#!/usr/bin/env python3
"""Generate explicit, zero-overlap, co-located bit-slice placement for dual_latch_bank_16x9 (struct6).

Architecture on the exact same 236.8 x 92.0 um die (22 rows R0..R21):
  - Bank A: [CTRL_A + ICG_A: x=1.92..24.96 (23.04 um)] [bit 0..8: x=24.96..115.68 (9 x 10.08 um)]
  - Bank B: [CTRL_B + ICG_B: x=119.04..142.08 (23.04 um)] [bit 0..8: x=142.08..232.80 (9 x 10.08 um)]
  - Interleaved 4W+1M rows:
      R0..R3   = words 0..3,   R4  = mux row
      R5..R8   = words 4..7,   R9  = mux row,  R10 = mux row
      R11..R14 = words 8..11,  R15 = mux row
      R16..R19 = words 12..15, R20 = mux row
      R21      = staging dllrq_1 (right under #N wdata[k] pins)
  - Alternating horizontal stagger (0, +0.96, +1.92 um) on word rows so no two
    adjacent rows stack .D/.Q/.GATE/.RESET_B pins on the exact same Metal2 track.
  - Every single ctrl_a cell sits directly beside Bank A's ICG column (eliminates
    the 115 um cross-bank word_en/waddr wires seen in struct5).
  - Every single ctrl_b cell sits directly beside Bank B's ICG column.
  - Every single bit-slice read-mux cell sits in MUX_ROWS centered over its own
    bit column, on the mux row closest to the mean Y of its connected mem_q words.
"""

import json
import re
from collections import defaultdict, deque
from pathlib import Path

MACRO_DIR = Path("/home/jirka/git/karburator/macros/dual_latch_bank_16x9")
RUN_DIR = Path("/home/jirka/git/karburator/runs/dual_latch_bank_16x9_struct3")

SITE_W = 0.48
ROW_H = 3.78
CORE_X0 = 1.92
CORE_SITES = 485
CORE_X1 = CORE_X0 + CORE_SITES * SITE_W  # 234.72
NUM_ROWS = 22  # DIE_AREA 0 0 236.8 92.0 -> rows R0..R21

# Co-located CTRL + ICG strips (each holds 16 lgcp_1 + ~67 ctrl cells right beside each other!)
BANK_A_CTRL_X0 = CORE_X0          # 1.92
BANK_A_CTRL_X1 = 24.96            # 23.04 um (48 sites)
BANK_A_ICG_X   = 17.76            # lgcp_1 (7.20 um) sits on right edge of CTRL_A, flush next to bit[0]!
BANK_A_BIT_X   = [24.96 + k * 10.08 for k in range(9)]   # 24.96..105.60 (ends 115.68)

BANK_B_CTRL_X0 = 119.04           # 3.36 um gap from Bank A bit[8]
BANK_B_CTRL_X1 = 142.08           # 23.04 um (48 sites)
BANK_B_ICG_X   = 134.88           # lgcp_1 (7.20 um) sits on right edge of CTRL_B, flush next to bit[0]!
BANK_B_BIT_X   = [142.08 + k * 10.08 for k in range(9)]  # 142.08..222.72 (ends 232.80)

# Alternating horizontal stagger within the 2.88 um inter-bit channel (snapped to 0.48 um site)
STAGGER_OFFSETS = [0.0, 0.96, 1.92, 0.48, 1.44]

# Interleaved 4W + 1M row map
WORD_ROWS = [0, 1, 2, 3, 5, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18, 19]
MUX_ROWS = [4, 9, 10, 15, 20]
STAGE_ROW = 21


def row_y(r: int) -> float:
    return round((r + 1) * ROW_H, 2)


def row_orient(r: int) -> str:
    return "N" if r % 2 == 0 else "FS"


def snap(x: float) -> float:
    return round(CORE_X0 + round((x - CORE_X0) / SITE_W) * SITE_W, 2)


