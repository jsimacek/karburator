#!/usr/bin/env python3
"""Pre-route regular horizontal Metal3 row buses (row_tie_hi & word_clk) via OpenROAD Python odb API.

Direct Python port of gen_fixed_m3_buses.tcl for dual_latch_bank_16x9_sq (32 rows):
  - u_bank_a word rows: R00..R15 (y =  3.78.. 60.48 um)
  - u_bank_b word rows: R16..R31 (y = 64.26..120.96 um)
  - offset 3 (row_y + 1.68 um): row_tie_hi
  - offset 4 (row_y + 2.10 um): word_clk[*]
"""
from __future__ import annotations

import argparse
from collections import defaultdict
from typing import Dict, List, Optional, Tuple

import odb

ROW_H_DBU = 3780
ROW_TIE_YOFF = 1680
WORD_CLK_YOFF = 2100
PDN_CLEAR_DBU = 480


def snap_5nm(v: float) -> int:
    return int(round(v / 5.0)) * 5


def find_tech_via(tech, bot_layer: str, top_layer: str, max_w: int):
    for tv in tech.getVias():
        has_b = has_t = False
        max_bw = 0
        for b in tv.getBoxes():
            ln = b.getTechLayer().getName()
            if ln == bot_layer:
                has_b = True
                w = b.xMax() - b.xMin()
                if w > max_bw:
                    max_bw = w
            if ln == top_layer:
                has_t = True
        if has_b and has_t and max_bw <= max_w:
            return tv
    return None


def iterm_m1_box(iterm) -> Optional[Tuple[int, int, int, int]]:
    mterm = iterm.getMTerm()
    inst = iterm.getInst()
    bbox = inst.getBBox()
    ix0, iy0, ix1, iy1 = bbox.xMin(), bbox.yMin(), bbox.xMax(), bbox.yMax()
    orient = inst.getOrient()
    for mpin in mterm.getMPins():
        for g in mpin.getGeometry():
            if g.getTechLayer().getName() != "Metal1":
                continue
            bx0, by0, bx1, by1 = g.xMin(), g.yMin(), g.xMax(), g.yMax()
            if orient in ("FS", "MX"):
                return (ix0 + bx0, iy1 - by1, ix0 + bx1, iy1 - by0)
            if orient in ("FN", "MY"):
                return (ix1 - bx1, iy0 + by0, ix1 - bx0, iy0 + by1)
            if orient in ("S", "R180"):
                return (ix1 - bx1, iy1 - by1, ix1 - bx0, iy1 - by0)
            return (ix0 + bx0, iy0 + by0, ix0 + bx1, iy0 + by1)
    return None


def find_net_flex(block, *candidates: str):
    for name in candidates:
        n = block.findNet(name)
        if n is not None:
            return n
    return None


