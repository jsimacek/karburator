# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.triggers import ClockCycles, FallingEdge

from qspi_helpers import buf_rd, buf_wr, csr_wr, ctrl_cmd, load_and_start_profile, reset_dut


@cocotb.test()
async def test_i2c_100k_ack(dut):
    """Load i2c_100k.yaml, verify open-drain SDA/SCL toggling and slave ACK capture."""
    await reset_dut(dut)
    bundle = await load_and_start_profile(dut, "i2c_100k.yaml")
    # Speed up divider for fast sim while running the exact assembled program
    await ctrl_cmd(dut, 0b01, bundle["start_mask"])
    await csr_wr(dut, 1, 0, 0x04, 2)  # 3 cycles/tick
    await csr_wr(dut, 1, 0, 0x05, 0)
    await ctrl_cmd(dut, 0b00, bundle["start_mask"])

    stop_flag = [False]
    scl_edges = [0]

    async def model_open_drain_bus():
        prev_scl = 1
        while not stop_flag[0]:
            await FallingEdge(dut.clk)
            oe = dut.uio_oe.value
            sda_oe = 1 if str(oe[0]) == "1" else 0
            scl_oe = 1 if str(oe[1]) == "1" else 0
            scl = 0 if scl_oe else 1
            if prev_scl == 1 and scl == 0:
                scl_edges[0] += 1
            prev_scl = scl
            # Hold SDA low (ACK=0) during the 9th SCL bit (after 8th/9th falling edge)
            slave_ack_low = 1 if (scl_edges[0] in (9, 10)) else 0
            sda = 0 if (sda_oe or slave_ack_low) else 1
            dut.uio_in.value = (scl << 1) | sda

    cocotb.start_soon(model_open_drain_bus())
    await buf_wr(dut, 0, [0xA6], eof=False)
    await ClockCycles(dut.clk, 260)
    stop_flag[0] = True

    eof, data, status = await buf_rd(dut, 0, max_len=16)
    dut._log.info(
        f"I2C open-drain: scl_edges={scl_edges[0]}, eof={eof}, "
        f"ack_data={[hex(x) for x in data]}, status={status}"
    )
    assert scl_edges[0] >= 9, f"Expected >= 9 SCL rising edges, got {scl_edges[0]}"
    assert len(data) == 1 and (data[0] & 1) == 0, f"Expected ACK=0 byte, got {[hex(x) for x in data]}"
