#!/usr/bin/env python3
"""Verify horizontal Metal3 pass-through channels in a hardened dual_latch_bank_16x9 run.

Checks that all 24 reserved bands (offsets 0 & 8 at every 3.78 um row boundary, r=1..24)
have zero internal Metal3 segments in final/def/dual_latch_bank_16x9.def, and summarizes
the resulting OBS Metal3 strips in final/lef/dual_latch_bank_16x9.lef.
"""
import re
import sys
from pathlib import Path


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <run_dir>", file=sys.stderr)
        return 2
    run = Path(sys.argv[1])
    def_path = run / "final" / "def" / "dual_latch_bank_16x9.def"
    lef_path = run / "final" / "lef" / "dual_latch_bank_16x9.lef"

    # Parse all Metal3 routing segments (horizontal + vertical) in DBU/1000 (um)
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
                            m3_boxes.append((yy - 0.10, yy + 0.10))
                        else:
                            m3_boxes.append((min(ly, y) / 1000.0, max(ly, y) / 1000.0))
                    lx, ly = x, y

    violations = 0
    for r in range(1, 25):
        y0 = r * 3.78 - 0.31
        y1 = r * 3.78 + 0.42 + 0.31
        hits = sum(1 for by0, by1 in m3_boxes if by1 > y0 and by0 < y1)
        if hits:
            print(f"FAIL: R{r:02d} band [{y0:.2f}, {y1:.2f}] has {hits} Metal3 segment(s)")
            violations += hits

    if violations == 0:
        print("PASS: All 24 horizontal Metal3 pass-through channels (48 tracks) are 100% clear in DEF.")
    else:
        print(f"FAIL: {violations} Metal3 segment(s) intrude into reserved pass-through channels.")

    # Report OBS Metal3 rect count in LEF
    obs_m3 = []
    in_obs = False
    in_m3 = False
    with lef_path.open() as f:
        for line in f:
            s = line.strip()
            if s == "OBS":
                in_obs = True
            elif in_obs and s.startswith("END"):
                break
            elif in_obs and s.startswith("LAYER "):
                in_m3 = s.startswith("LAYER Metal3")
            elif in_obs and in_m3 and s.startswith("RECT "):
                obs_m3.append(s)
    print(f"LEF OBS Metal3 rects: {len(obs_m3)}")
    for r in obs_m3[:6]:
        print(" ", r)
    if len(obs_m3) > 6:
        print(f"  ... ({len(obs_m3) - 6} more)")
    return 0 if violations == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
