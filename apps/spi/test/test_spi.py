# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.triggers import ClockCycles, FallingEdge

from qspi_helpers import buf_rd, buf_wr, load_and_start_profile, reset_dut, set_ui_hi


@cocotb.test()
async def test_spi_10m_loopback(dut):
    """Load spi_10m.yaml, loop MOSI (uio0) -> MISO (ui7), verify full-duplex byte."""
    await reset_dut(dut)
    bundle = await load_and_start_profile(dut, "spi_10m.yaml")
    assert bundle["start_mask"] == 0x01

    stop_flag = [False]

    async def loopback_mosi_to_miso():
        while not stop_flag[0]:
            await FallingEdge(dut.clk)
            mosi = 1 if str(dut.uio_out.value[0]) == "1" else 0
            set_ui_hi(dut, mosi << 1)

    cocotb.start_soon(loopback_mosi_to_miso())
    await buf_wr(dut, 0, [0xA5], eof=False)
    await ClockCycles(dut.clk, 200)
    stop_flag[0] = True

    eof, data, status = await buf_rd(dut, 0, max_len=16)
    dut._log.info(f"SPI loopback: eof={eof}, data={[hex(x) for x in data]}, status={status}")
    assert data == [0xA5], f"Expected [0xA5], got {[hex(x) for x in data]}"
