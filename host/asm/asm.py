#!/usr/bin/env python3
"""
Karburator 16-bit PIO Assembler & Disassembler.

Matches the exact instruction encoding implemented in src/core.v:
  - Standard format: [15:13] OP (3b) | [12:8] SIDE/DELAY (5b) | [7:0] OPERANDS (8b)
  - JMP format:      [15:13] 000     | [12:11] SIDE/DLY (2b) | [10:8] COND (3b) | [7:0] ADDR (8b)

Directives:
  .side_bits N     (0, 1, or 2; default 0)
  .define NAME VAL (integer constant)
  .org ADDR        (set current word address, 0..255)
  label:           (define jump target at current address)

Side-set and delay modifiers (append to any instruction):
  side V           (binary/hex/dec value matching .side_bits width)
  [D]              (delay cycles in clk_div ticks)

Example usage:
  python3 tools/asm.py examples/uart_tx.asm -f lst
  python3 tools/asm.py examples/eth10b_tx.asm -f hex -o /tmp/eth10b_tx.hex
  python3 tools/asm.py --disasm 0xE0A0 --side-bits 0
"""

from __future__ import annotations

import argparse
import re
import shlex
import sys
from dataclasses import dataclass, field
from pathlib import Path
from string import Template
from typing import Any, Dict, List, Optional, Tuple

# Canonical 3-bit register maps per instruction class (from src/core.v)
IN_SRC = {
    "PINS": 0, "RX": 0,
    "X": 1,
    "Y": 2,
    "NULL": 3,
    "AUX": 4,
    "STATUS": 5,
    "ISR": 6,
    "OSR": 7,
}
OUT_DST = {
    "PINS": 0, "TX": 0,
    "X": 1,
    "Y": 2,
    "NULL": 3,
    "EXEC": 4,
    "OE": 5,
    "ISR": 6,
    "PC": 7,
}
MOV_SRC = {
    "PINS": 0, "RX": 0,
    "X": 1,
    "Y": 2,
    "NULL": 3,
    "TS": 4,
    "STATUS": 5,
    "ISR": 6,
    "OSR": 7,
}
MOV_DST = {
    "PINS": 0, "TX": 0,
    "X": 1,
    "Y": 2,
    "NULL": 3,
    "EXEC": 4,
    "OE": 5,
    "ISR": 6,
    "OSR": 7,
}
SET_DST = {
    "PINS": 0, "TX": 0,
    "X": 1,
    "Y": 2,
    "OE": 3,
    "IRQ": 4,
    "TIMEOUT": 5,
    "ISR": 6,
    "OSR": 7,
}
JMP_COND = {
    "ALWAYS": 0,
    "!X": 1,
    "X--": 2,
    "!Y": 3,
    "Y--": 4,
    "X!=Y": 5,
    "PIN": 6,
    "STATUS": 7,
}
WAIT_SRC = {
    "RX": 0, "PIN": 0, "GPIO": 0,
    "AUX": 1,
    "STATUS": 2,
    "TIMEOUT": 3,
}
MOV_OP = {
    "": 0,
    "~": 1, "!": 1, "INV": 1,
    "::": 2, "BITREV": 2, "REV": 2,
    "BSWAP": 3, "SWAP": 3,
}
PHY_SUB = {
    "PHY_TX": 0,
    "PHY_RX": 1,
    "PHY_CRC": 2,
    "PHY_SPECIAL": 3,
    "SYS": 4,
    "WAIT_PHY": 5,
    "NOP": 6,
    "HALT": 7,
}
PHY_CRC_ARG = {
    "BIT0": 0x00,
    "INIT": 0x01,
    "BIT1": 0x02,
    "RX": 0x04,
    "OSR": 0x08,
    "BYTE": 0x0C,
    "CHECK": 0x10,
    "RD_LO": 0x11,
    "RD_HI": 0x12,
}
PHY_SPECIAL_ARG = {
    "NLP": 0,
    "SE0": 1,
    "IDLE": 2,
    "USB_K": 3,
    "USB_J": 4,
    "CAN_ACK": 5,
    "UART_BREAK": 6,
    "ONEWIRE_RST": 7,
    "USB_EOP": 8,
}
REV_PHY_CRC_ARG = {v: k for k, v in PHY_CRC_ARG.items()}
REV_PHY_SPECIAL_ARG = {v: k for k, v in PHY_SPECIAL_ARG.items()}

