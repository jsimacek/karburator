/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Compact Gray-pointer asynchronous FIFO for QSPI <-> system clock CDC.
 * DEPTH must be a power of 2 (default 4 entries x 8 bits).
 */

`default_nettype none

module qspi_cdc_fifo #(
    parameter WIDTH = 8,
    parameter ADDR_BITS = 2
) (
    // Write clock domain
    input  wire             wr_clk,
    input  wire             wr_rst_n,
    input  wire             wr_en,
    input  wire [WIDTH-1:0] wr_data,
    output wire             wr_full,

    // Read clock domain
    input  wire             rd_clk,
    input  wire             rd_rst_n,
    input  wire             rd_en,
    output wire [WIDTH-1:0] rd_data,
    output wire             rd_empty
);

  localparam DEPTH = (1 << ADDR_BITS);

  reg [WIDTH-1:0] mem [0:DEPTH-1];

  // Binary + Gray pointers (ADDR_BITS + 1 bits for full/empty distinction)
  reg  [ADDR_BITS:0] wr_bin, wr_gray;
  reg  [ADDR_BITS:0] rd_bin, rd_gray;
  reg  [ADDR_BITS:0] rd_gray_sync0, rd_gray_sync1;
  reg  [ADDR_BITS:0] wr_gray_sync0, wr_gray_sync1;

  function [ADDR_BITS:0] bin2gray;
    input [ADDR_BITS:0] b;
    begin
      bin2gray = b ^ (b >> 1);
    end
  endfunction

  wire [ADDR_BITS:0] wr_bin_next  = wr_bin + {{ADDR_BITS{1'b0}}, (wr_en && !wr_full)};
  wire [ADDR_BITS:0] wr_gray_next = bin2gray(wr_bin_next);
  wire [ADDR_BITS:0] rd_bin_next  = rd_bin + {{ADDR_BITS{1'b0}}, (rd_en && !rd_empty)};
  wire [ADDR_BITS:0] rd_gray_next = bin2gray(rd_bin_next);

  assign wr_full  = (wr_gray == {~rd_gray_sync1[ADDR_BITS:ADDR_BITS-1], rd_gray_sync1[ADDR_BITS-2:0]});
  assign rd_empty = (rd_gray == wr_gray_sync1);
  assign rd_data  = mem[rd_bin[ADDR_BITS-1:0]];

  // Write domain
  integer k;
  always @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
      wr_bin        <= {(ADDR_BITS+1){1'b0}};
      wr_gray       <= {(ADDR_BITS+1){1'b0}};
      rd_gray_sync0 <= {(ADDR_BITS+1){1'b0}};
      rd_gray_sync1 <= {(ADDR_BITS+1){1'b0}};
      for (k = 0; k < DEPTH; k = k + 1) begin
        mem[k] <= {WIDTH{1'b0}};
      end
    end else begin
      rd_gray_sync0 <= rd_gray;
      rd_gray_sync1 <= rd_gray_sync0;
      if (wr_en && !wr_full) begin
        mem[wr_bin[ADDR_BITS-1:0]] <= wr_data;
        wr_bin  <= wr_bin_next;
        wr_gray <= wr_gray_next;
      end
    end
  end

  // Read domain
  always @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
      rd_bin        <= {(ADDR_BITS+1){1'b0}};
      rd_gray       <= {(ADDR_BITS+1){1'b0}};
      wr_gray_sync0 <= {(ADDR_BITS+1){1'b0}};
      wr_gray_sync1 <= {(ADDR_BITS+1){1'b0}};
    end else begin
      wr_gray_sync0 <= wr_gray;
      wr_gray_sync1 <= wr_gray_sync0;
      if (rd_en && !rd_empty) begin
        rd_bin  <= rd_bin_next;
        rd_gray <= rd_gray_next;
      end
    end
  end

endmodule
