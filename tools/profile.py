#!/usr/bin/env python3
"""
Karburator Profile Loader & Bundler (YAML or JSON).

Resolves a symbolic YAML (or JSON) profile under examples/profiles/ together
with reusable .asm programs under examples/programs/, validates side_bits
against EXEC_CFG[1:0], and emits a QSPI-ready bundle of global CSRs, per-core
CSRs, and 16-bit IMEM words.

Uses PyYAML when installed, with a compact built-in YAML subset parser
fallback so it runs with zero external dependencies on any Python 3 system.
"""

from __future__ import annotations

import argparse
import json
import re
import sys
from pathlib import Path
from typing import Any, Dict, List, Tuple

from .asm import AsmError, assemble

SYS_CLK_HZ = 60_000_000

# Global CSR byte offsets (src/project.v)
GLOBAL_CSR = {
    "irq_mask": 0x04,
    "pad_sync_en_l": 0x06,
    "pad_sync_en_h": 0x07,
    "ts_cfg": 0x08,
    "pad_cfg_base": 0x10,
}

# Per-core CSR byte offsets (src/core.v)
CORE_CSR = {
    "exec_cfg": 0x00,
    "cond_cfg": 0x01,
    "pin_in_sel": 0x02,
    "mem_cfg": 0x03,
    "clk_div_l": 0x04,
    "clk_div_h": 0x05,
    "timeout": 0x06,
    "irq_wm": 0x08,
    "phy_cfg0": 0x14,
    "phy_cfg1": 0x15,
    "phy_cfg2": 0x16,
    "phy_cfg3": 0x17,
    "crc0": 0x18,
    "crc1": 0x19,
    "crc2": 0x1A,
    "crc3": 0x1B,
    "phy_cfg4": 0x1C,
}

PAD_INDEX = {
    "uio0": 0, "uio1": 1, "uio2": 2, "uio3": 3,
    "uio4": 4, "uio5": 5, "uio6": 6, "uio7": 7,
    "uo6": 8, "uo7": 9,
}
INPUT_PAD_INDEX = {
    "uio0": 0, "uio1": 1, "uio2": 2, "uio3": 3,
    "uio4": 4, "uio5": 5, "uio6": 6, "uio7": 7,
    "ui6": 8, "ui7": 9,
}
DRIVE_MODES = {"hiz": 0, "push_pull": 1, "open_drain": 2, "core_oe": 3}
SIG_OFFSETS = {"tx_d": 0, "side0": 1, "side1": 2}
TS_PRESCALERS = {1: 0, 6: 1, 60: 2, 600: 3}
TS_MATCH_TOL = 0.01  # 1% max relative error when mapping period_ns / freq_hz to hardware prescaler
PHY_MODES = {
    "nrz": 0, "bypass": 0, "can": 0,
    "manchester": 1, "10base_t": 1,
    "nrzi_space": 2, "usb": 2,
    "nrzi_mark": 3,
}
# 8 fixed hardware CRC presets -> (crc_sel[0..7], reflect, init1, xorout1)
#   0: CAN-15 (0x4599), 1: USB-16 (0x8005), 2: IEEE-32 (0x04C11DB7), 3: CCITT-16 (0x1021),
#   4: USB-5 (0x05),    5: CANFD-17 (0x1685B), 6: CANFD-21 (0x102899), 7: SMBus-8 (0x07)
CRC_PRESETS = {
    "crc15":        (0, 0, 0, 0),
    "crc15_can":    (0, 0, 0, 0),
    15:             (0, 0, 0, 0),
    "crc16":        (1, 1, 1, 1),
    "crc16_usb":    (1, 1, 1, 1),
    "crc16_arc":    (1, 1, 0, 0),
    "crc16_modbus": (1, 1, 1, 0),
    16:             (1, 1, 1, 1),
    "crc32":        (2, 1, 1, 1),
    "crc32_ieee":   (2, 1, 1, 1),
    "crc32_mpeg2":  (2, 0, 1, 0),
    32:             (2, 1, 1, 1),
    "crc16_ccitt":  (3, 1, 1, 1),
    "crc16_x25":    (3, 1, 1, 1),
    "crc16_xmodem": (3, 0, 0, 0),
    "crc16_kermit": (3, 1, 0, 0),
    "crc5":         (4, 1, 1, 1),
    "crc5_usb":     (4, 1, 1, 1),
    5:              (4, 1, 1, 1),
    "crc17":        (5, 0, 0, 0),
    "crc17_canfd":  (5, 0, 0, 0),
    17:             (5, 0, 0, 0),
    "crc21":        (6, 0, 0, 0),
    "crc21_canfd":  (6, 0, 0, 0),
    21:             (6, 0, 0, 0),
    "crc8":         (7, 0, 0, 0),
    "crc8_smbus":   (7, 0, 0, 0),
    8:              (7, 0, 0, 0),
}
STATUS_BITS = {
    "buf_flag": 0,
    "phy_busy": 1,
    "overrun": 2,
    "timeout": 3,
    "arb_lost": 4,
    "crc_err": 5,
    "abort": 6,
    "ctl": 7,
    "eof": 7,
}
BUFFER_MODES = {
    "tx_only": (0, 0),  # (BUF_SPLIT, BUF_DIR)
    "rx_only": (0, 1),
    "split": (1, 0),
}


