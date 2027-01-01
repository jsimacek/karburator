# `src/` — Legacy Tiny Tapeout CI Export Target

This directory exists for compatibility with the stock Tiny Tapeout GitHub
Actions workflow (`TinyTapeout/tt-gds-action`), which expects flat Verilog
sources and `config.json` under root `src/`.

**Do not treat the `.v` files here as the source of truth.**
The single source of truth is the Hardcaml design under `silicon/`.

To regenerate the exported RTL from Hardcaml:

```sh
make export-tt
```

Keep TT-specific PnR configuration (`config.json`, `pdn_cfg_macro.tcl`) and
legacy artifacts (`legacy/artifacts/`) isolated from `silicon/`.