# Reverse maps for disassembly
REV_IN_SRC = {0: "PINS", 1: "X", 2: "Y", 3: "NULL", 4: "AUX", 5: "STATUS", 6: "ISR", 7: "OSR"}
REV_OUT_DST = {0: "PINS", 1: "X", 2: "Y", 3: "NULL", 4: "EXEC", 5: "OE", 6: "ISR", 7: "PC"}
REV_MOV_SRC = {0: "PINS", 1: "X", 2: "Y", 3: "NULL", 4: "TS", 5: "STATUS", 6: "ISR", 7: "OSR"}
REV_MOV_DST = {0: "PINS", 1: "X", 2: "Y", 3: "NULL", 4: "EXEC", 5: "OE", 6: "ISR", 7: "OSR"}
REV_SET_DST = {0: "PINS", 1: "X", 2: "Y", 3: "OE", 4: "IRQ", 5: "TIMEOUT", 6: "ISR", 7: "OSR"}
REV_JMP_COND = {0: "", 1: "!X", 2: "X--", 3: "!Y", 4: "Y--", 5: "X!=Y", 6: "PIN", 7: "STATUS"}
REV_WAIT_SRC = {0: "RX", 1: "AUX", 2: "STATUS", 3: "TIMEOUT"}
REV_MOV_OP = {0: "", 1: "~", 2: "::", 3: "BSWAP "}
REV_PHY_SUB = {
    0: "PHY_TX",
    1: "PHY_RX",
    2: "PHY_CRC",
    3: "PHY_SPECIAL",
    4: "SYS",
    5: "WAIT_PHY",
    6: "NOP",
    7: "HALT",
}


class AsmError(Exception):
    pass


@dataclass
class AsmLine:
    lineno: int
    addr: int
    raw: str
    word: int


@dataclass
class AsmResult:
    words: List[int]
    lines: List[AsmLine]
    labels: Dict[str, int]
    defines: Dict[str, int]
    side_bits: int
    params: Dict[str, Any] = field(default_factory=dict)
    config: Dict[str, Any] = field(default_factory=dict)


def _parse_pragma_scalar(text: str) -> Any:
    s = text.strip()
    lo = s.lower()
    if lo == "true":
        return True
    if lo == "false":
        return False
    try:
        return int(s.replace("_", ""), 0)
    except ValueError:
        pass
    try:
        return float(s)
    except ValueError:
        return s


def _parse_kv_args(args: List[str], lineno: int, directive: str) -> Dict[str, Any]:
    out: Dict[str, Any] = {}
    for tok in args:
        if "=" not in tok:
            raise AsmError(f"Line {lineno}: {directive} expects key=value pairs (got '{tok}')")
        k, v = tok.split("=", 1)
        out[k.strip()] = _parse_pragma_scalar(v)
    return out


def _subst_params(text: str, params: Dict[str, Any], lineno: int) -> str:
    if "$" not in text:
        return text
    mapping = {
        k: ("true" if v else "false") if isinstance(v, bool) else str(v)
        for k, v in params.items()
    }
    try:
        return Template(text).substitute(mapping)
    except KeyError as e:
        raise AsmError(f"Line {lineno}: unknown parameter '${e.args[0]}'")
    except ValueError as e:
        raise AsmError(f"Line {lineno}: invalid parameter syntax ({e})")


def _strip_comment(line: str) -> str:
    for marker in (";", "//", "#"):
        idx = line.find(marker)
        if idx != -1:
            line = line[:idx]
    return line.strip()


