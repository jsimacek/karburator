# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.triggers import ClockCycles, FallingEdge

from qspi_helpers import (
    buf_rd,
    buf_wr,
    csr_wr,
    ctrl_cmd,
    load_and_start_profile,
    reset_dut,
    set_ui_hi,
)


@cocotb.test()
async def test_uart_115200_loopback(dut):
    """Load uart_115200.yaml, loop TX (uo6) -> RX (ui6), verify 8N1 byte."""
    await reset_dut(dut)
    bundle = await load_and_start_profile(dut, "uart_115200.yaml")
    # Speed up divider for fast sim while running the exact assembled program
    await ctrl_cmd(dut, 0b01, bundle["start_mask"])  # STOP
    await csr_wr(dut, 1, 0, 0x04, 3)  # tx div = 3 (4 cycles/tick, 2 ticks/bit)
    await csr_wr(dut, 1, 0, 0x05, 0)
    await csr_wr(dut, 1, 1, 0x04, 3)  # rx div = 3 (4 cycles/tick, 2 ticks/bit)
    await csr_wr(dut, 1, 1, 0x05, 0)
    set_ui_hi(dut, 0x01)  # idle line high on ui6 before starting RX
    await ctrl_cmd(dut, 0b00, bundle["start_mask"])  # START

    stop_flag = [False]

    async def loopback_tx_to_rx():
        while not stop_flag[0]:
            await FallingEdge(dut.clk)
            tx = 1 if str(dut.uo_out.value[6]) == "1" else 0
            set_ui_hi(dut, tx)

    cocotb.start_soon(loopback_tx_to_rx())
    await ClockCycles(dut.clk, 40)
    await buf_wr(dut, 0, [0x53], eof=False)
    await ClockCycles(dut.clk, 300)
    stop_flag[0] = True

    eof, data, status = await buf_rd(dut, 1, max_len=16)
    dut._log.info(f"UART loopback: eof={eof}, data={[hex(x) for x in data]}, status={status}")
    assert data == [0x53], f"Expected [0x53], got {[hex(x) for x in data]}"
