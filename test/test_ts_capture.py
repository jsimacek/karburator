# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.triggers import ClockCycles, FallingEdge

from qspi_helpers import buf_rd, buf_wr, csr_wr, load_and_start_profile, reset_dut


@cocotb.test()
async def test_ts_capture_fanout(dut):
    """Combo 4: Load ts_capture.yaml, verify Eth0 RX + shared 16-bit TS capture on uio2."""
    await reset_dut(dut)
    bundle = await load_and_start_profile(dut, "ts_capture.yaml")
    assert bundle["start_mask"] == 0x3F
    # Clear shared 16-bit TS counter via host-only TS_CFG[3] W1C (keeping EN=1, prescaler=1)
    await csr_wr(dut, 0, 0, 0x08, bundle["global_csr"]["0x08"] | 0x08)

    stop_flag = [False]

    async def loopback_eth0():
        while not stop_flag[0]:
            await FallingEdge(dut.clk)
            p0_tx = 1 if str(dut.uio_out.value[0]) == "1" else 0
            dut.uio_in.value = p0_tx << 2

    cocotb.start_soon(loopback_eth0())
    expected = [0xDE, 0xAD, 0xBE, 0xEF]
    await buf_wr(dut, 0, expected, eof=True)
    await ClockCycles(dut.clk, 450)
    stop_flag[0] = True

    eof, data, status = await buf_rd(dut, 1, max_len=16)
    ts_eof, ts_data, ts_status = await buf_rd(dut, 5, max_len=16)
    dut._log.info(
        f"ts_capture: eth_eof={eof}, eth_data={[hex(x) for x in data]}, "
        f"ts_eof={ts_eof}, ts_data={[hex(x) for x in ts_data]}, ts_status={ts_status}"
    )
    assert data == expected, f"Eth0 expected {[hex(x) for x in expected]}, got {[hex(x) for x in data]}"
    assert ts_eof == 1 and len(ts_data) == 2, (
        f"Expected 2-byte TS + EOF on core 5, got eof={ts_eof}, data={[hex(x) for x in ts_data]}"
    )