def _parse_int(token: str, symbols: Dict[str, int], lineno: int) -> int:
    t = token.strip()
    if t in symbols:
        return symbols[t]
    t_up = t.upper()
    if t_up in symbols:
        return symbols[t_up]
    try:
        return int(t, 0)
    except ValueError:
        raise AsmError(f"Line {lineno}: unknown symbol or invalid integer '{token}'")


def _encode_side_delay(
    op: int,
    side_bits: int,
    side_val: int,
    delay_val: int,
    lineno: int,
    jmp_cond: int = 0,
) -> int:
    if side_bits not in (0, 1, 2):
        raise AsmError(f"Line {lineno}: .side_bits must be 0, 1, or 2 (got {side_bits})")

    max_side = (1 << side_bits) - 1
    if not (0 <= side_val <= max_side):
        raise AsmError(
            f"Line {lineno}: side value {side_val} out of range 0..{max_side} for side_bits={side_bits}"
        )

    if op == 0:  # JMP uses [12:11] for side/delay and [10:8] for cond
        delay_bits = 2 - side_bits
        max_delay = (1 << delay_bits) - 1
        if not (0 <= delay_val <= max_delay):
            raise AsmError(
                f"Line {lineno}: JMP delay [{delay_val}] out of range 0..{max_delay} for side_bits={side_bits}"
            )
        if side_bits == 0:
            top2 = delay_val & 0x3
        elif side_bits == 1:
            top2 = ((side_val & 0x1) << 1) | (delay_val & 0x1)
        else:
            top2 = side_val & 0x3
        return (top2 << 3) | (jmp_cond & 0x7)

    # Non-JMP uses all 5 bits [12:8]
    delay_bits = 5 - side_bits
    max_delay = (1 << delay_bits) - 1
    if not (0 <= delay_val <= max_delay):
        raise AsmError(
            f"Line {lineno}: delay [{delay_val}] out of range 0..{max_delay} for side_bits={side_bits}"
        )
    if side_bits == 0:
        return delay_val & 0x1F
    if side_bits == 1:
        return ((side_val & 0x1) << 4) | (delay_val & 0xF)
    return ((side_val & 0x3) << 3) | (delay_val & 0x7)


def _extract_side_delay(body: str, symbols: Dict[str, int], lineno: int) -> Tuple[str, int, int]:
    """Strip trailing `side <val>` and `[<delay>]` modifiers in either order."""
    side_val = 0
    delay_val = 0
    rest = body.strip()

    # Loop allows both `side 1 [3]` and `[3] side 1`
    while True:
        m_dly = re.search(r"\[([^\]]+)\]\s*$", rest)
        if m_dly:
            delay_val = _parse_int(m_dly.group(1), symbols, lineno)
            rest = rest[: m_dly.start()].strip()
            continue
        m_side = re.search(r"\bside\s+([^\s,]+)\s*$", rest, re.IGNORECASE)
        if m_side:
            side_val = _parse_int(m_side.group(1), symbols, lineno)
            rest = rest[: m_side.start()].strip()
            continue
        break

    return rest, side_val, delay_val


def _tokenize_args(s: str) -> List[str]:
    if not s.strip():
        return []
    return [tok for tok in re.split(r"[\s,]+", s.strip()) if tok]