def collect_m3_row_bus(net, row_y: int, bus_yoff: int, skip_xs: List[int]):
    bus_y = snap_5nm(row_y + bus_yoff)
    y_lo, y_hi = row_y, row_y + ROW_H_DBU
    pins: List[Tuple[int, int]] = []
    for iterm in net.getITerms():
        box = iterm_m1_box(iterm)
        if box is None:
            return None
        x0, y0, x1, y1 = box
        py = (y0 + y1) // 2
        if py < y_lo or py >= y_hi:
            return None
        cx = snap_5nm((x0 + x1) // 2)
        sy = snap_5nm(py)
        if any(abs(cx - kx) < PDN_CLEAR_DBU for kx in skip_xs):
            print(f"INFO: Skipping {net.getName()} (pin {iterm.getName()} at {cx} within {PDN_CLEAR_DBU}nm of PDN M2 stripe)")
            return None
        pins.append((cx, sy))
    if len(pins) < 2:
        return None
    xs = [p[0] for p in pins]
    return (min(xs), max(xs), bus_y, pins)


def emit_net_buses(tech, net, bus_list, via12, via23) -> int:
    m1 = tech.findLayer("Metal1")
    m2 = tech.findLayer("Metal2")
    m3 = tech.findLayer("Metal3")
    wire = net.getWire()
    if wire is None:
        wire = odb.dbWire_create(net)
    enc = odb.dbWireEncoder()
    enc.begin(wire)
    total_pins = 0
    for min_x, max_x, bus_y, pins in bus_list:
        enc.newPath(m3, "ROUTED")
        enc.addPoint(min_x, bus_y)
        enc.addPoint(max_x, bus_y)
        for sx, sy in pins:
            enc.newPath(m1, "ROUTED")
            enc.addPoint(sx, sy)
            enc.addTechVia(via12)
            if sy != bus_y:
                enc.addPoint(sx, bus_y)
            enc.addTechVia(via23)
            py0 = min(sy, bus_y) - 145
            py1 = max(sy, bus_y) + 145
            if py1 - py0 < 520:
                mid = snap_5nm((py0 + py1) / 2.0)
                py0, py1 = mid - 260, mid + 260
            py0, py1 = snap_5nm(py0), snap_5nm(py1)
            enc.newPath(m2, "ROUTED")
            enc.addPoint(sx, bus_y)
            enc.addRect(-145, py0 - bus_y, 145, py1 - bus_y)
        total_pins += len(pins)
    enc.end()
    return total_pins


def pre_route_m3_buses(block, tech) -> None:
    via12 = find_tech_via(tech, "Metal1", "Metal2", 350)
    via23 = find_tech_via(tech, "Metal2", "Metal3", 350)
    if via12 is None or via23 is None:
        print("WARNING: Could not find narrow Via12/Via23 tech vias; skipping M3 bus pre-routing.")
        return

    pdn_xs: List[int] = []
    for nname in ("VPWR", "VGND"):
        pnet = block.findNet(nname)
        if pnet is None:
            continue
        for sw in pnet.getSWires():
            for b in sw.getWires():
                if not b.isVia() and b.getTechLayer().getName() == "Metal2" and (b.yMax() - b.yMin()) > 50000:
                    pdn_xs.append((b.xMin() + b.xMax()) // 2)

    net_buses: Dict[str, list] = defaultdict(list)
    net_objs: Dict[str, object] = {}

    def queue_bus(net, row_y: int, bus_yoff: int) -> None:
        if net is None:
            return
        bus = collect_m3_row_bus(net, row_y, bus_yoff, pdn_xs)
        if bus is None:
            return
        nname = net.getName()
        net_objs[nname] = net
        net_buses[nname].append(bus)

    for bank, r_base in (("u_bank_a", 0), ("u_bank_b", 16)):
        for w in range(16):
            ry = (r_base + w + 1) * ROW_H_DBU
            g, lw = w // 4, w % 4
            tie_net = find_net_flex(
                block,
                f"{bank}.gen_grp[{g}].gen_word[{lw}].row_tie_hi",
                f"{bank}.gen_grp\\[{g}\\].gen_word\\[{lw}\\].row_tie_hi",
            )
            clk_net = find_net_flex(
                block,
                f"{bank}.word_clk[{w}]",
                f"{bank}.word_clk\\[{w}\\]",
            )
            queue_bus(tie_net, ry, ROW_TIE_YOFF)
            queue_bus(clk_net, ry, WORD_CLK_YOFF)

    routed_buses = 0
    routed_pins = 0
    for nname, buses in net_buses.items():
        routed_pins += emit_net_buses(tech, net_objs[nname], buses, via12, via23)
        routed_buses += len(buses)
    print(
        f"INFO: Pre-routed {routed_buses} regular horizontal Metal3 row buses "
        f"across {len(net_buses)} nets ({routed_pins} pins) using "
        f"{via12.getName()} / {via23.getName()}."
    )


def main() -> None:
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

    pre_route_m3_buses(block, tech)

    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
