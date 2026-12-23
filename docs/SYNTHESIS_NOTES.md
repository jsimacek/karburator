# Karburator Synthesis & Hardening Notes

This document summarizes the architectural and physical-design evolution of **Karburator** (`tt_um_karburator`) on Tiny Tapeout IHP **`ihp-sg13cmos5l`** (`8×4` tiles, `60 MHz` clock, `8× RM_IHPSG13_1P_64x16_c2` SRAM macros). It focuses on the structural lessons learned rather than individual run logs.

---

## 1. Original Plan: Hierarchical `core_pair` Macro (4×)

The original strategy was to harden a single `core_pair` macro (two cores, `circ_buf_pair`, and two SRAM macros) once and instantiate it **4 times** at the top level. On paper, this offered symmetry, modularity, and tighter local control around the SRAMs.

In practice, that approach ran into several compounding issues:

1. **Wide interface blow-up:**
   The initial `core_pair` boundary exposed a very wide set of per-core buses and control signals. Pin escape and top-level routing between the four macros blew up immediately.
2. **Design simplifications to free up macro space:**
   Parts of the `core_pair` logic and interface were simplified in order to free up space within the macro. Those simplifications did not introduce any real-life limits and are kept in the final design — however, they were still not enough to make the hierarchical macro viable.
3. **Unfortunate metal-stack geometry:**
   With the signal stack capped at `Metal4` and `Metal1` reserved for standard-cell rails, only a single preferred routing layer effectively spanned the taller dimension of the `core_pair` macro. That left very little headroom for vertical signal flow across the macro's tall axis.
4. **Pass-throughs (close, but too much overhead):**
   Adding pass-through routes inside the `core_pair` macro came close to solving the top-level wiring problem between pairs. Ultimately, though, the additional logic, pins, and routing overhead inside the macro pushed it past what could converge cleanly.

---

## 2. Pivot to Flat PnR

Dropping the `core_pair` hard macro removed the artificial macro boundary and let OpenROAD place, buffer, and route standard cells continuously across the entire die while keeping only the `8` SRAMs as hard macros. This eliminated the double pin-escape overhead and immediately allowed clean global routing across the full chip.

### SRAM Placement: Why the Original Columnar Layout Won

Several ad-hoc SRAM placement layouts (vertical stacks, `2×2` clusters, staggered rows with pins facing a middle channel) were explored in an attempt to "organically" improve routing. All of them performed noticeably worse than the simple columnar back-to-back layout — producing higher congestion, longer wirelength, and poor detailed-routing convergence.

Ironically, the winning SRAM placement is **a remnant of the original isolated `core_pair` floorplan**: keeping each pair's two SRAM macros paired back-to-back along the bottom edge leaves a single, large, unbroken standard-cell region above them for all four pairs, `qspi_slave`, `pin_crossbar`, and the `#N` IO pins.

---

## 3. Generalizable Hardening Lessons

