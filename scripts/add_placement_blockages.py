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


def _resolve_macro(block, name: str):
    """Find a macro block instance by exact name (handling DEF-escaped brackets); fail loudly if missing."""
    inst = block.findInst(name)
    if inst is None:
        # OpenROAD stores DEF-escaped brackets (e.g. gen_sram\[1\].u_sram)
        for cand in block.getInsts():
            if not cand.getMaster().isBlock():
                continue
            unesc = cand.getName().replace(r"\[", "[").replace(r"\]", "]")
            if unesc == name:
                inst = cand
                break
    if inst is None:
        avail = sorted(
            i.getName().replace(r"\[", "[").replace(r"\]", "]")
            for i in block.getInsts()
            if i.getMaster().isBlock()
        )
        raise ValueError(f"SPACER_GRID zone macro not found: {name!r} (available: {avail})")
    if not inst.getMaster().isBlock():
        raise ValueError(f"SPACER_GRID zone macro {name!r} is not a macro block (master={inst.getMaster().getName()!r})")
    return inst


def _validate_positive(val: float, label: str) -> float:
    if val <= 0:
        raise ValueError(f"SPACER_GRID {label} must be > 0, got {val}")
    return val


def _validate_nonneg(val: float, label: str) -> float:
    if val < 0:
        raise ValueError(f"SPACER_GRID {label} must be >= 0, got {val}")
    return val


def _parse_sides(obj, label: str) -> tuple[float, float, float, float]:
    """Parse per-side margins (left, right, top, bottom) from a dict or scalar."""
    if obj is None:
        return 0.0, 0.0, 0.0, 0.0
    if isinstance(obj, (int, float)):
        v = _validate_nonneg(float(obj), label)
        return v, v, v, v
    if isinstance(obj, dict):
        return (
            _validate_nonneg(float(obj.get("left", 0.0)), f"{label}.left"),
            _validate_nonneg(float(obj.get("right", 0.0)), f"{label}.right"),
            _validate_nonneg(float(obj.get("top", 0.0)), f"{label}.top"),
            _validate_nonneg(float(obj.get("bottom", 0.0)), f"{label}.bottom"),
        )
    raise ValueError(f"SPACER_GRID {label} must be a number or {{left,right,top,bottom}} dict, got {obj!r}")


def _macro_keepouts(
    block,
    u: int,
    sides: tuple[float, float, float, float],
) -> list[tuple[float, float, float, float]]:
    """Build keepout boxes for all macros (with independent per-side padding) + explicit blockages."""
    pl, pr, pt, pb = sides
    keepouts: list[tuple[float, float, float, float]] = []
    for inst in block.getInsts():
        if inst.getMaster().isBlock():
            bb = inst.getBBox()
            keepouts.append((
                bb.xMin() / u - pl,
                bb.yMin() / u - pb,
                bb.xMax() / u + pr,
                bb.yMax() / u + pt,
            ))
    for blk in block.getBlockages():
        bb = blk.getBBox()
        keepouts.append((bb.xMin() / u, bb.yMin() / u, bb.xMax() / u, bb.yMax() / u))
    return keepouts


def _opt(d: dict, key: str, default):
    val = d.get(key)
    return default if val is None else val


