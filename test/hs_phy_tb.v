/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Standalone self-checking unit testbench for generalized src/hs_phy.v.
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
  reg        tx_cmd, rx_cmd;
  reg  [2:0] tx_sub;
  reg  [4:0] tx_arg;
  wire       tx_pop, rx_push;
  reg  [8:0] tx_data;
  reg        tx_empty;
  wire [8:0] rx_data;
  wire       tx_d, side0, oe;
  wire       tx_busy, tx_crc_err, tx_arb_lost, tx_eof;
  wire       rx_busy, rx_crc_err, rx_arb_lost, rx_eof;

  reg        idle_dp, idle_dm;
  reg        flip_rx;
  reg        force_dom;
  wire       wire_dp = force_dom ? 1'b0 : (oe ? tx_d : idle_dp);
  wire       wire_dm = oe ? side0 : idle_dm;
  wire       rx_dp   = wire_dp ^ flip_rx;

  hs_phy #(.HAS_CRC32(1)) u_tx (
    .clk(clk), .rst_n(rst_n),
    .phy_cfg0(c0), .phy_cfg1(c1), .phy_cfg2(c2), .phy_cfg3(c3),
    .cmd_valid(tx_cmd), .cmd_sub(tx_sub), .cmd_arg(tx_arg),
    .tx_pop(tx_pop), .tx_data(tx_data), .tx_empty(tx_empty),
    .rx_push(), .rx_data(), .rx_full(1'b0),
    .rx_in(wire_dp), .aux_in(wire_dm),
    .phy_tx_d(tx_d), .phy_side0(side0), .phy_oe(oe),
    .phy_busy(tx_busy), .phy_crc_err(tx_crc_err), .phy_arb_lost(tx_arb_lost), .phy_eof(tx_eof)
  );

  hs_phy #(.HAS_CRC32(1)) u_rx (
    .clk(clk), .rst_n(rst_n),
    .phy_cfg0(c0), .phy_cfg1(c1), .phy_cfg2(c2), .phy_cfg3(c3),
    .cmd_valid(rx_cmd), .cmd_sub(3'b001), .cmd_arg(5'd0),
    .tx_pop(), .tx_data(9'd0), .tx_empty(1'b1),
    .rx_push(rx_push), .rx_data(rx_data), .rx_full(1'b0),
    .rx_in(rx_dp), .aux_in(wire_dm),
    .phy_tx_d(), .phy_side0(), .phy_oe(),
    .phy_busy(rx_busy), .phy_crc_err(rx_crc_err), .phy_arb_lost(rx_arb_lost), .phy_eof(rx_eof)
  );

  // Disabled instance check (HAS_HS_PHY=0)
  wire off_pop, off_push, off_tx, off_s0, off_oe, off_busy, off_cerr, off_arb, off_eof;
  wire [8:0] off_rdata;
  hs_phy #(.HAS_HS_PHY(0)) u_off (
    .clk(clk), .rst_n(rst_n),
    .phy_cfg0(8'hFF), .phy_cfg1(8'd4), .phy_cfg2(8'd12), .phy_cfg3(8'hFF),
    .cmd_valid(1'b1), .cmd_sub(3'b000), .cmd_arg(5'd0),
    .tx_pop(off_pop), .tx_data(9'h0AA), .tx_empty(1'b0),
    .rx_push(off_push), .rx_data(off_rdata), .rx_full(1'b0),
    .rx_in(1'b1), .aux_in(1'b1),
    .phy_tx_d(off_tx), .phy_side0(off_s0), .phy_oe(off_oe),
    .phy_busy(off_busy), .phy_crc_err(off_cerr), .phy_arb_lost(off_arb), .phy_eof(off_eof)
  );

  // HAS_CRC32=0 fallback instance (phy_cfg3[5:4]=2'b01 must fall back to legacy CRC-16)
  reg c32_cmd;
  reg [4:0] c32_arg;
  hs_phy #(.HAS_CRC32(0)) u_no_crc32 (
    .clk(clk), .rst_n(rst_n),
    .phy_cfg0(8'b00_1_0_0_1_00), .phy_cfg1(8'd4), .phy_cfg2(8'd20), .phy_cfg3(8'b0_0_01_0000),
    .cmd_valid(c32_cmd), .cmd_sub(3'b010), .cmd_arg(c32_arg),
    .tx_pop(), .tx_data(9'd0), .tx_empty(1'b1),
    .rx_push(), .rx_data(), .rx_full(1'b0),
    .rx_in(1'b0), .aux_in(1'b0),
    .phy_tx_d(), .phy_side0(), .phy_oe(),
    .phy_busy(), .phy_crc_err(), .phy_arb_lost(), .phy_eof()
  );

  // Separate-clock/div Manchester RX (mirrors 10BASE-T: TX half-bit div=3 -> RX bit div=6)
  wire mrx_push;
  wire [8:0] mrx_data;
  reg mrx_cmd;
  reg [7:0] mrx_c0, mrx_c1, mrx_c2, mrx_c3;
  hs_phy #(.HAS_CRC32(1)) u_mrx (
    .clk(clk), .rst_n(rst_n),
    .phy_cfg0(mrx_c0), .phy_cfg1(mrx_c1), .phy_cfg2(mrx_c2), .phy_cfg3(mrx_c3),
    .cmd_valid(mrx_cmd), .cmd_sub(3'b001), .cmd_arg(5'd0),
    .tx_pop(), .tx_data(9'd0), .tx_empty(1'b1),
    .rx_push(mrx_push), .rx_data(mrx_data), .rx_full(1'b0),
    .rx_in(wire_dp), .aux_in(1'b0),
    .phy_tx_d(), .phy_side0(), .phy_oe(),
    .phy_busy(), .phy_crc_err(), .phy_arb_lost(), .phy_eof()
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
    input [7:0] pc0, pc1, pc2, pc3;
    input idp, idm;
    begin
      c0 = pc0; c1 = pc1; c2 = pc2; c3 = pc3;
      idle_dp = idp; idle_dm = idm;
      flip_rx = 1'b0; force_dom = 1'b0;
      tx_cmd = 1'b0; rx_cmd = 1'b0; mrx_cmd = 1'b0; c32_cmd = 1'b0;
      tx_sub = 3'b000; tx_arg = 5'd0; c32_arg = 5'd0;
      mrx_c0 = 8'd0; mrx_c1 = 8'd1; mrx_c2 = 8'd12; mrx_c3 = 8'd0;
      f_rd = 0; f_cnt = 0; rx_cnt = 0; got_eof = 0; eof_status = 8'd0;
      rst_n = 1'b0;
      repeat (4) @(posedge clk);
      rst_n = 1'b1;
      repeat (2) @(posedge clk);
    end
  endtask

  task check_se0_pkt;
    input [191:0] name;
    input [7:0]   pc0, pc1, pc2, pc3;
    input [7:0]   b0, b1, b2, b3;
    input integer exp_len;
    input         exp_crc_err;
    input         inject_flip;
    integer i;
    begin
      reset_all(pc0, pc1, pc2, pc3, pc3[0] ? 1'b0 : 1'b1, pc3[0] ? 1'b1 : 1'b0);
      fifo[0] = {1'b0, b0}; fifo[1] = {1'b0, b1}; fifo[2] = {1'b0, b2}; fifo[3] = {1'b0, b3};
      fifo[4] = 9'h100; f_cnt = 5;
      rx_cmd = 1'b1; @(posedge clk); rx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      for (i = 0; i < 800 && !got_eof; i = i + 1) begin
        if (inject_flip && i == 60) flip_rx = 1'b1;
        else if (inject_flip && i == 66) flip_rx = 1'b0;
        @(posedge clk);
      end
      if (got_eof && rx_cnt == exp_len && eof_status[5] === exp_crc_err &&
          (exp_crc_err || (rx_buf[0] === b0 && rx_buf[1] === b1 && rx_buf[2] === b2 && rx_buf[3] === b3))) begin
        $display("PASS %-24s len=%0d status=0x%02X", name, rx_cnt, eof_status);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s got_eof=%0d len=%0d(exp %0d) status=0x%02X bytes=%02X %02X %02X %02X",
                 name, got_eof, rx_cnt, exp_len, eof_status, rx_buf[0], rx_buf[1], rx_buf[2], rx_buf[3]);
        failed = failed + 1;
      end
    end
  endtask

  task check_residue;
    input [191:0] name;
    input [7:0]   pc0, pc1, pc2, pc3;
    input         idp;
    input [7:0]   b0, b1, b2, b3;
    input integer exp_len;
    input [31:0]  exp_res;
    input         inject_flip;
    integer i;
    begin
      reset_all(pc0, pc1, pc2, pc3, idp, 1'b0);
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
      if (!inject_flip && rx_cnt == exp_len && u_rx.gen_phy.rx_crc_ok === 1'b1 && u_rx.gen_phy.crc_reg === exp_res) begin
        $display("PASS %-24s len=%0d crc_reg=0x%08X", name, rx_cnt, u_rx.gen_phy.crc_reg);
        passed = passed + 1;
      end else if (inject_flip && rx_cnt == exp_len && u_rx.gen_phy.rx_crc_ok === 1'b0) begin
        $display("PASS %-24s len=%0d error_detected crc_reg=0x%08X", name, rx_cnt, u_rx.gen_phy.crc_reg);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s len=%0d(exp %0d) ok=%b crc_reg=0x%08X(exp 0x%08X)",
                 name, rx_cnt, exp_len, u_rx.gen_phy.rx_crc_ok, u_rx.gen_phy.crc_reg, exp_res);
        failed = failed + 1;
      end
    end
  endtask

  integer k, seen_diff, saw_nlp, saw_se0;
  initial begin
    // c0 = {stuff[1:0], lsb_first, arb_loss, crc_type, crc_en, mode[1:0]}
    // c3 = {1'b0, se0_eof, crc_poly_ext[1:0], j_pol, diff_tx, inv_rx, inv_tx}

    // 1-3: USB NRZI + SE0 EOP (stuffed, bad CRC, unstuffed)
    check_se0_pkt("USB_CRC16_SE0_STF",     8'b00_1_0_0_1_10, 8'd5, 8'd38, 8'b0_1_00_0000, 8'h80, 8'hFF, 8'h5A, 8'hA5, 6, 1'b0, 1'b0);
    check_se0_pkt("USB_CRC16_SE0_BAD_CRC", 8'b00_1_0_0_1_10, 8'd5, 8'd38, 8'b0_1_00_0000, 8'h80, 8'hFF, 8'h5A, 8'hA5, 6, 1'b1, 1'b1);
    check_se0_pkt("USB_CRC16_NO_STF",      8'b01_1_0_0_1_10, 8'd5, 8'd38, 8'b0_1_00_0000, 8'h80, 8'hAD, 8'hBE, 8'hEF, 6, 1'b0, 1'b0);

    // 4-7: CRC-32 variants (IEEE 802.3 good/bad, CRC-32C w/ SE0, MPEG-2 MSB-first)
    check_residue("CRC32_IEEE_NRZ",        8'b00_1_0_0_1_00, 8'd4, 8'd48, 8'b0_0_01_0000, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 8, 32'hDEBB_20E3, 1'b0);
    check_residue("CRC32_IEEE_BAD_CRC",    8'b00_1_0_0_1_00, 8'd4, 8'd48, 8'b0_0_01_0000, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 8, 32'hDEBB_20E3, 1'b1);
    check_se0_pkt("CRC32C_NRZI_SE0",       8'b01_1_0_0_1_10, 8'd5, 8'd60, 8'b0_1_10_0000, 8'h80, 8'hAD, 8'hBE, 8'hEF, 8, 1'b0, 1'b0);
    check_residue("CRC32_MPEG2_MSB",       8'b00_0_0_0_1_00, 8'd4, 8'd48, 8'b0_0_11_0000, 1'b0, 8'hDF, 8'hAD, 8'hBE, 8'hEF, 8, 32'h0000_0000, 1'b0);

    // 8: Orthogonal INV_TX + INV_RX with CRC-32C + SE0
    check_se0_pkt("INV_TX_RX_CRC32C",      8'b01_1_0_0_1_10, 8'd5, 8'd38, 8'b0_1_10_0011, 8'h80, 8'h55, 8'hAA, 8'h12, 8, 1'b0, 1'b0);

    // 9: Arbitration loss detection in NRZ mode (dominant 0 forces arb_lost)
    reset_all(8'b00_0_1_1_1_00, 8'd4, 8'd48, 8'b0_0_00_0000, 1'b1, 1'b0);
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

    // 10: DIFF_TX_EN in NRZ mode (side0 == ~tx_d once registered in ST_TX_BIT)
    reset_all(8'b01_1_0_0_0_00, 8'd3, 8'd24, 8'b0_0_00_0100, 1'b0, 1'b0);
    fifo[0] = 9'h05A; fifo[1] = 9'h100; f_cnt = 2;
    seen_diff = 1;
    tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
    for (k = 0; k < 20; k = k + 1) begin
      @(posedge clk);
      if (oe && u_tx.gen_phy.state == 4'd2 && u_tx.gen_phy.div_cnt != 8'd2 && side0 !== ~tx_d)
        seen_diff = 0;
    end
    if (seen_diff) begin
      $display("PASS %-24s", "DIFF_TX_NRZ");
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s", "DIFF_TX_NRZ");
      failed = failed + 1;
    end

    // 11: PHY_SPECIAL NLP (arg=0, 6 cycles) & SE0 (arg=1, 2*bit_div cycles)
    reset_all(8'b00_0_0_0_0_01, 8'd4, 8'd20, 8'b0_0_00_0000, 1'b0, 1'b0);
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

    // 12: HAS_HS_PHY=0 outputs stay zero
    if ({off_pop, off_push, off_tx, off_s0, off_oe, off_busy, off_cerr, off_arb, off_eof, off_rdata} === 18'd0) begin
      $display("PASS %-24s", "PARAM_HAS_HS_PHY_0");
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s", "PARAM_HAS_HS_PHY_0");
      failed = failed + 1;
    end

    // 13: Manchester (10BASE-T) TX->RX loopback (TX half-bit div=3, RX full-bit div=6)
    begin : blk_manch
      reg [7:0] mbuf [0:7];
      integer mcnt, meof, mi;
      reset_all(8'b00_1_0_0_0_01, 8'd3, 8'd24, 8'd0, 1'b0, 1'b0);
      mrx_c0 = 8'b00_1_0_0_0_01; mrx_c1 = 8'd6; mrx_c2 = 8'd18; mrx_c3 = 8'd0;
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

    // 14: CAN mode (mode=11, auto same-level x5 stuffing, CRC-15 0x4599)
    begin : blk_can
      integer ci;
      reset_all(8'b00_0_0_1_1_11, 8'd4, 8'd48, 8'd0, 1'b0, 1'b0);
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

    // 15: Bypass / Raw NRZ (mode=00, crc_en=0, stuff=off)
    begin : blk_raw
      integer ri;
      reset_all(8'b01_1_0_0_0_00, 8'd4, 8'd48, 8'd0, 1'b0, 1'b0);
      fifo[0] = 9'h0DF; fifo[1] = 9'h055; fifo[2] = 9'h0AA; fifo[3] = 9'h0C3; fifo[4] = 9'h100;
      f_cnt = 5;
      rx_cmd = 1'b1; @(posedge clk); rx_cmd = 1'b0;
      repeat (2) @(posedge clk);
      tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0;
      for (ri = 0; ri < 600 && rx_cnt < 4; ri = ri + 1) @(posedge clk);
      repeat (2) @(posedge clk);
      if (rx_cnt >= 4 && rx_buf[0] === 8'hDF && rx_buf[1] === 8'h55 && rx_buf[2] === 8'hAA && rx_buf[3] === 8'hC3) begin
        $display("PASS %-24s bytes=%02X %02X %02X %02X", "RAW_NRZ_BYPASS", rx_buf[0], rx_buf[1], rx_buf[2], rx_buf[3]);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s len=%0d bytes=%02X %02X %02X %02X", "RAW_NRZ_BYPASS", rx_cnt, rx_buf[0], rx_buf[1], rx_buf[2], rx_buf[3]);
        failed = failed + 1;
      end
    end

    // 16: PHY_CRC manual command (cmd_sub=3'b010: init + single-bit feed)
    reset_all(8'b00_1_0_0_1_00, 8'd4, 8'd20, 8'b0_0_01_0000, 1'b0, 1'b0); // CRC-32/IEEE
    tx_sub = 3'b010; tx_arg = 5'b00001; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0; @(posedge clk);
    if (u_tx.gen_phy.crc_reg === 32'hFFFF_FFFF) begin
      tx_arg = 5'b00000; tx_cmd = 1'b1; @(posedge clk); tx_cmd = 1'b0; @(posedge clk); // feed bit 0
      if (u_tx.gen_phy.crc_reg === (32'h7FFF_FFFF ^ 32'hEDB8_8320)) begin
        $display("PASS %-24s crc_reg=0x%08X", "PHY_CRC_MANUAL_CMD", u_tx.gen_phy.crc_reg);
        passed = passed + 1;
      end else begin
        $display("FAIL %-24s feed got 0x%08X", "PHY_CRC_MANUAL_CMD", u_tx.gen_phy.crc_reg);
        failed = failed + 1;
      end
    end else begin
      $display("FAIL %-24s init got 0x%08X", "PHY_CRC_MANUAL_CMD", u_tx.gen_phy.crc_reg);
      failed = failed + 1;
    end

    // 17: HAS_CRC32=0 fallback (phy_cfg3[5:4]=2'b01 falls back to legacy CRC-16 init 0xFFFF)
    c32_arg = 5'b00001; c32_cmd = 1'b1; @(posedge clk); c32_cmd = 1'b0; @(posedge clk);
    if (u_no_crc32.gen_phy.crc_reg === 32'h0000_FFFF) begin
      $display("PASS %-24s crc_reg=0x%08X", "PARAM_HAS_CRC32_0", u_no_crc32.gen_phy.crc_reg);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s crc_reg=0x%08X(exp 0x0000FFFF)", "PARAM_HAS_CRC32_0", u_no_crc32.gen_phy.crc_reg);
      failed = failed + 1;
    end

    $display("SUMMARY: %0d passed, %0d failed", passed, failed);
    if (failed != 0) $fatal(1, "hs_phy_tb failed");
    $finish;
  end
endmodule
