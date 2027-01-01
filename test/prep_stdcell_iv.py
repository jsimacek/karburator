#!/usr/bin/env python3
"""Generate an Icarus-Verilog-compatible copy of sg13cmos5l_stdcell.v.

Icarus Verilog leaves `delayed_*` notifier wires at X when `specify` blocks
are present in the PDK behavioral model. Strip `specify`..`endspecify` blocks
and map `delayed_<PIN>` directly to `<PIN>`.
"""
import pathlib
import re
import sys

src, dst = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2])
text = src.read_text()
text = re.sub(r"(?s)\bspecify\b.*?\bendspecify\b", "", text)
text = re.sub(r"\bdelayed_([A-Za-z0-9_]+)\b", r"\1", text)
dst.parent.mkdir(parents=True, exist_ok=True)
dst.write_text(text)