def _emit_grid(
    block,
    region: tuple[float, float, float, float],
    spec: dict,
    keepouts: list[tuple[float, float, float, float]],
    u: int,
    site_w: float,
    label: str,
) -> int:
    """Emit centered, staggered, site-aligned spacer dots inside `region` avoiding `keepouts`."""
    dx = _validate_positive(float(_opt(spec, "dx_um", 24.0)), f"{label}.dx_um")
    dy = _validate_positive(float(_opt(spec, "dy_um", 18.9)), f"{label}.dy_um")
    bw = _validate_positive(float(_opt(spec, "width_um", 2.88)), f"{label}.width_um")
    bh = _validate_positive(float(_opt(spec, "height_um", 3.78)), f"{label}.height_um")
    stagger = bool(_opt(spec, "stagger", True))

    def blocked(x0, y0, x1, y1) -> bool:
        return any(x0 < kx1 and x1 > kx0 and y0 < ky1 and y1 > ky0 for kx0, ky0, kx1, ky1 in keepouts)

    rx0, ry0, rx1, ry1 = region
    avail_w = rx1 - rx0
    n_even = int((avail_w - bw) // dx) + 1 if avail_w >= bw else 0
    used_even = (n_even - 1) * dx + bw if n_even else 0.0
    x_even_start = rx0 + (avail_w - used_even) / 2.0

    count = 0
    y = ry0
    ri = 0
    while y + bh <= ry1 + 1e-9:
        if stagger and (ri % 2):
            xs = [x_even_start + (ci + 0.5) * dx for ci in range(max(0, n_even - 1))]
        else:
            xs = [x_even_start + ci * dx for ci in range(n_even)]
        for x in xs:
            x_s = round(x / site_w) * site_w if site_w > 0 else x
            if x_s >= rx0 - 1e-9 and x_s + bw <= rx1 + 1e-9 and not blocked(x_s, y, x_s + bw, y + bh):
                odb.dbBlockage_create(
                    block,
                    int(round(x_s * u)),
                    int(round(y * u)),
                    int(round((x_s + bw) * u)),
                    int(round((y + bh) * u)),
                )
                count += 1
        y += dy
        ri += 1
    print(
        f"INFO: Created {count} spacer grid blockage(s) [{label}] "
        f"({bw:.2f}x{bh:.2f} um, pitch {dx:.2f}x{dy:.2f} um, stagger={stagger}, "
        f"region=({rx0:.2f},{ry0:.2f})-({rx1:.2f},{ry1:.2f}))."
    )
    return count


def add_spacer_grid(block, grid: dict) -> int:
    """Create generic site/row-aligned spacer grid blockage dots.

    Supports:
    - Flat top-level global grid (backward compatible: `dx_um`, `dy_um`, `width_um`,
      `height_um`, `edge_margin_um`, `bottom_margin_um`, `top_margin_um`,
      `macro_margin_x_um`, `macro_margin_y_um`, or `macro_halo_um`).
    - Self-contained `zones`: list of dicts, each specifying *either* `macro`
      (exact instance name + `left_um`/`right_um`/`top_um`/`bottom_um` or `extent_um`)
      *or* `box` ("x0 y0 x1 y1" in um), plus its own `width_um`, `height_um`,
      `dx_um`, `dy_um`, `stagger`, and optional per-side `macro_halo_um`
      (`{left, right, top, bottom}` or scalar). Zones clip directly to the die area
      and never inherit top-level global-grid parameters.
    """
    if not grid:
        return 0
    u = block.getDbUnitsPerMicron()
    die = block.getDieArea()
    die_x0, die_y0, die_x1, die_y1 = die.xMin() / u, die.yMin() / u, die.xMax() / u, die.yMax() / u
    site_w = float(_opt(grid, "site_um", 0.48))

    total = 0
    zone_boxes: list[tuple[float, float, float, float]] = []
    zones = grid.get("zones") or []
    for idx, zone in enumerate(zones):
        has_macro = "macro" in zone and zone["macro"] is not None
        has_box = "box" in zone and zone["box"] is not None
        if has_macro == has_box:
            raise ValueError(f"SPACER_GRID zones[{idx}] must set exactly one of 'macro' or 'box', got: {zone!r}")

        z_halo = _parse_sides(zone.get("macro_halo_um"), f"zones[{idx}].macro_halo_um")
        keepouts = _macro_keepouts(block, u, z_halo)
        if has_macro:
            name = str(zone["macro"])
            inst = _resolve_macro(block, name)
            bb = inst.getBBox()
            mx0, my0, mx1, my1 = bb.xMin() / u, bb.yMin() / u, bb.xMax() / u, bb.yMax() / u
            el, er, et, eb = _parse_sides(zone.get("extent_um"), f"zones[{idx}].extent_um")
            region = (
                max(die_x0, mx0 - el),
                max(die_y0, my0 - eb),
                min(die_x1, mx1 + er),
                min(die_y1, my1 + et),
            )
            label = f"macro:{name}"
        else:
            bx0, by0, bx1, by1, _ = parse_blockage(zone["box"])
            region = (
                max(die_x0, bx0),
                max(die_y0, by0),
                min(die_x1, bx1),
                min(die_y1, by1),
            )
            label = f"box:{idx}"

        if region[2] <= region[0] or region[3] <= region[1]:
            raise ValueError(f"SPACER_GRID zones[{idx}] resolved to empty region: {region}")
        zone_boxes.append(region)
        z_site = float(_opt(zone, "site_um", site_w))
        total += _emit_grid(block, region, zone, keepouts, u, z_site, label)

    want_global = (not zones) or (grid.get("dx_um") is not None and grid.get("dy_um") is not None)
    if want_global and bool(_opt(grid, "global", True)):
        edge_x = _validate_nonneg(float(_opt(grid, "edge_margin_um", 11.52)), "edge_margin_um")
        edge_y_bot = _validate_nonneg(float(_opt(grid, "bottom_margin_um", 11.34)), "bottom_margin_um")
        edge_y_top = _validate_nonneg(float(_opt(grid, "top_margin_um", 7.56)), "top_margin_um")
        if grid.get("macro_halo_um") is not None:
            g_halo = _parse_sides(grid["macro_halo_um"], "macro_halo_um")
        else:
            mx = _validate_nonneg(float(_opt(grid, "macro_margin_x_um", 4.80)), "macro_margin_x_um")
            my = _validate_nonneg(float(_opt(grid, "macro_margin_y_um", 3.78)), "macro_margin_y_um")
            g_halo = (mx, mx, my, my)
        global_keepouts = _macro_keepouts(block, u, g_halo) + zone_boxes
        global_region = (die_x0 + edge_x, die_y0 + edge_y_bot, die_x1 - edge_x, die_y1 - edge_y_top)
        total += _emit_grid(block, global_region, grid, global_keepouts, u, site_w, "global")
    return total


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
    spacer_grid = cfg.get("SPACER_GRID") or None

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

    if spacer_grid:
        add_spacer_grid(block, spacer_grid)

    odb.write_db(db, args.output_odb)
    if args.output_def:
        odb.write_def(block, args.output_def)


if __name__ == "__main__":
    main()
