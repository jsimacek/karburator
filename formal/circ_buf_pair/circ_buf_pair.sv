/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Circular Buffer Pair (4 x 16x9b latch-based SCM banks per core pair).
 * Area-optimized architecture:
 *   - 1 write port & 1 read port per 16x9b bank (no 4-layer write muxes or 64:1 read muxes)
 *   - Latch SCM storage (sg13cmos5l_dlhrq_1 + sg13cmos5l_lgcp_1 + sg13cmos5l_dllrq_1 staging)
 *   - Incremental frame_len/frame_eof tracker + 1-entry/cycle rescan after EOF pop
 */

`default_nettype none

module latch_bank_16x9 (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       wen,
    input  wire [3:0] waddr,
    input  wire [8:0] wdata,
    input  wire [3:0] raddr,
    output wire [8:0] rdata
);
  // Anti-shoot-through negative-level staging latch: transparent when clk=0, frozen when clk=1.
  wire [8:0] wdata_lat;
  genvar b, w;
  generate
    for (b = 0; b < 9; b = b + 1) begin : gen_stage
      sg13cmos5l_dllrq_1 u_stage (
          .D       (wdata[b]),
          .GATE_N  (clk),
          .RESET_B (rst_n),
          .Q       (wdata_lat[b])
      );
    end
  endgenerate

  // 16 x 9b active-high latch array with 1 ICG (sg13cmos5l_lgcp_1) per word.
  wire [8:0] mem_q [0:15];
  generate
    for (w = 0; w < 16; w = w + 1) begin : gen_word
      wire wclk;
      wire word_en = wen && (waddr == w[3:0]);

      sg13cmos5l_lgcp_1 u_icg (
          .CLK  (clk),
          .GATE (word_en),
          .GCLK (wclk)
      );

      for (b = 0; b < 9; b = b + 1) begin : gen_bit
        sg13cmos5l_dlhrq_1 u_lat (
            .D       (wdata_lat[b]),
            .GATE    (wclk),
            .RESET_B (rst_n),
            .Q       (mem_q[w][b])
        );
      end
    end
  endgenerate

  assign rdata = mem_q[raddr];
endmodule

module latch_stage #(
    parameter WIDTH = 8
) (
    input  wire             clk,
    input  wire             rst_n,
    input  wire [WIDTH-1:0] d,
    output wire [WIDTH-1:0] q
);
  genvar b;
  generate
    for (b = 0; b < WIDTH; b = b + 1) begin : gen_bit
      sg13cmos5l_dllrq_1 u_stage (
          .D       (d[b]),
          .GATE_N  (clk),
          .RESET_B (rst_n),
          .Q       (q[b])
      );
    end
  endgenerate
endmodule

module latch_reg #(
    parameter WIDTH = 8,
    parameter [WIDTH-1:0] RESET_VAL = {WIDTH{1'b0}}
) (
    input  wire             clk,
    input  wire             rst_n,
    input  wire             wen,
    input  wire [WIDTH-1:0] wdata_lat,
    output wire [WIDTH-1:0] q
);
  wire wclk;
  sg13cmos5l_lgcp_1 u_icg (
      .CLK  (clk),
      .GATE (wen),
      .GCLK (wclk)
  );

  genvar b;
  generate
    for (b = 0; b < WIDTH; b = b + 1) begin : gen_bit
      wire d_bit = RESET_VAL[b] ? ~wdata_lat[b] : wdata_lat[b];
      wire q_bit;
      sg13cmos5l_dlhrq_1 u_lat (
          .D       (d_bit),
          .GATE    (wclk),
          .RESET_B (rst_n),
          .Q       (q_bit)
      );
      assign q[b] = RESET_VAL[b] ? ~q_bit : q_bit;
    end
  endgenerate
endmodule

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

  wire [8:0] b0_rdata;
  wire [8:0] b1_rdata;
  wire [8:0] b2_rdata;
  wire [8:0] b3_rdata;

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

  // 2 x hardened dual_latch_bank_16x9 macros (= 4 x 16x9b latch SCM banks, M1-M3 only)
  dual_latch_bank_16x9 u_bank01 (
      .clk    (clk),
      .a_wen  (b0_wen),
      .a_waddr(b0_waddr),
      .a_wdata(b0_wdata),
      .a_raddr(b0_raddr),
      .a_rdata(b0_rdata),
      .b_wen  (b1_wen),
      .b_waddr(b1_waddr),
      .b_wdata(b1_wdata),
      .b_raddr(b1_raddr),
      .b_rdata(b1_rdata)
  );
  dual_latch_bank_16x9 u_bank23 (
      .clk    (clk),
      .a_wen  (b2_wen),
      .a_waddr(b2_waddr),
      .a_wdata(b2_wdata),
      .a_raddr(b2_raddr),
      .a_rdata(b2_rdata),
      .b_wen  (b3_wen),
      .b_waddr(b3_waddr),
      .b_wdata(b3_wdata),
      .b_raddr(b3_raddr),
      .b_rdata(b3_rdata)
  );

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


`ifdef FORMAL
  // Standard initial reset state (after rst_n=0)
  initial begin
    tx0_wr = 0; tx0_rd = 0; tx0_cnt = 0;
    rx0_wr = 0; rx0_rd = 0; rx0_cnt = 0;
    tx1_wr = 0; tx1_rd = 0; tx1_cnt = 0;
    rx1_wr = 0; rx1_rd = 0; rx1_cnt = 0;
    rx0_flen = 0; rx0_feof = 0; rx0_rescan = 0; rx0_scan_idx = 0;
    rx1_flen = 0; rx1_feof = 0; rx1_rescan = 0; rx1_scan_idx = 0;
  end

  reg f_past = 1'b0;
  reg f_prev_c0_flush = 1'b0;
  reg f_prev_c1_flush = 1'b0;
  // Assume mode config (split/dir/borrow) is held stable while running (matches software contract)
  reg f_cfg_valid = 1'b0;
  reg f_c0_split, f_c0_dir, f_c0_borrow, f_c1_split, f_c1_dir;

  always @(posedge clk) begin
    if (!rst_n) begin
      f_past <= 1'b0;
      f_cfg_valid <= 1'b0;
    end else begin
      if (!f_cfg_valid) begin
        f_c0_split  <= c0_split;
        f_c0_dir    <= c0_dir;
        f_c0_borrow <= c0_borrow;
        f_c1_split  <= c1_split;
        f_c1_dir    <= c1_dir;
        f_cfg_valid <= 1'b1;
      end else begin
        assume (c0_split  == f_c0_split);
        assume (c0_dir    == f_c0_dir);
        assume (c0_borrow == f_c0_borrow);
        assume (c1_split  == f_c1_split);
        assume (c1_dir    == f_c1_dir);
      end

      // 1. Occupancy bounds (never overflow/underflow)
      assert (tx0_cnt <= tx0_depth);
      assert (rx0_cnt <= rx0_depth);
      assert (tx1_cnt <= tx1_depth);
      assert (rx1_cnt <= rx1_depth);

      // 2. Flag consistency & mutual exclusion when enabled
      if (tx0_en) begin
        assert (!(c0_tx_empty && c0_tx_full));
        assert (c0_tx_empty == (c0_tx_free == tx0_depth));
        assert (c0_tx_full  == (c0_tx_free == 7'd0));
      end
      if (rx0_en) begin
        assert (!(c0_rx_empty && c0_rx_full));
        assert (c0_rx_empty == (c0_rx_used == 7'd0));
        assert (c0_rx_full  == (c0_rx_used == rx0_depth));
      end
      if (tx1_en) assert (!(c1_tx_empty && c1_tx_full));
      if (rx1_en) assert (!(c1_rx_empty && c1_rx_full));

      // 3. Flush post-conditions (1 cycle after flush)
      if (f_past && f_prev_c0_flush) begin
        assert (tx0_cnt == 7'd0);
        assert (rx0_cnt == 7'd0);
        assert (rx0_flen == 7'd0);
        assert (rx0_feof == 1'b0);
      end
      if (f_past && f_prev_c1_flush) begin
        assert (tx1_cnt == 6'd0);
        assert (rx1_cnt == 6'd0);
        assert (rx1_flen == 6'd0);
        assert (rx1_feof == 1'b0);
      end

      // 4. Watermark IRQ disabled when irq_wm == 0
      if (c0_irq_wm == 8'd0) assert (!c0_buf_irq);
      if (c1_irq_wm == 8'd0) assert (!c1_buf_irq);

      f_prev_c0_flush <= c0_flush;
      f_prev_c1_flush <= c1_flush;
      f_past <= 1'b1;
    end
  end
`endif
endmodule
