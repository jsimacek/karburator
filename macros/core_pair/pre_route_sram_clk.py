#!/usr/bin/env python3
"""Pre-route the SRAM clock net (gen_sram[0..1]/A_CLK) completely around sram[1].

Mirrors dual_latch_bank_16x9_sq/pre_route_m3_buses.py using Karburator.PreRouteOdbPy
right before DetailedRouting (+OpenROAD.STAMidPNR-3).

Encodes a 100% complete dbWire for the net driving gen_sram[0]/A_CLK & gen_sram[1]/A_CLK:
  - Routes from sram[1]/A_CLK's upper M3 escape right to the clear M4 track east of
    sram[1] (x=330.72 um, clear of VPWR at 328.64 and sram[1] at 319.36).
  - Drops straight down on M4 to the center-channel M3 track (y=89.04 um).
  - Runs left on M3 and drops on M2 into gen_sram[0]/A_CLK.
  - Connects all remaining pins (clkbuf, clkload) into (s1_x, top_y) on M1/M2/M3.
"""
from __future__ import annotations

import argparse

import odb

DETOUR_X_DBU = 330720   # snapped M4 X track east of sram[1] (319.36) & VPWR (328.64)
TOP_ESC_Y_DBU = 166740  # snapped M3 Y track just above sram[1] top (162.64)
BOT_ESC_Y_DBU = 89040   # snapped M3 Y track inside SRAM-SRAM center channel (75.70..94.50)


def snap_5nm(v: float) -> int:
    return int(round(v / 5.0)) * 5


def nearest_track(tracks, target: int) -> int:
    return min(tracks, key=lambda t: abs(t - target))


def collect_obstacles(block, layer_name: str, exclude_net):
    """Collect (x0, y0, x1, y1) DBU boxes on layer_name for PG special wires and obstructions."""
    boxes = []
    for net in block.getNets():
        if net == exclude_net or not net.isSpecial():
            continue
        for sw in net.getSWires():
            for sb in sw.getWires():
                if sb.isVia():
                    tv = sb.getTechVia() or sb.getBlockVia()
                    if tv is not None:
                        for tb in tv.getBoxes():
                            if tb.getTechLayer().getName() == layer_name:
                                x, y = sb.getViaXY()
                                boxes.append((x + tb.xMin(), y + tb.yMin(), x + tb.xMax(), y + tb.yMax()))
                elif sb.getTechLayer() and sb.getTechLayer().getName() == layer_name:
                    boxes.append((sb.xMin(), sb.yMin(), sb.xMax(), sb.yMax()))
    for obs in block.getObstructions():
        bb = obs.getBBox()
        lay = bb.getTechLayer()
        if lay and lay.getName() == layer_name:
            boxes.append((bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()))
    return boxes


def pick_clear_track(tracks, target: int, obstacles, is_horiz: bool, span_a: int, span_b: int,
                     min_y=None, max_y=None, min_x=None, half_w: int = 100, clearance: int = 210,
                     label: str = "") -> int | None:
    """Return the nearest track to target with zero PG/OBS collisions along [span_a, span_b]."""
    pad = half_w + clearance
    lo, hi = min(span_a, span_b), max(span_a, span_b)
    cands = sorted(tracks, key=lambda t: abs(t - target))
    for t in cands:
        if is_horiz and min_y is not None and t < min_y:
            continue
        if is_horiz and max_y is not None and t > max_y:
            continue
        if not is_horiz and min_x is not None and t < min_x:
            continue
        if is_horiz:
            rx0, ry0, rx1, ry1 = lo - pad, t - pad, hi + pad, t + pad
        else:
            rx0, ry0, rx1, ry1 = t - pad, lo - pad, t + pad, hi + pad
        hit = False
        for ox0, oy0, ox1, oy1 in obstacles:
            if ox0 < rx1 and ox1 > rx0 and oy0 < ry1 and oy1 > ry0:
                hit = True
                break
        if not hit:
            return t
    print(f"WARNING: No PG/OBS-clear track found for {label or 'segment'}.")
    return None


