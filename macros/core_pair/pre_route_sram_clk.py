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
    detour_x = nearest_track(tg4, DETOUR_X_DBU)
    top_y = nearest_track(tg3, TOP_ESC_Y_DBU)
    bot_y = nearest_track(tg3, BOT_ESC_Y_DBU)
    drop_x = nearest_track(tg4, 206880)  # snapped M4 X track for upper clkbuf/clkload drops

    def pin_center(iterm):
        geoms = iterm.getGeometries()
        g_layer, r = geoms[0]
        return g_layer, snap_5nm((r.xMin() + r.xMax()) / 2), snap_5nm((r.yMin() + r.yMax()) / 2)

    _, s0_x_raw, s0_y = pin_center(sram0.findITerm("A_CLK"))
    _, s1_x_raw, s1_y = pin_center(sram1.findITerm("A_CLK"))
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

    # 1. Main SRAM detour: sram[1]/A_CLK (M2) -> top_y (M3) -> detour_x (M4) -> bot_y (M3) -> sram[0]/A_CLK (M2)
    enc.newPath(m2, "FIXED")
    enc.addPoint(s1_x_raw, s1_y)
    if s1_x != s1_x_raw:
        enc.addPoint(s1_x, s1_y)
    enc.addPoint(s1_x, top_y)
    enc.addTechVia(via23)
    enc.addPoint(detour_x, top_y)
    enc.addTechVia(via34)
    enc.addPoint(detour_x, bot_y)
    enc.addTechVia(via34)
    enc.addPoint(s0_x, bot_y)
    enc.addTechVia(via23)
    enc.addPoint(s0_x, s0_y)
    if s0_x != s0_x_raw:
        enc.addPoint(s0_x_raw, s0_y)

    # 2. Connect every remaining pin (e.g. clkbuf_1_0__f_clk, clkload0) into (s1_x, top_y)
    #    using on-grid M3 horizontal + M4 vertical drop (avoids off-grid M2 crowding at x~206).
    for iname, play, px, py in others:
        track_y = nearest_track(tg3, py)
        px_grid = nearest_track(tg4, px)
        enc.newPath(m1 if play == m1 else m2, "FIXED")
        enc.addPoint(px, py)
        if play == m1:
            enc.addTechVia(via12)
        if px_grid != px:
            enc.addPoint(px_grid, py)
        if py != track_y:
            enc.addPoint(px_grid, track_y)
        enc.addTechVia(via23)
        if px_grid != drop_x:
            enc.addPoint(drop_x, track_y)
        enc.addTechVia(via34)
        enc.addPoint(drop_x, top_y)
        enc.addTechVia(via34)
        if drop_x != s1_x:
            enc.addPoint(s1_x, top_y)
        print(
            f"INFO:   connected {iname.replace(chr(92), '')} "
            f"({px/1000:.2f}, {py/1000:.2f}) [{play.getName()}] -> M4 x={drop_x/1000:.2f} "
            f"-> ({s1_x/1000:.2f}, {top_y/1000:.2f}) [M3]"
        )

    enc.end()
    print(
        f"INFO: Pre-routed {net0.getName()} completely around sram[1]: "
        f"x_detour={detour_x/1000:.2f} um (M4), y_top={top_y/1000:.2f} um (M3), y_bot={bot_y/1000:.2f} um (M3), "
        f"{len(others) + 2} pin(s) connected."
    )
    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