# ---------------------------------------------------------------------------
# Minimal zero-dependency YAML subset parser (used if PyYAML is unavailable)
# Supports: comments, nested dicts, lists of dicts/scalars, inline {k: v},
# inline [a, b], strings, ints (dec/hex/bin), floats, and booleans.
# ---------------------------------------------------------------------------

def _strip_yaml_comment(line: str) -> str:
    in_s = False
    in_d = False
    for i, ch in enumerate(line):
        if ch == "'" and not in_d:
            in_s = not in_s
        elif ch == '"' and not in_s:
            in_d = not in_d
        elif ch == "#" and not in_s and not in_d:
            if i == 0 or line[i - 1].isspace():
                return line[:i].rstrip()
    return line.rstrip()


def _parse_yaml_scalar(text: str) -> Any:
    s = text.strip()
    if s == "" or s in ("null", "~"):
        return None
    if s.lower() == "true":
        return True
    if s.lower() == "false":
        return False
    if (s.startswith('"') and s.endswith('"')) or (s.startswith("'") and s.endswith("'")):
        return s[1:-1]
    if s.startswith("{") and s.endswith("}"):
        inner = s[1:-1].strip()
        if not inner:
            return {}
        out: Dict[str, Any] = {}
        for item in _split_flow(inner):
            k, v = item.split(":", 1)
            out[k.strip()] = _parse_yaml_scalar(v)
        return out
    if s.startswith("[") and s.endswith("]"):
        inner = s[1:-1].strip()
        if not inner:
            return []
        return [_parse_yaml_scalar(item) for item in _split_flow(inner)]
    if re.match(r"^-?(?:0x[0-9a-fA-F_]+|0b[01_]+|[0-9][0-9_]*)$", s):
        return int(s.replace("_", ""), 0)
    if re.match(r"^-?[0-9]+\.[0-9]+(?:[eE][+-]?[0-9]+)?$", s):
        return float(s)
    return s


def _split_flow(inner: str) -> List[str]:
    parts: List[str] = []
    cur: List[str] = []
    depth = 0
    for ch in inner:
        if ch in "{[":
            depth += 1
        elif ch in "}]":
            depth -= 1
        if ch == "," and depth == 0:
            parts.append("".join(cur))
            cur = []
        else:
            cur.append(ch)
    if cur:
        parts.append("".join(cur))
    return parts


