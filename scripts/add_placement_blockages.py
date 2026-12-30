#!/usr/bin/env python3
"""Generic OpenROAD Python (odb) hook: create placement blockages from PLACEMENT_BLOCKAGES.

Reads `PLACEMENT_BLOCKAGES` (list of "x0 y0 x1 y1" strings in um, matching the
convention of LibreLane's PDN_OBSTRUCTIONS / ROUTING_OBSTRUCTIONS) from the
step's `--step-config` JSON and creates matching `odb.dbBlockage` objects.
"""
from __future__ import annotations

import argparse
import json
from pathlib import Path
from typing import List

import odb


def parse_blockage(entry: str | dict[str, str]) -> tuple[float, float, float, float, str]:
    if isinstance(entry, dict):
        box = entry.get("box", "")
        reason = str(entry.get("reason", "")).strip()
    else:
        box = entry
        reason = ""
    parts = box.split()
    if len(parts) != 4:
        raise ValueError(f"Expected 'x0 y0 x1 y1' (um), got: {entry!r}")
    x0, y0, x1, y1 = (float(p) for p in parts)
    if x1 <= x0 or y1 <= y0:
        raise ValueError(f"Degenerate placement blockage bbox: {entry!r}")
    return x0, y0, x1, y1, reason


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
    entries: List[str] = cfg.get("PLACEMENT_BLOCKAGES") or []

    db = odb.dbDatabase.create()
    for lef in args.input_lef:
        odb.read_lef(db, lef)
    odb.read_db(db, args.input_odb)
    block = db.getChip().getBlock()

    for entry in entries:
        x0_um, y0_um, x1_um, y1_um, reason = parse_blockage(entry)
        odb.dbBlockage_create(
            block,
            int(round(x0_um * 1000)),
            int(round(y0_um * 1000)),
            int(round(x1_um * 1000)),
            int(round(y1_um * 1000)),
        )
        suffix = f" ({reason})" if reason else ""
        print(f"INFO: Created placement blockage ({x0_um:.2f}, {y0_um:.2f}) - ({x1_um:.2f}, {y1_um:.2f}) um{suffix}.")
    print(f"INFO: Created {len(entries)} placement blockage(s) from PLACEMENT_BLOCKAGES.")

    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
