/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Top-Level ASIC (tt_um_karburator):
 *   - 4-bit Full-Duplex QSPI Slave (qspi_sclk front-end + async Gray-pointer CDC FIFOs)
 *   - NUM_PAIRS (default 4 = 8 cores) x core_pair macro units
 *   - 12-Pin Crossbar + Global 16-bit Timestamp Counter
 */

`default_nettype none

module tt_um_karburator #(
    parameter integer NUM_PAIRS = 4 // 1..4 pairs (2..8 cores)
) (
    input  wire [7:0] ui_in,    // [3:0]=QSPI_DIN, [4]=QSPI_SCLK, [5]=QSPI_CS_N, [7:6]=Proto IN
    output wire [7:0] uo_out,   // [3:0]=QSPI_DOUT, [4]=IRQ, [5]=RDY, [7:6]=Proto OUT
    input  wire [7:0] uio_in,   // [7:0]=Proto IO
    output wire [7:0] uio_out,
    output wire [7:0] uio_oe,
    input  wire       ena,
    input  wire       clk,      // 60 MHz system clock
    input  wire       rst_n
);

  localparam [7:0] CHIP_ID_VAL  = 8'h46; // 'F'
  localparam [7:0] CHIP_REV_VAL = 8'h01;

  // Global CSRs
  reg [7:0]  global_cfg;
  reg [7:0]  core_run;
  reg [7:0]  irq_status;
  reg [7:0]  irq_mask;
  reg [7:0]  err_status;
  reg [7:0]  ts_cfg;         // [0]=EN, [2:1]=PRESCALER (0:1, 1:6, 2:60, 3:600), [3]=TS_CLR (W1C)
  reg [15:0] ts_counter;
  reg [9:0]  ts_prescale_cnt;
  reg [7:0]  ts_latch_hi;
  wire [79:0] pad_cfg;       // 10 x 8b (PAD_CFG[0..9], latch-based)

  // QSPI Slave signals
  wire [2:0]  qspi_sel_core;
  wire        qspi_buf_tx_push;
  wire [8:0]  qspi_buf_tx_data;
  wire        qspi_buf_rx_pop;
  wire        qspi_buf_rd_flen_en;
  wire [6:0]  qspi_buf_rd_max_len;
  wire        qspi_imem_lo_wr_en;
  wire        qspi_imem_wr_en;
  wire [2:0]  qspi_imem_wr_core;
  wire [5:0]  qspi_imem_wr_addr;
  wire [7:0]  qspi_imem_wr_byte;
  wire        qspi_csr_wr_en;
  wire        qspi_csr_rd_en;
  wire        qspi_csr_is_core;
  wire [2:0]  qspi_csr_core;
  wire [4:0]  qspi_csr_addr;
  wire [7:0]  qspi_csr_wdata;
  wire [7:0]  ctrl_start_mask;
  wire [7:0]  ctrl_stop_mask;
  wire [7:0]  ctrl_flush_mask;
  wire [7:0]  ctrl_clr_mask;
  wire [3:0]  qspi_dout;
  wire        qspi_rdy;

  // Per-core interconnect arrays (flat 8-core view)
  wire [7:0]  core_irq_set;
  wire        sel_tx_full_chain;
  wire        sel_rx_feof_chain;
  wire [8:0]  host_rdata_chain;
  wire [7:0]  core_buf_irq;

  wire [7:0]  core_out_tx_d;
  wire [7:0]  core_out_side0;
  wire [7:0]  core_out_side1;
  wire [7:0]  core_out_oe;

  // Live IRQ / ERR snapshots
  wire [7:0] irq_pending = irq_status | core_buf_irq;
  wire       irq_pin     = |(irq_pending & irq_mask);

  // CSR Read Mux (Global + Per-Core)
  reg [7:0] global_csr_rdata;
  always @(*) begin
    case (qspi_csr_addr)
      5'h00: global_csr_rdata = CHIP_ID_VAL;
      5'h01: global_csr_rdata = CHIP_REV_VAL;
      5'h02: global_csr_rdata = global_cfg;
      5'h03: global_csr_rdata = core_run;
      5'h04: global_csr_rdata = irq_pending;
      5'h05: global_csr_rdata = irq_mask;
      5'h06: global_csr_rdata = err_status;
      5'h08: global_csr_rdata = ts_cfg;
      5'h0A: global_csr_rdata = ts_counter[7:0];
      5'h0B: global_csr_rdata = ts_latch_hi;
      5'h10: global_csr_rdata = pad_cfg[0*8 +: 8];
      5'h11: global_csr_rdata = pad_cfg[1*8 +: 8];
      5'h12: global_csr_rdata = pad_cfg[2*8 +: 8];
      5'h13: global_csr_rdata = pad_cfg[3*8 +: 8];
      5'h14: global_csr_rdata = pad_cfg[4*8 +: 8];
      5'h15: global_csr_rdata = pad_cfg[5*8 +: 8];
      5'h16: global_csr_rdata = pad_cfg[6*8 +: 8];
      5'h17: global_csr_rdata = pad_cfg[7*8 +: 8];
      5'h18: global_csr_rdata = pad_cfg[8*8 +: 8];
      5'h19: global_csr_rdata = pad_cfg[9*8 +: 8];
      default: global_csr_rdata = 8'h00;
    endcase
  end

  wire [8:0] sel_host_rdata = host_rdata_chain;
  wire [7:0] csr_rdata_mux  = qspi_csr_is_core ? host_rdata_chain[7:0] : global_csr_rdata;

  // QSPI Slave Instance (qspi_sclk-clocked front-end + async CDC FIFOs)
  qspi_slave_async u_qspi (
      .clk               (clk),
      .rst_n             (rst_n),
      .qspi_sclk         (ui_in[4]),
      .qspi_cs_n         (ui_in[5]),
      .qspi_din          (ui_in[3:0]),
      .qspi_dout         (qspi_dout),
      .qspi_rdy          (qspi_rdy),
      .irq_snapshot      (irq_pending),
      .err_snapshot      (err_status),
      .sel_core          (qspi_sel_core),
      .buf_tx_push       (qspi_buf_tx_push),
      .buf_tx_data       (qspi_buf_tx_data),
      .sel_tx_full       (sel_tx_full_chain),
      .buf_rx_pop        (qspi_buf_rx_pop),
      .sel_rx_data       (sel_host_rdata),
      .buf_rd_flen_en    (qspi_buf_rd_flen_en),
      .buf_rd_max_len    (qspi_buf_rd_max_len),
      .sel_rx_frame_len  (sel_host_rdata[6:0]),
      .sel_rx_frame_eof  (sel_rx_feof_chain),
      .imem_lo_wr_en     (qspi_imem_lo_wr_en),
      .imem_wr_en        (qspi_imem_wr_en),
      .imem_wr_core      (qspi_imem_wr_core),
      .imem_wr_addr      (qspi_imem_wr_addr),
      .imem_wr_byte      (qspi_imem_wr_byte),
      .csr_wr_en         (qspi_csr_wr_en),
      .csr_rd_en         (qspi_csr_rd_en),
      .csr_is_core       (qspi_csr_is_core),
      .csr_core          (qspi_csr_core),
      .csr_addr          (qspi_csr_addr),
      .csr_wdata         (qspi_csr_wdata),
      .csr_rdata         (csr_rdata_mux),
      .ctrl_start_mask   (ctrl_start_mask),
      .ctrl_stop_mask    (ctrl_stop_mask),
      .ctrl_flush_mask   (ctrl_flush_mask),
      .ctrl_clr_mask     (ctrl_clr_mask)
  );

  // Global Registers & Timestamp Counter
  wire [9:0] ts_prescale_max = (ts_cfg[2:1] == 2'b00) ? 10'd0   :
                               (ts_cfg[2:1] == 2'b01) ? 10'd5   :
                               (ts_cfg[2:1] == 2'b10) ? 10'd59  : 10'd599;

  // Host-only TS clear pulse via TS_CFG[3] write-1-to-clear (avoids one core wiping shared TS).
  wire host_ts_clr = qspi_csr_wr_en && !qspi_csr_is_core && (qspi_csr_addr == 5'h08) && qspi_csr_wdata[3];
  wire any_ts_clr  = host_ts_clr;
  wire ts_tick_w   = ts_cfg[0] && (ts_prescale_cnt >= ts_prescale_max);

  wire [6:0]  shared_host_addr  = (qspi_imem_lo_wr_en || qspi_imem_wr_en) ? {1'b0, qspi_imem_wr_addr} :
                                  (qspi_csr_wr_en || qspi_csr_rd_en)     ? {2'b00, qspi_csr_addr} :
                                                                           qspi_buf_rd_max_len;
  wire [8:0]  shared_host_wdata = (qspi_imem_lo_wr_en || qspi_imem_wr_en) ? {1'b0, qspi_imem_wr_byte} :
                                  qspi_csr_wr_en                         ? {1'b0, qspi_csr_wdata} :
                                                                           qspi_buf_tx_data;
  wire [9:0]  pad_in_bus        = {ui_in[7:6], uio_in};

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      global_cfg      <= 8'd0;
      core_run        <= 8'd0;
      irq_status      <= 8'd0;
      irq_mask        <= 8'hFF;
      err_status      <= 8'd0;
      ts_cfg          <= 8'd1;
      ts_counter      <= 16'd0;
      ts_prescale_cnt <= 10'd0;
      ts_latch_hi     <= 8'd0;
    end else begin
      if (any_ts_clr) begin
        ts_counter      <= 16'd0;
        ts_prescale_cnt <= 10'd0;
      end else if (ts_cfg[0]) begin
        if (ts_prescale_cnt >= ts_prescale_max) begin
          ts_prescale_cnt <= 10'd0;
          ts_counter      <= ts_counter + 16'd1;
        end else begin
          ts_prescale_cnt <= ts_prescale_cnt + 10'd1;
        end
      end

      if (qspi_csr_rd_en && !qspi_csr_is_core && (qspi_csr_addr == 5'h0A)) begin
        ts_latch_hi <= ts_counter[15:8];
      end

      core_run   <= (core_run | ctrl_start_mask) & ~ctrl_stop_mask;
      irq_status <= (irq_status | core_irq_set) & ~ctrl_clr_mask;
      err_status <= (err_status | (qspi_imem_wr_en && core_run[qspi_imem_wr_core] ? (8'd1 << qspi_imem_wr_core) : 8'd0))
                    & ~ctrl_clr_mask;

      if (qspi_csr_wr_en && !qspi_csr_is_core) begin
        case (qspi_csr_addr)
          5'h02: global_cfg <= qspi_csr_wdata;
          5'h03: core_run   <= qspi_csr_wdata;
          5'h04: irq_status <= irq_status & ~qspi_csr_wdata;
          5'h05: irq_mask   <= qspi_csr_wdata;
          5'h06: err_status <= err_status & ~qspi_csr_wdata;
          5'h08: ts_cfg     <= {5'd0, qspi_csr_wdata[2:0]}; // [3]=W1C clear pulse only
          default: ;
        endcase
      end
    end
  end

  // PAD_CFG[0..9] latch-based storage (shared 8b dllrq_1 staging + lgcp_1/dlhrq_1 per byte)
  wire [7:0] global_csr_wdata_lat;
  latch_stage #(.WIDTH(8)) u_pad_cfg_stage (
      .clk   (clk),
      .rst_n (rst_n),
      .d     (qspi_csr_wdata),
      .q     (global_csr_wdata_lat)
  );
  genvar pc_i;
  generate
    for (pc_i = 0; pc_i < 10; pc_i = pc_i + 1) begin : gen_pad_cfg
      latch_reg #(.WIDTH(8)) u_pad_cfg (
          .clk       (clk),
          .rst_n     (rst_n),
          .wen       (qspi_csr_wr_en && !qspi_csr_is_core && (qspi_csr_addr == (5'h10 + pc_i[4:0]))),
          .wdata_lat (global_csr_wdata_lat),
          .q         (pad_cfg[pc_i*8 +: 8])
      );
    end
  endgenerate

  // Core Pairs (1..4) with #W <-> #E daisy-chained host, status & pad bus
  wire       chain_rst_n            [0:4];
  wire [7:0] chain_core_run         [0:4];
  wire [7:0] chain_flush_mask       [0:4];
  wire [1:0] chain_pair_id          [0:4];
  wire       chain_ts_tick          [0:4];
  wire       chain_ts_clr           [0:4];
  wire [9:0] chain_pad              [0:4];
  wire [6:0] chain_host_addr        [0:4];
  wire [8:0] chain_host_wdata       [0:4];
  wire [1:0] chain_qspi_pair        [0:4];
  wire       chain_qspi_c1          [0:4];
  wire       chain_qspi_buf_tx_push [0:4];
  wire       chain_qspi_buf_rx_pop  [0:4];
  wire       chain_qspi_rd_flen     [0:4];
  wire       chain_imem_lo_wr_en    [0:4];
  wire       chain_imem_wr_en       [0:4];
  wire [1:0] chain_imem_pair        [0:4];
  wire       chain_imem_wr_c1       [0:4];
  wire       chain_csr_wr_en        [0:4];
  wire       chain_csr_rd_en        [0:4];
  wire [1:0] chain_csr_pair         [0:4];
  wire       chain_csr_c1           [0:4];
  wire [8:0] chain_host_rdata       [0:4];
  wire [7:0] chain_core_irq_set     [0:4];
  wire [7:0] chain_buf_irq          [0:4];
  wire       chain_sel_tx_full      [0:4];
  wire       chain_sel_rx_feof      [0:4];

  assign chain_rst_n[0]            = rst_n;
  assign chain_core_run[0]         = core_run;
  assign chain_flush_mask[0]       = ctrl_flush_mask;
  assign chain_pair_id[0]          = 2'd0;
  assign chain_ts_tick[0]          = ts_tick_w;
  assign chain_ts_clr[0]           = any_ts_clr;
  assign chain_pad[0]              = pad_in_bus;
  assign chain_host_addr[0]        = shared_host_addr;
  assign chain_host_wdata[0]       = shared_host_wdata;
  assign chain_qspi_pair[0]        = qspi_sel_core[2:1];
  assign chain_qspi_c1[0]          = qspi_sel_core[0];
  assign chain_qspi_buf_tx_push[0] = qspi_buf_tx_push;
  assign chain_qspi_buf_rx_pop[0]  = qspi_buf_rx_pop;
  assign chain_qspi_rd_flen[0]     = qspi_buf_rd_flen_en;
  assign chain_imem_lo_wr_en[0]    = qspi_imem_lo_wr_en;
  assign chain_imem_wr_en[0]       = qspi_imem_wr_en;
  assign chain_imem_pair[0]        = qspi_imem_wr_core[2:1];
  assign chain_imem_wr_c1[0]       = qspi_imem_wr_core[0];
  assign chain_csr_wr_en[0]        = qspi_csr_wr_en && qspi_csr_is_core;
  assign chain_csr_rd_en[0]        = qspi_csr_rd_en && qspi_csr_is_core;
  assign chain_csr_pair[0]         = qspi_csr_core[2:1];
  assign chain_csr_c1[0]           = qspi_csr_core[0];
  assign chain_host_rdata[4]       = 9'd0;
  assign chain_core_irq_set[4]     = 8'd0;
  assign chain_buf_irq[4]          = 8'd0;
  assign chain_sel_tx_full[4]      = 1'b0;
  assign chain_sel_rx_feof[4]      = 1'b0;
  assign host_rdata_chain          = chain_host_rdata[0];
  assign core_irq_set              = chain_core_irq_set[0];
  assign core_buf_irq              = chain_buf_irq[0];
  assign sel_tx_full_chain         = chain_sel_tx_full[0];
  assign sel_rx_feof_chain         = chain_sel_rx_feof[0];

  genvar p;
  generate
    for (p = 0; p < 4; p = p + 1) begin : gen_pair
      localparam integer C0 = 2*p;
      localparam integer C1 = 2*p + 1;

      if (p < NUM_PAIRS) begin : gen_active_pair
        core_pair #(
            .HAS_HS_PHY   (1),
            .HAS_TX_ENC   (1),
            .HAS_RX_DEC   (1),
            .HAS_CRC15_16 (1)
        ) u_pair (
            .clk                  (clk),
            .out_tx_d             (core_out_tx_d[C1:C0]),
            .out_side0            (core_out_side0[C1:C0]),
            .out_side1            (core_out_side1[C1:C0]),
            .out_oe               (core_out_oe[C1:C0]),
            .rst_n_in             (chain_rst_n[p]),
            .rst_n_out            (chain_rst_n[p+1]),
            .core_run_in          (chain_core_run[p]),
            .core_run_out         (chain_core_run[p+1]),
            .flush_mask_in        (chain_flush_mask[p]),
            .flush_mask_out       (chain_flush_mask[p+1]),
            .pair_id_in           (chain_pair_id[p]),
            .pair_id_out          (chain_pair_id[p+1]),
            .ts_tick_in           (chain_ts_tick[p]),
            .ts_tick_out          (chain_ts_tick[p+1]),
            .ts_clr_in            (chain_ts_clr[p]),
            .ts_clr_out           (chain_ts_clr[p+1]),
            .pad_in               (chain_pad[p]),
            .pad_out              (chain_pad[p+1]),
            .host_addr_in         (chain_host_addr[p]),
            .host_addr_out        (chain_host_addr[p+1]),
            .host_wdata_in        (chain_host_wdata[p]),
            .host_wdata_out       (chain_host_wdata[p+1]),
            .qspi_pair_in         (chain_qspi_pair[p]),
            .qspi_pair_out        (chain_qspi_pair[p+1]),
            .qspi_c1_in           (chain_qspi_c1[p]),
            .qspi_c1_out          (chain_qspi_c1[p+1]),
            .qspi_buf_tx_push_in  (chain_qspi_buf_tx_push[p]),
            .qspi_buf_tx_push_out (chain_qspi_buf_tx_push[p+1]),
            .qspi_buf_rx_pop_in   (chain_qspi_buf_rx_pop[p]),
            .qspi_buf_rx_pop_out  (chain_qspi_buf_rx_pop[p+1]),
            .qspi_rd_flen_in      (chain_qspi_rd_flen[p]),
            .qspi_rd_flen_out     (chain_qspi_rd_flen[p+1]),
            .imem_lo_wr_en_in     (chain_imem_lo_wr_en[p]),
            .imem_lo_wr_en_out    (chain_imem_lo_wr_en[p+1]),
            .imem_wr_en_in        (chain_imem_wr_en[p]),
            .imem_wr_en_out       (chain_imem_wr_en[p+1]),
            .imem_pair_in         (chain_imem_pair[p]),
            .imem_pair_out        (chain_imem_pair[p+1]),
            .imem_wr_c1_in        (chain_imem_wr_c1[p]),
            .imem_wr_c1_out       (chain_imem_wr_c1[p+1]),
            .csr_wr_en_in         (chain_csr_wr_en[p]),
            .csr_wr_en_out        (chain_csr_wr_en[p+1]),
            .csr_rd_en_in         (chain_csr_rd_en[p]),
            .csr_rd_en_out        (chain_csr_rd_en[p+1]),
            .csr_pair_in          (chain_csr_pair[p]),
            .csr_pair_out         (chain_csr_pair[p+1]),
            .csr_c1_in            (chain_csr_c1[p]),
            .csr_c1_out           (chain_csr_c1[p+1]),
            .host_rdata_in        (chain_host_rdata[p+1]),
            .host_rdata_out       (chain_host_rdata[p]),
            .core_irq_set_in      (chain_core_irq_set[p+1]),
            .core_irq_set_out     (chain_core_irq_set[p]),
            .buf_irq_in           (chain_buf_irq[p+1]),
            .buf_irq_out          (chain_buf_irq[p]),
            .sel_tx_full_in       (chain_sel_tx_full[p+1]),
            .sel_tx_full_out      (chain_sel_tx_full[p]),
            .sel_rx_feof_in       (chain_sel_rx_feof[p+1]),
            .sel_rx_feof_out      (chain_sel_rx_feof[p])
        );
      end else begin : gen_stub_pair
        assign core_out_tx_d[C1:C0]        = 2'b00;
        assign core_out_side0[C1:C0]       = 2'b00;
        assign core_out_side1[C1:C0]       = 2'b00;
        assign core_out_oe[C1:C0]          = 2'b00;
        assign chain_rst_n[p+1]            = 1'b0;
        assign chain_core_run[p+1]         = 8'd0;
        assign chain_flush_mask[p+1]       = 8'd0;
        assign chain_pair_id[p+1]          = 2'd0;
        assign chain_ts_tick[p+1]          = 1'b0;
        assign chain_ts_clr[p+1]           = 1'b0;
        assign chain_pad[p+1]              = 10'd0;
        assign chain_host_addr[p+1]        = 7'd0;
        assign chain_host_wdata[p+1]       = 9'd0;
        assign chain_qspi_pair[p+1]        = 2'd0;
        assign chain_qspi_c1[p+1]          = 1'b0;
        assign chain_qspi_buf_tx_push[p+1] = 1'b0;
        assign chain_qspi_buf_rx_pop[p+1]  = 1'b0;
        assign chain_qspi_rd_flen[p+1]     = 1'b0;
        assign chain_imem_lo_wr_en[p+1]    = 1'b0;
        assign chain_imem_wr_en[p+1]       = 1'b0;
        assign chain_imem_pair[p+1]        = 2'd0;
        assign chain_imem_wr_c1[p+1]       = 1'b0;
        assign chain_csr_wr_en[p+1]        = 1'b0;
        assign chain_csr_rd_en[p+1]        = 1'b0;
        assign chain_csr_pair[p+1]         = 2'd0;
        assign chain_csr_c1[p+1]           = 1'b0;
        assign chain_host_rdata[p]         = 9'd0;
        assign chain_core_irq_set[p]       = {chain_core_irq_set[p+1][5:0], 2'b00};
        assign chain_buf_irq[p]            = {chain_buf_irq[p+1][5:0], 2'b00};
        assign chain_sel_tx_full[p]        = chain_sel_tx_full[p+1];
        assign chain_sel_rx_feof[p]        = chain_sel_rx_feof[p+1];
      end
    end
  endgenerate

  // 12-Pin Crossbar
  wire [1:0] xbar_uo_hi;
  pin_crossbar u_xbar (
      .uio_in      (uio_in),
      .ui_in_hi    (ui_in[7:6]),
      .uio_out     (uio_out),
      .uio_oe      (uio_oe),
      .uo_out_hi   (xbar_uo_hi),
      .core_tx_d   (core_out_tx_d),
      .core_side0  (core_out_side0),
      .core_side1  (core_out_side1),
      .core_oe     (core_out_oe),
      .pad_cfg     (pad_cfg)
  );

  assign uo_out[3:0] = qspi_dout;
  assign uo_out[4]   = irq_pin;
  assign uo_out[5]   = qspi_rdy;
  assign uo_out[7:6] = xbar_uo_hi;

  wire _unused = &{ena, 1'b0};

endmodule
