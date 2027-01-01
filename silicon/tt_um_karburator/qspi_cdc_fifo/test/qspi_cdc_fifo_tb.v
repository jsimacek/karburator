/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Self-checking unit testbench for src/qspi_cdc_fifo.v across 4 clock ratios:
 *   1. Slow writer (5 MHz) -> 60 MHz reader
 *   2. Fast writer (30 MHz) -> 60 MHz reader
 *   3. Beyond oversampling limit (40 MHz) -> 60 MHz reader
 *   4. Reverse direction (60 MHz writer -> 30 MHz reader)
 */

`timescale 1ns/1ps
`default_nettype none

module cdc_ratio_test #(
    parameter [191:0] NAME = "TEST",
    parameter real WR_HALF_NS = 10.0,
    parameter real RD_HALF_NS = 8.333,
    parameter integer COUNT = 64
) (
    input  wire start,
    output reg  done,
    output reg  ok
);
  reg wr_clk = 1'b0;
  reg rd_clk = 1'b0;
  always #(WR_HALF_NS) wr_clk = ~wr_clk;
  always #(RD_HALF_NS) rd_clk = ~rd_clk;

  reg        rst_n = 1'b0;
  reg        wr_en = 1'b0;
  reg  [7:0] wr_data = 8'd0;
  wire       wr_full;
  reg        rd_en = 1'b0;
  wire [7:0] rd_data;
  wire       rd_empty;

  qspi_cdc_fifo #(.WIDTH(8), .ADDR_BITS(2)) dut (
    .wr_clk(wr_clk), .wr_rst_n(rst_n), .wr_en(wr_en), .wr_data(wr_data), .wr_full(wr_full),
    .rd_clk(rd_clk), .rd_rst_n(rst_n), .rd_en(rd_en), .rd_data(rd_data), .rd_empty(rd_empty)
  );

  integer sent, recv, errs, guard;
  reg [7:0] exp_val;

  initial begin
    done = 1'b0; ok = 1'b0;
    wait (start);
    rst_n = 1'b0; #250; rst_n = 1'b1; #20;
    sent = 0; recv = 0; errs = 0; guard = 0;
    fork
      begin
        while (sent < COUNT && guard < 4000) begin
          @(negedge wr_clk);
          if (!wr_full) begin
            wr_en   = 1'b1;
            wr_data = (sent * 37 + 13) & 8'hFF;
            sent    = sent + 1;
          end else begin
            wr_en = 1'b0;
          end
        end
        @(negedge wr_clk);
        wr_en = 1'b0;
      end
      begin
        while (recv < COUNT && guard < 4000) begin
          @(negedge rd_clk);
          guard = guard + 1;
          if (!rd_empty) begin
            exp_val = (recv * 37 + 13) & 8'hFF;
            if (rd_data !== exp_val) begin
              $display("FAIL %s idx=%0d got=0x%02X exp=0x%02X", NAME, recv, rd_data, exp_val);
              errs = errs + 1;
            end
            rd_en = 1'b1;
            recv  = recv + 1;
          end else begin
            rd_en = 1'b0;
          end
        end
        @(negedge rd_clk);
        rd_en = 1'b0;
      end
    join
    ok = (recv == COUNT && errs == 0);
    if (ok) $display("PASS (%0d bytes, wr=%.1fns rd=%.1fns)", COUNT, WR_HALF_NS*2, RD_HALF_NS*2);
    else    $display("FAIL recv=%0d/%0d errs=%0d (wr=%.1fns rd=%.1fns)", recv, COUNT, errs, WR_HALF_NS*2, RD_HALF_NS*2);
    done = 1'b1;
  end
endmodule

module qspi_cdc_fifo_tb;
  reg start = 1'b0;
  wire [3:0] done, ok;

  cdc_ratio_test #(.NAME("5MHz_to_60MHz"),  .WR_HALF_NS(100.000), .RD_HALF_NS(8.333))  t0 (.start(start), .done(done[0]), .ok(ok[0]));
  cdc_ratio_test #(.NAME("30MHz_to_60MHz"), .WR_HALF_NS(16.667),  .RD_HALF_NS(8.333))  t1 (.start(start), .done(done[1]), .ok(ok[1]));
  cdc_ratio_test #(.NAME("40MHz_to_60MHz"), .WR_HALF_NS(12.500),  .RD_HALF_NS(8.333))  t2 (.start(start), .done(done[2]), .ok(ok[2]));
  cdc_ratio_test #(.NAME("60MHz_to_30MHz"), .WR_HALF_NS(8.333),   .RD_HALF_NS(16.667)) t3 (.start(start), .done(done[3]), .ok(ok[3]));

  initial begin
    #1; start = 1'b1;
    fork
      wait (&done);
      begin
        #200000;
        $display("TIMEOUT done=%b ok=%b", done, ok);
        $fatal(1, "watchdog");
      end
    join_any
    $display("SUMMARY: %0d passed, %0d failed", ok[0]+ok[1]+ok[2]+ok[3], 4-(ok[0]+ok[1]+ok[2]+ok[3]));
    if (!(&ok)) $fatal(1, "qspi_cdc_fifo_tb failed");
    $finish;
  end
endmodule
