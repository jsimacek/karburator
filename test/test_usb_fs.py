# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0

import cocotb
from cocotb.triggers import ClockCycles, FallingEdge

from qspi_helpers import buf_rd, buf_wr, csr_rd, csr_wr, load_and_start_profile, reset_dut


@cocotb.test()
async def test_usb_fs_loopback(dut):
    """Load usb_fs.yaml, externally loop USB D+ (uio0) -> RX (uio2), verify NRZI + bit-stuffing + RX."""
    await reset_dut(dut)
    dut.uio_in.value = 1 << 2  # Hold USB FS bus at idle J (D+=1) before RX starts
    bundle = await load_and_start_profile(dut, "usb_fs.yaml")
    assert bundle["start_mask"] == 0x03

    stop_flag = [False]
    dp_transitions = [0]
    prev_dp = [1]

    async def loopback_dp():
        while not stop_flag[0]:
            await FallingEdge(dut.clk)
            oe_dp = str(dut.uio_oe.value[0]) == "1"
            oe_dm = str(dut.uio_oe.value[1]) == "1"
            dp = (1 if str(dut.uio_out.value[0]) == "1" else 0) if oe_dp else 1  # USB FS J pull-up
            dm = (1 if str(dut.uio_out.value[1]) == "1" else 0) if oe_dm else 0  # USB FS D- pull-down
            if dp != prev_dp[0]:
                dp_transitions[0] += 1
                prev_dp[0] = dp
            dut.uio_in.value = (dm << 3) | (dp << 2)

    cocotb.start_soon(loopback_dp())

    # Stop TX core while loading the full packet so QSPI latency doesn't cause mid-packet underrun
    await csr_wr(dut, 0, 0, 0x02, 0x02)
    payload = [0x80, 0xFF, 0x5A, 0xA5]
    await buf_wr(dut, 0, payload, eof=True)
    await csr_wr(dut, 0, 0, 0x02, 0x03)

    await ClockCycles(dut.clk, 600)
    stop_flag[0] = True

    rx_used = await csr_rd(dut, 1, 1, 0x0B)
    eof, data, status = await buf_rd(dut, 1, max_len=32)
    dut._log.info(
        f"USB FS loopback: dp_transitions={dp_transitions[0]}, "
        f"rx_used={rx_used}, eof={eof}, data={[hex(x) for x in data]}, status=0x{status:02X}"
    )
    assert dp_transitions[0] > 0, "Expected USB D+ NRZI transitions on uio0"
    assert eof == 1, f"Expected EOF trailer from USB FS RX, got eof={eof}"
    # USB-16 uses crc_xorout=1 (residual 0xB001 != 0), so HW zero-residue check sets CRC_ERR (0xA0);
    # see hs_phy.v:31. Verify the exact transmitted USB-16 CRC bytes [0x1C, 0xF0] instead.
    assert status == 0xA0, f"Expected status=0xA0 (EOF=1, xorout=1 residual), got status=0x{status:02X}"
    assert data == payload + [0x1C, 0xF0], (
        f"Expected {[hex(x) for x in payload + [0x1C, 0xF0]]}, got {[hex(x) for x in data]}"
    )
