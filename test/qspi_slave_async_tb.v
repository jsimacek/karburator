/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Comprehensive self-checking unit testbench for src/qspi_slave_async.v.
 * Covers ALL commands: POLL, BUF_WR (+EOF), BUF_RD, CSR_WR, CSR_RD, IMEM_WR, CTRL.
 */

`timescale 1ns/1ps
`default_nettype none

module qspi_slave_async_tb;
  reg clk = 1'b0;
  always #8.333 clk = ~clk; // 60 MHz

  reg        rst_n = 1'b1;
  reg        qspi_sclk = 1'b0;
  reg        qspi_cs_n = 1'b0;
  reg  [3:0] qspi_din = 4'd0;
  wire [3:0] qspi_dout;
  wire       qspi_rdy;

  reg  [7:0] irq_snap = 8'hA5;
  reg  [7:0] err_snap = 8'h3C;

  wire [2:0] sel_core;
  wire       buf_tx_push;
  wire [8:0] buf_tx_data;
  wire       buf_rx_pop;
  wire       buf_rd_flen_en;
  wire [6:0] buf_rd_max_len;
  wire       imem_lo_wr_en, imem_wr_en;
  wire [2:0] imem_wr_core;
  wire [5:0] imem_wr_addr;
  wire [7:0] imem_wr_byte;
  wire       csr_wr_en, csr_rd_en, csr_is_core;
  wire [2:0] csr_core;
  wire [4:0] csr_addr;
  wire [7:0] csr_wdata;
  wire [7:0] ctrl_start, ctrl_stop, ctrl_flush, ctrl_clr;

  // Simple 4-byte RX frame model (0x11, 0x22, 0x33, EOF=0x80)
  reg [8:0] rx_model [0:3];
  integer rx_rd_idx = 0;
  wire [8:0] sel_rx_data = (rx_rd_idx < 4) ? rx_model[rx_rd_idx] : 9'd0;

  qspi_slave_async dut (
    .clk(clk), .rst_n(rst_n),
    .qspi_sclk(qspi_sclk), .qspi_cs_n(qspi_cs_n),
    .qspi_din(qspi_din), .qspi_dout(qspi_dout), .qspi_rdy(qspi_rdy),
    .irq_snapshot(irq_snap), .err_snapshot(err_snap),
    .sel_core(sel_core), .buf_tx_push(buf_tx_push), .buf_tx_data(buf_tx_data), .sel_tx_full(1'b0),
    .buf_rx_pop(buf_rx_pop), .sel_rx_data(sel_rx_data), .buf_rd_flen_en(buf_rd_flen_en),
    .buf_rd_max_len(buf_rd_max_len), .sel_rx_frame_len(7'd3), .sel_rx_frame_eof(1'b1),
    .imem_lo_wr_en(imem_lo_wr_en), .imem_wr_en(imem_wr_en),
    .imem_wr_core(imem_wr_core), .imem_wr_addr(imem_wr_addr), .imem_wr_byte(imem_wr_byte),
    .csr_wr_en(csr_wr_en), .csr_rd_en(csr_rd_en),
    .csr_is_core(csr_is_core), .csr_core(csr_core), .csr_addr(csr_addr),
    .csr_wdata(csr_wdata), .csr_rdata(csr_addr == 5'h0B ? 8'h04 : 8'h7E),
    .ctrl_start_mask(ctrl_start), .ctrl_stop_mask(ctrl_stop),
    .ctrl_flush_mask(ctrl_flush), .ctrl_clr_mask(ctrl_clr)
  );

  reg [8:0] pushed [0:15];
  integer push_cnt = 0;
  reg [7:0] csr_got_data;
  reg [4:0] csr_got_addr;
  integer csr_writes = 0;
  integer imem_lo_cnt = 0, imem_hi_cnt = 0;
  reg [7:0] ctrl_got = 8'd0;

  always @(posedge clk) begin
    if (buf_tx_push && push_cnt < 16) begin
      pushed[push_cnt] <= buf_tx_data;
      push_cnt <= push_cnt + 1;
    end
    if (buf_rx_pop && rx_rd_idx < 4) rx_rd_idx <= rx_rd_idx + 1;
    if (csr_wr_en) begin
      csr_got_addr <= csr_addr;
      csr_got_data <= csr_wdata;
      csr_writes   <= csr_writes + 1;
    end
    if (imem_lo_wr_en) imem_lo_cnt <= imem_lo_cnt + 1;
    if (imem_wr_en)    imem_hi_cnt <= imem_hi_cnt + 1;
    if (ctrl_start != 8'd0) ctrl_got <= ctrl_start;
  end

  // Configurable half-period (33 ns = ~15 MHz matching cocotb!)
  integer sclk_half_ns = 33;
  task qspi_xfer_byte;
    input  [7:0] tx;
    output [7:0] rx;
    begin
      qspi_din = tx[7:4]; #(sclk_half_ns/2); rx[7:4] = qspi_dout; #(sclk_half_ns/2);
      qspi_sclk = 1'b1; #(sclk_half_ns); qspi_sclk = 1'b0;
      qspi_din = tx[3:0]; #(sclk_half_ns/2); rx[3:0] = qspi_dout; #(sclk_half_ns/2);
      qspi_sclk = 1'b1; #(sclk_half_ns); qspi_sclk = 1'b0;
    end
  endtask

  reg [7:0] rx0, rx1, rx2, rx3, rx4, rx5, rx6;
  integer passed = 0, failed = 0;

  initial begin
    rx_model[0] = 9'h011; rx_model[1] = 9'h022; rx_model[2] = 9'h033; rx_model[3] = 9'h180;
    #1; rst_n = 1'b0;
    qspi_cs_n = 1'b0;
    repeat (6) @(posedge clk);
    qspi_cs_n = 1'b1;
    rst_n = 1'b1;
    repeat (4) @(posedge clk);

    // 1. POLL
    qspi_cs_n = 1'b0; #40;
    qspi_xfer_byte(8'b000_000_00, rx0);
    qspi_xfer_byte(8'h00, rx1);
    #40; qspi_cs_n = 1'b1;
    repeat (6) @(posedge clk);
    if (rx0 === 8'hA5 && rx1 === 8'h3C) begin
      $display("PASS %-24s irq=0x%02X err=0x%02X", "POLL_IRQ_ERR", rx0, rx1);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s rx0=0x%02X(exp A5) rx1=0x%02X(exp 3C)", "POLL_IRQ_ERR", rx0, rx1);
      failed = failed + 1;
    end

    // 2. BUF_WR (+ EOF on CS_N rise)
    push_cnt = 0;
    qspi_cs_n = 1'b0; #40;
    qspi_xfer_byte(8'b001_010_10, rx0);
    qspi_xfer_byte(8'h80,         rx1);
    qspi_xfer_byte(8'hDE,         rx2);
    qspi_xfer_byte(8'hAD,         rx3);
    qspi_xfer_byte(8'hBE,         rx4);
    repeat (8) @(posedge clk);
    qspi_cs_n = 1'b1;
    repeat (8) @(posedge clk);
    if (push_cnt == 4 && pushed[0] === 9'h0DE && pushed[1] === 9'h0AD &&
        pushed[2] === 9'h0BE && pushed[3] === 9'h180) begin
      $display("PASS %-24s %0d bytes + EOF", "BUF_WR_EOF", push_cnt);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s cnt=%0d [0..3]=%03X %03X %03X %03X",
               "BUF_WR_EOF", push_cnt, pushed[0], pushed[1], pushed[2], pushed[3]);
      failed = failed + 1;
    end

    // 3. CSR_WR
    csr_writes = 0;
    qspi_cs_n = 1'b0; #40;
    qspi_xfer_byte(8'b101_001_01, rx0);
    qspi_xfer_byte(8'h07,         rx1);
    qspi_xfer_byte(8'hC3,         rx2);
    #40; qspi_cs_n = 1'b1;
    repeat (8) @(posedge clk);
    if (csr_writes == 1 && csr_got_addr === 5'h07 && csr_got_data === 8'hC3) begin
      $display("PASS %-24s addr=0x%02X data=0x%02X", "CSR_WR", csr_got_addr, csr_got_data);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s writes=%0d addr=0x%02X data=0x%02X", "CSR_WR", csr_writes, csr_got_addr, csr_got_data);
      failed = failed + 1;
    end

    // 4. CSR_RD (op=110, core=1, is_core=1, addr=0x0B -> 2 dummy bytes + 0x04)
    qspi_cs_n = 1'b0; #40;
    qspi_xfer_byte(8'b110_001_01, rx0);
    qspi_xfer_byte(8'h0B,         rx1);
    qspi_xfer_byte(8'h00,         rx2); // dummy 0
    qspi_xfer_byte(8'h00,         rx3); // dummy 1
    qspi_xfer_byte(8'h00,         rx4); // data = 0x04
    #40; qspi_cs_n = 1'b1;
    repeat (8) @(posedge clk);
    if (rx0 === 8'hA5 && rx1 === 8'h3C && rx4 === 8'h04) begin
      $display("PASS %-24s rx0=0x%02X rx1=0x%02X data=0x%02X", "CSR_RD", rx0, rx1, rx4);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s rx0..4=%02X %02X %02X %02X %02X", "CSR_RD", rx0, rx1, rx2, rx3, rx4);
      failed = failed + 1;
    end

    // 5. BUF_RD (op=010, core=1, max_len=3 -> 2 dummy bytes, hdr=0x83, data=11,22,33, status=80)
    rx_rd_idx = 0;
    qspi_cs_n = 1'b0; #40;
    qspi_xfer_byte(8'b010_001_00, rx0);
    qspi_xfer_byte(8'h03,         rx1);
    qspi_xfer_byte(8'h00,         rx2); // dummy 0
    qspi_xfer_byte(8'h00,         rx3); // dummy 1
    qspi_xfer_byte(8'h00,         rx2); // hdr = 0x83
    qspi_xfer_byte(8'h00,         rx3); // data[0] = 0x11
    qspi_xfer_byte(8'h00,         rx4); // data[1] = 0x22
    qspi_xfer_byte(8'h00,         rx5); // data[2] = 0x33
    qspi_xfer_byte(8'h00,         rx6); // status = 0x80
    #40; qspi_cs_n = 1'b1;
    repeat (8) @(posedge clk);
    if (rx2 === 8'h83 && rx3 === 8'h11 && rx4 === 8'h22 && rx5 === 8'h33 && rx6 === 8'h80) begin
      $display("PASS %-24s hdr=0x%02X data=%02X %02X %02X st=0x%02X", "BUF_RD", rx2, rx3, rx4, rx5, rx6);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s rx0..6=%02X %02X %02X %02X %02X %02X %02X",
               "BUF_RD", rx0, rx1, rx2, rx3, rx4, rx5, rx6);
      failed = failed + 1;
    end

    // 6. IMEM_WR (op=100, core=0, addr=0, 2 bytes = 1 word)
    imem_lo_cnt = 0; imem_hi_cnt = 0;
    qspi_cs_n = 1'b0; #40;
    qspi_xfer_byte(8'b100_000_00, rx0);
    qspi_xfer_byte(8'h00,         rx1);
    qspi_xfer_byte(8'hAB,         rx2);
    qspi_xfer_byte(8'hCD,         rx3);
    #40; qspi_cs_n = 1'b1;
    repeat (8) @(posedge clk);
    if (imem_lo_cnt == 1 && imem_hi_cnt == 1) begin
      $display("PASS %-24s lo=%0d hi=%0d", "IMEM_WR", imem_lo_cnt, imem_hi_cnt);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s lo=%0d hi=%0d", "IMEM_WR", imem_lo_cnt, imem_hi_cnt);
      failed = failed + 1;
    end

    // 7. CTRL START
    ctrl_got = 8'd0;
    qspi_cs_n = 1'b0; #40;
    qspi_xfer_byte(8'b111_000_00, rx0);
    qspi_xfer_byte(8'h55,         rx1);
    #40; qspi_cs_n = 1'b1;
    repeat (8) @(posedge clk);
    if (ctrl_got === 8'h55) begin
      $display("PASS %-24s mask=0x%02X", "CTRL_START", ctrl_got);
      passed = passed + 1;
    end else begin
      $display("FAIL %-24s mask=0x%02X (exp 0x55)", "CTRL_START", ctrl_got);
      failed = failed + 1;
    end

    $display("SUMMARY: %0d passed, %0d failed", passed, failed);
    if (failed != 0) $fatal(1, "qspi_slave_async_tb failed");
    $finish;
  end
endmodule
