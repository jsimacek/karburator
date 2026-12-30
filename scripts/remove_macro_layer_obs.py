#!/usr/bin/env python3
"""Generic OpenROAD Python (odb) hook: remove macro-layer routing obstructions.

Reads `MACRO_LAYER_OBS` from the step's `config.json` and destroys any
`odb.dbObstruction` whose layer is listed in a matching rule and whose bbox
lies inside a matching macro instance's bbox.
"""

import argparse
import json
from pathlib import Path
from typing import Dict, List, Set, Tuple

import odb


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("--input-lef", action="append", default=[])
    ap.add_argument("--step-config", required=False)
    ap.add_argument("--output-odb", required=True)
    ap.add_argument("--output-def", required=False)
    ap.add_argument("input_odb")
    args = ap.parse_args()

    cfg_path = Path(args.step_config) if args.step_config else (Path(args.output_odb).parent / "config.json")
    cfg = json.loads(cfg_path.read_text()) if cfg_path.is_file() else {}
    rules = cfg.get("MACRO_LAYER_OBS") or []

    db = odb.dbDatabase.create()
    for lef in args.input_lef:
        odb.read_lef(db, lef)
    odb.read_db(db, args.input_odb)
    block = db.getChip().getBlock()

    # Map master name -> set of target layers
    master_layers: Dict[str, Set[str]] = {}
    for rule in rules:
        mname = rule.get("master")
        layers = rule.get("layers") or []
        if not mname or not layers:
            continue
        master_layers.setdefault(mname, set()).update(layers)

    # Collect target (layer_name, ix0, iy0, ix1, iy1) regions
    regions: List[Tuple[str, int, int, int, int]] = []
    for inst in block.getInsts():
        mname = inst.getMaster().getName()
        lyrs = master_layers.get(mname)
        if not lyrs:
            continue
        bb = inst.getBBox()
        for lyr in lyrs:
            regions.append((lyr, bb.xMin(), bb.yMin(), bb.xMax(), bb.yMax()))

    to_destroy = []
    for obs in block.getObstructions():
        b = obs.getBBox()
        lyr_name = b.getTechLayer().getName()
        ox0, oy0, ox1, oy1 = b.xMin(), b.yMin(), b.xMax(), b.yMax()
        for rlyr, ix0, iy0, ix1, iy1 in regions:
            if lyr_name == rlyr and ox0 >= ix0 and oy0 >= iy0 and ox1 <= ix1 and oy1 <= iy1:
                to_destroy.append(obs)
                break

    for obs in to_destroy:
        odb.dbObstruction_destroy(obs)

    print(f"INFO: Removed {len(to_destroy)} macro-layer routing obstruction(s).")
    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
