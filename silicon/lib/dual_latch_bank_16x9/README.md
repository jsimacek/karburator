# `dual_latch_bank_16x9` Macro

Fully explicit structural dual 16×9 latch FIFO bank (`528/528` placed cells, `M1–M3` only, `Metal4` 100% free, no `rst_n` port).

## One-Time Setup (LibreLane Plugin Step)

`config.json` registers a custom step (`Karburator.PreRouteTcl`) via `meta.substituting_steps` to source `PRE_ROUTE_TCL` right after `OpenROAD.DetailedPlacement` and before `OpenROAD.GlobalRouting`.

Install the plugin once into the Python environment where `librelane` runs:

```bash
pip install -e macros/dual_latch_bank_16x9
```

## Hardening & Verification

```bash
# Harden macro (imports dual_latch_steps inside the LibreLane container automatically)
./macros/dual_latch_bank_16x9/harden.sh --tag dual_latch_bank_16x9_s4

# Verify all 24 horizontal Metal3 pass-through bands (48 tracks) are clear in DEF
python3 macros/dual_latch_bank_16x9/verify_m3_channels.py runs/dual_latch_bank_16x9_s4
```

Unit testbench (runs against structural RTL and hardened `.nl.v`): [test/dual_latch_bank_16x9_tb.v](../../test/dual_latch_bank_16x9_tb.v).

## TODO (before merging / CI)

- [ ] Install custom step (`pip install -e macros/dual_latch_bank_16x9`) and document in top-level `README.md` (and/or CI if macro re-hardening is ever moved to GitHub Actions).
- [ ] Copy signed-off macro views (`gds`, `lef`, `lib`, `nl`) from `runs/<tag>/final/` into a tracked directory (e.g., `macros/dual_latch_bank_16x9/final/`).
- [ ] Update `MACROS.dual_latch_bank_16x9` paths in [src/config.json](../../src/config.json) from `dir::../runs/...` to the tracked directory.
- [ ] Update `gl_test` / `test/Makefile` if gate-level simulation needs `dual_latch_bank_16x9.nl.v`.
