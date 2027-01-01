# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.triggers import ClockCycles, FallingEdge

from qspi_helpers import buf_rd, buf_wr, csr_rd, load_and_start_profile, reset_dut, set_ui_hi


@cocotb.test()
async def test_eth10b_4x_concurrent(dut):
    """Combo 1: Load eth10b_4x.yaml (8/8 cores, 12/12 pins), loop all 4 TX->RX ports concurrently."""
    await reset_dut(dut)
    bundle = await load_and_start_profile(dut, "eth10b_4x.yaml")
    assert bundle["start_mask"] == 0xFF

    stop_flag = [False]

    async def loopback_all_4_ports():
        while not stop_flag[0]:
            await FallingEdge(dut.clk)
            p0_tx = 1 if str(dut.uio_out.value[0]) == "1" else 0
            p1_tx = 1 if str(dut.uio_out.value[3]) == "1" else 0
            p2_tx = 1 if str(dut.uio_out.value[6]) == "1" else 0
            p3_tx = 1 if str(dut.uo_out.value[6]) == "1" else 0
            dut.uio_in.value = (p1_tx << 5) | (p0_tx << 2)
            set_ui_hi(dut, (p3_tx << 1) | p2_tx)

    cocotb.start_soon(loopback_all_4_ports())

    # First byte LSB=0 gives a clean idle(0)->1 edge on the 1st half-bit (matching hs_phy Manchester lock)
    frames = {
        0: [0xDE, 0xAD, 0xBE, 0xEF],
        2: [0x10, 0x22, 0x33, 0x44],
        4: [0xCA, 0xFE, 0xBA, 0xBE],
        6: [0xAA, 0x55, 0xF0, 0x0F],
    }
    for tx_core, payload in frames.items():
        await buf_wr(dut, tx_core, payload, eof=True)

    await ClockCycles(dut.clk, 600)
    stop_flag[0] = True

    for port, (tx_core, expected) in enumerate(frames.items()):
        rx_core = tx_core + 1
        rx_used = await csr_rd(dut, 1, rx_core, 0x0B)
        eof, data, status = await buf_rd(dut, rx_core, max_len=32)
        dut._log.info(
            f"10BASE-T Port {port} (core {tx_core}->{rx_core}): "
            f"rx_used={rx_used}, eof={eof}, data={[hex(x) for x in data]}, status={status}"
        )
        assert data == expected, f"Port {port}: expected {[hex(x) for x in expected]}, got {[hex(x) for x in data]}"
