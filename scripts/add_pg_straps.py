#!/usr/bin/env python3
"""Generic OpenROAD Python (odb) hook: populate PG shapes from PG_STRAPS.

Reads `PG_STRAPS` (list of declarative dicts) from `--step-config` JSON and
writes the specified `STRIPE` shapes into each special net. Supports:
  1. Explicit rectangle:
       {"net": "VGND", "layer": "Metal4", "box": "x0 y0 x1 y1", "reason": "..."}
  2. Macro PG pin extension tabs (avoids listing individual stripe coords):
       {"net": "VGND", "layer": "Metal4",
        "extend_macro_pins": {
          "instance_substr": "u_pair",
          "pin_y_min_um": 680.0,
          "to_y_um": 693.0,
          "overlap_um": 0.5
        }, "reason": "..."}
"""

import argparse
import json
from pathlib import Path

import odb


def get_swire(block, net_name):
    net = block.findNet(net_name)
    if net is None:
        raise RuntimeError(f"Net {net_name} not found")
    swires = net.getSWires()
    return swires[0] if swires else odb.dbSWire_create(net, "ROUTED")


def parse_box_dbu(box_str, um=1000):
    parts = box_str.split()
    if len(parts) != 4:
        raise ValueError(f"Expected 'x0 y0 x1 y1' (um), got: {box_str!r}")
    x0, y0, x1, y1 = (float(p) for p in parts)
    if x1 <= x0 or y1 <= y0:
        raise ValueError(f"Degenerate PG strap bbox: {box_str!r}")
    return (
        int(round(x0 * um)),
        int(round(y0 * um)),
        int(round(x1 * um)),
        int(round(y1 * um)),
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--input-lef", action="append", default=[])
    ap.add_argument("--step-config", required=False)
    ap.add_argument("--output-odb", required=True)
    ap.add_argument("--output-def", required=False)
    ap.add_argument("input_odb")
    args = ap.parse_args()

    cfg_path = (
        Path(args.step_config)
        if args.step_config
        else (Path(args.output_odb).parent / "config.json")
    )
    cfg = json.loads(cfg_path.read_text())
    entries = cfg.get("PG_STRAPS") or []

    db = odb.dbDatabase.create()
    for lef in args.input_lef:
        odb.read_lef(db, lef)
    odb.read_db(db, args.input_odb)

    tech = db.getTech()
    block = db.getChip().getBlock()
    um = 1000
    created = 0

    for entry in entries:
        net_name = entry["net"]
        layer_name = entry["layer"]
        layer = tech.findLayer(layer_name)
        if layer is None:
            raise RuntimeError(f"Layer {layer_name} not found")
        swire = get_swire(block, net_name)
        reason = str(entry.get("reason", "")).strip()
        suffix = f" ({reason})" if reason else ""

        if entry.get("box"):
            x0, y0, x1, y1 = parse_box_dbu(entry["box"], um)
            odb.dbSBox_create(swire, layer, x0, y0, x1, y1, "STRIPE")
            created += 1
            print(
                f"INFO: {net_name} {layer_name} strap "
                f"({x0/um:.2f}, {y0/um:.2f}) - ({x1/um:.2f}, {y1/um:.2f}) um{suffix}."
            )
            if entry.get("expose_bpin"):
                bterm = block.findBTerm(net_name)
                if bterm is None:
                    net = block.findNet(net_name)
                    if net is None:
                        raise RuntimeError(f"Net {net_name} not found for expose_bpin")
                    bterm = odb.dbBTerm_create(net, net_name)
                    if bterm is None:
                        raise RuntimeError(f"Failed to create BTerm {net_name}")
                    bterm.setSigType(net.getSigType())
                    bterm.setIoType("INOUT")
                    bterm.setSpecial()
                    print(
                        f"INFO:   created missing {net_name} BTerm "
                        f"({net.getSigType()}, INOUT, SPECIAL)."
                    )
                bpin = odb.dbBPin_create(bterm)
                odb.dbBox_create(bpin, layer, x0, y0, x1, y1)
                bpin.setPlacementStatus("FIRM")
                print(
                    f"INFO:   exposed {net_name} {layer_name} BPin "
                    f"({x0/um:.2f}, {y0/um:.2f}) - ({x1/um:.2f}, {y1/um:.2f}) um."
                )
            conn_layer_name = entry.get("connect_layer")
            via_name = entry.get("via_name")
            if conn_layer_name and via_name:
                conn_layer = tech.findLayer(conn_layer_name)
                if conn_layer is None:
                    raise RuntimeError(f"connect_layer {conn_layer_name} not found")
                via = tech.findVia(via_name)
                if via is None:
                    raise RuntimeError(f"via_name {via_name} not found")
                # Collect intersections with same-net non-via shapes on conn_layer.
                # Snapshot first so newly created vias do not affect iteration.
                hits = []
                for w in swire.getWires():
                    if w.isVia() or w.getTechLayer() != conn_layer:
                        continue
                    ix0 = max(x0, w.xMin())
                    iy0 = max(y0, w.yMin())
                    ix1 = min(x1, w.xMax())
                    iy1 = min(y1, w.yMax())
                    if ix1 > ix0 and iy1 > iy0:
                        hits.append((ix0, iy0, ix1, iy1))
                vias_added = 0
                for ix0, iy0, ix1, iy1 in hits:
                    cx = (ix0 + ix1) // 2
                    cy = (iy0 + iy1) // 2
                    # Place a 2x2 array if the overlap is large enough (>= 1.0 x 1.0 um), else 1 centered via.
                    if (ix1 - ix0) >= 1000 and (iy1 - iy0) >= 1000:
                        dx = 250  # 0.50 um center-to-center (Via3 cut=0.19 um, spacing=0.31 um)
                        dy = 350  # 0.70 um center-to-center
                        for sx in (-dx, dx):
                            for sy in (-dy, dy):
                                odb.dbSBox_create(swire, via, cx + sx, cy + sy, "STRIPE")
                                vias_added += 1
                    else:
                        odb.dbSBox_create(swire, via, cx, cy, "STRIPE")
                        vias_added += 1
                created += vias_added
                print(
                    f"INFO:   placed {vias_added} {via_name} via(s) at {len(hits)} "
                    f"{net_name} {layer_name}/{conn_layer_name} intersection(s)."
                )
        elif entry.get("extend_macro_pins"):
            ext = entry["extend_macro_pins"]
            substr = ext.get("instance_substr", "")
            y_min_dbu = int(round(float(ext["pin_y_min_um"]) * um))
            to_y_dbu = int(round(float(ext["to_y_um"]) * um))
            overlap = int(round(float(ext.get("overlap_um", 0.5)) * um))
            tabs = 0
            for inst in block.getInsts():
                if substr not in inst.getName():
                    continue
                iterm = inst.findITerm(net_name)
                if iterm is None:
                    continue
                for geo_layer, rect in iterm.getGeometries():
                    if geo_layer != layer:
                        continue
                    if rect.yMax() >= y_min_dbu:
                        y0_t = min(rect.yMax() - overlap, to_y_dbu)
                        y1_t = max(rect.yMax() - overlap, to_y_dbu)
                        odb.dbSBox_create(swire, layer, rect.xMin(), y0_t, rect.xMax(), y1_t, "STRIPE")
                        print(
                            f"INFO:   tab {inst.getName()} {net_name} {layer_name} "
                            f"({rect.xMin()/um:.2f}, {y0_t/um:.2f}) - ({rect.xMax()/um:.2f}, {y1_t/um:.2f}) um."
                        )
                        tabs += 1
            created += tabs
            print(f"INFO: {net_name} {layer_name} extended {tabs} macro pin(s) to y={to_y_dbu/um:.2f} um{suffix}.")
        else:
            raise ValueError(f"PG_STRAPS entry must contain 'box' or 'extend_macro_pins': {entry!r}")

    print(f"INFO: Created {created} PG strap shape(s) from PG_STRAPS.")
    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