def assemble(
    source: str,
    default_side_bits: int = 0,
    vars: Optional[Dict[str, Any]] = None,
) -> AsmResult:
    raw_lines = source.splitlines()
    labels: Dict[str, int] = {}
    defines: Dict[str, int] = {}
    params: Dict[str, Any] = dict(vars) if vars else {}
    config: Dict[str, Any] = {}
    side_bits = default_side_bits

    # Pass 1: collect labels, defines, .param, core setup pragmas, and instruction addresses
    parsed: List[Tuple[int, int, str, str]] = []  # (lineno, addr, raw, instr_text)
    pc = 0

    for lineno, orig in enumerate(raw_lines, start=1):
        text = _strip_comment(orig)
        if not text:
            continue

        # Handle one or more leading labels (`loop: ...`)
        while True:
            m_lbl = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*:\s*(.*)$", text)
            if not m_lbl:
                break
            lbl, text = m_lbl.group(1), m_lbl.group(2).strip()
            if lbl in labels:
                raise AsmError(f"Line {lineno}: duplicate label '{lbl}'")
            labels[lbl] = pc
            if not text:
                break

        if not text:
            continue

        if text.startswith("."):
            # Handle .param before $var substitution so its own name isn't expanded
            head_parts = text.split(None, 1)
            raw_head = head_parts[0].lower()
            if raw_head == ".param":
                if len(head_parts) < 2:
                    raise AsmError(f"Line {lineno}: .param expects NAME or NAME = DEFAULT")
                rest = head_parts[1].strip()
                if "=" in rest:
                    pname, pdef = rest.split("=", 1)
                    pname = pname.strip()
                    if not pname.isidentifier():
                        raise AsmError(f"Line {lineno}: invalid parameter name '{pname}'")
                    if pname not in params:
                        params[pname] = _parse_pragma_scalar(pdef)
                else:
                    pname = rest
                    if not pname.isidentifier():
                        raise AsmError(f"Line {lineno}: invalid parameter name '{pname}'")
                    if pname not in params:
                        raise AsmError(f"Line {lineno}: missing required parameter '{pname}'")
                pval = params[pname]
                if isinstance(pval, bool):
                    defines[pname] = int(pval)
                elif isinstance(pval, int):
                    defines[pname] = pval
                continue

            text = _subst_params(text, params, lineno)
            directive = text.split(None, 1)[0].lower()
            if directive in (".exec", ".cond", ".phy", ".buffer"):
                try:
                    parts = shlex.split(text)
                except ValueError as e:
                    raise AsmError(f"Line {lineno}: invalid pragma quoting ({e})")
            else:
                parts = _tokenize_args(text)

            if directive in (".side_bits", ".side_set"):
                if len(parts) != 2:
                    raise AsmError(f"Line {lineno}: {directive} requires 1 integer argument")
                val = _parse_int(parts[1], defines, lineno)
                if val not in (0, 1, 2):
                    raise AsmError(f"Line {lineno}: {directive} must be 0, 1, or 2")
                side_bits = val
            elif directive == ".define":
                if len(parts) != 3:
                    raise AsmError(f"Line {lineno}: .define requires NAME VALUE")
                defines[parts[1]] = _parse_int(parts[2], defines, lineno)
            elif directive == ".org":
                if len(parts) != 2:
                    raise AsmError(f"Line {lineno}: .org requires 1 address argument")
                target = _parse_int(parts[1], {**defines, **labels}, lineno)
                if not (0 <= target <= 255):
                    raise AsmError(f"Line {lineno}: .org address {target} out of range 0..255")
                pc = target
            elif directive == ".clk_div":
                if len(parts) != 2:
                    raise AsmError(f"Line {lineno}: .clk_div requires 1 integer argument")
                config["clk_div"] = _parse_int(parts[1], defines, lineno)
            elif directive == ".tick_hz":
                if len(parts) != 2:
                    raise AsmError(f"Line {lineno}: .tick_hz requires 1 numeric argument")
                val = _parse_pragma_scalar(parts[1])
                if not isinstance(val, (int, float)) or isinstance(val, bool) or val <= 0:
                    raise AsmError(f"Line {lineno}: .tick_hz must be a positive number (got '{parts[1]}')")
                config["tick_hz"] = float(val)
            elif directive == ".timeout":
                if len(parts) != 2:
                    raise AsmError(f"Line {lineno}: .timeout requires 1 integer argument")
                config["timeout"] = _parse_int(parts[1], defines, lineno)
            elif directive == ".irq_wm":
                if len(parts) != 2:
                    raise AsmError(f"Line {lineno}: .irq_wm requires 1 integer argument")
                config["irq_wm"] = _parse_int(parts[1], defines, lineno)
            elif directive == ".buffer":
                if len(parts) < 2:
                    raise AsmError(f"Line {lineno}: .buffer requires MODE [borrow=...] [imem_chain=...]")
                config["buffer"] = parts[1].lower()
                kv = _parse_kv_args(parts[2:], lineno, ".buffer")
                for k in ("borrow", "imem_chain"):
                    if k in kv:
                        config[k] = bool(kv[k])
                unknown = set(kv) - {"borrow", "imem_chain"}
                if unknown:
                    raise AsmError(f"Line {lineno}: unknown .buffer option(s): {sorted(unknown)}")
            elif directive in (".exec", ".cond", ".phy"):
                key = directive[1:]
                existing = config.get(key, {})
                existing.update(_parse_kv_args(parts[1:], lineno, directive))
                config[key] = existing
            else:
                raise AsmError(f"Line {lineno}: unknown directive '{parts[0]}'")
            continue

        text = _subst_params(text, params, lineno)
        if pc > 255:
            raise AsmError(f"Line {lineno}: program exceeds 256-word 8-bit PC space")
        parsed.append((lineno, pc, orig.rstrip(), text))
        pc += 1

    symbols = {**defines, **labels}

    # Pass 2: encode instructions
    mem: Dict[int, int] = {}
    asm_lines: List[AsmLine] = []

    for lineno, addr, raw, text in parsed:
        body, side_val, delay_val = _extract_side_delay(text, symbols, lineno)
        parts = _tokenize_args(body)
        if not parts:
            raise AsmError(f"Line {lineno}: empty instruction")
        mnem = parts[0].upper()
        args = parts[1:]

        op = 0
        oper = 0
        jmp_cond = 0

        if mnem == "JMP":
            op = 0
            if len(args) == 1:
                cond_str = "ALWAYS"
                target_tok = args[0]
            elif len(args) == 2:
                cond_str = args[0].upper()
                target_tok = args[1]
            else:
                raise AsmError(f"Line {lineno}: JMP expects [COND] TARGET")
            if cond_str not in JMP_COND:
                raise AsmError(f"Line {lineno}: unknown JMP condition '{cond_str}'")
            jmp_cond = JMP_COND[cond_str]
            target = _parse_int(target_tok, symbols, lineno)
            if not (0 <= target <= 255):
                raise AsmError(f"Line {lineno}: JMP target {target} out of range 0..255")
            oper = target

        elif mnem == "WAIT":
            op = 1
            if len(args) < 2 or len(args) > 3:
                raise AsmError(f"Line {lineno}: WAIT expects POL SRC [IDX]")
            pol = _parse_int(args[0], symbols, lineno)
            if pol not in (0, 1):
                raise AsmError(f"Line {lineno}: WAIT polarity must be 0 or 1")
            src_str = args[1].upper()
            if src_str not in WAIT_SRC:
                raise AsmError(f"Line {lineno}: unknown WAIT source '{src_str}'")
            idx = _parse_int(args[2], symbols, lineno) if len(args) == 3 else 0
            if not (0 <= idx <= 31):
                raise AsmError(f"Line {lineno}: WAIT index {idx} out of range 0..31")
            oper = (pol << 7) | (WAIT_SRC[src_str] << 5) | idx

        elif mnem == "IN":
            op = 2
            if len(args) != 2:
                raise AsmError(f"Line {lineno}: IN expects SRC CNT")
            src_str = args[0].upper()
            if src_str not in IN_SRC:
                raise AsmError(f"Line {lineno}: unknown IN source '{src_str}'")
            cnt = _parse_int(args[1], symbols, lineno)
            if not (1 <= cnt <= 16):
                raise AsmError(f"Line {lineno}: IN count {cnt} out of range 1..16")
            oper = (IN_SRC[src_str] << 5) | (0 if cnt == 16 else cnt)

        elif mnem == "OUT":
            op = 3
            if len(args) != 2:
                raise AsmError(f"Line {lineno}: OUT expects DST CNT")
            dst_str = args[0].upper()
            if dst_str not in OUT_DST:
                raise AsmError(f"Line {lineno}: unknown OUT destination '{dst_str}'")
            cnt = _parse_int(args[1], symbols, lineno)
            if not (1 <= cnt <= 16):
                raise AsmError(f"Line {lineno}: OUT count {cnt} out of range 1..16")
            oper = (OUT_DST[dst_str] << 5) | (0 if cnt == 16 else cnt)

        elif mnem in ("PUSH", "PULL"):
            op = 4
            is_pull = 1 if mnem == "PULL" else 0
            if_fe = 0
            blk = 1  # default BLOCK
            ctl = 0
            sub = 0
            i = 0
            while i < len(args):
                a = args[i].upper()
                if a in ("IFFULL", "IFEMPTY", "IF"):
                    if_fe = 1
                elif a in ("BLOCK", "BLK"):
                    blk = 1
                elif a in ("NOBLOCK", "NOBLK"):
                    blk = 0
                elif a == "CTL":
                    ctl = 1
                elif a == "SUB":
                    if i + 1 >= len(args):
                        raise AsmError(f"Line {lineno}: SUB requires a value 0..15")
                    sub = _parse_int(args[i + 1], symbols, lineno)
                    if not (0 <= sub <= 15):
                        raise AsmError(f"Line {lineno}: SUB {sub} out of range 0..15")
                    i += 1
                else:
                    # Allow bare numeric sub after CTL
                    if ctl and re.match(r"^(0x|0b|\d)", args[i], re.IGNORECASE):
                        sub = _parse_int(args[i], symbols, lineno)
                        if not (0 <= sub <= 15):
                            raise AsmError(f"Line {lineno}: CTL sub {sub} out of range 0..15")
                    else:
                        raise AsmError(f"Line {lineno}: unknown {mnem} modifier '{args[i]}'")
                i += 1
            oper = (is_pull << 7) | (if_fe << 6) | (blk << 5) | (ctl << 4) | (sub & 0xF)

        elif mnem == "MOV":
            op = 5
            if len(args) not in (2, 3):
                raise AsmError(f"Line {lineno}: MOV expects DST [OP] SRC")
            dst_str = args[0].upper()
            if dst_str not in MOV_DST:
                raise AsmError(f"Line {lineno}: unknown MOV destination '{dst_str}'")
            if len(args) == 3:
                op_tok = args[1].upper()
                if op_tok not in MOV_OP:
                    raise AsmError(f"Line {lineno}: unknown MOV op '{args[1]}'")
                mov_op = MOV_OP[op_tok]
                src_tok = args[2]
            else:
                src_tok = args[1]
                mov_op = 0
                if src_tok.startswith("~") or src_tok.startswith("!"):
                    mov_op = 1
                    src_tok = src_tok[1:]
                elif src_tok.startswith("::"):
                    mov_op = 2
                    src_tok = src_tok[2:]
            src_str = src_tok.upper()
            if src_str not in MOV_SRC:
                raise AsmError(f"Line {lineno}: unknown MOV source '{src_tok}'")
            oper = (MOV_DST[dst_str] << 5) | (mov_op << 3) | MOV_SRC[src_str]

        elif mnem == "SET":
            op = 6
            if len(args) != 2:
                raise AsmError(f"Line {lineno}: SET expects DST IMM5")
            dst_str = args[0].upper()
            if dst_str not in SET_DST:
                raise AsmError(f"Line {lineno}: unknown SET destination '{dst_str}'")
            imm = _parse_int(args[1], symbols, lineno)
            if not (0 <= imm <= 31):
                raise AsmError(f"Line {lineno}: SET immediate {imm} out of range 0..31")
            oper = (SET_DST[dst_str] << 5) | imm

        elif mnem in PHY_SUB:
            op = 7
            sub = PHY_SUB[mnem]
            arg5 = 0
            if len(args) == 1:
                tok = args[0].upper()
                if mnem == "PHY_CRC" and tok in PHY_CRC_ARG:
                    arg5 = PHY_CRC_ARG[tok]
                elif mnem == "PHY_SPECIAL" and tok in PHY_SPECIAL_ARG:
                    arg5 = PHY_SPECIAL_ARG[tok]
                else:
                    arg5 = _parse_int(args[0], symbols, lineno)
                if not (0 <= arg5 <= 31):
                    raise AsmError(f"Line {lineno}: {mnem} arg {arg5} out of range 0..31")
            elif len(args) > 1:
                raise AsmError(f"Line {lineno}: {mnem} expects at most 1 argument")
            oper = (sub << 5) | arg5

        elif mnem == "IRQ":
            # Friendly alias: IRQ 0/1 -> SET IRQ 0/1
            op = 6
            if len(args) != 1:
                raise AsmError(f"Line {lineno}: IRQ expects 0 or 1")
            imm = _parse_int(args[0], symbols, lineno)
            if imm not in (0, 1):
                raise AsmError(f"Line {lineno}: IRQ value must be 0 or 1")
            oper = (SET_DST["IRQ"] << 5) | imm

        elif mnem == "TIMEOUT":
            # Friendly alias: TIMEOUT 0/1 -> SET TIMEOUT 0/1
            op = 6
            if len(args) != 1:
                raise AsmError(f"Line {lineno}: TIMEOUT expects 0 or 1")
            imm = _parse_int(args[0], symbols, lineno)
            if imm not in (0, 1):
                raise AsmError(f"Line {lineno}: TIMEOUT value must be 0 or 1")
            oper = (SET_DST["TIMEOUT"] << 5) | imm

        else:
            raise AsmError(f"Line {lineno}: unknown mnemonic '{mnem}'")

        sd = _encode_side_delay(op, side_bits, side_val, delay_val, lineno, jmp_cond=jmp_cond)
        word = ((op & 0x7) << 13) | ((sd & 0x1F) << 8) | (oper & 0xFF)
        mem[addr] = word
        asm_lines.append(AsmLine(lineno=lineno, addr=addr, raw=raw, word=word))

    max_addr = max(mem.keys(), default=-1)
    words = [mem.get(i, 0xE0C0) for i in range(max_addr + 1)]  # pad gaps with NOP
    return AsmResult(
        words=words,
        lines=asm_lines,
        labels=labels,
        defines=defines,
        side_bits=side_bits,
        params=params,
        config=config,
    )


