/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Circular Buffer Pair (4 x 16x9b FF banks per core pair).
 * Area-optimized architecture:
 *   - 1 write port & 1 read port per 16x9b bank (no 4-layer write muxes or 64:1 read muxes)
 *   - Incremental frame_len/frame_eof tracker + 1-entry/cycle rescan after EOF pop
 */

`default_nettype none

module circ_buf_pair (
    input  wire       clk,
    input  wire       rst_n,

    // Configuration for Core 0 and Core 1 in the pair
    input  wire       c0_split,
    input  wire       c0_dir,      // 0 = TX, 1 = RX (combined mode)
    input  wire       c0_borrow,
    input  wire [7:0] c0_irq_wm,

    input  wire       c1_split,
    input  wire       c1_dir,
    input  wire       c1_borrow,
    input  wire [7:0] c1_irq_wm,

    // Flush controls (1-cycle atomic)
    input  wire       c0_flush,
    input  wire       c1_flush,

    // Core 0 TX/RX ports
    input  wire       c0_tx_pop,
    output wire [8:0] c0_tx_data,
    output wire       c0_tx_empty,
    output wire       c0_tx_full,
    output wire [6:0] c0_tx_free,

    input  wire       c0_rx_push,
    input  wire [8:0] c0_rx_data,
    output wire       c0_rx_empty,
    output wire       c0_rx_full,
    output wire [6:0] c0_rx_used,

    // Core 1 TX/RX ports
    input  wire       c1_tx_pop,
    output wire [8:0] c1_tx_data,
    output wire       c1_tx_empty,
    output wire       c1_tx_full,
    output wire [6:0] c1_tx_free,

    input  wire       c1_rx_push,
    input  wire [8:0] c1_rx_data,
    output wire       c1_rx_empty,
    output wire       c1_rx_full,
    output wire [6:0] c1_rx_used,

    // QSPI Host ports
    input  wire       qspi_c0_tx_push,
    input  wire [8:0] qspi_c0_tx_data,
    input  wire       qspi_c0_rx_pop,
    output wire [8:0] qspi_c0_rx_data,
    input  wire [6:0] qspi_c0_max_len,
    output wire [6:0] qspi_c0_frame_len,
    output wire       qspi_c0_frame_eof,

    input  wire       qspi_c1_tx_push,
    input  wire [8:0] qspi_c1_tx_data,
    input  wire       qspi_c1_rx_pop,
    output wire [8:0] qspi_c1_rx_data,
    input  wire [6:0] qspi_c1_max_len,
    output wire [6:0] qspi_c1_frame_len,
    output wire       qspi_c1_frame_eof,

    // Watermark IRQ outputs
    output wire       c0_buf_irq,
    output wire       c1_buf_irq
);

  // 4 x 16x9b FF banks
  reg [8:0] bank0 [0:15];
  reg [8:0] bank1 [0:15];
  reg [8:0] bank2 [0:15];
  reg [8:0] bank3 [0:15];

  // Pointer & count state: Core 0 flexible (up to 64), Core 1 flexible on bank2/3 (0/32, 16/16, 32/0)
  reg [5:0] tx0_wr, tx0_rd;
  reg [6:0] tx0_cnt;

  reg [5:0] rx0_wr, rx0_rd;
  reg [6:0] rx0_cnt;

  reg [4:0] tx1_wr, tx1_rd;
  reg [5:0] tx1_cnt;

  reg [4:0] rx1_wr, rx1_rd;
  reg [5:0] rx1_cnt;

  // Incremental frame tracker state for RX0 & RX1
  reg [6:0] rx0_flen;
  reg       rx0_feof;
  reg       rx0_rescan;
  reg [6:0] rx0_scan_idx;

  reg [5:0] rx1_flen;
  reg       rx1_feof;
  reg       rx1_rescan;
  reg [5:0] rx1_scan_idx;

  wire _unused_c1_cfg = &{c1_borrow, 1'b0};

  // Depths (Core 0: 16/32/64; Core 1: 16/32 on bank2/3)
  wire [6:0] tx0_depth = !c0_split ? (c0_borrow ? 7'd64 : 7'd32) : (c0_borrow ? 7'd32 : 7'd16);
  wire [6:0] rx0_depth = !c0_split ? (c0_borrow ? 7'd64 : 7'd32) : (c0_borrow ? 7'd32 : 7'd16);
  wire [5:0] tx1_depth = !c1_split ? 6'd32 : 6'd16;
  wire [5:0] rx1_depth = !c1_split ? 6'd32 : 6'd16;

  // Active enables
  wire tx0_en = c0_split || !c0_dir;
  wire rx0_en = c0_split ||  c0_dir;
  wire tx1_en = !c0_borrow && (c1_split || !c1_dir);
  wire rx1_en = !c0_borrow && (c1_split ||  c1_dir);

  // Status outputs
  assign c0_tx_empty = !tx0_en || (tx0_cnt == 7'd0);
  assign c0_tx_full  = !tx0_en || (tx0_cnt >= tx0_depth);
  assign c0_tx_free  = tx0_en ? (tx0_depth - tx0_cnt) : 7'd0;

  assign c0_rx_empty = !rx0_en || (rx0_cnt == 7'd0);
  assign c0_rx_full  = !rx0_en || (rx0_cnt >= rx0_depth);
  assign c0_rx_used  = rx0_en ? rx0_cnt : 7'd0;

  assign c1_tx_empty = !tx1_en || (tx1_cnt == 6'd0);
  assign c1_tx_full  = !tx1_en || (tx1_cnt >= tx1_depth);
  assign c1_tx_free  = tx1_en ? {1'b0, (tx1_depth - tx1_cnt)} : 7'd0;

  assign c1_rx_empty = !rx1_en || (rx1_cnt == 6'd0);
  assign c1_rx_full  = !rx1_en || (rx1_cnt >= rx1_depth);
  assign c1_rx_used  = rx1_en ? {1'b0, rx1_cnt} : 7'd0;

  // Watermark IRQs
  assign c0_buf_irq = (c0_irq_wm != 8'd0) && (
                        (rx0_en && ({1'b0, c0_rx_used} >= c0_irq_wm)) ||
                        (!rx0_en && tx0_en && ({1'b0, c0_tx_free} >= c0_irq_wm))
                      );
  assign c1_buf_irq = (c1_irq_wm != 8'd0) && (
                        (rx1_en && ({1'b0, c1_rx_used} >= c1_irq_wm)) ||
                        (!rx1_en && tx1_en && ({1'b0, c1_tx_free} >= c1_irq_wm))
                      );

  // Push / Pop effective strobes
  wire tx0_do_push = tx0_en && qspi_c0_tx_push && (tx0_cnt < tx0_depth);
  wire tx0_do_pop  = tx0_en && c0_tx_pop && (tx0_cnt != 7'd0);

  wire rx0_do_push = rx0_en && c0_rx_push && (rx0_cnt < rx0_depth);
  wire rx0_do_pop  = rx0_en && qspi_c0_rx_pop && (rx0_cnt != 7'd0);

  wire tx1_do_push = tx1_en && qspi_c1_tx_push && (tx1_cnt < tx1_depth);
  wire tx1_do_pop  = tx1_en && c1_tx_pop && (tx1_cnt != 6'd0);

  wire rx1_do_push = rx1_en && c1_rx_push && (rx1_cnt < rx1_depth);
  wire rx1_do_pop  = rx1_en && qspi_c1_rx_pop && (rx1_cnt != 6'd0);

  wire [5:0] tx0_mask = tx0_depth[5:0] - 6'd1;
  wire [5:0] rx0_mask = rx0_depth[5:0] - 6'd1;
  wire [4:0] tx1_mask = tx1_depth[4:0] - 5'd1;
  wire [4:0] rx1_mask = rx1_depth[4:0] - 5'd1;

  // Address mapping helpers (Core 0: bank0/1 + borrowed bank2/3; Core 1: fixed bank2/3)
  function [5:0] map_rx0;
    input [5:0] ptr;
    input       split;
    input       borrow;
    begin
      if (!split)      map_rx0 = ptr;
      else if (borrow) map_rx0 = {2'd2 + {1'b0, ptr[4]}, ptr[3:0]};
      else             map_rx0 = {2'd1, ptr[3:0]};
    end
  endfunction

  wire [5:0] tx0_wr_ba = tx0_wr;
  wire [5:0] rx0_wr_ba = map_rx0(rx0_wr, c0_split, c0_borrow);
  wire [5:0] tx0_rd_ba = tx0_rd;
  wire [5:0] rx0_rd_ba = map_rx0(rx0_rescan ? ((rx0_rd + rx0_scan_idx[5:0]) & rx0_mask) : rx0_rd, c0_split, c0_borrow);
  wire [4:0] rx1_rd_eff = rx1_rescan ? ((rx1_rd + rx1_scan_idx[4:0]) & rx1_mask) : rx1_rd;
  wire       rx1_rd_b3  = c1_split || rx1_rd_eff[4];

  // Read mux per bank (bank0/1: Core 0 only; bank2/3: Core 1 or borrowed Core 0)
  wire [3:0] b0_raddr = (rx0_en && rx0_rd_ba[5:4] == 2'd0) ? rx0_rd_ba[3:0] : tx0_rd_ba[3:0];
  wire [3:0] b1_raddr = (tx0_en && tx0_rd_ba[5:4] == 2'd1) ? tx0_rd_ba[3:0] : rx0_rd_ba[3:0];
  wire [3:0] b2_raddr = c0_borrow ? ((rx0_en && rx0_rd_ba[5:4] == 2'd2) ? rx0_rd_ba[3:0] : tx0_rd_ba[3:0])
                                  : ((rx1_en && !rx1_rd_b3) ? rx1_rd_eff[3:0] : tx1_rd[3:0]);
  wire [3:0] b3_raddr = c0_borrow ? ((tx0_en && tx0_rd_ba[5:4] == 2'd3) ? tx0_rd_ba[3:0] : rx0_rd_ba[3:0])
                                  : ((tx1_en && tx1_rd[4]) ? tx1_rd[3:0] : rx1_rd_eff[3:0]);

  wire [8:0] b0_rdata = bank0[b0_raddr];
  wire [8:0] b1_rdata = bank1[b1_raddr];
  wire [8:0] b2_rdata = bank2[b2_raddr];
  wire [8:0] b3_rdata = bank3[b3_raddr];

  function [8:0] pick_bank;
    input [1:0] sel;
    input [8:0] d0, d1, d2, d3;
    begin
      case (sel)
        2'd0: pick_bank = d0;
        2'd1: pick_bank = d1;
        2'd2: pick_bank = d2;
        2'd3: pick_bank = d3;
      endcase
    end
  endfunction

  assign c0_tx_data      = pick_bank(tx0_rd_ba[5:4], b0_rdata, b1_rdata, b2_rdata, b3_rdata);
  assign qspi_c0_rx_data = pick_bank(rx0_rd_ba[5:4], b0_rdata, b1_rdata, b2_rdata, b3_rdata);
  assign c1_tx_data      = tx1_rd[4] ? b3_rdata : b2_rdata;
  assign qspi_c1_rx_data = rx1_rd_b3 ? b3_rdata : b2_rdata;

  // Single write port mux per bank
  reg       b0_wen, b1_wen, b2_wen, b3_wen;
  reg [3:0] b0_waddr, b1_waddr, b2_waddr, b3_waddr;
  reg [8:0] b0_wdata, b1_wdata, b2_wdata, b3_wdata;

  always @(*) begin
    b0_wen = 1'b0; b0_waddr = 4'd0; b0_wdata = 9'd0;
    b1_wen = 1'b0; b1_waddr = 4'd0; b1_wdata = 9'd0;
    b2_wen = 1'b0; b2_waddr = 4'd0; b2_wdata = 9'd0;
    b3_wen = 1'b0; b3_waddr = 4'd0; b3_wdata = 9'd0;

    if (tx0_do_push) begin
      case (tx0_wr_ba[5:4])
        2'd0: begin b0_wen = 1'b1; b0_waddr = tx0_wr_ba[3:0]; b0_wdata = qspi_c0_tx_data; end
        2'd1: begin b1_wen = 1'b1; b1_waddr = tx0_wr_ba[3:0]; b1_wdata = qspi_c0_tx_data; end
        2'd2: begin b2_wen = 1'b1; b2_waddr = tx0_wr_ba[3:0]; b2_wdata = qspi_c0_tx_data; end
        2'd3: begin b3_wen = 1'b1; b3_waddr = tx0_wr_ba[3:0]; b3_wdata = qspi_c0_tx_data; end
      endcase
    end
    if (rx0_do_push) begin
      case (rx0_wr_ba[5:4])
        2'd0: begin b0_wen = 1'b1; b0_waddr = rx0_wr_ba[3:0]; b0_wdata = c0_rx_data; end
        2'd1: begin b1_wen = 1'b1; b1_waddr = rx0_wr_ba[3:0]; b1_wdata = c0_rx_data; end
        2'd2: begin b2_wen = 1'b1; b2_waddr = rx0_wr_ba[3:0]; b2_wdata = c0_rx_data; end
        2'd3: begin b3_wen = 1'b1; b3_waddr = rx0_wr_ba[3:0]; b3_wdata = c0_rx_data; end
      endcase
    end
    if (tx1_do_push) begin
      if (tx1_wr[4]) begin
        b3_wen = 1'b1; b3_waddr = tx1_wr[3:0]; b3_wdata = qspi_c1_tx_data;
      end else begin
        b2_wen = 1'b1; b2_waddr = tx1_wr[3:0]; b2_wdata = qspi_c1_tx_data;
      end
    end
    if (rx1_do_push) begin
      if (c1_split || rx1_wr[4]) begin
        b3_wen = 1'b1; b3_waddr = rx1_wr[3:0]; b3_wdata = c1_rx_data;
      end else begin
        b2_wen = 1'b1; b2_waddr = rx1_wr[3:0]; b2_wdata = c1_rx_data;
      end
    end
  end

  // QSPI RX frame length & EOF outputs (capped by MAX_LEN)
  wire c0_capped = (qspi_c0_max_len != 7'd0) && (rx0_flen > qspi_c0_max_len);
  assign qspi_c0_frame_len = !rx0_en ? 7'd0 : (c0_capped ? qspi_c0_max_len : rx0_flen);
  assign qspi_c0_frame_eof =  rx0_en && rx0_feof && !c0_capped;

  wire c1_capped = (qspi_c1_max_len != 7'd0) && ({1'b0, rx1_flen} > qspi_c1_max_len);
  assign qspi_c1_frame_len = !rx1_en ? 7'd0 : (c1_capped ? qspi_c1_max_len : {1'b0, rx1_flen});
  assign qspi_c1_frame_eof =  rx1_en && rx1_feof && !c1_capped;

  // Async reset on data banks avoids 2,304 singleton tiehi cells on sg13cmos5l (dfrbpq_1 has no resetless variant).
  integer bi;
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      for (bi = 0; bi < 16; bi = bi + 1) begin
        bank0[bi] <= 9'd0;
        bank1[bi] <= 9'd0;
        bank2[bi] <= 9'd0;
        bank3[bi] <= 9'd0;
      end
    end else begin
      if (b0_wen) bank0[b0_waddr] <= b0_wdata;
      if (b1_wen) bank1[b1_waddr] <= b1_wdata;
      if (b2_wen) bank2[b2_waddr] <= b2_wdata;
      if (b3_wen) bank3[b3_waddr] <= b3_wdata;
    end
  end

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      tx0_wr <= 6'd0; tx0_rd <= 6'd0; tx0_cnt <= 7'd0;
      rx0_wr <= 6'd0; rx0_rd <= 6'd0; rx0_cnt <= 7'd0;
      tx1_wr <= 5'd0; tx1_rd <= 5'd0; tx1_cnt <= 6'd0;
      rx1_wr <= 5'd0; rx1_rd <= 5'd0; rx1_cnt <= 6'd0;
      rx0_flen <= 7'd0; rx0_feof <= 1'b0; rx0_rescan <= 1'b0; rx0_scan_idx <= 7'd0;
      rx1_flen <= 6'd0; rx1_feof <= 1'b0; rx1_rescan <= 1'b0; rx1_scan_idx <= 6'd0;
    end else begin

      // Core 0 TX
      if (c0_flush) begin
        tx0_wr <= 6'd0; tx0_rd <= 6'd0; tx0_cnt <= 7'd0;
      end else begin
        if (tx0_do_push) tx0_wr <= (tx0_wr + 6'd1) & tx0_mask;
        if (tx0_do_pop)  tx0_rd <= (tx0_rd + 6'd1) & tx0_mask;
        tx0_cnt <= tx0_cnt + (tx0_do_push ? 7'd1 : 7'd0) - (tx0_do_pop ? 7'd1 : 7'd0);
      end

      // Core 0 RX + incremental frame tracker
      if (c0_flush) begin
        rx0_wr <= 6'd0; rx0_rd <= 6'd0; rx0_cnt <= 7'd0;
        rx0_flen <= 7'd0; rx0_feof <= 1'b0; rx0_rescan <= 1'b0; rx0_scan_idx <= 7'd0;
      end else begin
        if (rx0_do_push) rx0_wr <= (rx0_wr + 6'd1) & rx0_mask;
        if (rx0_do_pop)  rx0_rd <= (rx0_rd + 6'd1) & rx0_mask;
        rx0_cnt <= rx0_cnt + (rx0_do_push ? 7'd1 : 7'd0) - (rx0_do_pop ? 7'd1 : 7'd0);

        if (rx0_do_pop && qspi_c0_rx_data[8]) begin
          // Popped EOF/STATUS: rescan remaining entries
          rx0_flen <= 7'd0;
          rx0_feof <= 1'b0;
          if ((rx0_cnt > 7'd1) || rx0_do_push) begin
            rx0_rescan   <= 1'b1;
            rx0_scan_idx <= 7'd0;
          end else begin
            rx0_rescan <= 1'b0;
          end
        end else if (rx0_rescan) begin
          if (rx0_scan_idx >= rx0_cnt) begin
            rx0_rescan <= 1'b0;
          end else if (qspi_c0_rx_data[8]) begin
            rx0_feof   <= 1'b1;
            rx0_rescan <= 1'b0;
          end else begin
            rx0_flen     <= rx0_flen + 7'd1;
            rx0_scan_idx <= rx0_scan_idx + 7'd1;
          end
        end else begin
          rx0_flen <= rx0_flen
                      + ((rx0_do_push && !rx0_feof && !c0_rx_data[8]) ? 7'd1 : 7'd0)
                      - ((rx0_do_pop && (rx0_flen != 7'd0)) ? 7'd1 : 7'd0);
          if (rx0_do_push && !rx0_feof && c0_rx_data[8]) begin
            rx0_feof <= 1'b1;
          end
        end
      end

      // Core 1 TX (16 or 32 on bank2/3)
      if (c1_flush) begin
        tx1_wr <= 5'd0; tx1_rd <= 5'd0; tx1_cnt <= 6'd0;
      end else begin
        if (tx1_do_push) tx1_wr <= (tx1_wr + 5'd1) & tx1_mask;
        if (tx1_do_pop)  tx1_rd <= (tx1_rd + 5'd1) & tx1_mask;
        tx1_cnt <= tx1_cnt + (tx1_do_push ? 6'd1 : 6'd0) - (tx1_do_pop ? 6'd1 : 6'd0);
      end

      // Core 1 RX (16 or 32 on bank2/3) + incremental frame tracker
      if (c1_flush) begin
        rx1_wr <= 5'd0; rx1_rd <= 5'd0; rx1_cnt <= 6'd0;
        rx1_flen <= 6'd0; rx1_feof <= 1'b0; rx1_rescan <= 1'b0; rx1_scan_idx <= 6'd0;
      end else begin
        if (rx1_do_push) rx1_wr <= (rx1_wr + 5'd1) & rx1_mask;
        if (rx1_do_pop)  rx1_rd <= (rx1_rd + 5'd1) & rx1_mask;
        rx1_cnt <= rx1_cnt + (rx1_do_push ? 6'd1 : 6'd0) - (rx1_do_pop ? 6'd1 : 6'd0);

        if (rx1_do_pop && qspi_c1_rx_data[8]) begin
          rx1_flen <= 6'd0;
          rx1_feof <= 1'b0;
          if ((rx1_cnt > 6'd1) || rx1_do_push) begin
            rx1_rescan   <= 1'b1;
            rx1_scan_idx <= 6'd0;
          end else begin
            rx1_rescan <= 1'b0;
          end
        end else if (rx1_rescan) begin
          if (rx1_scan_idx >= rx1_cnt) begin
            rx1_rescan <= 1'b0;
          end else if (qspi_c1_rx_data[8]) begin
            rx1_feof   <= 1'b1;
            rx1_rescan <= 1'b0;
          end else begin
            rx1_flen     <= rx1_flen + 6'd1;
            rx1_scan_idx <= rx1_scan_idx + 6'd1;
          end
        end else begin
          rx1_flen <= rx1_flen
                      + ((rx1_do_push && !rx1_feof && !c1_rx_data[8]) ? 6'd1 : 6'd0)
                      - ((rx1_do_pop && (rx1_flen != 6'd0)) ? 6'd1 : 6'd0);
          if (rx1_do_push && !rx1_feof && c1_rx_data[8]) begin
            rx1_feof <= 1'b1;
          end
        end
      end
    end
  end

endmodule
