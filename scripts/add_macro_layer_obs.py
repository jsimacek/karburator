#!/usr/bin/env python3
"""Generic OpenROAD Python (odb) hook: derive routing obstructions from macro geometry.

Reads `MACRO_LAYER_OBS` from the step's `config.json` (no hardcoded macros or layers):
  [
    {
      "master": "RM_IHPSG13_1P_64x16_c2",
      "layers": ["Metal4"],
      "include_pg_pins": true,
      "margin_um": "auto",   # float in um, or "auto" = layer pitch
      "merge_gap_um": 0.50
    }
  ]

For every matching instance, collects its real `master.getObstructions()` and optional
POWER/GROUND `MPin` boxes on each requested layer, expands each box by `margin_um`
(clamped to the macro bbox), merges adjacent rects, and creates `odb.dbObstruction`s.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import Any, Dict, List, Tuple

import odb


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


def merge_2d_rects(
    rects: List[Tuple[int, int, int, int]], merge_gap_x: int = 0
) -> List[Tuple[int, int, int, int]]:
    if not rects:
        return []
    out = sorted(rects, key=lambda r: (r[1], r[3], r[0], r[2]))
    changed = True
    while changed:
        changed = False
        nxt: List[Tuple[int, int, int, int]] = []
        for x0, y0, x1, y1 in out:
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
                nxt.append((x0, y0, x1, y1))
        out = nxt
    return out


def resolve_margin_dbu(layer, margin_spec: Any) -> int:
    if margin_spec is None or margin_spec == "auto":
        pitch = layer.getPitch()
        if pitch > 0:
            return int(pitch)
        return int(layer.getSpacing() + (layer.getWidth() // 2))
    return int(round(float(margin_spec) * 1000))


def apply_rule(block, tech, rule: Dict[str, Any]) -> int:
    master_pat = rule["master"]
    layer_names: List[str] = list(rule.get("layers") or [])
    include_pg = bool(rule.get("include_pg_pins", True))
    margin_spec = rule.get("margin_um", "auto")
    merge_gap = int(round(float(rule.get("merge_gap_um", 0.50)) * 1000))

    created = 0
    for inst in block.getInsts():
        master = inst.getMaster()
        if master.getName() != master_pat:
            continue
        bb = inst.getBBox()
        ix0, iy0, ix1, iy1 = bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()
        orient = inst.getOrient()
        macro_area = max(1, (ix1 - ix0) * (iy1 - iy0))

        for lname in layer_names:
            layer = tech.findLayer(lname)
            if layer is None:
                print(f"WARN: layer '{lname}' not found in tech; skipping.")
                continue
            margin = resolve_margin_dbu(layer, margin_spec)
            raw_obs: List[Tuple[int, int, int, int]] = []
            raw_pg: List[Tuple[int, int, int, int]] = []

            for g in master.getObstructions():
                if g.getTechLayer().getName() == lname:
                    raw_obs.append(
                        xform_box(ix0, iy0, ix1, iy1, orient, g.xMin(), g.yMin(), g.xMax(), g.yMax())
                    )
            if include_pg:
                for mterm in master.getMTerms():
                    if mterm.getSigType() not in ("POWER", "GROUND"):
                        continue
                    for mpin in mterm.getMPins():
                        for g in mpin.getGeometry():
                            if g.getTechLayer().getName() == lname:
                                raw_pg.append(
                                    xform_box(
                                        ix0, iy0, ix1, iy1, orient, g.xMin(), g.yMin(), g.xMax(), g.yMax()
                                    )
                                )

            expanded: List[Tuple[int, int, int, int]] = []
            for x0, y0, x1, y1 in raw_obs + raw_pg:
                cx0, cy0 = max(ix0, x0 - margin), max(iy0, y0 - margin)
                cx1, cy1 = min(ix1, x1 + margin), min(iy1, y1 + margin)
                if cx1 > cx0 and cy1 > cy0:
                    expanded.append((cx0, cy0, cx1, cy1))

            merged = merge_2d_rects(expanded, merge_gap_x=merge_gap)
            for x0, y0, x1, y1 in merged:
                odb.dbObstruction_create(block, layer, x0, y0, x1, y1)
            created += len(merged)

            area_sum = sum((x1 - x0) * (y1 - y0) for x0, y0, x1, y1 in merged)
            print(
                f"INFO: {inst.getName()} [{lname}] macro_layer_obs: "
                f"raw_obs={len(raw_obs)}, raw_pg={len(raw_pg)}, merged={len(merged)}, "
                f"area_sum/macro={100.0 * area_sum / macro_area:.1f}% "
                f"(margin={margin/1000.0:.3f} um [{margin_spec}], merge_gap={merge_gap/1000.0:.2f} um)."
            )
    return created


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--input-lef", action="append", default=[])
    ap.add_argument("--step-config", required=False)
    ap.add_argument("--output-odb", required=True)
    ap.add_argument("--output-def", required=False)
    ap.add_argument("input_odb")
    args = ap.parse_args()

    cfg_path = Path(args.step_config) if args.step_config else (Path(args.output_odb).parent / "config.json")
    cfg = json.loads(cfg_path.read_text())
    rules: List[Dict[str, Any]] = cfg.get("MACRO_LAYER_OBS") or []

    db = odb.dbDatabase.create()
    for lef in args.input_lef:
        odb.read_lef(db, lef)
    odb.read_db(db, args.input_odb)
    tech = db.getTech()
    block = db.getChip().getBlock()

    total = sum(apply_rule(block, tech, r) for r in rules)
    print(f"INFO: Created {total} macro-layer routing obstruction(s) from {len(rules)} rule(s).")

    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