def _parse_simple_yaml(source: str) -> Any:
    tokens: List[Tuple[int, str]] = []
    for raw in source.splitlines():
        cleaned = _strip_yaml_comment(raw)
        if not cleaned.strip():
            continue
        indent = len(cleaned) - len(cleaned.lstrip(" "))
        tokens.append((indent, cleaned.strip()))

    def parse_block(idx: int, min_indent: int) -> Tuple[Any, int]:
        if idx >= len(tokens):
            return None, idx
        if tokens[idx][1].startswith("- "):
            items: List[Any] = []
            list_indent = tokens[idx][0]
            while idx < len(tokens) and tokens[idx][0] == list_indent and tokens[idx][1].startswith("- "):
                rest = tokens[idx][1][2:].strip()
                idx += 1
                if not rest:
                    val, idx = parse_block(idx, list_indent + 1)
                    items.append(val)
                elif ":" in rest and not rest.startswith("{"):
                    # List item starts a mapping on the same line (`- id: 0`)
                    k, v = rest.split(":", 1)
                    d: Dict[str, Any] = {}
                    v = v.strip()
                    if v == "":
                        val, idx = parse_block(idx, list_indent + 2)
                        d[k.strip()] = val
                    else:
                        d[k.strip()] = _parse_yaml_scalar(v)
                    while idx < len(tokens) and tokens[idx][0] > list_indent:
                        sub_k, sub_v = tokens[idx][1].split(":", 1)
                        sub_indent = tokens[idx][0]
                        sub_v = sub_v.strip()
                        idx += 1
                        if sub_v == "":
                            val, idx = parse_block(idx, sub_indent + 1)
                            d[sub_k.strip()] = val
                        else:
                            d[sub_k.strip()] = _parse_yaml_scalar(sub_v)
                    items.append(d)
                else:
                    items.append(_parse_yaml_scalar(rest))
            return items, idx

        mapping: Dict[str, Any] = {}
        map_indent = tokens[idx][0]
        while idx < len(tokens) and tokens[idx][0] == map_indent and not tokens[idx][1].startswith("- "):
            k, v = tokens[idx][1].split(":", 1)
            k = k.strip()
            v = v.strip()
            idx += 1
            if v == "":
                val, idx = parse_block(idx, map_indent + 1)
                mapping[k] = val
            else:
                mapping[k] = _parse_yaml_scalar(v)
        return mapping, idx

    result, _ = parse_block(0, 0)
    return result


def _load_structured_file(path: Path) -> Dict[str, Any]:
    text = path.read_text(encoding="utf-8")
    if path.suffix.lower() == ".json":
        return json.loads(text)
    try:
        import yaml  # type: ignore
        return yaml.safe_load(text)
    except ModuleNotFoundError:
        return _parse_simple_yaml(text)


# ---------------------------------------------------------------------------
# Symbolic CSR encoders
# ---------------------------------------------------------------------------

def _to_int(val: Any) -> int:
    if isinstance(val, bool):
        return int(val)
    if isinstance(val, int):
        return val
    return int(str(val), 0)


def encode_pad_cfg(spec: Dict[str, Any]) -> int:
    """Encode PAD_CFG byte: [7]=INV, [6:5]=DRIVE_MODE, [4:0]=PIN_SEL."""
    core = int(spec["core"])
    sig = SIG_OFFSETS[spec["sig"]]
    drive = DRIVE_MODES[spec.get("drive", "push_pull")]
    inv = 1 if spec.get("inv", False) else 0
    if not (0 <= core <= 7):
        raise ValueError(f"core {core} out of range 0..7")
    pin_sel = 1 + 3 * core + sig
    return (inv << 7) | (drive << 5) | pin_sel


def _match_ts_prescaler(computed: float, label: str, raw_val: Any) -> int:
    for p, code in TS_PRESCALERS.items():
        if abs(computed - p) / p <= TS_MATCH_TOL:
            return code
    valid = sorted(TS_PRESCALERS)
    raise ValueError(
        f"timestamp.{label}={raw_val!r} implies prescaler {computed:.4g}, "
        f"which does not match hardware prescalers {valid} within {TS_MATCH_TOL * 100:.1f}%"
    )


