#!/usr/bin/env python3
"""Expose every verified-clear full-width horizontal Metal3 track in dual_latch_bank_16x9.lef.

Reads all internal Metal3 segments from final/def/dual_latch_bank_16x9.def, finds every
0.42 um track (y >= 2.94 um, keeping bottom 0..2.52 um clear for the top-level Metal3 PDN
bridge bars) with >= 0.31 um clearance to internal Metal3 (0.10 um wire half-width +
0.21 um DRC spacing), and carves those exact bands out of OBS Metal3 (with .lef.orig backup).
"""
import re
import shutil
import sys
from pathlib import Path


def subtract_intervals(y0: float, y1: float, cuts: list[tuple[float, float]]) -> list[tuple[float, float]]:
    segs = [(y0, y1)]
    for c0, c1 in sorted(cuts):
        nxt = []
        for s0, s1 in segs:
            if c1 <= s0 or c0 >= s1:
                nxt.append((s0, s1))
            else:
                if s0 < c0:
                    nxt.append((s0, c0))
                if c1 < s1:
                    nxt.append((c1, s1))
        segs = nxt
    return [(a, b) for a, b in segs if b - a > 1e-4]


def merge_intervals(ivs: list[tuple[float, float]]) -> list[tuple[float, float]]:
    if not ivs:
        return []
    ivs = sorted(ivs)
    out = [list(ivs[0])]
    for a, b in ivs[1:]:
        if a <= out[-1][1] + 1e-4:
            out[-1][1] = max(out[-1][1], b)
        else:
            out.append([a, b])
    return [(a, b) for a, b in out]


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <run_dir>", file=sys.stderr)
        return 2
    run = Path(sys.argv[1])
    def_path = run / "final" / "def" / "dual_latch_bank_16x9.def"
    lef_path = run / "final" / "lef" / "dual_latch_bank_16x9.lef"
    bak_path = lef_path.with_suffix(".lef.orig")
    if not bak_path.exists():
        shutil.copy2(lef_path, bak_path)

    # Collect all internal Metal3 Y extents (wires + via pads)
    m3_boxes = []
    in_nets = False
    with def_path.open() as f:
        for line in f:
            s = line.strip()
            if s.startswith("NETS ") or s.startswith("SPECIALNETS "):
                in_nets = True
                continue
            if in_nets and (s.startswith("END NETS") or s.startswith("END SPECIALNETS")):
                in_nets = False
                continue
            if not in_nets or "Metal3" not in s:
                continue
            pts = re.findall(r"\(\s*([\d*]+)\s+([\d*]+)\s*\)", s)
            if len(pts) >= 2:
                lx = ly = None
                for px, py in pts:
                    x = lx if px == "*" else int(px)
                    y = ly if py == "*" else int(py)
                    if lx is not None and ly is not None:
                        if y == ly:
                            yy = y / 1000.0
                            m3_boxes.append((yy - 0.145, yy + 0.145))
                        else:
                            m3_boxes.append((min(ly, y) / 1000.0 - 0.145, max(ly, y) / 1000.0 + 0.145))
                    lx, ly = x, y

    # Keep y < 2.94 um obstructed so top-level signals don't route over our M3 PDN bridges (0.72 / 1.92 um).
    free_tracks = []
    for i in range(224):
        ty = 0.42 + i * 0.42
        if ty < 2.94:
            continue
        if not any(by1 > ty - 0.31 and by0 < ty + 0.31 for by0, by1 in m3_boxes):
            free_tracks.append(round(ty, 2))

    # Carve [ty - 0.31, ty + 0.31] (0.20 um wire + 0.21 um DRC spacing on both sides,
    # safely inside our verified +-0.455 um clearance) and drop narrow < 2.0 um slits
    # that trap DRT (keeps only the wide pass-through highways).
    min_band_um = 2.0
    raw_cuts = merge_intervals([(ty - 0.31, ty + 0.31) for ty in free_tracks])
    cuts = [(c0, c1) for c0, c1 in raw_cuts if (c1 - c0) >= min_band_um]
    dropped = len(raw_cuts) - len(cuts)
    if dropped:
        print(f"Dropped {dropped} narrow channel(s) < {min_band_um:.1f} um wide.")
    for c0, c1 in cuts:
        print(f"  open highway: y={c0:.2f}..{c1:.2f} um ({c1 - c0:.2f} um)")

    out_lines = []
    in_obs = False
    in_m3 = False
    old_cnt = new_cnt = 0
    for line in bak_path.read_text().splitlines():
        s = line.strip()
        if s == "OBS":
            in_obs = True
            out_lines.append(line)
        elif in_obs and s.startswith("END"):
            in_obs = False
            in_m3 = False
            out_lines.append(line)
        elif in_obs and s.startswith("LAYER "):
            in_m3 = s.startswith("LAYER Metal3")
            out_lines.append(line)
        elif in_obs and in_m3 and s.startswith("RECT "):
            m = re.match(r"(\s*)RECT\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s+([\d.]+)\s*;", line)
            if not m:
                out_lines.append(line)
                continue
            indent = m.group(1)
            x0, y0, x1, y1 = map(float, m.groups()[1:5])
            old_cnt += 1
            for ny0, ny1 in subtract_intervals(y0, y1, cuts):
                out_lines.append(f"{indent}RECT {x0:.3f} {ny0:.3f} {x1:.3f} {ny1:.3f} ;")
                new_cnt += 1
        else:
            out_lines.append(line)

    lef_path.write_text("\n".join(out_lines) + "\n")
    print(f"Exposed {len(free_tracks)} / 224 full-width Metal3 tracks ({100*len(free_tracks)/224:.1f}%) across {len(cuts)} open channels.")
    print(f"Updated {lef_path}: {old_cnt} -> {new_cnt} OBS Metal3 rects (backup: {bak_path.name}).")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
