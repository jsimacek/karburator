/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Hard-Macro Unit: core_pair
 * Encapsulates 2 x RM_IHPSG13_1P_64x16_c2 SRAMs, 2 x PIO Cores (+ HS_PHY),
 * and 1 x circ_buf_pair (4 x 16x9b FF banks) with 2-way IMEM bank-chaining.
 */

`default_nettype none

module core_pair (
    input  wire        clk,

    // Pin Crossbar outputs (#N / #S)
    output wire [1:0]  out_tx_d,
    output wire [1:0]  out_side0,
    output wire [1:0]  out_side1,
    output wire [1:0]  out_oe,

    // #W -> #E Daisy-Chain Feedthrough Bus (compact, N-pair-agnostic)
    input  wire        rst_n_in,
    output wire        rst_n_out,
    input  wire [1:0]  pair_id_in,
    output wire [1:0]  pair_id_out,
    input  wire        ts_tick_in,
    output wire        ts_tick_out,
    input  wire        ts_clr_in,
    output wire        ts_clr_out,
    input  wire [9:0]  pad_in,
    output wire [9:0]  pad_out,
    input  wire [6:0]  host_addr_in,
    output wire [6:0]  host_addr_out,
    input  wire [8:0]  host_wdata_in,
    output wire [8:0]  host_wdata_out,
    input  wire [2:0]  host_core_sel_in, // {pair[1:0], c1}
    output wire [2:0]  host_core_sel_out,
    input  wire [3:0]  host_op_in,       // OP_* encoded host strobe / broadcast
    output wire [3:0]  host_op_out,

    // #E -> #W Return Chain
    input  wire [8:0]  host_rdata_in,
    output wire [8:0]  host_rdata_out,
    input  wire        irq_in,
    output wire        irq_out,
    input  wire        sel_tx_full_in,
    output wire        sel_tx_full_out,
    input  wire        sel_rx_feof_in,
    output wire        sel_rx_feof_out
);

  // Encoded host_op values (mutually exclusive strobes + atomic broadcasts)
  localparam [3:0]
    OP_NOP      = 4'd0,
    OP_TX_PUSH  = 4'd1,
    OP_RX_POP   = 4'd2,
    OP_RD_FLEN  = 4'd3,
    OP_IMEM_LO  = 4'd4,
    OP_IMEM_WR  = 4'd5,
    OP_CSR_WR   = 4'd6,
    OP_CSR_RD   = 4'd7,
    OP_RUN_WR   = 4'd8,
    OP_FLUSH    = 4'd9,
    OP_IRQ_RD   = 4'd10,
    OP_IRQ_CLR  = 4'd11,
    OP_IRQ_MASK = 4'd12;

  // Pass-through & shift feedthroughs (#W -> #E)
  assign rst_n_out         = rst_n_in;
  assign pair_id_out       = pair_id_in + 2'd1;
  assign ts_tick_out       = ts_tick_in;
  assign ts_clr_out        = ts_clr_in;
  assign pad_out           = pad_in;
  assign host_addr_out     = host_addr_in;
  assign host_wdata_out    = host_wdata_in;
  assign host_core_sel_out = host_core_sel_in;
  assign host_op_out       = host_op_in;

  // Local pair-select & op decode
  wire [1:0] host_pair          = host_core_sel_in[2:1];
  wire       host_c1            = host_core_sel_in[0];
  wire       pair_hit           = (host_pair == pair_id_in);
  wire       qspi_buf_tx_push_in = (host_op_in == OP_TX_PUSH);
  wire       qspi_buf_rx_pop_in  = (host_op_in == OP_RX_POP);
  wire       qspi_rd_flen_in     = (host_op_in == OP_RD_FLEN);
  wire       imem_lo_wr_en_in    = (host_op_in == OP_IMEM_LO);
  wire       imem_wr_en_in       = (host_op_in == OP_IMEM_WR);
  wire       csr_wr_en_in        = (host_op_in == OP_CSR_WR);
  wire       csr_rd_en_in        = (host_op_in == OP_CSR_RD);
  wire       op_run_wr           = (host_op_in == OP_RUN_WR);
  wire       op_flush            = (host_op_in == OP_FLUSH);
  wire       op_irq_rd           = (host_op_in == OP_IRQ_RD);
  wire       op_irq_clr          = (host_op_in == OP_IRQ_CLR);
  wire       op_irq_mask         = (host_op_in == OP_IRQ_MASK);

  wire [1:0] pair_wslice         = (pair_id_in == 2'd0) ? host_wdata_in[1:0] :
                                   (pair_id_in == 2'd1) ? host_wdata_in[3:2] :
                                   (pair_id_in == 2'd2) ? host_wdata_in[5:4] :
                                                          host_wdata_in[7:6];

  wire qspi_pair_hit    = pair_hit;
  wire qspi_sel_c0      = pair_hit && !host_c1;
  wire qspi_sel_c1      = pair_hit &&  host_c1;
  wire imem_pair_hit    = pair_hit;
  wire csr_pair_hit     = pair_hit;
  wire csr_rd_en        = csr_rd_en_in && pair_hit;
  wire csr_c1           = host_c1;
  wire ts_tick          = ts_tick_in;
  wire ts_clr           = ts_clr_in;
  wire qspi_buf_rx_pop  = qspi_buf_rx_pop_in;
  wire qspi_rd_flen     = qspi_rd_flen_in;
  wire [1:0] flush_mask = op_flush ? pair_wslice : 2'b00;
  wire [1:0] core_irq_set;
  wire [1:0] core_halted;
  wire [1:0] buf_irq;
  wire [1:0] buf_tx_full;
  wire [1:0] qspi_rx_feof;

  wire rst_n = rst_n_in;

  // Local per-pair core_run, sticky irq_status, and irq_mask (eliminates 64 W<->E pins).
  reg [1:0] core_run_q;
  reg [1:0] irq_status_q;
  reg [1:0] irq_mask_q;
  wire [1:0] core_run    = core_run_q;
  wire [1:0] irq_pending = irq_status_q | buf_irq;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      core_run_q   <= 2'd0;
      irq_status_q <= 2'd0;
      irq_mask_q   <= 2'b11;
    end else begin
      if (op_run_wr)   core_run_q <= pair_wslice;
      if (op_irq_mask) irq_mask_q <= pair_wslice;
      irq_status_q <= (irq_status_q | core_irq_set) & ~(op_irq_clr ? pair_wslice : 2'b00);
    end
  end

  // Registered local write slice per core_pair (keeps write fanout local instead of routing wide global buses).
  reg       csr_wr_en_q;
  reg       csr_wr_c1_q;
  reg       imem_lo_wr_en_q;
  reg       imem_wr_en_q;
  reg       imem_wr_c1_q;
  reg       qspi_tx_push_q;
  reg       qspi_tx_c1_q;
  reg [8:0] wr_data_q;
  reg [5:0] wr_addr_q;

  wire local_any_wr = (csr_wr_en_in || imem_lo_wr_en_in || imem_wr_en_in || qspi_buf_tx_push_in) && pair_hit;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      csr_wr_en_q     <= 1'b0;
      csr_wr_c1_q     <= 1'b0;
      imem_lo_wr_en_q <= 1'b0;
      imem_wr_en_q    <= 1'b0;
      imem_wr_c1_q    <= 1'b0;
      qspi_tx_push_q  <= 1'b0;
      qspi_tx_c1_q    <= 1'b0;
    end else begin
      csr_wr_en_q     <= csr_wr_en_in && pair_hit;
      csr_wr_c1_q     <= host_c1;
      imem_lo_wr_en_q <= imem_lo_wr_en_in && pair_hit;
      imem_wr_en_q    <= imem_wr_en_in    && pair_hit;
      imem_wr_c1_q    <= host_c1;
      qspi_tx_push_q  <= qspi_buf_tx_push_in && pair_hit;
      qspi_tx_c1_q    <= host_c1;
    end
  end

  // Async reset avoids singleton tiehi cells on sg13cmos5l (dfrbpq_1 has no resetless variant).
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wr_data_q <= 9'd0;
      wr_addr_q <= 6'd0;
    end else if (local_any_wr) begin
      wr_data_q <= host_wdata_in;
      wr_addr_q <= host_addr_in[5:0];
    end
  end

  wire imem_lo_wr_en    = imem_lo_wr_en_q;
  wire imem_wr_en       = imem_wr_en_q;
  wire imem_wr_c1       = imem_wr_c1_q;
  wire csr_wr_en        = csr_wr_en_q;
  wire qspi_buf_tx_push = qspi_tx_push_q;
  wire [6:0] host_addr  = host_addr_in;
  wire [8:0] host_wdata = wr_data_q;

  // Return-chain outputs (#E -> #W): 1-bit N-pair-agnostic OR-chain IRQ
  assign irq_out         = irq_in | (|(irq_pending & irq_mask_q));
  assign sel_tx_full_out = pair_hit ? (host_c1 ? buf_tx_full[1]  : buf_tx_full[0])  : sel_tx_full_in;
  assign sel_rx_feof_out = pair_hit ? (host_c1 ? qspi_rx_feof[1] : qspi_rx_feof[0]) : sel_rx_feof_in;
  wire   _unused_halted  = &{core_halted, 1'b0};

  // Internal interconnect
  wire [7:0]  core_imem_pc   [0:1];
  wire [1:0]  core_imem_ren;
  reg         imem_from_partner_q0;
  wire [15:0] sram_dout      [0:1];

  wire [1:0]  core_buf_tx_pop;
  wire [8:0]  core_buf_tx_data [0:1];
  wire [1:0]  core_buf_tx_empty;
  wire [6:0]  core_buf_tx_free [0:1];

  wire [1:0]  core_buf_rx_push;
  wire [8:0]  core_buf_rx_data [0:1];
  wire [1:0]  core_buf_rx_empty;
  wire [1:0]  core_buf_rx_full;
  wire [6:0]  core_buf_rx_used [0:1];

  wire [1:0]  core_cfg_split;
  wire [1:0]  core_cfg_dir;
  wire [1:0]  core_cfg_borrow;
  wire [1:0]  core_cfg_imem_chain;
  wire [7:0]  core_irq_wm    [0:1];
  wire [1:0]  core_out_side  [0:1];

  // Local 16-bit timestamp counter synchronized via global ts_tick / host-only ts_clr (TS_CFG[3]).
  reg [15:0] ts_counter;
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      ts_counter <= 16'd0;
    end else if (ts_clr) begin
      ts_counter <= 16'd0;
    end else if (ts_tick) begin
      ts_counter <= ts_counter + 16'd1;
    end
  end

  wire [8:0] c0_rx_data_w;
  wire [8:0] c1_rx_data_w;
  wire [6:0] c0_rx_flen_w;
  wire [6:0] c1_rx_flen_w;

  circ_buf_pair u_buf_pair (
      .clk               (clk),
      .rst_n             (rst_n),
      .c0_split          (core_cfg_split[0]),
      .c0_dir            (core_cfg_dir[0]),
      .c0_borrow         (core_cfg_borrow[0]),
      .c0_irq_wm         (core_irq_wm[0]),
      .c1_split          (core_cfg_split[1]),
      .c1_dir            (core_cfg_dir[1]),
      .c1_borrow         (core_cfg_borrow[1]),
      .c1_irq_wm         (core_irq_wm[1]),
      .c0_flush          (flush_mask[0]),
      .c1_flush          (flush_mask[1]),
      .c0_tx_pop         (core_buf_tx_pop[0]),
      .c0_tx_data        (core_buf_tx_data[0]),
      .c0_tx_empty       (core_buf_tx_empty[0]),
      .c0_tx_full        (buf_tx_full[0]),
      .c0_tx_free        (core_buf_tx_free[0]),
      .c0_rx_push        (core_buf_rx_push[0]),
      .c0_rx_data        (core_buf_rx_data[0]),
      .c0_rx_empty       (core_buf_rx_empty[0]),
      .c0_rx_full        (core_buf_rx_full[0]),
      .c0_rx_used        (core_buf_rx_used[0]),
      .c1_tx_pop         (core_buf_tx_pop[1]),
      .c1_tx_data        (core_buf_tx_data[1]),
      .c1_tx_empty       (core_buf_tx_empty[1]),
      .c1_tx_full        (buf_tx_full[1]),
      .c1_tx_free        (core_buf_tx_free[1]),
      .c1_rx_push        (core_buf_rx_push[1]),
      .c1_rx_data        (core_buf_rx_data[1]),
      .c1_rx_empty       (core_buf_rx_empty[1]),
      .c1_rx_full        (core_buf_rx_full[1]),
      .c1_rx_used        (core_buf_rx_used[1]),
      .qspi_c0_tx_push   (qspi_buf_tx_push && !qspi_tx_c1_q),
      .qspi_c0_tx_data   (host_wdata[8:0]),
      .qspi_c0_rx_pop    (qspi_buf_rx_pop  && qspi_sel_c0),
      .qspi_c0_rx_data   (c0_rx_data_w),
      .qspi_c0_max_len   (host_addr),
      .qspi_c0_frame_len (c0_rx_flen_w),
      .qspi_c0_frame_eof (qspi_rx_feof[0]),
      .qspi_c1_tx_push   (qspi_buf_tx_push && qspi_tx_c1_q),
      .qspi_c1_tx_data   (host_wdata[8:0]),
      .qspi_c1_rx_pop    (qspi_buf_rx_pop  && qspi_sel_c1),
      .qspi_c1_rx_data   (c1_rx_data_w),
      .qspi_c1_max_len   (host_addr),
      .qspi_c1_frame_len (c1_rx_flen_w),
      .qspi_c1_frame_eof (qspi_rx_feof[1]),
      .c0_buf_irq        (buf_irq[0]),
      .c1_buf_irq        (buf_irq[1])
  );

  wire [7:0] csr_rdata_arr [0:1];
  wire [8:0] rx_data_mux = qspi_sel_c1 ? c1_rx_data_w : c0_rx_data_w;
  wire [6:0] rx_flen_mux = qspi_sel_c1 ? c1_rx_flen_w : c0_rx_flen_w;
  wire [7:0] csr_mux     = csr_c1      ? csr_rdata_arr[1] : csr_rdata_arr[0];
  wire [8:0] local_host_rdata = csr_rd_en    ? {1'b0, csr_mux} :
                                qspi_rd_flen ? {2'b00, rx_flen_mux} :
                                               rx_data_mux;
  wire local_rdata_active = csr_rd_en || qspi_sel_c0 || qspi_sel_c1;
  wire [7:0] irq_merged_rdata =
      (pair_id_in == 2'd0) ? {host_rdata_in[7:2], irq_pending} :
      (pair_id_in == 2'd1) ? {host_rdata_in[7:4], irq_pending, host_rdata_in[1:0]} :
      (pair_id_in == 2'd2) ? {host_rdata_in[7:6], irq_pending, host_rdata_in[3:0]} :
                             {irq_pending,        host_rdata_in[5:0]};
  assign host_rdata_out = op_irq_rd          ? {1'b0, irq_merged_rdata} :
                          local_rdata_active ? local_host_rdata :
                                               host_rdata_in;

  // Asymmetric IMEM chaining: Core 0 may chain into SRAM 1 (PC[6]=1); Core 1 reads SRAM 1 only
  wire _unused_chain1 = core_cfg_imem_chain[1];

  genvar i;
  generate
    for (i = 0; i < 2; i = i + 1) begin : gen_sram
      wire        partner_reads_me = (i == 1) ? (core_run[0] && core_cfg_imem_chain[0] &&
                                                 core_imem_pc[0][6] && core_imem_ren[0]) : 1'b0;
      wire        qspi_writes_me   = !core_run[i] && imem_wr_en && (imem_wr_c1 == i[0]);
      wire        self_reads_me    = (i == 0) ? (core_run[0] && !(core_cfg_imem_chain[0] && core_imem_pc[0][6]) &&
                                                 core_imem_ren[0]) :
                                                (core_run[1] && core_imem_ren[1]);

      wire        sram_men  = rst_n && (qspi_writes_me || partner_reads_me || self_reads_me);
      wire        sram_wen  = qspi_writes_me;
      wire        sram_ren  = !qspi_writes_me && (partner_reads_me || self_reads_me);
      wire [5:0]  sram_addr = qspi_writes_me   ? wr_addr_q[5:0] :
                              partner_reads_me ? core_imem_pc[0][5:0] :
                                                 core_imem_pc[i][5:0];

      // Per-SRAM duplicated low-byte latch to halve A_DIN slew/cap load.
      (* keep *) reg [7:0] sram_lo_byte;
      always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          sram_lo_byte <= 8'd0;
        end else if (imem_lo_wr_en) begin
          sram_lo_byte <= host_wdata[7:0];
        end
      end
      wire [15:0] sram_din = {host_wdata[7:0], sram_lo_byte};

      RM_IHPSG13_1P_64x16_c2 u_sram (
          .A_CLK  (clk),
          .A_MEN  (sram_men),
          .A_WEN  (sram_wen),
          .A_REN  (sram_ren),
          .A_ADDR (sram_addr),
          .A_DIN  (sram_din),
          .A_DLY  (1'b1),
          .A_DOUT (sram_dout[i])
      );

      wire [15:0] core_imem_rdata;
      if (i == 0) begin : gen_chain_rd
        always @(posedge clk or negedge rst_n) begin
          if (!rst_n) begin
            imem_from_partner_q0 <= 1'b0;
          end else if (core_imem_ren[0]) begin
            imem_from_partner_q0 <= core_cfg_imem_chain[0] && core_imem_pc[0][6];
          end
        end
        assign core_imem_rdata = imem_from_partner_q0 ? sram_dout[1] : sram_dout[0];
      end else begin : gen_direct_rd
        assign core_imem_rdata = sram_dout[1];
      end

      wire [7:0] core_pin_in_sel;
      wire [3:0] rx_sel  = core_pin_in_sel[3:0];
      wire [3:0] aux_sel = core_pin_in_sel[7:4];
      wire       local_rx_in  = (rx_sel  < 4'd10) ? pad_in[rx_sel]  : 1'b0;
      wire       local_aux_in = (aux_sel < 4'd10) ? pad_in[aux_sel] : 1'b0;

      core u_core (
          .clk            (clk),
          .rst_n          (rst_n),
          .core_run       (core_run[i]),
          .core_irq_set   (core_irq_set[i]),
          .core_halted    (core_halted[i]),
          .ts_val         (ts_counter),
          .imem_pc        (core_imem_pc[i]),
          .imem_ren       (core_imem_ren[i]),
          .imem_rdata     (core_imem_rdata),
          .buf_tx_pop     (core_buf_tx_pop[i]),
          .buf_tx_data    (core_buf_tx_data[i]),
          .buf_tx_empty   (core_buf_tx_empty[i]),
          .buf_tx_full    (buf_tx_full[i]),
          .buf_tx_free    (core_buf_tx_free[i]),
          .buf_rx_push    (core_buf_rx_push[i]),
          .buf_rx_data    (core_buf_rx_data[i]),
          .buf_rx_empty   (core_buf_rx_empty[i]),
          .buf_rx_full    (core_buf_rx_full[i]),
          .buf_rx_used    (core_buf_rx_used[i]),
          .rx_in          (local_rx_in),
          .aux_in         (local_aux_in),
          .out_tx_d       (out_tx_d[i]),
          .out_side       (core_out_side[i]),
          .out_oe         (out_oe[i]),
          .cfg_buf_split  (core_cfg_split[i]),
          .cfg_buf_dir    (core_cfg_dir[i]),
          .cfg_buf_borrow (core_cfg_borrow[i]),
          .cfg_imem_chain (core_cfg_imem_chain[i]),
          .cfg_pin_in_sel (core_pin_in_sel),
          .cfg_irq_wm     (core_irq_wm[i]),
          .csr_wr         (csr_wr_en && (csr_wr_c1_q == i[0])),
          .csr_rd         (csr_rd_en && (csr_c1 == i[0])),
          .csr_addr       (csr_wr_en && (csr_wr_c1_q == i[0]) ? wr_addr_q[4:0] : host_addr[4:0]),
          .csr_wdata      (host_wdata[7:0]),
          .csr_rdata      (csr_rdata_arr[i])
      );

      assign out_side0[i] = core_out_side[i][0];
      assign out_side1[i] = core_out_side[i][1];
    end
  endgenerate


`ifdef FORMAL
  always @(*) begin
    // 1. IMEM write safety guard: running core's SRAM can NEVER be written by host
    if (core_run_q[0]) assert (!gen_sram[0].sram_wen);
    if (core_run_q[1]) assert (!gen_sram[1].sram_wen);

    // 2. Single-port SRAM mutual exclusion: never assert WEN and REN simultaneously
    assert (!(gen_sram[0].sram_wen && gen_sram[0].sram_ren));
    assert (!(gen_sram[1].sram_wen && gen_sram[1].sram_ren));

    // 3. Compact #W -> #E daisy-chain feedthrough integrity
    assert (pair_id_out       == (pair_id_in + 2'd1));
    assert (host_op_out       == host_op_in);
    assert (host_addr_out     == host_addr_in);
    assert (host_core_sel_out == host_core_sel_in);
    assert (irq_out           == (irq_in | (|(irq_pending & irq_mask_q))));
  end
`endif
endmodule
