#!/usr/bin/env python3
"""Post-PDN OpenROAD Python (odb) hook for dual_latch_bank_16x9_sq.

Clean Python port of the procedural trim logic in macros/dual_latch_bank_16x9_sq/pdn_cfg.tcl:
  1. Trim bottom ends of vertical VPWR/VGND Metal2 stripes to y >= 2.50 um (clear of #S pins).
  2. Rebuild matching VPWR/VGND dbBPin boxes trimmed to y >= 2.50 um.
"""
from __future__ import annotations

import argparse

import odb


def trim_m2_stripes_and_bpins(
    block, tech, vdd_name: str = "VPWR", gnd_name: str = "VGND", min_y_um: float = 2.50
) -> None:
    m2 = tech.findLayer("Metal2")
    min_y = int(round(min_y_um * 1000))
    trimmed = 0
    bpin_fixed = 0

    for nname in (vdd_name, gnd_name):
        net = block.findNet(nname)
        if net is None:
            continue
        for swire in net.getSWires():
            to_trim = []
            for box in swire.getWires():
                if box.isVia():
                    continue
                if box.getTechLayer().getName() == "Metal2" and box.yMin() < min_y:
                    to_trim.append((box, box.xMin(), box.xMax(), box.yMax()))
            for old_box, bx0, bx1, by1 in to_trim:
                odb.dbSBox_destroy(old_box)
                if by1 > min_y:
                    odb.dbSBox_create(swire, m2, bx0, min_y, bx1, by1, "STRIPE")
                trimmed += 1

        for bterm in net.getBTerms():
            recreate_rects = []
            drop_bpins = []
            for bpin in bterm.getBPins():
                touched = any(
                    b.getTechLayer().getName() == "Metal2" and b.yMin() < min_y
                    for b in bpin.getBoxes()
                )
                if touched:
                    for b in bpin.getBoxes():
                        if b.getTechLayer().getName() == "Metal2" and b.yMax() > min_y:
                            new_y0 = max(min_y, b.yMin())
                            recreate_rects.append((b.xMin(), new_y0, b.xMax(), b.yMax()))
                    drop_bpins.append(bpin)
            for bpin in drop_bpins:
                odb.dbBPin_destroy(bpin)
            for rx0, ry0, rx1, ry1 in recreate_rects:
                new_bp = odb.dbBPin_create(bterm)
                new_bp.setPlacementStatus("FIRM")
                odb.dbBox_create(new_bp, m2, rx0, ry0, rx1, ry1)
                bpin_fixed += 1

    print(
        f"INFO: Trimmed {trimmed} vertical PDN Metal2 stripe(s) and rebuilt "
        f"{bpin_fixed} VPWR/VGND dbBPin box(es) to y >= {min_y_um:.2f} um."
    )


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--input-lef", action="append", default=[])
    ap.add_argument("--step-config", required=False)
    ap.add_argument("--output-odb", required=True)
    ap.add_argument("--output-def", required=False)
    ap.add_argument("--vdd-pin", default="VPWR")
    ap.add_argument("--gnd-pin", default="VGND")
    ap.add_argument("--min-y-um", type=float, default=2.50)
    ap.add_argument("input_odb")
    args = ap.parse_args()

    db = odb.dbDatabase.create()
    for lef in args.input_lef:
        odb.read_lef(db, lef)
    odb.read_db(db, args.input_odb)
    tech = db.getTech()
    block = db.getChip().getBlock()

    trim_m2_stripes_and_bpins(
        block, tech, vdd_name=args.vdd_pin, gnd_name=args.gnd_pin, min_y_um=args.min_y_um
    )

    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
