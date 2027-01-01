#!/usr/bin/env python3
"""Reusable 5-panel SVG heatmap generator for LibreLane runs.

Panels:
  1. Metal2 GRT guide density (0-100%, fixed scale)
  2. Metal3 GRT guide density (0-100%, fixed scale)
  3. Metal4 GRT guide density (0-100%, fixed scale)
  4. StdCell placement density (0-100%, fixed scale)
  5. Latest DRT violations hotspot map (auto-scaled, if present)

Layout heuristic (--layout auto|stacked|row):
  - Wide die (w/h >= 1.4, e.g. top_macro): stacked vertical strips ("portrait")
  - Tall/square die (w/h < 1.4, e.g. core_pair): side-by-side row ("landscape")

Example:
  ./scripts/plot_heatmap.py runs/top_macro_v4
  ./scripts/plot_heatmap.py runs/core_pair_v27 --layout row --bin-um 10
"""
from __future__ import annotations

import argparse
import glob
import json
import math
import os
import re
import xml.etree.ElementTree as ET
from collections import Counter
from html import escape
from pathlib import Path
from typing import Dict, List, Optional, Tuple

REPO_ROOT = Path(__file__).resolve().parent.parent


def parse_die_area(raw) -> Tuple[float, float, float, float]:
    if isinstance(raw, str):
        vals = [float(x) for x in raw.split()]
    else:
        vals = [float(x) for x in raw]
    return vals[0], vals[1], vals[2], vals[3]


def parse_lef_size(lef_path: Path) -> Optional[Tuple[float, float]]:
    if not lef_path.is_file():
        return None
    try:
        txt = lef_path.read_text(errors="ignore")
    except OSError:
        return None
    m = re.search(r"\bSIZE\s+([\d.]+)\s+BY\s+([\d.]+)", txt)
    if m:
        return float(m.group(1)), float(m.group(2))
    return None


def resolve_macro_boxes(res: dict) -> List[Tuple[str, float, float, float, float]]:
    boxes: List[Tuple[str, float, float, float, float]] = []
    macros = res.get("MACROS") or {}
    for mname, mcfg in macros.items():
        size = None
        for lp in mcfg.get("lef") or []:
            size = parse_lef_size(Path(lp))
            if size is not None:
                break
        if size is None:
            print(f"WARN: could not read LEF SIZE for macro '{mname}'; skipping outline.")
            continue
        mw, mh = size
        for iname, icfg in (mcfg.get("instances") or {}).items():
            loc = icfg.get("location")
            if not loc:
                continue
            x0, y0 = float(loc[0]), float(loc[1])
            short = iname.split(".")[-1]
            if "u_pair" in iname:
                m = re.search(r"gen_pair\[(\d+)\]", iname)
                if m:
                    short = f"core_pair[{m.group(1)}]"
            elif "u_sram" in iname:
                m = re.search(r"gen_sram\[(\d+)\]", iname)
                if m:
                    short = f"sram[{m.group(1)}]"
            boxes.append((short, x0, y0, mw, mh))
    return boxes


def color_ramp(t: float) -> str:
    t = max(0.0, min(1.0, t))
    stops = [
        (0.00, (15, 23, 42)),
        (0.20, (29, 78, 216)),
        (0.45, (6, 182, 212)),
        (0.65, (34, 197, 94)),
        (0.82, (250, 204, 21)),
        (1.00, (239, 68, 68)),
    ]
    for i in range(len(stops) - 1):
        t0, c0 = stops[i]
        t1, c1 = stops[i + 1]
        if t <= t1:
            u = (t - t0) / (t1 - t0) if t1 > t0 else 0.0
            r = int(round(c0[0] + u * (c1[0] - c0[0])))
            g = int(round(c0[1] + u * (c1[1] - c0[1])))
            b = int(round(c0[2] + u * (c1[2] - c0[2])))
            return f"#{r:02x}{g:02x}{b:02x}"
    return "#ef4444"