def encode_ts_cfg(spec: Dict[str, Any]) -> int:
    en = 1 if spec.get("enabled", True) else 0
    chosen = [k for k in ("prescaler", "period_ns", "freq_hz") if k in spec]
    if len(chosen) > 1:
        raise ValueError(
            f"timestamp accepts only one of 'prescaler', 'period_ns', or 'freq_hz' (got {chosen})"
        )
    if not chosen:
        return en  # default prescaler = 1 (code 0)

    key = chosen[0]
    raw_val = spec[key]
    if key == "prescaler":
        val = _to_int(raw_val)
        if val not in TS_PRESCALERS:
            raise ValueError(
                f"timestamp.prescaler must be one of {sorted(TS_PRESCALERS)} (got {raw_val!r})"
            )
        code = TS_PRESCALERS[val]
    elif key == "period_ns":
        ns = float(raw_val)
        if ns <= 0:
            raise ValueError(f"timestamp.period_ns must be > 0 (got {raw_val!r})")
        code = _match_ts_prescaler(ns * SYS_CLK_HZ / 1e9, "period_ns", raw_val)
    else:  # freq_hz
        hz = float(raw_val)
        if hz <= 0:
            raise ValueError(f"timestamp.freq_hz must be > 0 (got {raw_val!r})")
        code = _match_ts_prescaler(SYS_CLK_HZ / hz, "freq_hz", raw_val)
    return (code << 1) | en


def encode_irq_mask(val: Any, name_to_id: Dict[str, int]) -> int:
    if isinstance(val, int):
        return val & 0xFF
    if isinstance(val, str):
        s = val.strip().lower()
        if s == "all":
            return 0xFF
        if s == "none":
            return 0x00
        return int(val, 0) & 0xFF
    if isinstance(val, list):
        mask = 0
        for item in val:
            if isinstance(item, int):
                cid = item
            elif str(item) in name_to_id:
                cid = name_to_id[str(item)]
            else:
                raise ValueError(f"Unknown core '{item}' in irq_mask")
            if not (0 <= cid <= 7):
                raise ValueError(f"Core id {cid} out of range 0..7 in irq_mask")
            mask |= 1 << cid
        return mask
    raise ValueError(f"Invalid irq_mask value: {val!r}")


def encode_exec_cfg(spec: Dict[str, Any], default_side_bits: int) -> int:
    side_bits = int(spec.get("side_bits", default_side_bits))
    if side_bits not in (0, 1, 2):
        raise ValueError(f"exec.side_bits must be 0, 1, or 2 (got {side_bits})")
    in_dir = {"left": 0, "right": 1}[spec.get("in_shift", "left")]
    out_dir = {"left": 0, "right": 1}[spec.get("out_shift", "left")]
    autopush = 1 if spec.get("autopush", False) else 0
    autopull = 1 if spec.get("autopull", False) else 0
    jmp_pin = {"rx": 0, "aux": 1}[spec.get("jmp_pin", "rx")]
    hs_phy = 1 if spec.get("hs_phy", False) else 0
    return (
        (hs_phy << 7)
        | (jmp_pin << 6)
        | (autopull << 5)
        | (autopush << 4)
        | (out_dir << 3)
        | (in_dir << 2)
        | side_bits
    )


def encode_cond_cfg(spec: Dict[str, Any]) -> int:
    st_raw = spec.get("status_sel", "buf_flag")
    st_sel = STATUS_BITS[st_raw] if isinstance(st_raw, str) else int(st_raw)
    wait_edge = 1 if spec.get("wait_edge", False) else 0
    thresh = int(spec.get("shift_thresh", 0)) & 0xF
    return (thresh << 4) | (wait_edge << 3) | (st_sel & 0x7)


def encode_pin_in_sel(spec: Dict[str, Any]) -> int:
    def idx(name: Any) -> int:
        if isinstance(name, int):
            return name
        if name not in INPUT_PAD_INDEX:
            raise ValueError(f"Unknown input pad '{name}' (expected {sorted(INPUT_PAD_INDEX)})")
        return INPUT_PAD_INDEX[name]

    rx_sel = idx(spec.get("rx", "uio0"))
    aux_sel = idx(spec.get("aux", "uio0"))
    return ((aux_sel & 0xF) << 4) | (rx_sel & 0xF)


