# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0
#
# Shared QSPI + profile-loading helpers for Karburator cocotb tests.

import json
import os
from pathlib import Path

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles

REPO_ROOT = Path(__file__).resolve().parent.parent

# Shared ui_in state so QSPI (bits [5:0]) and loopback coroutines (bits [7:6]) never race.
_UI_QSPI = 0x20  # CS_N=1, SCLK=0, DIN=0
_UI_HI = 0x00    # ui_in[7:6]


def _apply_ui_in(dut):
    dut.ui_in.value = ((_UI_HI & 0x3) << 6) | (_UI_QSPI & 0x3F)


def set_qspi(dut, din, sclk, cs_n):
    global _UI_QSPI
    _UI_QSPI = ((cs_n & 1) << 5) | ((sclk & 1) << 4) | (din & 0xF)
    _apply_ui_in(dut)


def set_ui_hi(dut, hi_bits):
    global _UI_HI
    _UI_HI = hi_bits & 0x3
    _apply_ui_in(dut)


async def qspi_start(dut):
    set_qspi(dut, 0, 0, 0)
    await ClockCycles(dut.clk, 4)


async def qspi_stop(dut):
    set_qspi(dut, 0, 0, 0)
    await ClockCycles(dut.clk, 2)
    set_qspi(dut, 0, 0, 1)
    await ClockCycles(dut.clk, 6)


async def qspi_xfer_byte(dut, tx_b, capture=True):
    set_qspi(dut, (tx_b >> 4) & 0xF, 0, 0)
    await ClockCycles(dut.clk, 2)
    hi_r = int(dut.uo_out.value[3:0]) if capture else 0
    set_qspi(dut, (tx_b >> 4) & 0xF, 1, 0)
    await ClockCycles(dut.clk, 4)
    set_qspi(dut, (tx_b >> 4) & 0xF, 0, 0)
    await ClockCycles(dut.clk, 2)

    set_qspi(dut, tx_b & 0xF, 0, 0)
    await ClockCycles(dut.clk, 2)
    lo_r = int(dut.uo_out.value[3:0]) if capture else 0
    set_qspi(dut, tx_b & 0xF, 1, 0)
    await ClockCycles(dut.clk, 4)
    set_qspi(dut, tx_b & 0xF, 0, 0)
    await ClockCycles(dut.clk, 2)

    return (hi_r << 4) | lo_r


async def csr_wr(dut, is_core, core_id, addr, val):
    hdr = (0b101 << 5) | ((core_id & 0x7) << 2) | (is_core & 1)
    await qspi_start(dut)
    await qspi_xfer_byte(dut, hdr, capture=False)
    await qspi_xfer_byte(dut, addr & 0x1F, capture=False)
    await qspi_xfer_byte(dut, val & 0xFF, capture=False)
    await qspi_stop(dut)


async def csr_rd(dut, is_core, core_id, addr):
    hdr = (0b110 << 5) | ((core_id & 0x7) << 2) | (is_core & 1)
    await qspi_start(dut)
    await qspi_xfer_byte(dut, hdr, capture=False)
    await qspi_xfer_byte(dut, addr & 0x1F, capture=False)
    # 2 dummy turnaround bytes for async qspi_sclk <-> clk CDC round-trip
    await qspi_xfer_byte(dut, 0x00, capture=False)
    await qspi_xfer_byte(dut, 0x00, capture=False)
    val = await qspi_xfer_byte(dut, 0x00, capture=True)
    await qspi_stop(dut)
    return val


async def imem_wr(dut, core_id, words, start_addr=0):
    hdr = (0b100 << 5) | ((core_id & 0x7) << 2)
    await qspi_start(dut)
    await qspi_xfer_byte(dut, hdr, capture=False)
    await qspi_xfer_byte(dut, start_addr & 0x3F, capture=False)
    for w in words:
        await qspi_xfer_byte(dut, w & 0xFF, capture=False)
        await qspi_xfer_byte(dut, (w >> 8) & 0xFF, capture=False)
    await qspi_stop(dut)


async def ctrl_cmd(dut, sub, mask):
    hdr = (0b111 << 5) | (sub & 0x3)
    await qspi_start(dut)
    await qspi_xfer_byte(dut, hdr, capture=False)
    await qspi_xfer_byte(dut, mask & 0xFF, capture=False)
    await qspi_stop(dut)


async def buf_wr(dut, core_id, payload, eof=False):
    sub = 0b10 if eof else 0b00
    hdr = (0b001 << 5) | ((core_id & 0x7) << 2) | sub
    await qspi_start(dut)
    await qspi_xfer_byte(dut, hdr, capture=False)
    await qspi_xfer_byte(dut, 0x80 if eof else 0x00, capture=False)
    for b in payload:
        await qspi_xfer_byte(dut, b & 0xFF, capture=False)
    await qspi_stop(dut)


async def buf_rd(dut, core_id, max_len=0):
    hdr = (0b010 << 5) | ((core_id & 0x7) << 2)
    await qspi_start(dut)
    await qspi_xfer_byte(dut, hdr, capture=False)
    await qspi_xfer_byte(dut, max_len & 0x7F, capture=False)
    # 2 dummy turnaround bytes for async qspi_sclk <-> clk CDC round-trip
    await qspi_xfer_byte(dut, 0x00, capture=False)
    await qspi_xfer_byte(dut, 0x00, capture=False)
    meta = await qspi_xfer_byte(dut, 0x00, capture=True)
    eof = (meta >> 7) & 1
    length = meta & 0x7F
    data = []
    for _ in range(length):
        data.append(await qspi_xfer_byte(dut, 0x00, capture=True))
    status = None
    if eof:
        status = await qspi_xfer_byte(dut, 0x00, capture=True)
    await qspi_stop(dut)
    return eof, data, status


async def reset_dut(dut):
    global _UI_QSPI, _UI_HI
    clock = Clock(dut.clk, 16, unit="ns")  # ~62.5 MHz clean integer tick
    cocotb.start_soon(clock.start())
    dut.ena.value = 1
    dut.uio_in.value = 0
    _UI_QSPI = 0x20
    _UI_HI = 0x00
    _apply_ui_in(dut)
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 10)


async def load_and_start_profile(dut, profile_name):
    bundle_env = os.environ.get("KARBURATOR_BUNDLE")
    if not bundle_env:
        raise RuntimeError(
            f"KARBURATOR_BUNDLE is not set; run via `make -C apps/<app> test` (profile={profile_name})"
        )
    raw = json.loads(Path(bundle_env).read_text())
    to_int = lambda v: int(v, 0) if isinstance(v, str) else int(v)
    global_csrs = {k: to_int(v) for k, v in raw["global_csrs"].items()}
    for addr_hex, val in global_csrs.items():
        await csr_wr(dut, 0, 0, to_int(addr_hex), val)
    cores = []
    for core in raw["cores"]:
        cid = core["id"]
        csrs = {k: to_int(v) for k, v in core["csrs"].items()}
        words = [to_int(w) for w in core["words"]]
        for addr_hex, val in csrs.items():
            await csr_wr(dut, 1, cid, to_int(addr_hex), val)
        await imem_wr(dut, cid, words)
        cores.append({**core, "csr": csrs, "words": words})
    bundle = {**raw, "global_csr": global_csrs, "cores": cores}
    await ctrl_cmd(dut, 0b00, bundle["start_mask"])
    return bundle