def parse_cell_sizes(lef_paths: List[str]) -> Dict[str, Tuple[float, float]]:
    sizes: Dict[str, Tuple[float, float]] = {}
    for lp in lef_paths:
        p = Path(lp)
        if not p.is_file():
            continue
        cur: Optional[str] = None
        try:
            with p.open(errors="ignore") as f:
                for line in f:
                    if line.startswith("MACRO "):
                        toks = line.split()
                        if len(toks) >= 2:
                            cur = toks[1]
                    elif cur and line.lstrip().startswith("SIZE "):
                        m = re.search(r"\bSIZE\s+([\d.]+)\s+BY\s+([\d.]+)", line)
                        if m:
                            sizes[cur] = (float(m.group(1)), float(m.group(2)))
                        cur = None
        except OSError:
            continue
    return sizes


def rect_overlap_area(
    ax0: float, ay0: float, ax1: float, ay1: float,
    bx0: float, by0: float, bx1: float, by1: float,
) -> float:
    ox = min(ax1, bx1) - max(ax0, bx0)
    if ox <= 0.0:
        return 0.0
    oy = min(ay1, by1) - max(ay0, by0)
    if oy <= 0.0:
        return 0.0
    return ox * oy


def find_latest_drc(run_dir: Path, override: Optional[str]) -> Optional[Path]:
    if override:
        p = Path(override)
        return p if p.is_file() else None
    rpts = glob.glob(str(run_dir / "*-openroad-detailedrouting" / "drt-run-0" / "*.drc-*.rpt"))
    if rpts:
        def it_num(s: str) -> int:
            m = re.search(r"\.drc-(\d+)\.rpt$", s)
            return int(m.group(1)) if m else -1
        return Path(max(rpts, key=it_num))
    finals = glob.glob(str(run_dir / "*-openroad-detailedrouting" / "*.drc"))
    if finals:
        return Path(finals[-1])
    return None


