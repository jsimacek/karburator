#!/usr/bin/env python3
"""Post-PDN OpenROAD Python (odb) hook for core_pair.

Clean, readable Python port of all ODB post-processing previously embedded inside
macros/core_pair/pdn_cfg.tcl (leaving pdn_cfg.tcl with only declarative pdngen lines):
  1. SRAM VDD!/VDDARRAY!/VSS! bridge shapes & VDDARRAY! M3 buses.
  2. SRAM M4 vertical stripe + dbBPin 4.0 um trim (clear of M3 bus zone).
  3. Dynamic horizontal M3 buses tying all 20 SRAM VDD!/VSS! fingers to flanking stripes.
  4. dual_latch_bank_16x9 pinless-#N M3 bridges tied to nearest full-height boulevard M4 stripe.
  5. Generalized pin-segment-only placement halos (macro_pin_halo policy table).
  6. Dynamic Metal4 signal-routing obstructions over SRAM macros (after check_power_grid!).
"""
from __future__ import annotations

import argparse
from typing import Dict, List, Optional, Tuple

import odb

# Per-macro pin-segment halo policy: (depth_um, pad_um, merge_gap_um)
MACRO_PIN_HALO = {
    "RM_IHPSG13_1P_64x16_c2": (5.00, 1.50, 12.0),
    "dual_latch_bank_16x9": (3.78, 1.00, 8.0),
}
EDGE_TOL_DBU = 2000


def xform_box(
    ix0: int, iy0: int, ix1: int, iy1: int, orient: str, bx0: int, by0: int, bx1: int, by1: int
) -> Tuple[int, int, int, int]:
    if orient in ("FS", "MX"):
        return (ix0 + bx0, iy1 - by1, ix0 + bx1, iy1 - by0)
    if orient in ("FN", "MY"):
        return (ix1 - bx1, iy0 + by0, ix1 - bx0, iy0 + by1)
    if orient in ("S", "R180"):
        return (ix1 - bx1, iy1 - by1, ix1 - bx0, iy1 - by0)
    return (ix0 + bx0, iy0 + by0, ix0 + bx1, iy0 + by1)


def find_block_via34(block):
    for v in block.getVias():
        names = {b.getTechLayer().getName() for b in v.getBoxes()}
        if "Metal3" in names and "Metal4" in names:
            return v
    return None


def find_narrow_via23(tech):
    for tv in tech.getVias():
        has_m2 = has_m3 = has_v2 = False
        max_m2_w = 0
        for b in tv.getBoxes():
            ln = b.getTechLayer().getName()
            if ln == "Metal2":
                has_m2 = True
                max_m2_w = max(max_m2_w, b.xMax() - b.xMin())
            elif ln == "Metal3":
                has_m3 = True
            elif ln == "Via2":
                has_v2 = True
        if has_m2 and has_m3 and has_v2 and max_m2_w <= 480:
            return tv
    return None


def merge_intervals(ivs: List[Tuple[int, int]], merge_gap: int) -> List[Tuple[int, int]]:
    if not ivs:
        return []
    ivs_s = sorted(ivs, key=lambda t: t[0])
    merged: List[Tuple[int, int]] = []
    c0, c1 = ivs_s[0]
    for n0, n1 in ivs_s[1:]:
        if n0 <= c1 + merge_gap:
            c1 = max(c1, n1)
        else:
            merged.append((c0, c1))
            c0, c1 = n0, n1
    merged.append((c0, c1))
    return merged


def add_clamped_blockage(block, die, x0: int, y0: int, x1: int, y1: int) -> bool:
    x0 = max(die.xMin(), x0)
    y0 = max(die.yMin(), y0)
    x1 = min(die.xMax(), x1)
    y1 = min(die.yMax(), y1)
    if x1 > x0 and y1 > y0:
        odb.dbBlockage_create(block, x0, y0, x1, y1)
        return True
    return False


def is_sram_top_orient(orient: str) -> bool:
    return orient in ("FS", "MX", "S", "R180")


