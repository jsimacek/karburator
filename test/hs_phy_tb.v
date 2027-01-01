/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Standalone self-checking unit testbench for pure v2 src/hs_phy.v.
 * Run:
 *   iverilog -g2005 -o /tmp/hs_phy_tb.vvp src/hs_phy.v test/hs_phy_tb.v && vvp /tmp/hs_phy_tb.vvp
 */

`timescale 1ns/1ps
`default_nettype none

module hs_phy_tb;
  reg clk = 1'b0;
  always #8.333 clk = ~clk;

  reg        rst_n;
  reg  [7:0] c0, c1, c2, c3;
  reg  [2:0] c4;
  reg        tx_cmd, rx_cmd;
  reg  [2:0] tx_sub;
  reg  [4:0] tx_arg;
  reg        tx_crc_ext_bit;
  wire       tx_pop, rx_push;
  reg  [8:0] tx_data;
  reg        tx_empty;
  wire [8:0] rx_data;
  wire       tx_d, side0, oe;
  wire       tx_busy, tx_crc_err, tx_arb_lost, tx_eof;
  wire       rx_busy, rx_crc_err, rx_arb_lost, rx_eof;
  wire [31:0] tx_crc_val, rx_crc_val;

  reg        idle_dp, idle_dm;
  reg        flip_rx;
  reg        force_dom;
  wire       wire_dp = force_dom ? 1'b0 : (oe ? tx_d : idle_dp);
  wire       wire_dm = oe ? side0 : idle_dm;
  wire       rx_dp   = wire_dp ^ flip_rx;

  // c0 = {stuff[1:0], lsb_first, crc_sel[1:0], crc_en, mode[1:0]}
  //   mode   : 00=NRZ, 01=Manch, 10=NRZI-Space, 11=NRZI-Mark
  //   crc_sel: {c4[2], c0[4:3]} = 0:CAN15, 1:USB16, 2:IEEE32, 3:CCITT16, 4:USB5, 5:CANFD17, 6:CANFD21, 7:SMBus8
  //   stuff  : 00=off, 01=ones x6, 10=same x5
  // c3 = {crc_reflect, dpll_en, se0_eof, arb_loss, j_pol, diff_tx, inv_rx, inv_tx}
  // c4 = {crc_sel[2], crc_xorout1, crc_init1}

  hs_phy u_tx (
    .clk(clk), .rst_n(rst_n),
    .phy_cfg0(c0), .phy_cfg1(c1), .phy_cfg2(c2), .phy_cfg3(c3), .phy_cfg4(c4),
    .cmd_valid(tx_cmd), .cmd_sub(tx_sub), .cmd_arg(tx_arg), .crc_ext_bit(tx_crc_ext_bit),
    .tx_pop(tx_pop), .tx_data(tx_data), .tx_empty(tx_empty),
    .rx_push(), .rx_data(), .rx_full(1'b0),
    .rx_in(wire_dp), .aux_in(wire_dm),
    .phy_tx_d(tx_d), .phy_side0(side0), .phy_oe(oe),
    .phy_busy(tx_busy), .phy_crc_err(tx_crc_err), .phy_arb_lost(tx_arb_lost), .phy_eof(tx_eof),
    .phy_crc_val(tx_crc_val)
  );

  hs_phy u_rx (
    .clk(clk), .rst_n(rst_n),
    .phy_cfg0(c0), .phy_cfg1(c1), .phy_cfg2(c2), .phy_cfg3(c3), .phy_cfg4(c4),
    .cmd_valid(rx_cmd), .cmd_sub(3'b001), .cmd_arg(5'd0), .crc_ext_bit(1'b0),
    .tx_pop(), .tx_data(9'd0), .tx_empty(1'b1),
    .rx_push(rx_push), .rx_data(rx_data), .rx_full(1'b0),
    .rx_in(rx_dp), .aux_in(wire_dm),
    .phy_tx_d(), .phy_side0(), .phy_oe(),
    .phy_busy(rx_busy), .phy_crc_err(rx_crc_err), .phy_arb_lost(rx_arb_lost), .phy_eof(rx_eof),
    .phy_crc_val(rx_crc_val)
  );

  // Separate-div Manchester RX (TX half-bit div=3 -> RX full-bit div=6)
  wire mrx_push;
  wire [8:0] mrx_data;
  reg mrx_cmd;
  reg [7:0] mrx_c0, mrx_c1, mrx_c2, mrx_c3;
  hs_phy u_mrx (
    .clk(clk), .rst_n(rst_n),
    .phy_cfg0(mrx_c0), .phy_cfg1(mrx_c1), .phy_cfg2(mrx_c2), .phy_cfg3(mrx_c3), .phy_cfg4(3'd0),
    .cmd_valid(mrx_cmd), .cmd_sub(3'b001), .cmd_arg(5'd0), .crc_ext_bit(1'b0),
    .tx_pop(), .tx_data(9'd0), .tx_empty(1'b1),
    .rx_push(mrx_push), .rx_data(mrx_data), .rx_full(1'b0),
    .rx_in(wire_dp), .aux_in(1'b0),
    .phy_tx_d(), .phy_side0(), .phy_oe(),
    .phy_busy(), .phy_crc_err(), .phy_arb_lost(), .phy_eof(),
    .phy_crc_val()
  );

  reg [8:0] fifo [0:7];
  integer f_rd, f_cnt;
  always @(posedge clk) begin
    if (tx_pop && f_rd < f_cnt) f_rd <= f_rd + 1;
  end
  always @(*) begin
    tx_empty = (f_rd >= f_cnt);
    tx_data  = tx_empty ? 9'd0 : fifo[f_rd];
  end

  reg [7:0] rx_buf [0:15];
  reg [7:0] eof_status;
  integer rx_cnt, got_eof;
  integer passed = 0, failed = 0;

  always @(posedge clk) begin
    if (rx_push) begin
      if (rx_data[8]) begin
        got_eof    <= 1;
        eof_status <= rx_data[7:0];
      end else if (rx_cnt < 16) begin
        rx_buf[rx_cnt] <= rx_data[7:0];
        rx_cnt         <= rx_cnt + 1;
      end
    end
  end

  task reset_all;
    input [7:0]  pc0, pc1, pc2, pc3;
    input [2:0]  pc4;
    input idp, idm;
    begin
      c0 = pc0; c1 = pc1; c2 = pc2; c3 = pc3; c4 = pc4;
      idle_dp = idp; idle_dm = idm;
      flip_rx = 1'b0; force_dom = 1'b0;
      tx_cmd = 1'b0; rx_cmd = 1'b0; mrx_cmd = 1'b0;
      tx_sub = 3'b000; tx_arg = 5'd0; tx_crc_ext_bit = 1'b0;
      mrx_c0 = 8'd0; mrx_c1 = 8'd1; mrx_c2 = 8'd12; mrx_c3 = 8'd0;
      f_rd = 0; f_cnt = 0; rx_cnt = 0; got_eof = 0; eof_status = 8'd0;
      rst_n = 1'b0;
      repeat (4) @(posedge clk);
      rst_n = 1'b1;
      repeat (2) @(posedge clk);
    end
  endtask

  task check_se0_residue;
    input [191:0] name;
    input [7:0]   pc0, pc1, pc2, pc3;
    input [2:0]   pc4;
    input [7:0]   b0, b1, b2, b3;
    input integer exp_len;
    input [31:0]  exp_res;
    input [31:0]  res_mask;
    input         inject_flip;
    integer i;
    begin
      reset_all(pc0, pc1, pc2, pc3, pc4,
                (pc3[3] ^ pc3[0]) ? 1'b0 : 1'b1,
                (pc3[3] ^ pc3[0]) ? 1'b1 : 1'b0);
      fifo[0] = {1'b0, b0}; fifo[1] = {1'b0, b1}; fifo[2] = {1'b0, b2}; fifo[3] = {1'b0, b3};
      fifo[4] = 9'h100; f_cnt = 5;
      rx_cmd = 1'b1; @(posedge clk); rx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      for (i = 0; i < 1000 && !got_eof; i = i + 1) begin
        if (inject_flip && i == 60) flip_rx = 1'b1;
        else if (inject_flip && i == 66) flip_rx = 1'b0;
        @(posedge clk);
      end
      if (got_eof && rx_cnt == exp_len &&
          ((!inject_flip && (rx_crc_val & res_mask) === exp_res &&
            rx_buf[0] === b0 && rx_buf[1] === b1 && rx_buf[2] === b2 && rx_buf[3] === b3) ||
           (inject_flip && (rx_crc_val & res_mask) !== exp_res))) begin
        $display("PASS %-24s len=%0d crc=0x%08X status=0x%02X", name, rx_cnt, rx_crc_val & res_mask, eof_status);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s eof=%0d len=%0d(exp %0d) crc=0x%08X(exp 0x%08X) bytes=%02X %02X %02X %02X",
                 name, got_eof, rx_cnt, exp_len, rx_crc_val & res_mask, exp_res, rx_buf[0], rx_buf[1], rx_buf[2], rx_buf[3]);
        failed = failed + 1;
      end
    end
  endtask

  task check_residue;
    input [191:0] name;
    input [7:0]   pc0, pc1, pc2, pc3;
    input [2:0]   pc4;
    input         idp;
    input [7:0]   b0, b1, b2, b3;
    input integer exp_len;
    input [31:0]  exp_res;
    input         expect_hw_ok;
    input         inject_flip;
    integer i;
    begin
      reset_all(pc0, pc1, pc2, pc3, pc4, idp, 1'b0);
      fifo[0] = {1'b0, b0}; fifo[1] = {1'b0, b1}; fifo[2] = {1'b0, b2}; fifo[3] = {1'b0, b3};
      fifo[4] = 9'h100; f_cnt = 5;
      rx_cmd = 1'b1; @(posedge clk); rx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      for (i = 0; i < 1200 && rx_cnt < exp_len; i = i + 1) begin
        if (inject_flip && i == 50) flip_rx = 1'b1;
        else if (inject_flip && i == 55) flip_rx = 1'b0;
        @(posedge clk);
      end
      @(posedge clk);
      if (!inject_flip && rx_cnt == exp_len && rx_crc_val === exp_res &&
          (!expect_hw_ok || u_rx.rx_crc_ok === 1'b1)) begin
        $display("PASS %-24s len=%0d crc=0x%08X", name, rx_cnt, rx_crc_val);
        passed = passed + 1;
      end else if (inject_flip && rx_cnt == exp_len && rx_crc_val !== exp_res) begin
        $display("PASS %-24s len=%0d error_detected crc=0x%08X", name, rx_cnt, rx_crc_val);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s len=%0d(exp %0d) ok=%b crc=0x%08X(exp 0x%08X)",
                 name, rx_cnt, exp_len, u_rx.rx_crc_ok, rx_crc_val, exp_res);
        failed = failed + 1;
      end
    end
  endtask

  integer k, seen_diff, saw_nlp, saw_se0;
  initial begin
    // 1-3: USB NRZI-Space + preset 001 CRC-16/USB (0x8005 / ref 0xA001, init1=1, xor1=1 -> residue 0xB001)
    check_se0_residue("USB_CRC16_SE0_STF",     8'b01_1_01_1_10, 8'd5, 8'd8, 8'b1_0_1_0_0_0_0_0, 3'b011, 8'h80, 8'hFF, 8'h5A, 8'hA5, 6, 32'h0000_B001, 32'h0000_FFFF, 1'b0);
    check_se0_residue("USB_CRC16_SE0_BAD_CRC", 8'b01_1_01_1_10, 8'd5, 8'd8, 8'b1_0_1_0_0_0_0_0, 3'b011, 8'h80, 8'hFF, 8'h5A, 8'hA5, 6, 32'h0000_B001, 32'h0000_FFFF, 1'b1);
    check_se0_residue("USB_CRC16_NO_STF",      8'b00_1_01_1_10, 8'd5, 8'd8, 8'b1_0_1_0_0_0_0_0, 3'b011, 8'h80, 8'hAD, 8'hBE, 8'hEF, 6, 32'h0000_B001, 32'h0000_FFFF, 1'b0);

    // 4-6: Preset 010 CRC-32 IEEE / MPEG-2 (MSB-first with HW zero-residue check)
    check_residue("CRC32_IEEE_NRZ",     8'b00_1_10_1_00, 8'd4, 8'd12, 8'b1_0_0_0_0_0_0_0, 3'b011, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 8, 32'hDEBB_20E3, 1'b0, 1'b0);
    check_residue("CRC32_IEEE_BAD_CRC", 8'b00_1_10_1_00, 8'd4, 8'd12, 8'b1_0_0_0_0_0_0_0, 3'b011, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 8, 32'hDEBB_20E3, 1'b0, 1'b1);
    check_residue("CRC32_MPEG2_MSB",    8'b00_0_10_1_00, 8'd4, 8'd12, 8'b0_0_0_0_0_0_0_0, 3'b001, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 8, 32'h0000_0000, 1'b1, 1'b0);

    // 7-8: New 8-preset widths: 101 CANFD-17, 110 CANFD-21, 111 SMBus-8 (all zero-residue!)
    check_residue("CRC17_CANFD_HW_OK",  8'b00_0_01_1_00, 8'd4, 8'd12, 8'b0_0_0_0_0_0_0_0, 3'b100, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 6, 32'h0000_0000, 1'b1, 1'b0);
    begin : blk_crc21
      integer ci21, saw_ok21;
      reset_all(8'b00_0_10_1_00, 8'd4, 8'd12, 8'b0_0_0_0_0_0_0_0, 3'b100, 1'b0, 1'b0);
      fifo[0] = 9'h0DF; fifo[1] = 9'h0AD; fifo[2] = 9'h0BE; fifo[3] = 9'h0EF; fifo[4] = 9'h100;
      f_cnt = 5; saw_ok21 = 0;
      rx_cmd = 1'b1; @(posedge clk); rx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      for (ci21 = 0; ci21 < 1200 && tx_busy; ci21 = ci21 + 1) begin
        @(posedge clk);
        if (rx_cnt >= 6 && u_rx.rx_crc_ok === 1'b1) saw_ok21 = 1;
      end
      if (saw_ok21) begin
        $display("PASS %-24s len=%0d zero_residue_seen", "CRC21_CANFD_HW_OK", rx_cnt);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s len=%0d ok=%b crc=0x%08X", "CRC21_CANFD_HW_OK", rx_cnt, u_rx.rx_crc_ok, rx_crc_val);
        failed = failed + 1;
      end
    end
    check_residue("CRC8_SMBUS_HW_OK",   8'b00_0_11_1_00, 8'd4, 8'd12, 8'b0_0_0_0_0_0_0_0, 3'b100, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 5, 32'h0000_0000, 1'b1, 1'b0);

    // 8b: Orthogonal INV_TX + INV_RX with CRC-32 IEEE + SE0
    check_se0_residue("INV_TX_RX_CRC32", 8'b00_1_10_1_10, 8'd5, 8'd8, 8'b1_0_1_0_0_0_1_1, 3'b011, 8'h80, 8'h55, 8'hAA, 8'h12, 8, 32'hDEBB_20E3, 32'hFFFF_FFFF, 1'b0);

    // 9: Arbitration loss detection in NRZ mode (preset 000 CAN-15)
    reset_all(8'b00_0_00_1_00, 8'd4, 8'd12, 8'b0_0_0_1_0_0_0_0, 3'b000, 1'b1, 1'b0);
    fifo[0] = 9'h0FF; fifo[1] = 9'h100; f_cnt = 2;
    force_dom = 1'b1;
    tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
    repeat (20) @(posedge clk);
    if (tx_arb_lost === 1'b1 && oe === 1'b0 && tx_busy === 1'b0) begin
      $display("PASS %-24s arb_lost=%b oe=%b busy=%b", "ARB_LOSS_NRZ", tx_arb_lost, oe, tx_busy);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s arb_lost=%b oe=%b busy=%b", "ARB_LOSS_NRZ", tx_arb_lost, oe, tx_busy);
      failed = failed + 1;
    end

    // 10: DIFF_TX_EN in NRZ mode
    reset_all(8'b00_1_00_0_00, 8'd3, 8'd8, 8'b0_0_0_0_0_1_0_0, 3'b000, 1'b0, 1'b0);
    fifo[0] = 9'h05A; fifo[1] = 9'h100; f_cnt = 2;
    seen_diff = 1;
    tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
    for (k = 0; k < 20; k = k + 1) begin
      @(posedge clk);
      if (oe && u_tx.state == 4'd2 && u_tx.div_cnt != 8'd2 && side0 !== ~tx_d)
        seen_diff = 0;
    end
    if (seen_diff) begin
      $display("PASS %-24s", "DIFF_TX_NRZ");
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s", "DIFF_TX_NRZ");
      failed = failed + 1;
    end

    // 11: PHY_SPECIAL NLP (arg=0) & SE0 (arg=1)
    reset_all(8'b00_0_00_0_01, 8'd4, 8'd8, 8'd0, 3'd0, 1'b0, 1'b0);
    saw_nlp = 0; tx_sub = 3'b011; tx_arg = 5'd0; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
    for (k = 0; k < 10; k = k + 1) begin @(posedge clk); if (oe && tx_d && !side0) saw_nlp = saw_nlp + 1; end
    saw_se0 = 0; tx_sub = 3'b011; tx_arg = 5'd1; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
    for (k = 0; k < 14; k = k + 1) begin @(posedge clk); if (oe && !tx_d && !side0) saw_se0 = saw_se0 + 1; end
    if (saw_nlp == 5 && saw_se0 == 7) begin
      $display("PASS %-24s nlp=%0d se0=%0d", "SPECIAL_NLP_SE0", saw_nlp, saw_se0);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s nlp=%0d(exp 5) se0=%0d(exp 7)", "SPECIAL_NLP_SE0", saw_nlp, saw_se0);
      failed = failed + 1;
    end

    // 12: Manchester (10BASE-T) TX->RX loopback
    begin : blk_manch
      reg [7:0] mbuf [0:7];
      integer mcnt, meof, mi;
      reset_all(8'b00_1_00_0_01, 8'd3, 8'd8, 8'd0, 3'd0, 1'b0, 1'b0);
      mrx_c0 = 8'b00_1_00_0_01; mrx_c1 = 8'd6; mrx_c2 = 8'd3; mrx_c3 = 8'd0;
      fifo[0] = 9'h0DE; fifo[1] = 9'h0AD; fifo[2] = 9'h0BE; fifo[3] = 9'h0EF; fifo[4] = 9'h100;
      f_cnt = 5; mcnt = 0; meof = 0;
      mrx_cmd = 1'b1; @(posedge clk); mrx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      for (mi = 0; mi < 400 && !meof; mi = mi + 1) begin
        @(posedge clk);
        if (mrx_push) begin
          if (mrx_data[8]) meof = 1;
          else if (mcnt < 8) begin mbuf[mcnt] = mrx_data[7:0]; mcnt = mcnt + 1; end
        end
      end
      if (meof && mcnt == 4 && mbuf[0] === 8'hDE && mbuf[1] === 8'hAD && mbuf[2] === 8'hBE && mbuf[3] === 8'hEF) begin
        $display("PASS %-24s len=%0d bytes=%02X %02X %02X %02X", "MANCH_10BT_LOOPBACK", mcnt, mbuf[0], mbuf[1], mbuf[2], mbuf[3]);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s meof=%0d len=%0d bytes=%02X %02X %02X %02X", "MANCH_10BT_LOOPBACK", meof, mcnt, mbuf[0], mbuf[1], mbuf[2], mbuf[3]);
        failed = failed + 1;
      end
    end

    // 13: CAN mode (NRZ + explicit same-level x5 stuffing + preset 000 CRC-15 0x4599)
    begin : blk_can
      integer ci;
      reset_all(8'b10_0_00_1_00, 8'd4, 8'd12, 8'b0_0_0_0_0_0_0_0, 3'b000, 1'b0, 1'b0);
      fifo[0] = 9'h0DF; fifo[1] = 9'h0AD; fifo[2] = 9'h0BE; fifo[3] = 9'h0EF; fifo[4] = 9'h100;
      f_cnt = 5;
      rx_cmd = 1'b1; @(posedge clk); rx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      for (ci = 0; ci < 900 && rx_cnt < 4; ci = ci + 1) @(posedge clk);
      repeat (2) @(posedge clk);
      if (rx_cnt >= 4 && rx_buf[0] === 8'hDF && rx_buf[1] === 8'hAD && rx_buf[2] === 8'hBE && rx_buf[3] === 8'hEF) begin
        $display("PASS %-24s bytes=%02X %02X %02X %02X", "CAN_SAME_STF_PAYLOAD", rx_buf[0], rx_buf[1], rx_buf[2], rx_buf[3]);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s len=%0d bytes=%02X %02X %02X %02X", "CAN_SAME_STF_PAYLOAD", rx_cnt, rx_buf[0], rx_buf[1], rx_buf[2], rx_buf[3]);
        failed = failed + 1;
      end
    end

    // 14: J_POL=1 (USB LS polarity: J=0, K=1) NRZI-Space + SE0
    check_se0_residue("USB_JPOL1_LS_SE0", 8'b01_1_01_1_10, 8'd5, 8'd8, 8'b1_0_1_0_1_0_0_0, 3'b011, 8'h80, 8'hFF, 8'h5A, 8'hA5, 6, 32'h0000_B001, 32'h0000_FFFF, 1'b0);

    // 15: PHY_CRC extended sources (01=live rx_sig, 10=crc_ext_bit) + CHECK + ST_CRC_BYTE (preset 010 IEEE-32)
    begin : blk_crc_ext
      reg [31:0] ref_c;
      reset_all(8'b00_1_10_1_00, 8'd4, 8'd8, 8'b1_0_0_0_0_0_0_0, 3'b011, 1'b1, 1'b0);
      tx_sub = 3'b010;
      tx_arg = 5'b00001; @(negedge clk); tx_cmd = 1'b1; @(posedge clk); @(negedge clk); tx_cmd = 1'b0;
      tx_arg = 5'b00100; @(negedge clk); tx_cmd = 1'b1; @(posedge clk); @(negedge clk); tx_cmd = 1'b0;
      ref_c = (32'hFFFF_FFFF >> 1);
      tx_crc_ext_bit = 1'b1;
      tx_arg = 5'b01000; @(negedge clk); tx_cmd = 1'b1; @(posedge clk); @(negedge clk); tx_cmd = 1'b0;
      ref_c = (ref_c >> 1) ^ ((ref_c[0] ^ 1'b1) ? 32'hEDB8_8320 : 32'd0);
      tx_arg = 5'b10000; @(negedge clk); tx_cmd = 1'b1; @(posedge clk); @(negedge clk); tx_cmd = 1'b0;
      if (tx_crc_val === ref_c && tx_crc_err === 1'b1) begin
        $display("PASS %-24s crc=0x%08X err=%b", "PHY_CRC_SRC_AND_RES", tx_crc_val, tx_crc_err);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s crc=0x%08X(exp 0x%08X) err=%b", "PHY_CRC_SRC_AND_RES", tx_crc_val, ref_c, tx_crc_err);
        failed = failed + 1;
      end
    end

    // 16: ST_CRC_BYTE (8 cycles, CRC-32/IEEE)
    begin : blk_crc_byte
      reg [31:0] ref_c;
      reg [7:0]  by;
      integer    bi, cyc;
      reset_all(8'b00_1_10_1_00, 8'd4, 8'd8, 8'b1_0_0_0_0_0_0_0, 3'b011, 1'b0, 1'b0);
      by = 8'hA5;
      fifo[0] = {1'b0, by}; f_cnt = 1; f_rd = 0;
      ref_c = 32'hFFFF_FFFF;
      for (bi = 0; bi < 8; bi = bi + 1)
        ref_c = (ref_c >> 1) ^ (((ref_c[0] ^ by[bi]) != 1'b0) ? 32'hEDB8_8320 : 32'd0);
      tx_sub = 3'b010;
      tx_arg = 5'b00001; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0; @(posedge clk);
      tx_arg = 5'b01100; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      cyc = 0;
      while (tx_busy && cyc < 16) begin @(posedge clk); cyc = cyc + 1; end
      if (cyc == 8 && tx_crc_val === ref_c) begin
        $display("PASS %-24s cyc=%0d crc=0x%08X", "ST_CRC_BYTE_8CYC", cyc, tx_crc_val);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s cyc=%0d(exp 8) crc=0x%08X(exp 0x%08X)", "ST_CRC_BYTE_8CYC", cyc, tx_crc_val, ref_c);
        failed = failed + 1;
      end
    end

    // 17: PHY_SPECIAL arg=3..8 + latched cmd_arg stability
    begin : blk_special_ext
      integer s_cyc, ok_cnt, arg_i, exp_bits, se0_c, j_c;
      ok_cnt = 0;
      reset_all(8'b00_1_00_0_10, 8'd3, 8'd8, 8'b0_0_0_0_1_0_0_0, 3'd0, 1'b0, 1'b1); // J_POL=1
      tx_sub = 3'b011;
      tx_arg = 5'd3; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      s_cyc = 0;
      for (arg_i = 0; arg_i < 10; arg_i = arg_i + 1) begin @(posedge clk); if (oe && tx_d === 1'b1 && side0 === 1'b0) s_cyc = s_cyc + 1; end
      if (s_cyc == 2) ok_cnt = ok_cnt + 1;
      tx_arg = 5'd4; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      s_cyc = 0;
      for (arg_i = 0; arg_i < 10; arg_i = arg_i + 1) begin @(posedge clk); if (oe && tx_d === 1'b0 && side0 === 1'b1) s_cyc = s_cyc + 1; end
      if (s_cyc == 2) ok_cnt = ok_cnt + 1;
      for (arg_i = 5; arg_i <= 7; arg_i = arg_i + 1) begin
        exp_bits = (arg_i == 5) ? 1 : ((arg_i == 6) ? 10 : 8);
        tx_arg = arg_i[4:0]; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
        s_cyc = 0;
        while (tx_busy && s_cyc < 60) begin @(posedge clk); if (oe && tx_d === 1'b0 && side0 === 1'b0) s_cyc = s_cyc + 1; end
        if (s_cyc == exp_bits * 3 - 1) ok_cnt = ok_cnt + 1;
      end
      tx_arg = 5'd8; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      tx_arg = 5'd2; // mutate mid-symbol
      se0_c = 0; j_c = 0;
      while (tx_busy && (se0_c + j_c) < 20) begin
        @(posedge clk);
        if (oe && tx_d === 1'b0 && side0 === 1'b0) se0_c = se0_c + 1;
        else if (oe && tx_d === 1'b0 && side0 === 1'b1) j_c = j_c + 1;
      end
      if (se0_c == 6 && j_c == 2) ok_cnt = ok_cnt + 1;
      if (ok_cnt == 6) begin
        $display("PASS %-24s all_6_symbols_exact", "PHY_SPECIAL_EXT_3_8");
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s ok=%0d/6 (eop se0=%0d j=%0d)", "PHY_SPECIAL_EXT_3_8", ok_cnt, se0_c, j_c);
        failed = failed + 1;
      end
    end

    // 18: Bit-time RX idle timeout (always bit-times in v2)
    begin : blk_to_bit
      integer ti;
      reset_all(8'b00_1_00_0_00, 8'd6, 8'd5, 8'd0, 3'd0, 1'b0, 1'b0);
      rx_cmd = 1'b1; @(posedge clk); rx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      idle_dp = 1'b1; @(posedge clk); idle_dp = 1'b0;
      for (ti = 0; ti < 80 && !got_eof; ti = ti + 1) @(posedge clk);
      if (got_eof && ti >= 25 && ti <= 45) begin
        $display("PASS %-24s cycles=%0d", "RX_TO_BIT_MODE", ti);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s got_eof=%0d cycles=%0d", "RX_TO_BIT_MODE", got_eof, ti);
        failed = failed + 1;
      end
    end

    // 19: RX stuff-error / abort flag distinguish
    begin : blk_stuff_err
      integer si;
      reset_all(8'b01_1_00_0_00, 8'd4, 8'd20, 8'd0, 3'd0, 1'b0, 1'b0); // NRZ + stuff_ones x6
      rx_cmd = 1'b1; @(posedge clk); rx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      idle_dp = 1'b1;
      for (si = 0; si < 80 && !got_eof; si = si + 1) @(posedge clk);
      if (got_eof && eof_status[6] === 1'b1 && rx_arb_lost === 1'b1) begin
        $display("PASS %-24s status=0x%02X", "RX_STUFF_ERR_ABORT", eof_status);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s got_eof=%0d status=0x%02X arb=%b", "RX_STUFF_ERR_ABORT", got_eof, eof_status, rx_arb_lost);
        failed = failed + 1;
      end
    end

    // 20: NRZI-Mark (mode=11) + preset 001 CRC-16 + SE0
    check_se0_residue("NRZI_MARK_CRC16_SE0", 8'b01_1_01_1_11, 8'd5, 8'd8, 8'b1_0_1_0_0_0_0_0, 3'b011, 8'h81, 8'h5A, 8'hA5, 8'hC3, 6, 32'h0000_B001, 32'h0000_FFFF, 1'b0);

    // 21: Soft-sync DPLL (phy_cfg3[6] = 1)
    check_se0_residue("RX_SOFT_SYNC_DPLL", 8'b01_1_01_1_10, 8'd5, 8'd8, 8'b1_1_1_0_0_0_0_0, 3'b011, 8'h80, 8'hFF, 8'h5A, 8'hA5, 6, 32'h0000_B001, 32'h0000_FFFF, 1'b0);

    // 22: Preset 011 CRC-16/CCITT/XMODEM (normal, zero-xorout -> HW zero-residue check PASS)
    check_residue("CRC16_XMODEM_HW_OK", 8'b00_0_11_1_00, 8'd4, 8'd12, 8'b0_0_0_0_0_0_0_0, 3'b000, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 6, 32'h0000_0000, 1'b1, 1'b0);

    // 23: Preset 100 CRC-5-USB (11-bit token ref check via PHY_CRC)
    begin : blk_crc5
      reg [4:0] ref5;
      integer b5;
      reg [10:0] tok;
      reset_all(8'b00_1_00_1_00, 8'd4, 8'd8, 8'b1_0_0_0_0_0_0_0, 3'b111, 1'b0, 1'b0);
      tok = 11'h53A;
      ref5 = 5'h1F;
      tx_sub = 3'b010;
      tx_arg = 5'b00001; @(negedge clk); tx_cmd = 1'b1; @(posedge clk); @(negedge clk); tx_cmd = 1'b0;
      for (b5 = 0; b5 < 11; b5 = b5 + 1) begin
        tx_arg = {3'b000, tok[b5], 1'b0};
        @(negedge clk); tx_cmd = 1'b1; @(posedge clk); @(negedge clk); tx_cmd = 1'b0;
        ref5 = (ref5 >> 1) ^ (((ref5[0] ^ tok[b5]) != 1'b0) ? 5'h14 : 5'h00);
      end
      if (tx_crc_val[4:0] === ref5 && tx_crc_val[31:5] === 27'd0) begin
        $display("PASS %-24s crc5=0x%02X", "CRC5_USB_TOKEN", tx_crc_val[4:0]);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s crc5=0x%08X(exp 0x%02X)", "CRC5_USB_TOKEN", tx_crc_val, ref5);
        failed = failed + 1;
      end
    end

    $display("SUMMARY: %0d passed, %0d failed", passed, failed);
    if (failed != 0) $fatal(1, "hs_phy_tb failed");
    $finish;
  end
endmodule