def disassemble(word: int, side_bits: int = 0) -> str:
    op = (word >> 13) & 0x7
    sd = (word >> 8) & 0x1F
    oper = word & 0xFF

    if op == 0:
        cond = sd & 0x7
        top2 = (sd >> 3) & 0x3
        if side_bits == 0:
            side, delay = 0, top2
        elif side_bits == 1:
            side, delay = (top2 >> 1) & 1, top2 & 1
        else:
            side, delay = top2, 0
        c_str = REV_JMP_COND[cond]
        text = f"JMP {c_str} {oper}" if c_str else f"JMP {oper}"
    else:
        if side_bits == 0:
            side, delay = 0, sd
        elif side_bits == 1:
            side, delay = (sd >> 4) & 1, sd & 0xF
        else:
            side, delay = (sd >> 3) & 0x3, sd & 0x7

        if op == 1:
            pol = (oper >> 7) & 1
            src = REV_WAIT_SRC[(oper >> 5) & 3]
            idx = oper & 0x1F
            text = f"WAIT {pol} {src}" + (f" {idx}" if idx else "")
        elif op == 2:
            src = REV_IN_SRC[(oper >> 5) & 7]
            cnt = oper & 0x1F
            text = f"IN {src}, {16 if cnt == 0 else cnt}"
        elif op == 3:
            dst = REV_OUT_DST[(oper >> 5) & 7]
            cnt = oper & 0x1F
            text = f"OUT {dst}, {16 if cnt == 0 else cnt}"
        elif op == 4:
            is_pull = (oper >> 7) & 1
            if_fe = (oper >> 6) & 1
            blk = (oper >> 5) & 1
            ctl = (oper >> 4) & 1
            sub = oper & 0xF
            parts = ["PULL" if is_pull else "PUSH"]
            if if_fe:
                parts.append("IFEMPTY" if is_pull else "IFFULL")
            parts.append("BLOCK" if blk else "NOBLOCK")
            if ctl:
                parts.append(f"CTL {sub}")
            text = " ".join(parts)
        elif op == 5:
            dst = REV_MOV_DST[(oper >> 5) & 7]
            mop = REV_MOV_OP[(oper >> 3) & 3]
            src = REV_MOV_SRC[oper & 7]
            text = f"MOV {dst}, {mop}{src}"
        elif op == 6:
            dst = REV_SET_DST[(oper >> 5) & 7]
            imm = oper & 0x1F
            text = f"SET {dst}, {imm}"
        else:
            sub = REV_PHY_SUB[(oper >> 5) & 7]
            arg5 = oper & 0x1F
            if sub == "PHY_CRC" and arg5 in REV_PHY_CRC_ARG:
                text = f"{sub} {REV_PHY_CRC_ARG[arg5]}"
            elif sub == "PHY_SPECIAL" and arg5 in REV_PHY_SPECIAL_ARG:
                text = f"{sub} {REV_PHY_SPECIAL_ARG[arg5]}"
            else:
                text = f"{sub} {arg5}" if arg5 else sub

    if side_bits > 0 and side != 0:
        text += f" side {side}"
    if delay != 0:
        text += f" [{delay}]"
    return text


