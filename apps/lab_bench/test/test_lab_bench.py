# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.triggers import ClockCycles, FallingEdge

from qspi_helpers import buf_rd, buf_wr, csr_rd, load_and_start_profile, reset_dut


@cocotb.test()
async def test_lab_bench_usb_and_can(dut):
    """Combo 2: Load lab_bench.yaml (8/8 cores, 12/12 pins), verify USB FS TX + CAN arb-loss."""
    await reset_dut(dut)
    bundle = await load_and_start_profile(dut, "lab_bench.yaml")
    assert bundle["start_mask"] == 0xFF

    stop_flag = [False]
    usb_transitions = [0]
    usb_dp_prev = [0]

    async def monitor_usb_and_force_can_collision():
        while not stop_flag[0]:
            await FallingEdge(dut.clk)
            dp = 1 if str(dut.uio_out.value[3]) == "1" else 0
            if dp != usb_dp_prev[0]:
                usb_transitions[0] += 1
                usb_dp_prev[0] = dp
            # Hold CAN RX (uio5) dominant (0) to trigger ARB_LOSS_EN on recessive TX bits
            dut.uio_in.value = 0x00

    cocotb.start_soon(monitor_usb_and_force_can_collision())

    # Trigger CAN TX with all-recessive byte 0xFF (should abort immediately with ARB_LOST)
    await buf_wr(dut, 5, [0xFF], eof=True)
    # Trigger USB FS TX packet (NRZI + bit-stuff + CRC-16 + SE0 EOP)
    await buf_wr(dut, 4, [0x5A, 0xA5], eof=True)
    await ClockCycles(dut.clk, 500)
    stop_flag[0] = True

    can_status_csr = await csr_rd(dut, 1, 5, 0x09)
    can_eof, can_data, can_status = await buf_rd(dut, 5, max_len=16)
    dut._log.info(
        f"lab_bench: usb_transitions={usb_transitions[0]}, "
        f"can_status_csr=0x{can_status_csr:02X}, can_eof={can_eof}, "
        f"can_data={[hex(x) for x in can_data]}, can_status={can_status}"
    )
    assert usb_transitions[0] >= 4, f"Expected USB D+ transitions >= 4, got {usb_transitions[0]}"
    assert (can_status_csr & 0x10) != 0 or (can_status is not None and (can_status & 0x10) != 0), (
        f"Expected CAN ARB_LOST (bit 4), got status_csr=0x{can_status_csr:02X}, status={can_status}"
    )