def main() -> None:
    ap = argparse.ArgumentParser(description="Generate a 5-panel SVG heatmap for a LibreLane run.")
    ap.add_argument("run_dir", help="Path to LibreLane run directory (e.g. runs/top_macro_v4).")
    ap.add_argument("--out", help="Output SVG path (default: vis/<run_tag>_all_heatmap.svg).")
    ap.add_argument("--drc", help="Explicit DRC report path.")
    ap.add_argument("--layout", choices=("auto", "stacked", "row"), default="auto")
    ap.add_argument("--bin-um", type=float, default=0.0, help="Target bin size in um (0 = auto).")
    ap.add_argument("--track-cap", type=float, default=0.0, help="Guide-count cap per bin (0 = auto max across Metal2-4).")
    ap.add_argument("--scale", choices=("exp", "linear", "log"), default="exp", help="Color scaling (exp gives more granularity near 100%% / max).")
    args = ap.parse_args()

    run_dir = Path(args.run_dir)
    if not run_dir.is_absolute():
        run_dir = (REPO_ROOT / run_dir).resolve()
    run_tag = run_dir.name

    res = json.loads((run_dir / "resolved.json").read_text())
    design = res.get("DESIGN_NAME", run_tag)
    _, _, die_w, die_h = parse_die_area(res["DIE_AREA"])
    macro_boxes = resolve_macro_boxes(res)
    macro_names = set((res.get("MACROS") or {}).keys())

    # Choose layout heuristic
    if args.layout == "auto":
        layout = "stacked" if (die_w / die_h) >= 1.4 else "row"
    else:
        layout = args.layout

    # Bin size
    bin_um = args.bin_um if args.bin_um > 0 else (14.4 if max(die_w, die_h) > 1000 else 7.2)
    nx = max(16, int(round(die_w / bin_um)))
    ny = max(16, int(round(die_h / bin_um)))
    bx_w = die_w / nx
    by_h = die_h / ny

    # Find GRT dir
    grt_dirs = sorted(run_dir.glob("*-globalrouting"))
    if not grt_dirs:
        raise SystemExit(f"No *-globalrouting directory found in {run_dir}")
    grt_dir = grt_dirs[-1]
    guide_path = grt_dir / "after_grt.guide"
    def_path = grt_dir / f"{design}.def"

    # 1. GRT guide density
    layer_grids = {lyr: [[0.0] * nx for _ in range(ny)] for lyr in ("Metal2", "Metal3", "Metal4")}
    if guide_path.is_file():
        with guide_path.open() as f:
            for line in f:
                parts = line.split()
                if len(parts) == 5 and parts[4] in layer_grids:
                    x0 = int(parts[0]) / 1000.0
                    y0 = int(parts[1]) / 1000.0
                    x1 = int(parts[2]) / 1000.0
                    y1 = int(parts[3]) / 1000.0
                    ix0 = max(0, min(nx - 1, int(x0 / bx_w)))
                    ix1 = max(0, min(nx - 1, int(max(x0, x1 - 1e-6) / bx_w)))
                    iy0 = max(0, min(ny - 1, int(y0 / by_h)))
                    iy1 = max(0, min(ny - 1, int(max(y0, y1 - 1e-6) / by_h)))
                    g = layer_grids[parts[4]]
                    for iy in range(iy0, iy1 + 1):
                        for ix in range(ix0, ix1 + 1):
                            g[iy][ix] += 1.0

    # 2. StdCell area density from DEF COMPONENTS (exact bbox overlap, free of macro area)
    cell_sizes = parse_cell_sizes(res.get("CELL_LEFS") or [])
    cell_area_grid = [[0.0] * nx for _ in range(ny)]
    total_cells = 0
    total_cell_area = 0.0
    if def_path.is_file():
        in_comp = False
        with def_path.open() as f:
            for line in f:
                s = line.strip()
                if s.startswith("COMPONENTS "):
                    in_comp = True
                    continue
                if s == "END COMPONENTS":
                    break
                if in_comp:
                    toks = s.split()
                    if len(toks) < 3 or toks[2] in macro_names:
                        continue
                    cell_name = toks[2]
                    if "fill_" in cell_name or "decap_" in cell_name:
                        continue
                    m = re.search(r"PLACED\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)\s+(\S+)", s)
                    if m:
                        x0, y0 = int(m.group(1)) / 1000.0, int(m.group(2)) / 1000.0
                        orient = m.group(3)
                        sz = cell_sizes.get(cell_name)
                        if sz is not None:
                            cw, ch = (sz[1], sz[0]) if orient in ("E", "W", "FE", "FW") else sz
                            x1, y1 = x0 + cw, y0 + ch
                            ix0 = max(0, min(nx - 1, int(x0 / bx_w)))
                            ix1 = max(0, min(nx - 1, int(max(x0, x1 - 1e-6) / bx_w)))
                            iy0 = max(0, min(ny - 1, int(y0 / by_h)))
                            iy1 = max(0, min(ny - 1, int(max(y0, y1 - 1e-6) / by_h)))
                            for iy in range(iy0, iy1 + 1):
                                by0, by1 = iy * by_h, (iy + 1) * by_h
                                for ix in range(ix0, ix1 + 1):
                                    bx0, bx1 = ix * bx_w, (ix + 1) * bx_w
                                    cell_area_grid[iy][ix] += rect_overlap_area(x0, y0, x1, y1, bx0, by0, bx1, by1)
                            total_cell_area += cw * ch
                        else:
                            ix = max(0, min(nx - 1, int(x0 / bx_w)))
                            iy = max(0, min(ny - 1, int(y0 / by_h)))
                            cell_area_grid[iy][ix] += 14.3
                            total_cell_area += 14.3
                        total_cells += 1

    global_grt_max = max(1.0, max(max(r) for g in layer_grids.values() for r in g))
    track_cap = args.track_cap if args.track_cap > 0 else global_grt_max

    bin_area = bx_w * by_h
    cell_pct = [[0.0] * nx for _ in range(ny)]
    for iy in range(ny):
        by0, by1 = iy * by_h, (iy + 1) * by_h
        for ix in range(nx):
            bx0, bx1 = ix * bx_w, (ix + 1) * bx_w
            macro_area = sum(
                rect_overlap_area(bx0, by0, bx1, by1, mx0, my0, mx0 + mw, my0 + mh)
                for _, mx0, my0, mw, mh in macro_boxes
            )
            free_area = bin_area - macro_area
            if free_area > 0.05 * bin_area:
                cell_pct[iy][ix] = min(100.0, 100.0 * cell_area_grid[iy][ix] / free_area)
    lyr_pct = {
        lyr: [[min(100.0, 100.0 * g[iy][ix] / track_cap) for ix in range(nx)] for iy in range(ny)]
        for lyr, g in layer_grids.items()
    }

    # 3. Latest DRC report
    drc_path = find_latest_drc(run_dir, args.drc)
    drc_viols: List[Tuple[str, float, float, str]] = []
    if drc_path is not None:
        txt = drc_path.read_text(errors="ignore")
        for b in re.split(r"(?=^violation type:)", txt, flags=re.M):
            m = re.search(r"violation type:\s*(.+)", b)
            bm = re.search(
                r"bbox = \(([\d.]+),\s*([\d.]+)\)\s*-\s*\(([\d.]+),\s*([\d.]+)\)\s*on Layer\s+(\S+)",
                b,
            )
            if m and bm:
                x0, y0, x1, y1 = float(bm.group(1)), float(bm.group(2)), float(bm.group(3)), float(bm.group(4))
                drc_viols.append((m.group(1).strip(), (x0 + x1) / 2.0, (y0 + y1) / 2.0, bm.group(5)))

    drc_grid = [[0] * nx for _ in range(ny)]
    for _, cx, cy, _ in drc_viols:
        ix = max(0, min(nx - 1, int(cx / bx_w)))
        iy = max(0, min(ny - 1, int(cy / by_h)))
        drc_grid[iy][ix] += 1
    drc_label = drc_path.name if drc_path else "none"
    drc_max = max(1, max(max(r) for r in drc_grid))

    def drc_color(t: float) -> str:
        t = max(0.0, min(1.0, t))
        # Smooth yellow -> orange -> red -> crimson ramp for DRC hotspots
        stops = [
            (0.00, (254, 240, 138)),
            (0.40, (250, 204, 21)),
            (0.70, (249, 115, 22)),
            (1.00, (220, 38, 38)),
        ]
        for (p0, c0), (p1, c1) in zip(stops, stops[1:]):
            if t <= p1:
                u = (t - p0) / (p1 - p0) if p1 > p0 else 0.0
                r = int(round(c0[0] + u * (c1[0] - c0[0])))
                g = int(round(c0[1] + u * (c1[1] - c0[1])))
                b = int(round(c0[2] + u * (c1[2] - c0[2])))
                return f"#{r:02x}{g:02x}{b:02x}"
        return "#dc2626"

    def scale_t(val: float, max_val: float) -> float:
        u = max(0.0, min(1.0, val / max_val)) if max_val > 0 else 0.0
        if args.scale == "exp":
            # Quadratic/exponential curve: more color resolution near 100% / max
            return u * u
        if args.scale == "log":
            return math.log1p(val) / math.log1p(max_val) if max_val > 0 else 0.0
        return u

    def inv_scale_t(t: float, max_val: float) -> float:
        if args.scale == "exp":
            return math.sqrt(max(0.0, min(1.0, t))) * max_val
        if args.scale == "log":
            return math.expm1(t * math.log1p(max_val)) if max_val > 0 else 0.0
        return t * max_val

    panels = [
        (f"1. Metal2 GRT ({track_cap:.0f}/bin)", lyr_pct["Metal2"], False, "100%"),
        (f"2. Metal3 GRT ({track_cap:.0f}/bin)", lyr_pct["Metal3"], False, "100%"),
        (f"3. Metal4 GRT ({track_cap:.0f}/bin)", lyr_pct["Metal4"], False, "100%"),
        ("4. StdCell Density", cell_pct, False, "100%"),
        (f"5. DRC: {len(drc_viols)} ({drc_label})", drc_grid, True, str(drc_max)),
    ]

    if layout == "stacked":
        scale = min(0.58, 980.0 / die_w)
        pw, ph = die_w * scale, die_h * scale
        pad_l, pad_r, pad_t, pad_b, gap = 54, 100, 80, 32, 42
        W = int(round(pad_l + pw + pad_r))
        H = int(round(pad_t + len(panels) * ph + (len(panels) - 1) * gap + pad_b))
    else:
        scale = min(0.72, 460.0 / die_h)
        pw, ph = die_w * scale, die_h * scale
        pad_l, pad_r, pad_t, pad_b, gap = 36, 90, 86, 40, 30
        W = int(round(pad_l + len(panels) * pw + (len(panels) - 1) * gap + pad_r + 34))
        H = int(round(pad_t + ph + pad_b))

    parts = [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" font-family="DejaVu Sans, Arial, sans-serif">',
        '<rect width="100%" height="100%" fill="#0f172a"/>',
        f'<text x="{pad_l}" y="30" fill="#f8fafc" font-size="18" font-weight="bold">{escape(f"{run_tag} Heatmaps ({design}) — 0–100% [{args.scale}, {layout}]")}</text>',
        f'<text x="{pad_l}" y="52" fill="#94a3b8" font-size="12">{escape(f"Die: {die_w:.2f} × {die_h:.2f} µm  |  Bins: {bx_w:.1f} × {by_h:.1f} µm ({nx}×{ny})  |  StdCells: {total_cells}  |  DRC: {len(drc_viols)} ({drc_label})")}</text>',
    ]

    for idx, (title, grid, is_drc, max_lbl) in enumerate(panels):
        if layout == "stacked":
            ox, oy = pad_l, pad_t + idx * (ph + gap)
        else:
            ox, oy = pad_l + idx * (pw + gap) + (34 if idx == len(panels) - 1 else 0), pad_t
        parts.append(f'<text x="{ox:.1f}" y="{oy-10:.1f}" fill="#e2e8f0" font-size="12" font-weight="bold">{escape(title)}</text>')
        parts.append(f'<rect x="{ox:.1f}" y="{oy:.1f}" width="{pw:.1f}" height="{ph:.1f}" fill="#0f172a" stroke="#64748b" stroke-width="1"/>')
        max_v = drc_max if is_drc else 100.0
        bw_px = pw / nx
        bh_px = ph / ny
        for iy in range(ny):
            for ix in range(nx):
                v = grid[iy][ix]
                if v <= 0:
                    continue
                t = scale_t(v, max_v)
                col = drc_color(t) if is_drc else color_ramp(t)
                x = ox + ix * bw_px
                y = oy + ph - (iy + 1) * bh_px
                parts.append(f'<rect x="{x:.1f}" y="{y:.1f}" width="{bw_px+0.3:.1f}" height="{bh_px+0.3:.1f}" fill="{col}" fill-opacity="{0.92 if is_drc else 0.90}"/>')
        for lbl, mx0, my0, mw, mh in macro_boxes:
            mx = ox + mx0 * scale
            my = oy + (die_h - (my0 + mh)) * scale
            parts.append(f'<rect x="{mx:.1f}" y="{my:.1f}" width="{mw*scale:.1f}" height="{mh*scale:.1f}" fill="none" stroke="#cbd5e1" stroke-opacity="0.55" stroke-width="0.9" stroke-dasharray="4,3"/>')
            parts.append(f'<text x="{mx+(mw*scale)/2:.1f}" y="{my+(mh*scale)/2:.1f}" text-anchor="middle" fill="#cbd5e1" fill-opacity="0.6" font-size="9">{escape(lbl)}</text>')
        if layout == "stacked" or idx in (len(panels) - 2, len(panels) - 1):
            cbx = ox + pw + 14
            cbh = max(40.0, ph - 20)
            for s in range(20):
                t = 1.0 - s / 19.0
                col = drc_color(t) if is_drc else color_ramp(t)
                parts.append(f'<rect x="{cbx:.1f}" y="{oy+10+s*(cbh/20):.1f}" width="12" height="{cbh/20+0.6:.1f}" fill="{col}"/>')
            parts.append(f'<text x="{cbx+18:.1f}" y="{oy+18:.1f}" fill="#cbd5e1" font-size="9.5">{escape(max_lbl)}</text>')
            if args.scale != "linear":
                mid_val = inv_scale_t(0.5, max_v)
                mid_lbl = f"{mid_val:.0f}%" if not is_drc else f"{int(round(mid_val))}"
                parts.append(f'<text x="{cbx+18:.1f}" y="{oy+10+cbh*0.5+3:.1f}" fill="#94a3b8" font-size="9">{escape(mid_lbl)}</text>')
            parts.append(f'<text x="{cbx+18:.1f}" y="{oy+ph-8:.1f}" fill="#94a3b8" font-size="9.5">0</text>')

    parts.append("</svg>")
    out_path = Path(args.out) if args.out else (REPO_ROOT / "vis" / f"{run_tag}_all_heatmap.svg")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out_path.write_text("\n".join(parts))
    ET.parse(str(out_path))
    print(f"Wrote and XML-validated ({layout}): {out_path}")
    print(f"  StdCells: {total_cells} | DRC ({drc_label}): {len(drc_viols)} {dict(Counter(v[0] for v in drc_viols))}")


if __name__ == "__main__":
    main()