def encode_mem_cfg(buf_mode: str, borrow: bool, imem_chain: bool) -> int:
    if buf_mode not in BUFFER_MODES:
        raise ValueError(f"Unknown buffer mode '{buf_mode}' (expected {sorted(BUFFER_MODES)})")
    split, direction = BUFFER_MODES[buf_mode]
    return (int(imem_chain) << 3) | (int(borrow) << 2) | (direction << 1) | split


def encode_phy_csrs(spec: Dict[str, Any]) -> Dict[int, int]:
    mode_raw = spec.get("mode", "nrz")
    mode = PHY_MODES[mode_raw] if isinstance(mode_raw, str) else int(mode_raw)
    crc = spec.get("crc", False)
    crc_en = 0
    crc_sel = 0
    crc_reflect = 0
    crc_init1 = 0
    crc_xorout1 = 0

    if crc is False or crc == "none":
        crc_en = 0
    elif crc in CRC_PRESETS:
        crc_en = 1
        crc_sel, crc_reflect, crc_init1, crc_xorout1 = CRC_PRESETS[crc]
    else:
        raise ValueError(
            f"phy.crc must be false or a preset ({sorted(k for k in CRC_PRESETS if isinstance(k, str))}) "
            f"(got {crc!r})"
        )
    if "crc_reflect" in spec:
        crc_reflect = 1 if spec["crc_reflect"] else 0
    if "crc_init1" in spec:
        crc_init1 = 1 if spec["crc_init1"] else 0
    if "crc_xorout1" in spec:
        crc_xorout1 = 1 if spec["crc_xorout1"] else 0

    stuff_raw = spec.get("stuff", "off")
    stuff_map = {"off": 0, "none": 0, "ones": 1, "same": 2}
    if stuff_raw not in stuff_map:
        raise ValueError(f"phy.stuff must be one of {sorted(stuff_map)} (got {stuff_raw!r})")
    stuff_cfg = stuff_map[stuff_raw]

    lsb_first = 1 if spec.get("lsb_first", False) else 0
    cfg0 = (
        (stuff_cfg << 6)
        | (lsb_first << 5)
        | ((crc_sel & 0x3) << 3)
        | (crc_en << 2)
        | (mode & 0x3)
    )

    cfg1 = int(spec.get("bit_div", 1)) & 0xFF
    cfg2 = int(spec.get("idle_timeout", 12)) & 0xFF

    inv_tx = 1 if spec.get("inv_tx", False) else 0
    inv_rx = 1 if spec.get("inv_rx", False) else 0
    diff_tx = 1 if spec.get("diff_tx", False) else 0
    j_pol = 1 if spec.get("j_pol", False) else 0
    arb_loss = 1 if spec.get("arb_loss", False) else 0
    se0_eof = 1 if spec.get("se0_eof", False) else 0
    dpll_en = 1 if spec.get("dpll", False) else 0
    cfg3 = (
        (crc_reflect << 7)
        | (dpll_en << 6)
        | (se0_eof << 5)
        | (arb_loss << 4)
        | (j_pol << 3)
        | (diff_tx << 2)
        | (inv_rx << 1)
        | inv_tx
    )
    cfg4 = (((crc_sel >> 2) & 0x1) << 2) | (crc_xorout1 << 1) | crc_init1

    return {
        CORE_CSR["phy_cfg0"]: cfg0,
        CORE_CSR["phy_cfg1"]: cfg1,
        CORE_CSR["phy_cfg2"]: cfg2,
        CORE_CSR["phy_cfg3"]: cfg3,
        CORE_CSR["phy_cfg4"]: cfg4,
    }