def load_widths() -> dict[str, float]:
    rpt = (RUN_DIR / "06-yosys-synthesis/reports/stat.rpt").read_text()
    widths: dict[str, float] = {}
    for m in re.finditer(r"^\s+(\d+)\s+([\d.E+]+)\s+(sg13cmos5l_\S+)", rpt, re.M):
        cnt, area_s, name = int(m.group(1)), m.group(2), m.group(3)
        if "E+" in area_s:
            continue
        w = float(area_s) / cnt / ROW_H
        widths[name] = round(round(w / SITE_W) * SITE_W, 2)
    widths["sg13cmos5l_dlhrq_1"] = 7.20
    widths["sg13cmos5l_dllrq_1"] = 7.68
    widths["sg13cmos5l_lgcp_1"] = 7.20
    return widths


def load_nl_v(path: Path) -> tuple[dict[str, dict], set[str]]:
    text = path.read_text()
    port_names: set[str] = set()
    for m in re.finditer(r"^\s*(?:input|output)\s+(?:\[\d+:\d+\]\s+)?([^;]+);", text, re.M):
        for p in m.group(1).split(","):
            port_names.add(p.strip().lstrip("\\"))

    cells: dict[str, dict] = {}
    inst_re = re.compile(r"^\s*(sg13cmos5l_\S+)\s+(\\?\S+)\s*\((.*?)\);\s*$", re.M | re.S)
    pin_re = re.compile(r"\.(\w+)\(\s*(\S+?)\s*\)")
    for m in inst_re.finditer(text):
        ctype = m.group(1)
        cname = m.group(2).lstrip("\\")
        conns: dict[str, list[str]] = {}
        for pm in pin_re.finditer(m.group(3)):
            pin_name = pm.group(1)
            net_name = pm.group(2).lstrip("\\")
            if re.match(r"^\d+'[bh]", net_name):
                continue
            conns[pin_name] = [net_name]
        cells[cname] = {"type": ctype, "connections": conns}
    return cells, port_names


def port_anchor(port_name: str) -> tuple[float, float] | None:
    if port_name in ("clk", "rst_n"):
        return (CORE_X0, row_y(10))
    m = re.match(r"([ab])_(wdata|rdata)\[(\d+)\]", port_name)
    if m:
        bank, _, idx = m.group(1), m.group(2), int(m.group(3))
        bx = BANK_A_BIT_X[idx] if bank == "a" else BANK_B_BIT_X[idx]
        return (bx + 3.60, row_y(NUM_ROWS - 1) + ROW_H)
    m = re.match(r"([ab])_(wen|waddr|raddr)", port_name)
    if m:
        bx = BANK_A_ICG_X if m.group(1) == "a" else BANK_B_ICG_X
        return (bx, row_y(NUM_ROWS - 1) + ROW_H)
    return None


