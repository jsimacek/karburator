# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.clock import Clock
from cocotb.triggers import ClockCycles


def _set_qspi(dut, din, sclk, cs_n):
    dut.ui_in.value = ((cs_n & 1) << 5) | ((sclk & 1) << 4) | (din & 0xF)


async def qspi_start(dut):
    _set_qspi(dut, 0, 0, 0)
    await ClockCycles(dut.clk, 4)


async def qspi_stop(dut):
    _set_qspi(dut, 0, 0, 0)
    await ClockCycles(dut.clk, 2)
    _set_qspi(dut, 0, 0, 1)
    await ClockCycles(dut.clk, 6)


async def qspi_xfer_byte(dut, tx_b, capture=True):
    # High nibble
    _set_qspi(dut, (tx_b >> 4) & 0xF, 0, 0)
    await ClockCycles(dut.clk, 2)
    hi_r = int(dut.uo_out.value[3:0]) if capture else 0
    _set_qspi(dut, (tx_b >> 4) & 0xF, 1, 0)
    await ClockCycles(dut.clk, 4)
    _set_qspi(dut, (tx_b >> 4) & 0xF, 0, 0)
    await ClockCycles(dut.clk, 2)

    # Low nibble
    _set_qspi(dut, tx_b & 0xF, 0, 0)
    await ClockCycles(dut.clk, 2)
    lo_r = int(dut.uo_out.value[3:0]) if capture else 0
    _set_qspi(dut, tx_b & 0xF, 1, 0)
    await ClockCycles(dut.clk, 4)
    _set_qspi(dut, tx_b & 0xF, 0, 0)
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


@cocotb.test()
async def test_project(dut):
    dut._log.info("Start Karburator cocotb test")

    # 50 MHz system clock (20 ns period, clean integer tick for RTL & GL sim)
    clock = Clock(dut.clk, 20, unit="ns")
    cocotb.start_soon(clock.start())

    # Reset with CS_N=1, SCLK=0
    dut.ena.value = 1
    dut.uio_in.value = 0
    _set_qspi(dut, 0, 0, 1)
    dut.rst_n.value = 0
    await ClockCycles(dut.clk, 10)
    dut.rst_n.value = 1
    await ClockCycles(dut.clk, 10)

    # 1. Global CSR read: CHIP_ID (0x00) = 0x46, CHIP_REV (0x01) = 0x01
    chip_id = await csr_rd(dut, 0, 0, 0x00)
    chip_rev = await csr_rd(dut, 0, 0, 0x01)
    dut._log.info(f"CHIP_ID=0x{chip_id:02X}, CHIP_REV=0x{chip_rev:02X}")
    assert chip_id == 0x46, f"Expected CHIP_ID 0x46, got 0x{chip_id:02X}"
    assert chip_rev == 0x01, f"Expected CHIP_REV 0x01, got 0x{chip_rev:02X}"

    # 2. Per-core CSR write/readback (Core 0 PHY_CFG0/1)
    await csr_wr(dut, 1, 0, 0x14, 0xA5)
    await csr_wr(dut, 1, 0, 0x15, 0x5A)
    r0 = await csr_rd(dut, 1, 0, 0x14)
    r1 = await csr_rd(dut, 1, 0, 0x15)
    dut._log.info(f"Core 0 PHY_CFG0/1=0x{r1:02X}{r0:02X}")
    assert r0 == 0xA5 and r1 == 0x5A, f"Expected 0x5AA5, got 0x{r1:02X}{r0:02X}"

    # 3. Core 1 circular buffer split flexibility (16/16, 32/0, 0/32)
    await csr_wr(dut, 1, 1, 0x03, 0x01)  # split 16/16
    tx_free_split = await csr_rd(dut, 1, 1, 0x0A)
    await csr_wr(dut, 1, 1, 0x03, 0x00)  # all TX 32/0
    tx_free_tx = await csr_rd(dut, 1, 1, 0x0A)
    await csr_wr(dut, 1, 1, 0x03, 0x02)  # all RX 0/32
    tx_free_rx = await csr_rd(dut, 1, 1, 0x0A)
    dut._log.info(
        f"Core 1 TX_FREE: split={tx_free_split}, all_tx={tx_free_tx}, all_rx={tx_free_rx}"
    )
    assert tx_free_split == 16, f"Expected TX_FREE=16 in split mode, got {tx_free_split}"
    assert tx_free_tx == 32, f"Expected TX_FREE=32 in 32/0 mode, got {tx_free_tx}"
    assert tx_free_rx == 0, f"Expected TX_FREE=0 in 0/32 mode, got {tx_free_rx}"

    # 4. Core register CSR access: R/W on X (0x0C/0D) & Y (0x0E/0F), R on ISR (0x10/11) & OSR (0x12/13)
    await csr_wr(dut, 1, 0, 0x0C, 0x34)
    await csr_wr(dut, 1, 0, 0x0D, 0x12)
    await csr_wr(dut, 1, 0, 0x0E, 0x78)
    await csr_wr(dut, 1, 0, 0x0F, 0x56)
    x_lo = await csr_rd(dut, 1, 0, 0x0C)
    x_hi = await csr_rd(dut, 1, 0, 0x0D)
    y_lo = await csr_rd(dut, 1, 0, 0x0E)
    y_hi = await csr_rd(dut, 1, 0, 0x0F)
    isr_lo = await csr_rd(dut, 1, 0, 0x10)
    isr_hi = await csr_rd(dut, 1, 0, 0x11)
    osr_lo = await csr_rd(dut, 1, 0, 0x12)
    osr_hi = await csr_rd(dut, 1, 0, 0x13)
    dut._log.info(
        f"Core 0 regs: X=0x{x_hi:02X}{x_lo:02X}, Y=0x{y_hi:02X}{y_lo:02X}, "
        f"ISR=0x{isr_hi:02X}{isr_lo:02X}, OSR=0x{osr_hi:02X}{osr_lo:02X}"
    )
    assert (x_hi, x_lo) == (0x12, 0x34), f"Expected X=0x1234, got 0x{x_hi:02X}{x_lo:02X}"
    assert (y_hi, y_lo) == (0x56, 0x78), f"Expected Y=0x5678, got 0x{y_hi:02X}{y_lo:02X}"
    assert (isr_hi, isr_lo) == (0x00, 0x00), f"Expected ISR=0x0000 after reset, got 0x{isr_hi:02X}{isr_lo:02X}"
    assert (osr_hi, osr_lo) == (0x00, 0x00), f"Expected OSR=0x0000 after reset, got 0x{osr_hi:02X}{osr_lo:02X}"

    dut._log.info("ALL KARBURATOR COCOTB CHECKS PASSED")
