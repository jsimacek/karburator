#!/usr/bin/env python3
"""Pre-route horizontal Metal3 top-corridor buses for top_macro via OpenROAD Python odb API.

Mirrors macros/dual_latch_bank_16x9_sq/pre_route_m3_buses.py using the existing
Karburator.PreRouteOdbPy hook (right before GlobalRouting):
  - Collects the 32 core_pair[0..3] crossbar output pins (Metal2, flush at y=687.96 um)
  - Routes a vertical Metal2 riser underneath the packed Metal3 PG buses (y=688.40-691.20 um)
  - Drops a Via2_s onto an assigned snapped Metal3 track (y=691.74..704.76 um)
  - Runs straight left on Metal3 to x=95.0 um inside the left stdcell band
"""
from __future__ import annotations

import argparse
import re

import odb

PIN_RE = re.compile(r"(out_side[01]|out_oe|out_tx_d)\[[0-9]+\]")
TRACK_Y_MIN_DBU = 691740  # 0.54 um clear above VPWR Metal3 bus top (691.20 um)
TRACK_Y_MAX_DBU = 705000  # ~4 um clear below top TT IO pins
LEFT_X_DBU = 95000        # lands inside left stdcell band (< 99.84 um)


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
    m2 = tech.findLayer("Metal2")
    m3 = tech.findLayer("Metal3")
    via23 = tech.findVia("Via2_s") or find_tech_via(tech, "Metal2", "Metal3", 300)
    if m2 is None or m3 is None or via23 is None:
        raise RuntimeError("Required layer/via (Metal2, Metal3, Via2_s) not found")

    tg = block.findTrackGrid(m3)
    tracks = [y for y in tg.getGridY() if TRACK_Y_MIN_DBU <= y <= TRACK_Y_MAX_DBU]

    pins = []
    for inst in block.getInsts():
        if inst.getMaster().getName() != "core_pair":
            continue
        for it in inst.getITerms():
            if not PIN_RE.fullmatch(it.getMTerm().getName()):
                continue
            net = it.getNet()
            if net is None:
                continue
            geoms = [g[1] for g in it.getGeometries() if g[0] == m2]
            if not geoms:
                continue
            r = max(geoms, key=lambda rect: rect.yMax())
            pins.append((snap_5nm((r.xMin() + r.xMax()) / 2), snap_5nm((r.yMin() + r.yMax()) / 2), net))

    pins.sort(key=lambda p: p[0])
    if len(pins) > len(tracks):
        raise RuntimeError(f"Need {len(pins)} Metal3 tracks, only {len(tracks)} available")

    routed = 0
    for idx, (cx, y_pin, net) in enumerate(pins):
        if cx <= LEFT_X_DBU:
            continue
        bus_y = snap_5nm(tracks[idx])
        wire = net.getWire()
        if wire is None:
            wire = odb.dbWire_create(net)
        enc = odb.dbWireEncoder()
        enc.begin(wire)
        enc.newPath(m2, "ROUTED")
        enc.addPoint(cx, y_pin)
        enc.addPoint(cx, bus_y)
        enc.addTechVia(via23)
        enc.addPoint(LEFT_X_DBU, bus_y)
        enc.end()
        routed += 1
        print(
            f"INFO:   [{idx:2d}] {net.getName().replace(chr(92), '')} "
            f"({cx/1000:.2f}, {y_pin/1000:.2f}) -> ({cx/1000:.2f}, {bus_y/1000:.2f}) "
            f"-> ({LEFT_X_DBU/1000:.2f}, {bus_y/1000:.2f})"
        )

    print(
        f"INFO: Pre-routed {routed}/{len(pins)} core_pair bus net(s) on Metal3 "
        f"using {via23.getName()} (y={tracks[0]/1000:.2f}..{tracks[max(0, routed-1)]/1000:.2f} um)."
    )
    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