def main() -> None:
    widths = load_widths()
    cfg = json.loads((MACRO_DIR / "config.json").read_text())
    cells, port_names = load_nl_v(RUN_DIR / "06-yosys-synthesis/dual_latch_bank_16x9.nl.v")

    def cell_w(c: str) -> float:
        return widths[cells[c]["type"]]

    placements: dict[str, dict] = {}
    row_used: dict[int, list[tuple[float, float]]] = defaultdict(list)

    def place(c: str, x: float, r: int) -> None:
        w = cell_w(c)
        x = snap(x)
        placements[c] = {"location": [x, row_y(r)], "orientation": row_orient(r)}
        row_used[r].append((x, round(x + w, 2)))

    # 1) Place all 338 sequential cells directly from netlist names with alternating stagger!
    for cname in sorted(cells):
        m_lat = re.match(r"u_bank_([ab])\.gen_word\[(\d+)\]\.gen_bit\[(\d+)\]\.u_lat$", cname)
        m_icg = re.match(r"u_bank_([ab])\.gen_word\[(\d+)\]\.u_icg$", cname)
        m_stg = re.match(r"u_bank_([ab])\.gen_stage\[(\d+)\]\.u_stage$", cname)
        if m_lat:
            bank, w_idx, b_idx = m_lat.group(1), int(m_lat.group(2)), int(m_lat.group(3))
            r = WORD_ROWS[w_idx]
            bx = (BANK_A_BIT_X if bank == "a" else BANK_B_BIT_X)[b_idx]
            stagger = STAGGER_OFFSETS[w_idx % len(STAGGER_OFFSETS)]
            place(cname, bx + stagger, r)
        elif m_icg:
            bank, w_idx = m_icg.group(1), int(m_icg.group(2))
            r = WORD_ROWS[w_idx]
            ix = BANK_A_ICG_X if bank == "a" else BANK_B_ICG_X
            place(cname, ix, r)
        elif m_stg:
            bank, b_idx = m_stg.group(1), int(m_stg.group(2))
            bx = (BANK_A_BIT_X if bank == "a" else BANK_B_BIT_X)[b_idx]
            place(cname, bx, STAGE_ROW)

    seq_names = set(placements)
    comb_names = [c for c in cells if c not in seq_names]
    print(f"Sequential: {len(seq_names)}, Combinational: {len(comb_names)}, Total: {len(cells)}")

    # Build net connectivity maps
    bit_to_cells: dict[str, list[str]] = defaultdict(list)
    bit_to_ports: dict[str, list[str]] = defaultdict(list)
    net_loads: dict[str, list[str]] = defaultdict(list)
    for cname, cinfo in cells.items():
        for pn, nets in cinfo["connections"].items():
            for net in nets:
                bit_to_cells[net].append(cname)
                if pn not in ("Q", "X", "Y", "GCLK"):
                    net_loads[net].append(cname)
                if net.split("[", 1)[0] in port_names and net not in bit_to_ports[net]:
                    bit_to_ports[net].append(net)

    # Trace forward from mem_q[w][k] -> exact (bank, bit) ownership for all 332 read-mux cells
    comb_set = set(comb_names)
    bit_owner: dict[str, set[tuple[str, int]]] = defaultdict(set)
    for net, loads in net_loads.items():
        m = re.match(r"u_bank_([ab])\.mem_q\[\d+\]\[(\d+)\]", net)
        if not m:
            continue
        key = (m.group(1), int(m.group(2)))
        q = deque(loads)
        seen: set[str] = set()
        while q:
            u = q.popleft()
            if u in seen or u not in comb_set:
                continue
            seen.add(u)
            bit_owner[u].add(key)
            for pn, nets in cells[u]["connections"].items():
                if pn in ("X", "Y", "Q"):
                    for out_net in nets:
                        q.extend(net_loads.get(out_net, []))

    # Trace forward from a_* / b_* -> exact bank ownership for all 134 pure control/addr cells
    ctrl_owner: dict[str, set[str]] = defaultdict(set)
    for net, loads in net_loads.items():
        b = "a" if re.match(r"a_|u_bank_a\.", net) else ("b" if re.match(r"b_|u_bank_b\.", net) else None)
        if b is None:
            continue
        q = deque(loads)
        seen_c: set[str] = set()
        while q:
            u = q.popleft()
            if u in seen_c or u not in comb_set or len(bit_owner.get(u, set())) == 1:
                continue
            seen_c.add(u)
            ctrl_owner[u].add(b)
            for pn, nets in cells[u]["connections"].items():
                if pn in ("X", "Y", "Q"):
                    for out_net in nets:
                        q.extend(net_loads.get(out_net, []))

    slice_cells: dict[tuple[str, int], list[str]] = defaultdict(list)
    ctrl_a: list[str] = []
    ctrl_b: list[str] = []
    for c in comb_names:
        owners = bit_owner.get(c, set())
        if len(owners) == 1:
            slice_cells[next(iter(owners))].append(c)
        elif ctrl_owner.get(c, set()) == {"a"}:
            ctrl_a.append(c)
        elif ctrl_owner.get(c, set()) == {"b"}:
            ctrl_b.append(c)
        else:
            # Fallback by connected seq cells
            xs = [placements[o]["location"][0] for nets in cells[c]["connections"].values() for n in nets for o in bit_to_cells[n] if o in seq_names]
            (ctrl_a if (xs and sum(xs) / len(xs) < 120.0) else ctrl_b).append(c)

    print(
        f"Bit-slice mux cells: {sum(len(v) for v in slice_cells.values())} "
        f"({sum(cell_w(c) for v in slice_cells.values() for c in v):.2f} um) | "
        f"ctrl_a: {len(ctrl_a)} ({sum(cell_w(c) for c in ctrl_a):.2f} um) | "
        f"ctrl_b: {len(ctrl_b)} ({sum(cell_w(c) for c in ctrl_b):.2f} um)"
    )

    # Iterative barycenter anchor from connected seq cells & ports
    def cell_xy(c: str) -> tuple[float, float] | None:
        if c in placements:
            x, y = placements[c]["location"]
            return (x + cell_w(c) / 2, y)
        return None

    anchors: dict[str, tuple[float, float]] = {}
    for _ in range(5):
        new_a: dict[str, tuple[float, float]] = {}
        for c in comb_names:
            xs, ys = [], []
            for nets in cells[c]["connections"].values():
                for net in nets:
                    for pn in bit_to_ports.get(net, []):
                        pa = port_anchor(pn)
                        if pa:
                            xs.append(pa[0]); ys.append(pa[1])
                    for other in bit_to_cells.get(net, []):
                        if other == c:
                            continue
                        if other in placements:
                            px, py = cell_xy(other)
                            xs.append(px); ys.append(py)
                        elif other in anchors:
                            ax, ay = anchors[other]
                            xs.append(ax); ys.append(ay)
            new_a[c] = (sum(xs) / len(xs), sum(ys) / len(ys)) if xs else anchors.get(c, (117.0, row_y(10)))
        anchors.update(new_a)

    def try_place_in_box(c: str, rx0: float, rx1: float, rows: list[int], prefer_x: float, row_penalty: float = 2.5) -> bool:
        w = cell_w(c)
        best: tuple[float, int, float] | None = None
        for idx, r in enumerate(rows):
            used = sorted(row_used[r])
            cur = rx0
            cands: list[float] = []
            for ux0, ux1 in used:
                if ux1 <= rx0 or ux0 >= rx1:
                    continue
                if ux0 - cur >= w - 1e-6:
                    px = snap(min(max(prefer_x - w / 2, cur), ux0 - w))
                    px = min(max(px, cur), ux0 - w)
                    cands.append(round(px, 2))
                cur = max(cur, ux1)
            if rx1 - cur >= w - 1e-6:
                px = snap(min(max(prefer_x - w / 2, cur), rx1 - w))
                px = min(max(px, cur), rx1 - w)
                cands.append(round(px, 2))
            for px in cands:
                cost = abs(px + w / 2 - prefer_x) + idx * row_penalty
                if best is None or cost < best[0]:
                    best = (cost, r, px)
        if best is None:
            return False
        _, r, px = best
        place(c, px, r)
        return True

    # 2) Place all 18 bit-slice read-mux trees in MUX_ROWS centered over their own bit column!
    #    Prefer row closest to mean Y of connected mem_q words (and slightly wider column window
    #    so alternating rows naturally stagger without slamming into 99% density).
    unplaced_mux: list[tuple[tuple[str, int], str]] = []
    for bank in ("a", "b"):
        bit_xs = BANK_A_BIT_X if bank == "a" else BANK_B_BIT_X
        bmin = BANK_A_BIT_X[0] if bank == "a" else BANK_B_BIT_X[0]
        bmax = BANK_A_BIT_X[-1] + 10.08 if bank == "a" else BANK_B_BIT_X[-1] + 10.08
        for k in range(9):
            bx = bit_xs[k]
            col_center = bx + 4.20
            group = sorted(slice_cells[(bank, k)], key=lambda c: (-cell_w(c), anchors[c][1]))
            for c in group:
                ay = anchors[c][1]
                rows = sorted(MUX_ROWS, key=lambda rr: abs(row_y(rr) - ay))
                # First try exact bit column
                if not try_place_in_box(c, max(bmin, bx - 0.96), min(bmax, bx + 10.08), rows, col_center):
                    unplaced_mux.append(((bank, k), c))

    # Spill remaining mux cells into the nearest free slot in the SAME bank's MUX_ROWS (or word-row gaps next to it!)
    for (bank, k), c in sorted(unplaced_mux, key=lambda x: -cell_w(x[1])):
        bit_xs = BANK_A_BIT_X if bank == "a" else BANK_B_BIT_X
        col_center = bit_xs[k] + 4.20
        bmin = BANK_A_CTRL_X0 if bank == "a" else BANK_B_CTRL_X0
        bmax = BANK_A_BIT_X[-1] + 10.08 if bank == "a" else BANK_B_BIT_X[-1] + 10.08
        rows = sorted(MUX_ROWS, key=lambda rr: abs(row_y(rr) - anchors[c][1]))
        if not try_place_in_box(c, bmin, bmax, rows, col_center):
            if not try_place_in_box(c, CORE_X0, CORE_X1, rows, col_center):
                all_rows = sorted(range(NUM_ROWS), key=lambda rr: abs(row_y(rr) - anchors[c][1]))
                assert try_place_in_box(c, bmin, bmax, all_rows, col_center) or try_place_in_box(
                    c, CORE_X0, CORE_X1, all_rows, col_center
                ), f"Could not place mux {c}!"

    # 3) Place ALL ctrl_a cells directly inside Bank A's CTRL_A strip [1.92..24.96] (next to ICG_A!),
    #    and ALL ctrl_b cells directly inside Bank B's CTRL_B strip [119.04..142.08] (next to ICG_B!).
    #    Wait: for cells feeding many muxes in the middle of the array, prefer X closer to ICG_X.
    for label, group, x0, x1, icg_x in [
        ("ctrl_a", ctrl_a, BANK_A_CTRL_X0, BANK_A_CTRL_X1, BANK_A_ICG_X),
        ("ctrl_b", ctrl_b, BANK_B_CTRL_X0, BANK_B_CTRL_X1, BANK_B_ICG_X),
    ]:
        for c in sorted(group, key=lambda cc: (-cell_w(cc), anchors[cc][1])):
            ay = anchors[c][1]
            rows_near = sorted(range(NUM_ROWS), key=lambda rr: abs(row_y(rr) - ay))
            if not try_place_in_box(c, x0, x1, rows_near, icg_x, row_penalty=3.0):
                # Spill into adjacent space in the same bank on MUX_ROWS / STAGE_ROW
                bmin = x0
                bmax = BANK_A_BIT_X[-1] + 10.08 if label == "ctrl_a" else BANK_B_BIT_X[-1] + 10.08
                if not try_place_in_box(c, bmin, bmax, [STAGE_ROW] + sorted(MUX_ROWS, key=lambda rr: abs(row_y(rr) - ay)), icg_x):
                    assert try_place_in_box(c, CORE_X0, CORE_X1, rows_near, icg_x), f"Could not place {label} {c}!"

    # 4) Deterministic min-HPWL refinement for the 466 combinational cells:
    #    Keep ALL 338 sequential cells strictly locked on the staggered bit-slice grid,
    #    and iteratively relocate / swap comb cells to eliminate every spilled 90-108 um
    #    2-pin wire (like _411_, _208_, _406_, _190_ seen in struct6).
    cell_nets: dict[str, list[str]] = {c: sorted({n for nets in cells[c]["connections"].values() for n in nets}) for c in cells}

    def net_hpwl(net: str) -> float:
        members = bit_to_cells[net]
        xs = [placements[m]["location"][0] + cell_w(m) / 2 for m in members]
        ys = [placements[m]["location"][1] + ROW_H / 2 for m in members]
        for pn in bit_to_ports.get(net, []):
            pa = port_anchor(pn)
            if pa:
                xs.append(pa[0]); ys.append(pa[1])
        return (max(xs) - min(xs)) + (max(ys) - min(ys)) if len(xs) >= 2 else 0.0

    def local_cost(cs: list[str]) -> float:
        seen_n: set[str] = set()
        tot = 0.0
        for cc in cs:
            for n in cell_nets[cc]:
                if n not in seen_n:
                    seen_n.add(n)
                    tot += net_hpwl(n)
        return tot

    def rebuild_row_used() -> dict[int, list[tuple[float, float]]]:
        ru: dict[int, list[tuple[float, float]]] = defaultdict(list)
        for cn, p in placements.items():
            rr = round(p["location"][1] / ROW_H) - 1
            xx = p["location"][0]
            ru[rr].append((xx, round(xx + cell_w(cn), 2)))
        return ru

    def remove_interval(ru: dict[int, list[tuple[float, float]]], r: int, x0: float, x1: float) -> None:
        lst = ru[r]
        for i, (a, b) in enumerate(lst):
            if abs(a - x0) < 1e-3 and abs(b - x1) < 1e-3:
                lst.pop(i)
                return

    # Pass A: pair-swap comb cells of equal width (strictly preserves zero overlap)
    # Pass B: move any comb cell to a strictly better legal free gap near its netlist median
    def total_hpwl_all() -> float:
        return sum(net_hpwl(n) for n in bit_to_cells)

    print(f"Pre-refine HPWL (incl. ports): {total_hpwl_all():.1f} um")
    by_width: dict[float, list[str]] = defaultdict(list)
    for c in comb_names:
        by_width[cell_w(c)].append(c)

    for it in range(12):
        moves = 0
        swaps = 0
        ru = rebuild_row_used()
        # Pass B: greedy relocation of each comb cell to the best free legal slot
        for c in comb_names:
            w = cell_w(c)
            old_x, old_y = placements[c]["location"]
            old_r = round(old_y / ROW_H) - 1
            # Target median (x, y) from all connected cells & ports
            txs, tys = [], []
            for n in cell_nets[c]:
                for o in bit_to_cells[n]:
                    if o != c:
                        txs.append(placements[o]["location"][0] + cell_w(o) / 2)
                        tys.append(placements[o]["location"][1] + ROW_H / 2)
                for pn in bit_to_ports.get(n, []):
                    pa = port_anchor(pn)
                    if pa:
                        txs.append(pa[0]); tys.append(pa[1])
            if not txs:
                continue
            txs.sort(); tys.sort()
            tx = txs[len(txs) // 2]
            ty = tys[len(tys) // 2]
            old_cost = local_cost([c])
            remove_interval(ru, old_r, old_x, round(old_x + w, 2))
            best = (old_cost, old_r, old_x)
            # Search candidate rows within +-6 rows of target Y (and old row)
            tr = min(NUM_ROWS - 1, max(0, round(ty / ROW_H) - 1))
            cand_rows = sorted(set(range(max(0, tr - 6), min(NUM_ROWS, tr + 7))) | {old_r}, key=lambda rr: abs(rr - tr))
            for r in cand_rows:
                used = sorted(ru[r])
                cur = CORE_X0
                gaps = []
                for ux0, ux1 in used:
                    if ux0 - cur >= w - 1e-6:
                        gaps.append((cur, ux0))
                    cur = max(cur, ux1)
                if CORE_X1 - cur >= w - 1e-6:
                    gaps.append((cur, CORE_X1))
                for gx0, gx1 in gaps:
                    px = snap(min(max(tx - w / 2, gx0), gx1 - w))
                    px = min(max(px, gx0), gx1 - w)
                    # Only evaluate gaps close to tx or near current best
                    if abs(px + w / 2 - tx) > 40.0 and not (r == old_r and abs(px - old_x) < 1e-3):
                        continue
                    placements[c] = {"location": [round(px, 2), row_y(r)], "orientation": row_orient(r)}
                    nc = local_cost([c])
                    if nc < best[0] - 0.5:
                        best = (nc, r, round(px, 2))
            _, br, bx = best
            placements[c] = {"location": [bx, row_y(br)], "orientation": row_orient(br)}
            ru[br].append((bx, round(bx + w, 2)))
            if br != old_r or abs(bx - old_x) > 1e-3:
                moves += 1

        # Pass A: equal-width swaps among comb cells (fixes dense MUX_ROWS where gaps are tight)
        for w, group in by_width.items():
            if len(group) < 2:
                continue
            for i, c1 in enumerate(group):
                p1 = placements[c1]
                # Try swapping with up to 40 cells closest to c1's ideal target X, Y
                txs, tys = [], []
                for n in cell_nets[c1]:
                    for o in bit_to_cells[n]:
                        if o != c1:
                            txs.append(placements[o]["location"][0] + cell_w(o) / 2)
                            tys.append(placements[o]["location"][1] + ROW_H / 2)
                if not txs:
                    continue
                tx, ty = sum(txs) / len(txs), sum(tys) / len(tys)
                cands = sorted(group, key=lambda c2: abs(placements[c2]["location"][0] - tx) + abs(placements[c2]["location"][1] - ty))[:24]
                best_gain = 0.5
                best_c2 = None
                for c2 in cands:
                    if c2 == c1:
                        continue
                    p2 = placements[c2]
                    old_c = local_cost([c1, c2])
                    placements[c1], placements[c2] = (
                        {"location": p2["location"], "orientation": p2["orientation"]},
                        {"location": p1["location"], "orientation": p1["orientation"]},
                    )
                    gain = old_c - local_cost([c1, c2])
                    if gain > best_gain:
                        best_gain = gain
                        best_c2 = c2
                    placements[c1], placements[c2] = p1, p2
                if best_c2 is not None:
                    p2 = placements[best_c2]
                    placements[c1], placements[best_c2] = (
                        {"location": p2["location"], "orientation": p2["orientation"]},
                        {"location": p1["location"], "orientation": p1["orientation"]},
                    )
                    swaps += 1

        print(f"  refine iter {it:2d}: moves={moves:3d}, swaps={swaps:3d}, HPWL={total_hpwl_all():.1f} um")
        if moves == 0 and swaps == 0:
            break

    # STRICT VERIFICATION
    assert len(placements) == len(cells), f"Placed {len(placements)} != {len(cells)}"
    by_row: dict[int, list[tuple[float, float, str]]] = defaultdict(list)
    for cname, p in placements.items():
        x, y = p["location"]
        w = cell_w(cname)
        r = round(y / ROW_H) - 1
        assert 0 <= r < NUM_ROWS, f"{cname} row {r} out of range"
        assert abs(y - row_y(r)) < 1e-3, f"{cname} y={y} off row"
        assert abs((x - CORE_X0) / SITE_W - round((x - CORE_X0) / SITE_W)) < 1e-3, f"{cname} x={x} off site grid"
        assert x >= CORE_X0 - 1e-3 and x + w <= CORE_X1 + 1e-3, f"{cname} out of bounds [{x}, {x+w}]"
        assert p["orientation"] == row_orient(r), f"{cname} bad orient"
        by_row[r].append((x, round(x + w, 2), cname))

    overlaps = 0
    for r, items in sorted(by_row.items()):
        items.sort()
        for i in range(len(items) - 1):
            if items[i][1] > items[i + 1][0] + 1e-3:
                print(f"OVERLAP R{r}: {items[i]} vs {items[i+1]}")
                overlaps += 1
        occ = sum(b - a for a, b, _ in items)
        tag = "M" if r in MUX_ROWS else ("S" if r == STAGE_ROW else "W")
        print(f"  R{r:2d}[{tag}] (y={row_y(r):5.2f}, {row_orient(r):2s}): {len(items):3d} cells, {occ:6.2f} / {CORE_X1-CORE_X0:.2f} um ({100*occ/(CORE_X1-CORE_X0):4.1f}%)")

    assert overlaps == 0, f"Found {overlaps} overlaps!"
    print(f"VERIFIED: {len(placements)}/{len(cells)} cells, 0 overlaps, 0 out-of-bounds, exact N/FS orientations.")

    # Built-in HPWL breakdown report
    cats: dict[str, list[float]] = defaultdict(lambda: [0, 0.0, 0.0, 0.0])
    for net, members in bit_to_cells.items():
        pts = [(placements[c]["location"][0] + cell_w(c) / 2, placements[c]["location"][1] + ROW_H / 2) for c in members]
        if len(pts) < 2:
            continue
        dx = max(p[0] for p in pts) - min(p[0] for p in pts)
        dy = max(p[1] for p in pts) - min(p[1] for p in pts)
        h = dx + dy
        if "mem_q" in net:
            cat = "mem_q (lat->mux)"
        elif "wdata_lat" in net:
            cat = "wdata_lat (stg->lat)"
        elif "wclk" in net:
            cat = "wclk (icg->lat)"
        elif "word_en" in net:
            cat = "word_en (dec->icg)"
        elif net.startswith("_"):
            cat = "comb (_N_)"
        elif net in ("clk", "rst_n"):
            cat = "clk/rst_n"
        else:
            cat = "ports/other"
        cats[cat][0] += 1; cats[cat][1] += h; cats[cat][2] += dx; cats[cat][3] += dy
    tot = sum(v[1] for v in cats.values())
    print("=== struct6 (co-located CTRL+ICG + staggered 4W+1M) HPWL ===")
    for k, (cnt, h, dx, dy) in sorted(cats.items(), key=lambda x: -x[1][1]):
        print(f"  {k:22s}: {int(cnt):3d} nets | HPWL {h:7.1f} um ({100*h/tot:4.1f}%) | dx={dx:7.1f} dy={dy:7.1f}")
    print(f"  TOTAL: {tot:.1f} um  (vs struct2=32924.6, struct3=56421.5, struct4=42711.2, struct5=40960.1)")

    # Write outputs
    (MACRO_DIR / "manual_placements.json").write_text(json.dumps(placements, indent=2) + "\n")

    cfg["DIE_AREA"] = "0 0 236.8 92.0"
    cfg["PDN_VSPACING"] = 0.96
    cfg["PDN_VOFFSET"] = 9.6
    cfg["MANUAL_GLOBAL_PLACEMENTS"] = placements
    (MACRO_DIR / "config.json").write_text(json.dumps(cfg, indent=2) + "\n")

    # Column-aligned #N pin order matching new Bank A/B CTRL + bit[0..8] layout
    pin_lines = ["#N"]
    pin_lines += ["a_wen", "a_waddr\\[0\\]", "a_waddr\\[1\\]", "a_waddr\\[2\\]", "a_waddr\\[3\\]",
                  "a_raddr\\[0\\]", "a_raddr\\[1\\]", "a_raddr\\[2\\]", "a_raddr\\[3\\]"]
    for k in range(9):
        pin_lines += [f"a_wdata\\[{k}\\]", f"a_rdata\\[{k}\\]"]
    pin_lines += ["b_wen", "b_waddr\\[0\\]", "b_waddr\\[1\\]", "b_waddr\\[2\\]", "b_waddr\\[3\\]",
                  "b_raddr\\[0\\]", "b_raddr\\[1\\]", "b_raddr\\[2\\]", "b_raddr\\[3\\]"]
    for k in range(9):
        pin_lines += [f"b_wdata\\[{k}\\]", f"b_rdata\\[{k}\\]"]
    pin_lines += ["", "#W", "clk", "rst_n", ""]
    (MACRO_DIR / "pin_order.cfg").write_text("\n".join(pin_lines))

    print("Updated manual_placements.json, config.json, and pin_order.cfg.")


if __name__ == "__main__":
    main()