def load_profile(profile_path: Path) -> Dict[str, Any]:
    raw = _load_structured_file(profile_path)
    base_dir = profile_path.parent

    name_to_id = {
        str(entry["name"]): int(entry["id"])
        for entry in raw.get("cores", [])
        if "name" in entry and "id" in entry
    }

    global_csrs: Dict[int, int] = {}
    if "irq_mask" in raw:
        global_csrs[GLOBAL_CSR["irq_mask"]] = encode_irq_mask(raw["irq_mask"], name_to_id)
    if "timestamp" in raw:
        global_csrs[GLOBAL_CSR["ts_cfg"]] = encode_ts_cfg(raw["timestamp"])
    elif "ts_cfg" in raw:
        global_csrs[GLOBAL_CSR["ts_cfg"]] = _to_int(raw["ts_cfg"]) & 0xFF
    else:
        global_csrs[GLOBAL_CSR["ts_cfg"]] = 0x00  # disabled when unused

    for pad_name, spec in raw.get("pads", {}).items():
        if pad_name not in PAD_INDEX:
            raise ValueError(f"Unknown pad '{pad_name}' (expected {sorted(PAD_INDEX)})")
        addr = GLOBAL_CSR["pad_cfg_base"] + PAD_INDEX[pad_name]
        global_csrs[addr] = (
            encode_pad_cfg(spec) if isinstance(spec, dict) else (_to_int(spec) & 0xFF)
        )

    cores: List[Dict[str, Any]] = []
    start_mask = 0
    for entry in raw.get("cores", []):
        core_id = int(entry["id"])
        if not (0 <= core_id <= 7):
            raise ValueError(f"Core id {core_id} out of range 0..7")

        prog_path = (base_dir / entry["program"]).resolve()
        asm_res = assemble(prog_path.read_text(encoding="utf-8"), vars=entry.get("vars"))
        csr_map: Dict[int, int] = {}

        # Merge .asm pragma defaults with explicit profile overrides (profile wins)
        merged: Dict[str, Any] = dict(asm_res.config)
        for k, v in entry.items():
            if k in ("exec", "cond", "phy") and isinstance(v, dict) and isinstance(merged.get(k), dict):
                merged[k] = {**merged[k], **v}
            elif k in ("exec", "cond", "phy", "buffer", "borrow", "imem_chain", "tick_hz", "clk_div", "timeout", "irq_wm"):
                merged[k] = v

        # Symbolic fields
        if "exec" in merged:
            csr_map[CORE_CSR["exec_cfg"]] = encode_exec_cfg(merged["exec"], asm_res.side_bits)
        else:
            csr_map[CORE_CSR["exec_cfg"]] = asm_res.side_bits

        if "cond" in merged:
            csr_map[CORE_CSR["cond_cfg"]] = encode_cond_cfg(merged["cond"])

        if "pins" in entry:
            csr_map[CORE_CSR["pin_in_sel"]] = encode_pin_in_sel(entry["pins"])

        if "buffer" in merged:
            csr_map[CORE_CSR["mem_cfg"]] = encode_mem_cfg(
                merged["buffer"],
                borrow=bool(merged.get("borrow", False)),
                imem_chain=bool(merged.get("imem_chain", False)),
            )

        if "tick_hz" in entry:
            div_val = max(0, round(SYS_CLK_HZ / float(entry["tick_hz"])) - 1)
            csr_map[CORE_CSR["clk_div_l"]] = div_val & 0xFF
            csr_map[CORE_CSR["clk_div_h"]] = (div_val >> 8) & 0xFF
        elif "clk_div" in entry:
            div_val = _to_int(entry["clk_div"])
            csr_map[CORE_CSR["clk_div_l"]] = div_val & 0xFF
            csr_map[CORE_CSR["clk_div_h"]] = (div_val >> 8) & 0xFF
        elif "tick_hz" in merged:
            div_val = max(0, round(SYS_CLK_HZ / float(merged["tick_hz"])) - 1)
            csr_map[CORE_CSR["clk_div_l"]] = div_val & 0xFF
            csr_map[CORE_CSR["clk_div_h"]] = (div_val >> 8) & 0xFF
        elif "clk_div" in merged:
            div_val = _to_int(merged["clk_div"])
            csr_map[CORE_CSR["clk_div_l"]] = div_val & 0xFF
            csr_map[CORE_CSR["clk_div_h"]] = (div_val >> 8) & 0xFF

        csr_map[CORE_CSR["timeout"]] = _to_int(merged.get("timeout", 0)) & 0xFF
        csr_map[CORE_CSR["irq_wm"]] = _to_int(merged.get("irq_wm", 1)) & 0xFF

        if "phy" in merged:
            csr_map.update(encode_phy_csrs(merged["phy"]))

        # Optional raw CSR byte overrides (escape hatch)
        for key, val in entry.get("csr", {}).items():
            if key == "clk_div":
                div_val = _to_int(val)
                csr_map[CORE_CSR["clk_div_l"]] = div_val & 0xFF
                csr_map[CORE_CSR["clk_div_h"]] = (div_val >> 8) & 0xFF
            else:
                if key not in CORE_CSR:
                    raise ValueError(f"Core {core_id}: unknown CSR '{key}'")
                csr_map[CORE_CSR[key]] = _to_int(val) & 0xFF

        # Ensure EXEC_CFG[1:0] matches .side_bits in the .asm file
        exec_cfg = csr_map.get(CORE_CSR["exec_cfg"], 0)
        if (exec_cfg & 0x3) != asm_res.side_bits:
            raise ValueError(
                f"Core {core_id} ({prog_path.name}): EXEC_CFG[1:0]={exec_cfg & 0x3} "
                f"does not match .side_bits {asm_res.side_bits}"
            )

        if len(asm_res.words) > 64 and not (csr_map.get(CORE_CSR["mem_cfg"], 0) & 0x08):
            raise ValueError(
                f"Core {core_id} ({prog_path.name}): {len(asm_res.words)} words > 64 "
                f"without imem_chain enabled"
            )

        start_mask |= 1 << core_id
        cores.append({
            "id": core_id,
            "name": entry.get("name", prog_path.stem),
            "program": str(entry["program"]),
            "side_bits": asm_res.side_bits,
            "csr": {f"0x{k:02X}": v for k, v in sorted(csr_map.items())},
            "words": asm_res.words,
        })

    return {
        "name": raw.get("name", profile_path.stem),
        "description": raw.get("description", ""),
        "start_mask": start_mask,
        "global_csr": {f"0x{k:02X}": v for k, v in sorted(global_csrs.items())},
        "cores": cores,
    }