- **Avoid `ROUTING_OBSTRUCTIONS` over SRAMs in flat PDN:** Explicit obstructions over the SRAM macros caused power-grid connectivity/short errors during IR-drop analysis. Omitting them allowed clean `VPWR`/`VGND` connectivity across the die.
- **Align `PDN_VOFFSET` with the shifted SRAM columns:** With `PDN_VOFFSET: 10.0`, `336` SRAM `VPWR`/`VGND` PSM violations remained; setting `PDN_VOFFSET: 14.8` eliminated all `336` violations (`3.91 mV` worst IR drop in `final`, `3.93 mV` in `local66`).
- **Keep async reset on all `sg13cmos5l_dfrbpq_1` flops:** The cell has no resetless variant; omitting async reset on data flops forced `2,980` singleton `tiehi` cells instead of `8`, blowing up routing and timing.
- **Prefer local cuts over wide global buses:** Replacing `2` global wires (`ts_tick`, `ts_clr`) and local write slices with global `16`-bit `ts_counter` and write-slice buses added `+290k µm` wirelength and `+27.9%` DRT violations (`fast66`). Purely local optimizations (`hs_phy` `rx_is_eof`, `qspi_slave` `csr_rd_pending` pipeline, shared `IN`/`MOV` mux) cut area/timing without hurting DRT.
- **Keep detailed-placement padding modest:** High `DPL_CELL_PADDING` dramatically slows post-CTS timing repair, whereas keeping `GPL_CELL_PADDING` slightly higher than `DPL_CELL_PADDING` gives routability headroom without stalling the resizer.
- **Over-constrain `nom_typ` to close `nom_slow`:** Because OpenROAD's resizer optimizes on `nom_typ`, lowering `GRT_RESIZER_SETUP_SLACK_MARGIN` from `5.8` to `4.5` dropped `nom_slow` Fmax to `55.01 MHz` (`local66`) due to un-upsized `_1` buffers/gates. Keeping `SETUP_SLACK_MARGIN: 5.8` and `HOLD_SLACK_MARGIN: 0.05` balances setup closure against the `+1,434` hold buffers seen at `0.08`.
- **Use `Metal4` headroom:** `Metal4` tends to stay heavily underutilized relative to `Metal2`/`Metal3`. Slightly increasing lower-layer GRT adjustments shifts traffic upward and helps resolve stubborn `Metal2` spacing conflicts (especially around wide NDR clock nets).
- **Antenna repair margin & iterations:** Raising `GRT_ANTENNA_REPAIR_ITERS` from `3` to `5` and `GRT_ANTENNA_REPAIR_MARGIN` from `10` to `15` cleared all post-DRT antenna violations (`0` in both `signoff` and `local66` vs `2` leftover `Metal3` violations in `final`).
- **LibreLane `--from` behavior:** When a run directory already contains later steps, restarting from an earlier stage with `--from` can pick up the latest step's state instead of the earlier one. Use `--overwrite` when restarting an earlier PnR phase.

### Signoff Summary (local runs, `RT_MAX_LAYER = Metal4`, `TopMetal1 = 0 µm`)

| Run | `SETUP` / `HOLD` | DRT Passes / CPU | Util | `nom_slow` Fmax | `nom_fast` Hold | DRC / KLayout / LVS / PSM / Ant. |
|---|---:|---:|---:|---:|---:|---|
| `wokwi_no_tm1_final` | `5.8` / `0.03` | `4` / `29.23 h` | `77.81%` | `62.32 MHz` | `−0.028 ns` | `0` / `1` / `0` / `0` / `2` |
| `wokwi_no_tm1_signoff` | `5.8` / `0.08` | `4` / `36.82 h`\* | `79.73%` | `61.46 MHz` | `+0.025 ns` | **`0` / `0` / `0` / `0` / `0`** |
| `wokwi_no_tm1_local66` | `4.5` / `0.03` | `3` / `28.24 h`\* | `76.45%` | `55.01 MHz` | `−0.013 ns` | **`0` / `0` / `0` / `0` / `0`** |

*\*`signoff` and `local66` ran concurrently for most of DRT, inflating CPU time due to 16-thread contention. On GitHub Actions (`4` vCPUs), the matched `wokwi_flat_col` run (`21.49` local CPU-h) completed DRT in `12.42 CPU-h` / `3.36 h` wall (`4.75 h` total workflow).*

---

## 4. Open / Optional Design Ideas

The flat columnar flow achieves full manufacturable signoff (clean DRC, LVS, antenna, IR-drop, setup, and hold). Two ideas remain optional for future revisions:

- **Hardened 2-SRAM + collar-drivers macro:** Geometrically viable because each SRAM pair is already fixed back-to-back; placing drivers inside the collar along the SRAM pin edges could provide isolated, repeatable buffering and cleaner SRAM pin slew/cap margins at the cost of a nested-macro hardening step.
- **Direct host mailbox CSRs (`MBOX0`/`MBOX1`):** Exposing one-way mailboxes through the unused per-core CSR address slots would provide a zero-SRAM host/core register channel (handy when a buffer is disconnected or for single-shot timestamp capture) without adding a new QSPI opcode or write-conflict arbiter.
