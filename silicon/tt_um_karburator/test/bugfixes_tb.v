/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Targeted unit tests for RTL review functional fixes:
 *   A. Back-to-back PULL at CLK_DIV=0 advances FIFO head without dropping bytes
 *   C. hs_phy ST_SPECIAL SE0 duration works for bit_div >= 128 (no 8-bit overflow)
 *   D. hs_phy ST_RX_BIT skips sampling on the EOF timeout cycle
 */

`timescale 1ns/1ps
`default_nettype none

module bugfixes_tb;
  reg clk = 1'b0;
  always #8.333 clk = ~clk;

  reg rst_n = 1'b0;
  integer errors = 0;

  // ---------------------------------------------------------------------------
  // Test A: Back-to-back PULL at CLK_DIV=0
  // ---------------------------------------------------------------------------
  reg        c_run = 1'b0;
  wire [7:0] c_pc;
  wire       c_ren;
  reg [15:0] c_imem [0:7];
  reg [15:0] c_rdata = 16'd0;
  wire       c_tx_pop;
  reg  [8:0] fifo [0:7];
  reg  [2:0] f_rd = 3'd0;
  reg  [2:0] f_wr = 3'd0;
  wire       f_empty = (f_rd == f_wr);
  wire [8:0] f_head = fifo[f_rd];

  // Minimal CSR control for core test
  reg       c_csr_wr = 1'b0;
  reg [4:0] c_csr_addr = 5'd0;
  reg [7:0] c_csr_wdata = 8'd0;
  wire [7:0] c_csr_rdata;

  core u_core (
      .clk            (clk),
      .rst_n          (rst_n),
      .core_run       (c_run),
      .core_irq_set   (),
      .core_halted    (),
      .ts_val         (16'd0),
      .imem_pc        (c_pc),
      .imem_ren       (c_ren),
      .imem_rdata     (c_rdata),
      .buf_tx_pop     (c_tx_pop),
      .buf_tx_data    (f_head),
      .buf_tx_empty   (f_empty),
      .buf_tx_full    (1'b0),
      .buf_tx_free    (7'd16),
      .buf_rx_push    (),
      .buf_rx_data    (),
      .buf_rx_empty   (1'b1),
      .buf_rx_full    (1'b0),
      .buf_rx_used    (7'd0),
      .rx_in          (1'b0),
      .aux_in         (1'b0),
      .out_tx_d       (),
      .out_side       (),
      .out_oe         (),
      .cfg_buf_split  (),
      .cfg_buf_dir    (),
      .cfg_buf_borrow (),
      .cfg_imem_chain (),
      .cfg_pin_in_sel (),
      .cfg_irq_wm     (),
      .csr_wr         (c_csr_wr),
      .csr_rd         (1'b0),
      .csr_addr       (c_csr_addr),
      .csr_wdata      (c_csr_wdata),
      .csr_rdata      (c_csr_rdata)
  );

  always @(posedge clk) begin
    if (c_ren) c_rdata <= c_imem[c_pc[2:0]];
    if (c_tx_pop && !f_empty) f_rd <= f_rd + 3'd1;
  end

  // ---------------------------------------------------------------------------
  // Tests C & D: hs_phy SE0 (bit_div=150) and RX EOF timeout cycle
  // ---------------------------------------------------------------------------
  reg  [7:0] p_cfg0 = 8'd0, p_cfg1 = 8'd150, p_cfg2 = 8'd10, p_cfg3 = 8'd0;
  reg        p_cmd_valid = 1'b0;
  reg  [2:0] p_cmd_sub = 3'd0;
  reg  [4:0] p_cmd_arg = 5'd0;
  reg        p_rx_in = 1'b0;
  wire       p_rx_push;
  wire [8:0] p_rx_data;
  wire       p_busy;
  wire       p_oe;
  wire       p_eof;

  hs_phy u_phy (
      .clk          (clk),
      .rst_n        (rst_n),
      .phy_cfg0     (p_cfg0),
      .phy_cfg1     (p_cfg1),
      .phy_cfg2     (p_cfg2),
      .phy_cfg3     (p_cfg3),
      .cmd_valid    (p_cmd_valid),
      .cmd_sub      (p_cmd_sub),
      .cmd_arg      (p_cmd_arg),
      .tx_pop       (),
      .tx_data      (9'd0),
      .tx_empty     (1'b1),
      .rx_push      (p_rx_push),
      .rx_data      (p_rx_data),
      .rx_full      (1'b0),
      .rx_in        (p_rx_in),
      .phy_tx_d     (),
      .phy_side0    (),
      .phy_oe       (p_oe),
      .phy_busy     (p_busy),
      .phy_crc_err  (),
      .phy_arb_lost (),
      .phy_eof      (p_eof)
  );

  integer se0_cycles;
  integer rx_pushes;

  initial begin
    // Program: PULL BLOCK; PULL BLOCK; MOV X, OSR; HALT
    c_imem[0] = 16'h80A0; // PULL BLOCK
    c_imem[1] = 16'h80A0; // PULL BLOCK
    c_imem[2] = 16'hA027; // MOV X, OSR
    c_imem[3] = 16'hE0E0; // HALT
    fifo[0] = 9'h011;
    fifo[1] = 9'h022;
    fifo[2] = 9'h033;
    f_wr = 3'd3;

    repeat (5) @(posedge clk);
    rst_n = 1'b1;
    repeat (2) @(posedge clk);

    // Initialize CLK_DIV = 0
    @(negedge clk);
    c_csr_wr = 1'b1; c_csr_addr = 5'h04; c_csr_wdata = 8'd0;
    @(posedge clk); @(negedge clk);
    c_csr_wr = 1'b1; c_csr_addr = 5'h05; c_csr_wdata = 8'd0;
    @(posedge clk); @(negedge clk);
    c_csr_wr = 1'b0;

    // Run Test A (assert core_run away from posedge clk so behavioural SRAM captures PC=0)
    @(negedge clk);
    c_run = 1'b1;
    repeat (15) @(posedge clk);
    if (u_core.reg_x !== 16'h2200 || (f_wr - f_rd) !== 3'd1) begin
      $display("FAIL Test A: reg_x=0x%04x (exp 0x2200), fifo_rem=%0d (exp 1)", u_core.reg_x, f_wr - f_rd);
      errors = errors + 1;
    end else begin
      $display("PASS Test A: back-to-back PULL got 0x%04x, fifo_rem=%0d", u_core.reg_x, f_wr - f_rd);
    end

    // Run Test C: SE0 with bit_div=150 -> expect ~2*150 (300) cycles of phy_oe high (299 sampled edges)
    p_cfg1 = 8'd150;
    @(negedge clk);
    p_cmd_sub = 3'b011; p_cmd_arg = 5'd1; p_cmd_valid = 1'b1;
    @(posedge clk);
    @(negedge clk);
    p_cmd_valid = 1'b0;
    se0_cycles = 0;
    repeat (400) begin
      @(posedge clk);
      if (p_oe) se0_cycles = se0_cycles + 1;
    end
    if (se0_cycles < 299 || se0_cycles > 300) begin
      $display("FAIL Test C: SE0 oe_cycles=%0d (exp 299..300 for bit_div=150)", se0_cycles);
      errors = errors + 1;
    end else begin
      $display("PASS Test C: SE0 lasted %0d cycles for bit_div=150 (no 8-bit overflow)", se0_cycles);
    end

    // Run Test D: Raw RX (mode=00) with idle_to=10, bit_div=4; drive 7 bits then hold steady to EOF
    // Ensure timeout cycle (to_cnt == idle_to) does NOT also sample an 8th bit and push a stray byte.
    p_cfg0 = 8'h00; // raw mode, no CRC
    p_cfg1 = 8'd4;
    p_cfg2 = 8'd10;
    rx_pushes = 0;
    p_rx_in = 1'b0;
    p_cmd_sub = 3'b001; p_cmd_arg = 5'd0; p_cmd_valid = 1'b1;
    @(posedge clk);
    p_cmd_valid = 1'b0;
    @(posedge clk);
    // Start edge
    p_rx_in = 1'b1;
    repeat (30) begin
      @(posedge clk);
      if (p_rx_push && !p_rx_data[8]) rx_pushes = rx_pushes + 1;
    end
    if (rx_pushes !== 0) begin
      $display("FAIL Test D: saw %0d stray data byte push(es) on EOF timeout cycle", rx_pushes);
      errors = errors + 1;
    end else begin
      $display("PASS Test D: no stray data byte pushed on EOF timeout cycle");
    end

    if (errors == 0) begin
      $display("ALL BUGFIX UNIT TESTS PASSED!");
      $finish;
    end else begin
      $display("BUGFIX UNIT TESTS FAILED with %0d error(s)", errors);
      $fatal;
    end
  end
endmodule