def main(argv: List[str] | None = None) -> int:
    parser = argparse.ArgumentParser(description="Bundle a Karburator YAML/JSON profile + .asm programs")
    parser.add_argument("profile", help="Path to profile (.yaml or .json)")
    parser.add_argument("-o", "--output", help="Write bundled JSON to file (default: stdout)")
    parser.add_argument("--summary", action="store_true", help="Print a concise human-readable summary")
    args = parser.parse_args(argv)

    try:
        bundle = load_profile(Path(args.profile))
    except (AsmError, ValueError, KeyError, OSError) as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    if args.summary:
        print(f"Profile: {bundle['name']} (start_mask=0x{bundle['start_mask']:02X})")
        if bundle["description"]:
            print(f"  {bundle['description']}")
        g = ", ".join(f"{k}=0x{v:02X}" for k, v in bundle["global_csr"].items())
        print(f"  Global CSRs ({len(bundle['global_csr'])}): {g}")
        for c in bundle["cores"]:
            cs = ", ".join(f"{k}=0x{v:02X}" for k, v in c["csr"].items())
            print(f"  Core {c['id']} [{c['name']}]: {len(c['words'])}w, side={c['side_bits']}, {cs}")
        return 0

    text = json.dumps(bundle, indent=2) + "\n"
    if args.output:
        Path(args.output).write_text(text, encoding="utf-8")
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