def is_xflip_orient(orient: str) -> bool:
    return orient in ("FN", "MY", "S", "R180")


def bridge_sram_vddarray(block, tech, via34, vdd_name: str, gnd_name: str) -> None:
    m3 = tech.findLayer("Metal3")
    m4 = tech.findLayer("Metal4")
    for net_name, pin_names in ((vdd_name, ("VDD!", "VDDARRAY!")), (gnd_name, ("VSS!",))):
        net = block.findNet(net_name)
        if net is None or not net.getSWires():
            continue
        swire = net.getSWires()[0]
        stripe_xs = [
            (b.xMin(), b.xMax())
            for b in swire.getWires()
            if not b.isVia()
            and b.getTechLayer().getName() == "Metal4"
            and (b.xMax() - b.xMin()) < 10000
            and (b.yMax() - b.yMin()) > 10000
        ]
        vddarr_band: Dict[Tuple[int, int, int, int], Tuple[int, int, int, int, int]] = {}
        for inst in block.getInsts():
            master = inst.getMaster()
            if master.getName() != "RM_IHPSG13_1P_64x16_c2":
                continue
            bb = inst.getBBox()
            ix0, iy0, ix1, iy1 = bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()
            orient = inst.getOrient()
            for pname in pin_names:
                mterm = master.findMTerm(pname)
                if mterm is None:
                    continue
                for mpin in mterm.getMPins():
                    for g in mpin.getGeometry():
                        if g.getTechLayer().getName() != "Metal4":
                            continue
                        px0, py0, px1, py1 = xform_box(
                            ix0, iy0, ix1, iy1, orient, g.xMin(), g.yMin(), g.xMax(), g.yMax()
                        )
                        if pname == "VDDARRAY!":
                            for sx0, sx1 in stripe_xs:
                                bx0, bx1 = max(sx0, px0), min(sx1, px1)
                                if bx1 - bx0 >= 440:
                                    odb.dbSBox_create(swire, m4, bx0, py0, bx1, py1, "STRIPE")
                            if via34 is not None:
                                fcx = (px0 + px1) // 2
                                if py1 == iy1:
                                    ch_y0, ch_y1 = iy1 + 5900, iy1 + 6900
                                    ch_cy = (ch_y0 + ch_y1) // 2
                                    odb.dbSBox_create(swire, m4, fcx - 1050, iy1 - 500, fcx + 1050, ch_y1, "STRIPE")
                                    odb.dbSBox_create(swire, via34, fcx, ch_cy, "STRIPE")
                                    vddarr_band[(ix0, iy0, ix1, iy1)] = (ix0, ix1, ch_y0, ch_y1, ch_cy)
                                elif py0 == iy0:
                                    ch_y0, ch_y1 = iy0 - 5340, iy0 - 4340
                                    ch_cy = (ch_y0 + ch_y1) // 2
                                    odb.dbSBox_create(swire, m4, fcx - 1050, ch_y0, fcx + 1050, iy0 + 500, "STRIPE")
                                    odb.dbSBox_create(swire, via34, fcx, ch_cy, "STRIPE")
                                    vddarr_band[(ix0, iy0, ix1, iy1)] = (ix0, ix1, ch_y0, ch_y1, ch_cy)
        if net_name == vdd_name and via34 is not None:
            for ix0, ix1, ch_y0, ch_y1, ch_cy in vddarr_band.values():
                left_cands = [(sx0 + sx1) // 2 for sx0, sx1 in stripe_xs if sx1 < ix0]
                right_cands = [(sx0 + sx1) // 2 for sx0, sx1 in stripe_xs if sx0 > ix1]
                if left_cands and right_cands:
                    lx, rx = max(left_cands), min(right_cands)
                    odb.dbSBox_create(swire, m3, lx - 1050, ch_y0, rx + 1050, ch_y1, "STRIPE")
                    odb.dbSBox_create(swire, via34, lx, ch_cy, "STRIPE")
                    odb.dbSBox_create(swire, via34, rx, ch_cy, "STRIPE")


def trim_sram_stripes_and_bpins(block, tech, net_names: Tuple[str, ...]) -> None:
    m4 = tech.findLayer("Metal4")
    for inst in block.getInsts():
        if inst.getMaster().getName() != "RM_IHPSG13_1P_64x16_c2":
            continue
        bb = inst.getBBox()
        ix0, iy0, ix1, iy1 = bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()
        is_top = is_sram_top_orient(inst.getOrient())
        vdd_name = net_names[0] if net_names else "VPWR"
        trimmed = 0
        bp_rebuilt = 0
        for nname in net_names:
            bot_trim = 0 if (is_top and nname == vdd_name) else (6000 if is_top else 4000)
            top_trim = 0 if (not is_top and nname == vdd_name) else (4000 if is_top else 6000)
            net = block.findNet(nname)
            if net is None:
                continue
            for sw in net.getSWires():
                to_trim = []
                to_drop_vias = []
                for b in sw.getWires():
                    if b.isVia():
                        bx0, by0, bx1, by1 = b.xMin(), b.yMin(), b.xMax(), b.yMax()
                        if bx1 <= ix0 or bx0 >= ix1:
                            continue
                        if (bot_trim and (iy0 - bot_trim) < by1 and by0 < (iy0 + 500)) or (
                            top_trim and (iy1 - 500) < by1 and by0 < (iy1 + top_trim)
                        ):
                            to_drop_vias.append(b)
                        continue
                    if b.getTechLayer().getName() != "Metal4":
                        continue
                    bx0, by0, bx1, by1 = b.xMin(), b.yMin(), b.xMax(), b.yMax()
                    if (bx1 - bx0) >= 10000 or bx1 <= ix0 or bx0 >= ix1:
                        continue
                    nx0, ny0, nx1, ny1 = bx0, by0, bx1, by1
                    changed = False
                    if bot_trim and (iy0 - bot_trim) < ny1 <= (iy0 + 500):
                        ny1 = iy0 - bot_trim
                        changed = True
                    if top_trim and (iy1 - 500) <= ny0 < (iy1 + top_trim):
                        ny0 = iy1 + top_trim
                        changed = True
                    if changed:
                        to_trim.append((b, nx0, ny0, nx1, ny1))
                for vb in to_drop_vias:
                    odb.dbSBox_destroy(vb)
                    trimmed += 1
                for old_b, nx0, ny0, nx1, ny1 in to_trim:
                    odb.dbSBox_destroy(old_b)
                    if ny1 > ny0:
                        odb.dbSBox_create(sw, m4, nx0, ny0, nx1, ny1, "STRIPE")
                    trimmed += 1
            for bterm in net.getBTerms():
                recreate = []
                drop_bpins = []
                for bpin in bterm.getBPins():
                    touched = False
                    for b in bpin.getBoxes():
                        if b.getTechLayer().getName() != "Metal4":
                            continue
                        bx0, by0, bx1, by1 = b.xMin(), b.yMin(), b.xMax(), b.yMax()
                        if (bx1 - bx0) >= 10000 or bx1 <= ix0 or bx0 >= ix1:
                            continue
                        if (bot_trim and (iy0 - bot_trim) < by1 <= (iy0 + 500)) or (
                            top_trim and (iy1 - 500) <= by0 < (iy1 + top_trim)
                        ):
                            touched = True
                    if touched:
                        for b in bpin.getBoxes():
                            lyr = b.getTechLayer()
                            bx0, by0, bx1, by1 = b.xMin(), b.yMin(), b.xMax(), b.yMax()
                            if lyr.getName() == "Metal4" and (bx1 - bx0) < 10000 and bx1 > ix0 and bx0 < ix1:
                                if bot_trim and (iy0 - bot_trim) < by1 <= (iy0 + 500):
                                    by1 = iy0 - bot_trim
                                if top_trim and (iy1 - 500) <= by0 < (iy1 + top_trim):
                                    by0 = iy1 + top_trim
                            if by1 > by0:
                                recreate.append((lyr, bx0, by0, bx1, by1))
                        drop_bpins.append(bpin)
                for bpin in drop_bpins:
                    odb.dbBPin_destroy(bpin)
                for lyr, rx0, ry0, rx1, ry1 in recreate:
                    nbp = odb.dbBPin_create(bterm)
                    nbp.setPlacementStatus("FIRM")
                    odb.dbBox_create(nbp, lyr, rx0, ry0, rx1, ry1)
                    bp_rebuilt += 1
        print(f"INFO: Trimmed {trimmed} M4 stripe(s) & rebuilt {bp_rebuilt} dbBPin box(es) for {inst.getName()}.")


def tie_sram_m3_buses(block, tech, via34, vdd_name: str, gnd_name: str) -> None:
    if via34 is None:
        return
    m3 = tech.findLayer("Metal3")
    m4 = tech.findLayer("Metal4")
    specs = (
        (vdd_name, "VDD!", "bot", -1000),
        (gnd_name, "VSS!", "bot", -2500),
        (vdd_name, "VDD!", "top", 1000),
        (gnd_name, "VSS!", "top", 2500),
    )
    for net_name, pname, side, bus_dy in specs:
        net = block.findNet(net_name)
        if net is None or not net.getSWires():
            continue
        swire = net.getSWires()[0]
        full_sxs = [
            (b.xMin() + b.xMax()) // 2
            for b in swire.getWires()
            if not b.isVia()
            and b.getTechLayer().getName() == "Metal4"
            and (b.xMax() - b.xMin()) < 10000
            and (b.yMax() - b.yMin()) > 200000
        ]
        for inst in block.getInsts():
            master = inst.getMaster()
            if master.getName() != "RM_IHPSG13_1P_64x16_c2":
                continue
            orient = inst.getOrient()
            is_top = is_sram_top_orient(orient)
            if (side == "bot" and is_top) or (side == "top" and not is_top):
                continue
            bb = inst.getBBox()
            ix0, iy0, ix1, iy1 = bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()
            left_cands = [scx for scx in full_sxs if scx < ix0]
            right_cands = [scx for scx in full_sxs if scx > ix1]
            if not left_cands or not right_cands:
                continue
            lx, rx = max(left_cands), min(right_cands)
            bus_cy = (iy0 if side == "bot" else iy1) + bus_dy
            odb.dbSBox_create(swire, m3, lx - 1050, bus_cy - 500, rx + 1050, bus_cy + 500, "STRIPE")
            odb.dbSBox_create(swire, via34, lx, bus_cy, "STRIPE")
            odb.dbSBox_create(swire, via34, rx, bus_cy, "STRIPE")
            mterm = master.findMTerm(pname)
            if mterm is None:
                continue
            cnt = 0
            xflip = is_xflip_orient(orient)
            for mpin in mterm.getMPins():
                for g in mpin.getGeometry():
                    if g.getTechLayer().getName() != "Metal4":
                        continue
                    if side == "bot":
                        if iy0 + g.yMin() != iy0:
                            continue
                        y_lo, y_hi = bus_cy - 500, iy0 + 500
                    else:
                        if iy1 - g.yMin() != iy1:
                            continue
                        y_lo, y_hi = iy1 - 500, bus_cy + 500
                    mid_local = (g.xMin() + g.xMax()) // 2
                    fcx = (ix1 - mid_local) if xflip else (ix0 + mid_local)
                    odb.dbSBox_create(swire, m4, fcx - 1050, y_lo, fcx + 1050, y_hi, "STRIPE")
                    odb.dbSBox_create(swire, via34, fcx, bus_cy, "STRIPE")
                    cnt += 1
            print(f"INFO: Tied {cnt} {side} {net_name} ({pname}) fingers via M3 bus @ y={bus_cy/1000.0:.2f} um.")


def bridge_dual_latch_to_boulevard(block, tech, via34, vdd_name: str, gnd_name: str) -> None:
    m3 = tech.findLayer("Metal3")
    via23 = find_narrow_via23(tech)
    for net_name, pin_name, yoff in ((gnd_name, "VGND", 720), (vdd_name, "VPWR", 1920)):
        net = block.findNet(net_name)
        if net is None or not net.getSWires():
            continue
        swire = net.getSWires()[0]
        dl_sxs = [
            ((b.xMin() + b.xMax()) // 2, b.yMin(), b.yMax())
            for b in swire.getWires()
            if not b.isVia()
            and b.getTechLayer().getName() == "Metal4"
            and (b.xMax() - b.xMin()) < 10000
            and (b.yMax() - b.yMin()) > 10000
        ]
        for inst in block.getInsts():
            master = inst.getMaster()
            if master.getName() != "dual_latch_bank_16x9":
                continue
            bb = inst.getBBox()
            ix0, iy0, ix1, iy1 = bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()
            xflip = is_xflip_orient(inst.getOrient())
            mterm = master.findMTerm(pin_name)
            if mterm is None:
                continue
            # Auto-detect pinless edge from PG Metal2 stripes:
            #   s36 stripes touch local y==0 (pinless #S) -> bar_y = iy0 + yoff
            #   sq_v6 stripes touch local y==height (pinless #N) -> bar_y = iy1 - yoff
            touches_bot = any(
                g.getTechLayer().getName() == "Metal2" and g.yMin() <= 500
                for mpin in mterm.getMPins()
                for g in mpin.getGeometry()
            )
            bar_y = (iy0 + yoff) if touches_bot else (iy1 - yoff)
            min_x, max_x = ix1, ix0
            seen_pcx = set()
            for mpin in mterm.getMPins():
                for g in mpin.getGeometry():
                    if g.getTechLayer().getName() != "Metal2":
                        continue
                    if (g.yMax() - g.yMin()) < 1000:
                        continue
                    mid_local = (g.xMin() + g.xMax()) // 2
                    pcx = (ix1 - mid_local) if xflip else (ix0 + mid_local)
                    if pcx in seen_pcx:
                        continue
                    seen_pcx.add(pcx)
                    min_x, max_x = min(min_x, pcx), max(max_x, pcx)
                    if via23 is not None:
                        odb.dbSBox_create(swire, via23, pcx, bar_y, "STRIPE")
            best = None
            for scx, sy0, sy1 in dl_sxs:
                if sy0 > bar_y or sy1 < bar_y or (ix0 <= scx <= ix1):
                    continue
                d = (ix0 - scx) if scx < ix0 else (scx - ix1)
                if best is None or d < best[0]:
                    best = (d, scx)
            if best is not None:
                scx = best[1]
                min_x, max_x = min(min_x, scx), max(max_x, scx)
                if via34 is not None:
                    odb.dbSBox_create(swire, via34, scx, bar_y, "STRIPE")
                print(
                    f"INFO: Tied {inst.getName()} {net_name} M3 bridge @ y={bar_y/1000.0:.2f} um "
                    f"-> boulevard M4 stripe @ x={scx/1000.0:.2f} um."
                )
            if max_x > min_x:
                odb.dbSBox_create(swire, m3, min_x - 240, bar_y - 240, max_x + 240, bar_y + 240, "STRIPE")


def create_pin_segment_halos(block) -> None:
    die = block.getDieArea()
    count = 0
    for inst in block.getInsts():
        master = inst.getMaster()
        mname = master.getName()
        if mname not in MACRO_PIN_HALO:
            continue
        depth_um, pad_um, gap_um = MACRO_PIN_HALO[mname]
        depth, pad, gap = int(round(depth_um * 1000)), int(round(pad_um * 1000)), int(round(gap_um * 1000))
        bb = inst.getBBox()
        ix0, iy0, ix1, iy1 = bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()
        orient = inst.getOrient()
        edge_ivs: Dict[str, List[Tuple[int, int]]] = {e: [] for e in ("W", "E", "S", "N")}
        for mterm in master.getMTerms():
            if mterm.getSigType() in ("POWER", "GROUND"):
                continue
            for mpin in mterm.getMPins():
                for g in mpin.getGeometry():
                    gx0, gy0, gx1, gy1 = xform_box(
                        ix0, iy0, ix1, iy1, orient, g.xMin(), g.yMin(), g.xMax(), g.yMax()
                    )
                    if gx0 - ix0 <= EDGE_TOL_DBU:
                        edge_ivs["W"].append((gy0, gy1))
                    if ix1 - gx1 <= EDGE_TOL_DBU:
                        edge_ivs["E"].append((gy0, gy1))
                    if gy0 - iy0 <= EDGE_TOL_DBU:
                        edge_ivs["S"].append((gx0, gx1))
                    if iy1 - gy1 <= EDGE_TOL_DBU:
                        edge_ivs["N"].append((gx0, gx1))
        for e in ("W", "E", "S", "N"):
            for s0, s1 in merge_intervals(edge_ivs[e], gap):
                p0, p1 = s0 - pad, s1 + pad
                if e == "W":
                    rect = (ix0 - depth, p0, ix0, p1)
                elif e == "E":
                    rect = (ix1, p0, ix1 + depth, p1)
                elif e == "S":
                    rect = (p0, iy0 - depth, p1, iy0)
                else:
                    rect = (p0, iy1, p1, iy1 + depth)
                if add_clamped_blockage(block, die, *rect):
                    count += 1
                    print(
                        f"INFO: Pin-segment halo {inst.getName()} #{e}: "
                        f"{p0/1000.0:.2f}..{p1/1000.0:.2f} um (depth {depth_um:.2f} um)."
                    )
    print(f"INFO: Created {count} generalized pin-segment halo strip(s).")


def _merge_2d_rects(
    rects: List[Tuple[int, int, int, int]], merge_gap_x: int = 0
) -> List[Tuple[int, int, int, int]]:
    """Merge rectangles that share vertical span and overlap/touch (within merge_gap_x) in X."""
    if not rects:
        return []
    out = sorted(rects, key=lambda r: (r[1], r[3], r[0], r[2]))
    changed = True
    while changed:
        changed = False
        nxt: List[Tuple[int, int, int, int]] = []
        for r in out:
            x0, y0, x1, y1 = r
            merged = False
            for i, (px0, py0, px1, py1) in enumerate(nxt):
                if py0 == y0 and py1 == y1 and x0 <= px1 + merge_gap_x and px0 <= x1 + merge_gap_x:
                    nxt[i] = (min(px0, x0), y0, max(px1, x1), y1)
                    merged = True
                    changed = True
                    break
                if px0 == x0 and px1 == x1 and y0 <= py1 and py0 <= y1:
                    nxt[i] = (x0, min(py0, y0), x1, max(py1, y1))
                    merged = True
                    changed = True
                    break
            if not merged:
                nxt.append(r)
        out = nxt
    return out


def add_sram_m4_routing_obstructions(
    block, tech, margin_um: float = 0.0, merge_gap_um: float = 0.50
) -> None:
    """Block only actual Metal4 OBS and POWER/GROUND MPin shapes on SRAM macros.

    Unlike a full-macro bbox obstruction (which forces vertical routing into side chimneys),
    this reads each SRAM master's real Metal4 obstructions and PG pin geometry from OpenDB
    so open Metal4 channels between power fingers remain routable.
    """
    m4 = tech.findLayer("Metal4")
    margin = int(round(margin_um * 1000))
    merge_gap = int(round(merge_gap_um * 1000))
    total_obs_created = 0
    for inst in block.getInsts():
        master = inst.getMaster()
        if master.getName() != "RM_IHPSG13_1P_64x16_c2":
            continue
        bb = inst.getBBox()
        ix0, iy0, ix1, iy1 = bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()
        orient = inst.getOrient()

        raw_obs_rects: List[Tuple[int, int, int, int]] = []
        raw_pg_rects: List[Tuple[int, int, int, int]] = []
        pg_by_name: Dict[str, int] = {}

        for g in master.getObstructions():
            if g.getTechLayer().getName() != "Metal4":
                continue
            rx0, ry0, rx1, ry1 = xform_box(
                ix0, iy0, ix1, iy1, orient, g.xMin(), g.yMin(), g.xMax(), g.yMax()
            )
            raw_obs_rects.append((rx0, ry0, rx1, ry1))

        for mterm in master.getMTerms():
            if mterm.getSigType() not in ("POWER", "GROUND"):
                continue
            pname = mterm.getName()
            for mpin in mterm.getMPins():
                for g in mpin.getGeometry():
                    if g.getTechLayer().getName() != "Metal4":
                        continue
                    rx0, ry0, rx1, ry1 = xform_box(
                        ix0, iy0, ix1, iy1, orient, g.xMin(), g.yMin(), g.xMax(), g.yMax()
                    )
                    raw_pg_rects.append((rx0, ry0, rx1, ry1))
                    pg_by_name[pname] = pg_by_name.get(pname, 0) + 1

        all_rects: List[Tuple[int, int, int, int]] = []
        for x0, y0, x1, y1 in raw_obs_rects + raw_pg_rects:
            cx0 = max(ix0, x0 - margin)
            cy0 = max(iy0, y0 - margin)
            cx1 = min(ix1, x1 + margin)
            cy1 = min(iy1, y1 + margin)
            if cx1 > cx0 and cy1 > cy0:
                all_rects.append((cx0, cy0, cx1, cy1))

        merged = _merge_2d_rects(all_rects, merge_gap_x=merge_gap)
        for x0, y0, x1, y1 in merged:
            odb.dbObstruction_create(block, m4, x0, y0, x1, y1)
        total_obs_created += len(merged)

        # Report union x-width coverage across full macro height for quick sanity check.
        macro_area = max(1, (ix1 - ix0) * (iy1 - iy0))
        rect_area_sum = sum((x1 - x0) * (y1 - y0) for x0, y0, x1, y1 in merged)
        print(
            f"INFO: {inst.getName()} selective Metal4 OBS: "
            f"raw_obs={len(raw_obs_rects)}, raw_pg={len(raw_pg_rects)} {pg_by_name}, "
            f"merged={len(merged)} rect(s), area_sum/macro={100.0 * rect_area_sum / macro_area:.1f}% "
            f"(margin={margin_um:.2f} um, merge_gap={merge_gap_um:.2f} um)."
        )
        for x0, y0, x1, y1 in merged[:16]:
            print(
                f"INFO:   M4 obs [{x0/1000.0:6.2f}, {y0/1000.0:6.2f}] - "
                f"[{x1/1000.0:6.2f}, {y1/1000.0:6.2f}] "
                f"(w={(x1-x0)/1000.0:.2f} um, h={(y1-y0)/1000.0:.2f} um)"
            )
        if len(merged) > 16:
            print(f"INFO:   ... ({len(merged) - 16} more)")
    print(f"INFO: Added {total_obs_created} selective SRAM Metal4 routing obstruction(s).")


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--input-lef", action="append", default=[])
    ap.add_argument("--step-config", required=False)
    ap.add_argument("--output-odb", required=True)
    ap.add_argument("--output-def", required=False)
    ap.add_argument("--vdd-pin", default="VPWR")
    ap.add_argument("--gnd-pin", default="VGND")
    ap.add_argument("--include-m4-obs", action="store_true")
    ap.add_argument("input_odb")
    args = ap.parse_args()

    db = odb.dbDatabase.create()
    for lef in args.input_lef:
        odb.read_lef(db, lef)
    odb.read_db(db, args.input_odb)
    tech = db.getTech()
    block = db.getChip().getBlock()

    via34 = find_block_via34(block)
    bridge_sram_vddarray(block, tech, via34, args.vdd_pin, args.gnd_pin)
    trim_sram_stripes_and_bpins(block, tech, (args.vdd_pin, args.gnd_pin))
    tie_sram_m3_buses(block, tech, via34, args.vdd_pin, args.gnd_pin)
    bridge_dual_latch_to_boulevard(block, tech, via34, args.vdd_pin, args.gnd_pin)
    create_pin_segment_halos(block)
    if args.include_m4_obs:
        add_sram_m4_routing_obstructions(block, tech)

    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