def find_tech_via(tech, name: str, bot_layer: str, top_layer: str):
    v = tech.findVia(name)
    if v is not None:
        return v
    for tv in tech.getVias():
        has_b = has_t = False
        for b in tv.getBoxes():
            ln = b.getTechLayer().getName()
            if ln == bot_layer:
                has_b = True
            if ln == top_layer:
                has_t = True
        if has_b and has_t:
            return tv
    raise RuntimeError(f"Via {bot_layer}<->{top_layer} not found")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--input-lef", action="append", default=[])
    ap.add_argument("--step-config", required=False)
    ap.add_argument("--output-odb", required=True)
    ap.add_argument("--output-def", required=False)
    ap.add_argument("input_odb")
    args = ap.parse_args()

    db = odb.dbDatabase.create()
    for lef in args.input_lef:
        odb.read_lef(db, lef)
    odb.read_db(db, args.input_odb)

    tech = db.getTech()
    block = db.getChip().getBlock()
    m1 = tech.findLayer("Metal1")
    m2 = tech.findLayer("Metal2")
    m3 = tech.findLayer("Metal3")
    m4 = tech.findLayer("Metal4")
    via12 = find_tech_via(tech, "Via1_s", "Metal1", "Metal2")
    via23 = find_tech_via(tech, "Via2_s", "Metal2", "Metal3")
    via34 = find_tech_via(tech, "Via3_s", "Metal3", "Metal4")

    sram0 = block.findInst("gen_sram[0].u_sram") or block.findInst("gen_sram\\[0\\].u_sram")
    sram1 = block.findInst("gen_sram[1].u_sram") or block.findInst("gen_sram\\[1\\].u_sram")
    if sram0 is None or sram1 is None:
        raise RuntimeError("Could not find gen_sram[0/1].u_sram")

    net0 = sram0.findITerm("A_CLK").getNet()
    net1 = sram1.findITerm("A_CLK").getNet()
    if net0 is None or net0 != net1:
        print("INFO: SRAM A_CLK pins are already on separate nets; nothing to pre-route.")
        odb.write_db(db, args.output_odb)
        if args.output_def:
            odb.write_def(block, args.output_def)
        return

    tg2 = block.findTrackGrid(m2).getGridX()
    tg3 = block.findTrackGrid(m3).getGridY()
    tg4 = block.findTrackGrid(m4).getGridX()
    obs_m3 = collect_obstacles(block, "Metal3", net0)
    obs_m4 = collect_obstacles(block, "Metal4", net0)

    def pin_center(iterm):
        geoms = iterm.getGeometries()
        g_layer, r = geoms[0]
        return g_layer, snap_5nm((r.xMin() + r.xMax()) / 2), snap_5nm((r.yMin() + r.yMax()) / 2)

    _, s0_x_raw, s0_y = pin_center(sram0.findITerm("A_CLK"))
    _, s1_x_raw, s1_y = pin_center(sram1.findITerm("A_CLK"))

    detour_x = pick_clear_track(tg4, DETOUR_X_DBU, obs_m4, False, 85000, 170000, min_x=320000, label="detour_x")
    bot_y = pick_clear_track(tg3, BOT_ESC_Y_DBU, obs_m3, True, s0_x_raw, detour_x, label="bot_y")
    top_y = pick_clear_track(tg3, TOP_ESC_Y_DBU, obs_m3, True, s1_x_raw, detour_x, min_y=s1_y + 1000, label="top_y")
    drop_x = pick_clear_track(tg4, 206880, obs_m4, False, top_y, 210000, label="drop_x")
    s0_esc_y = pick_clear_track(tg3, s0_y + 2000, obs_m3, True, s0_x_raw, detour_x, min_y=s0_y + 500, label="s0_esc_y")
    s1_esc_y = pick_clear_track(tg3, s1_y + 2000, obs_m3, True, s1_x_raw, detour_x, min_y=s1_y + 500, label="s1_esc_y")
    print(
        f"INFO: Clear tracks: detour_x={detour_x/1000:.2f}, drop_x={drop_x/1000:.2f}, "
        f"bot_y={bot_y/1000:.2f}, s0_esc_y={s0_esc_y/1000:.2f}, s1_esc_y={s1_esc_y/1000:.2f}, top_y={top_y/1000:.2f}"
    )
    # Snap vertical M2 stubs to the exact routing grid (avoids 0.03 um off-grid M2.b / shorts).
    s0_x = nearest_track(tg2, s0_x_raw)
    s1_x = nearest_track(tg2, s1_x_raw)

    others = []
    for it in net0.getITerms():
        iname = it.getInst().getName()
        if "u_sram" in iname:
            continue
        others.append((iname, *pin_center(it)))

    wire = net0.getWire()
    if wire is None:
        wire = odb.dbWire_create(net0)
    enc = odb.dbWireEncoder()
    enc.begin(wire)

    # Encode every path as ROUTED (not FIXED) so DRT keeps our clean detour as its
    # starting geometry while still being free to nudge segments if a neighbor is tight.
    WIRE_TYPE = "ROUTED"

    def route_pin_to_trunk(enc, play, px, py, trunk_x, trunk_y, tg2, tg3, m1, m2, via12, via23, via34):
        track_y = nearest_track(tg3, py)
        px_grid = nearest_track(tg2, px)
        enc.newPath(m1 if play == m1 else m2, WIRE_TYPE)
        enc.addPoint(px, py)
        if play == m1:
            enc.addTechVia(via12)
        if px_grid != px:
            enc.addPoint(px_grid, py)
        if py != track_y:
            enc.addPoint(px_grid, track_y)
        enc.addTechVia(via23)
        if px_grid != trunk_x:
            enc.addPoint(trunk_x, track_y)
        enc.addTechVia(via34)
        if track_y != trunk_y:
            enc.addPoint(trunk_x, trunk_y)

    # 1. Main SRAM clock detour:
    #    Drop straight up from sram[0]/A_CLK & sram[1]/A_CLK using exact pin-center X
    #    (avoids the 0.07 um M2.b corner notch!) to the PG/OBS-clear M3 tracks
    #    s0_esc_y / s1_esc_y, then detour east on M4 x=detour_x.
    enc.newPath(m2, WIRE_TYPE)
    enc.addPoint(s1_x_raw, s1_y)
    enc.addPoint(s1_x_raw, s1_esc_y)
    enc.addTechVia(via23)
    enc.addPoint(detour_x, s1_esc_y)
    enc.addTechVia(via34)
    enc.addPoint(detour_x, bot_y)
    enc.addTechVia(via34)
    enc.addPoint(s0_x_raw, bot_y)
    enc.addTechVia(via23)
    enc.addPoint(s0_x_raw, s0_y)

    # Branch up from (detour_x, s1_esc_y) on M4 to top_y for upper clkbuf/clkload connections
    enc.newPath(m4, WIRE_TYPE)
    enc.addPoint(detour_x, s1_esc_y)
    enc.addPoint(detour_x, top_y)
    enc.addTechVia(via34)
    enc.addPoint(drop_x, top_y)

    # Reserve the tracks just used by A_CLK so crossing signal nets pick separate tracks.
    pad = 310
    obs_m4.append((detour_x - pad, bot_y - pad, detour_x + pad, top_y + pad))
    obs_m3.append((min(s1_x_raw, detour_x) - pad, s1_esc_y - pad, max(s1_x_raw, detour_x) + pad, s1_esc_y + pad))
    obs_m3.append((min(s0_x_raw, detour_x) - pad, bot_y - pad, max(s0_x_raw, detour_x) + pad, bot_y + pad))
    obs_m3.append((min(drop_x, detour_x) - pad, top_y - pad, max(drop_x, detour_x) + pad, top_y + pad))

    # 2. Connect every remaining pin (e.g. clkbuf_1_0__f_clk, clkload0) into (drop_x, top_y)
    for iname, play, px, py in others:
        route_pin_to_trunk(enc, play, px, py, drop_x, top_y, tg2, tg3, m1, m2, via12, via23, via34)
        print(
            f"INFO:   connected {iname.replace(chr(92), '')} "
            f"({px/1000:.2f}, {py/1000:.2f}) [{play.getName()}] -> M4 x={drop_x/1000:.2f} "
            f"-> ({drop_x/1000:.2f}, {top_y/1000:.2f}) [M3, {WIRE_TYPE}]"
        )

    enc.end()
    print(
        f"INFO: Pre-routed {net0.getName()} ({WIRE_TYPE}) around sram[1]: "
        f"x_detour={detour_x/1000:.2f} um (M4), y_top={top_y/1000:.2f} um (M3), y_bot={bot_y/1000:.2f} um (M3), "
        f"{len(others) + 2} pin(s) connected."
    )

    # 3. Auto-detect and pre-route (ROUTED) any other SRAM signal net whose pins span
    #    across sram[1] (e.g. core_imem_rdata[8:9], sram_addr[*]).
    s0_bb = sram0.getBBox()
    s1_bb = sram1.getBBox()
    east_min_x = s1_bb.xMax() + 2000
    west_max_x = s1_bb.xMin() - 2000
    handled_nets = {net0.getName()}
    routed_sigs = 0

    for sram_inst in (sram0, sram1):
        for it in sram_inst.getITerms():
            snet = it.getNet()
            if snet is None or snet.isSpecial() or snet.getName() in handled_nets:
                continue
            pins = []
            for pit in snet.getITerms():
                geoms = pit.getGeometries()
                if not geoms:
                    continue
                pins.append((pit.getInst().getName(), *pin_center(pit)))
            if len(pins) < 2:
                continue
            has_below = any(py < s1_bb.yMin() for _, _, _, py in pins)
            has_above = any(py >= s1_bb.yMax() - 500 for _, _, _, py in pins)
            if not (has_below and has_above):
                continue

            handled_nets.add(snet.getName())
            avg_x = sum(px for _, _, px, _ in pins) / len(pins)
            mid_x = (s1_bb.xMin() + s1_bb.xMax()) / 2
            go_east = (avg_x >= mid_x)
            if go_east:
                dx = pick_clear_track(tg4, east_min_x + 4000, obs_m4, False, s0_bb.yMax(), s1_bb.yMax() + 6000,
                                      min_x=east_min_x, label=f"{snet.getName()}_east")
            else:
                # pick_clear_track has min_x only; filter west candidates directly
                west_cands = [t for t in tg4 if t <= west_max_x]
                dx = pick_clear_track(west_cands or tg4, west_max_x - 4000, obs_m4, False,
                                      s0_bb.yMax(), s1_bb.yMax() + 6000, label=f"{snet.getName()}_west")

            xs = [px for _, _, px, _ in pins] + [dx]
            sig_top_y = pick_clear_track(tg3, s1_bb.yMax() + 3000, obs_m3, True, min(xs), max(xs),
                                         min_y=s1_bb.yMax() + 500, half_w=100, clearance=100,
                                         label=f"{snet.getName()}_top_y")
            sig_bot_y = pick_clear_track(tg3, (s0_bb.yMax() + s1_bb.yMin()) // 2, obs_m3, True, min(xs), max(xs),
                                         min_y=s0_bb.yMax() + 500, max_y=s1_bb.yMin() - 500,
                                         half_w=100, clearance=100,
                                         label=f"{snet.getName()}_bot_y")
            if dx is None or sig_top_y is None or sig_bot_y is None:
                print(f"WARNING: Skipping {snet.getName().replace(chr(92), '')} (no clear track in channel).")
                continue

            sw = snet.getWire()
            if sw is None:
                sw = odb.dbWire_create(snet)
            senc = odb.dbWireEncoder()
            senc.begin(sw)

            # Main vertical M4 detour trunk connecting top_y <-> bot_y
            senc.newPath(m3, WIRE_TYPE)
            senc.addPoint(dx, sig_bot_y)
            senc.addTechVia(via34)
            senc.addPoint(dx, sig_top_y)
            senc.addTechVia(via34)

            for iname, play, px, py in pins:
                ty = sig_top_y if py >= s1_bb.yMax() - 500 else sig_bot_y
                tx = nearest_track(tg2, px)
                senc.newPath(m1 if play == m1 else m2, WIRE_TYPE)
                senc.addPoint(px, py)
                if play == m1:
                    senc.addTechVia(via12)
                if tx != px:
                    senc.addPoint(tx, py)
                if py != ty:
                    senc.addPoint(tx, ty)
                senc.addTechVia(via23)
                if tx != dx:
                    senc.addPoint(dx, ty)

            senc.end()
            # Reserve actual wire half-width (100 nm) so adjacent 0.42 um M3 / 0.48 um M4 tracks stay usable.
            sp = 100
            obs_m4.append((dx - sp, sig_bot_y - sp, dx + sp, sig_top_y + sp))
            obs_m3.append((min(xs) - sp, sig_top_y - sp, max(xs) + sp, sig_top_y + sp))
            obs_m3.append((min(xs) - sp, sig_bot_y - sp, max(xs) + sp, sig_bot_y + sp))
            routed_sigs += 1
            print(
                f"INFO: Pre-routed crossing signal {snet.getName().replace(chr(92), '')} ({WIRE_TYPE}): "
                f"{'east' if go_east else 'west'} x={dx/1000:.2f} um (M4), "
                f"y_top={sig_top_y/1000:.2f}, y_bot={sig_bot_y/1000:.2f}, {len(pins)} pin(s)."
            )

    print(f"INFO: Total crossing SRAM signal nets pre-routed ({WIRE_TYPE}): {routed_sigs}")
    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