def format_output(res: AsmResult, fmt: str, name: str) -> str:
    if fmt == "hex":
        return "\n".join(f"{w:04x}" for w in res.words) + "\n"
    if fmt == "py":
        body = ", ".join(f"0x{w:04X}" for w in res.words)
        return f"{name.upper()} = [{body}]\n"
    if fmt == "verilog":
        lines = [f"16'h{w:04X}" for w in res.words]
        return "\n".join(lines) + "\n"
    if fmt == "lst":
        out = [f"; Karburator listing ({len(res.words)} words, side_bits={res.side_bits})"]
        for al in res.lines:
            dis = disassemble(al.word, side_bits=res.side_bits)
            out.append(f"  {al.addr:02d} (0x{al.addr:02X}): {al.word:04X}  {dis:<32s} ; {al.raw.strip()}")
        return "\n".join(out) + "\n"
    raise ValueError(f"Unsupported format: {fmt}")


def main(argv: Optional[List[str]] = None) -> int:
    parser = argparse.ArgumentParser(description="Karburator 16-bit PIO Assembler/Disassembler")
    parser.add_argument("input", nargs="?", help="Input .asm file")
    parser.add_argument("-o", "--output", help="Output file (default: stdout)")
    parser.add_argument(
        "-f", "--format",
        choices=("hex", "lst", "py", "verilog"),
        default="lst",
        help="Output format (default: lst)",
    )
    parser.add_argument("--side-bits", type=int, choices=(0, 1, 2), default=0, help="Default side_bits")
    parser.add_argument("--name", default="PROG", help="Array name for -f py")
    parser.add_argument("--disasm", nargs="+", help="Disassemble 16-bit hex word(s) instead of assembling")
    args = parser.parse_args(argv)

    if args.disasm:
        for tok in args.disasm:
            w = int(tok, 0)
            print(f"0x{w:04X}: {disassemble(w, side_bits=args.side_bits)}")
        return 0

    if not args.input:
        parser.error("input .asm file is required (unless using --disasm)")

    src_path = Path(args.input)
    try:
        res = assemble(src_path.read_text(encoding="utf-8"), default_side_bits=args.side_bits)
    except AsmError as exc:
        print(f"Error: {exc}", file=sys.stderr)
        return 1

    text = format_output(res, args.format, args.name)
    if args.output:
        Path(args.output).write_text(text, encoding="utf-8")
    else:
        sys.stdout.write(text)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
