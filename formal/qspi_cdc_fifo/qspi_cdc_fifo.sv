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


`ifdef FORMAL
  initial begin
    wr_bin        = 0;
    wr_gray       = 0;
    rd_gray_sync0 = 0;
    rd_gray_sync1 = 0;
    rd_bin        = 0;
    rd_gray       = 0;
    wr_gray_sync0 = 0;
    wr_gray_sync1 = 0;
  end

  reg f_wr_past = 1'b0;
  reg f_rd_past = 1'b0;
  reg [ADDR_BITS:0] f_prev_wr_gray = 0;
  reg [ADDR_BITS:0] f_prev_rd_gray = 0;

  always @(posedge wr_clk or negedge wr_rst_n) begin
    if (!wr_rst_n) begin
      f_wr_past <= 1'b0;
    end else begin
      // 1. Exact binary-to-Gray encoding invariant
      assert (wr_gray == (wr_bin ^ (wr_bin >> 1)));
      // 2. No overflow: when full, next write pointer MUST hold steady
      if (wr_full) assert (wr_bin_next == wr_bin);
      if (f_wr_past) begin
        // 3. CDC Metastability Safety: at most 1 bit of wr_gray changes per wr_clk edge
        assert (((wr_gray ^ f_prev_wr_gray) & ((wr_gray ^ f_prev_wr_gray) - 1'b1)) == 0);
      end
      f_prev_wr_gray <= wr_gray;
      f_wr_past      <= 1'b1;
    end
  end

  always @(posedge rd_clk or negedge rd_rst_n) begin
    if (!rd_rst_n) begin
      f_rd_past <= 1'b0;
    end else begin
      // 4. Exact binary-to-Gray encoding invariant (read domain)
      assert (rd_gray == (rd_bin ^ (rd_bin >> 1)));
      // 5. No underflow: when empty, next read pointer MUST hold steady
      if (rd_empty) assert (rd_bin_next == rd_bin);
      if (f_rd_past) begin
        // 6. CDC Metastability Safety: at most 1 bit of rd_gray changes per rd_clk edge
        assert (((rd_gray ^ f_prev_rd_gray) & ((rd_gray ^ f_prev_rd_gray) - 1'b1)) == 0);
      end
      f_prev_rd_gray <= rd_gray;
      f_rd_past      <= 1'b1;
    end
  end
`endif
endmodule
