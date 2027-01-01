/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Programmable 16-bit PIO Core + Attached HS_PHY.
 *   - 2-stage Fetch/Execute pipeline (1-cycle SRAM A_DLY=1'b1)
 *   - 60 MHz fetch, 16-bit integer CLK_DIV (N-1)
 *   - 16-bit X, Y, ISR, OSR, MBOX0, MBOX1, flat 8-bit PC (0..255)
 *   - Unified 8-bit STATUS vector
 */

`default_nettype none

module core (
    input  wire        clk,
    input  wire        rst_n,

    // Run control & IRQ/SYS
    input  wire        core_run,
    output reg         core_irq_set,
    output reg         core_halted,
    input  wire [15:0] ts_val,

    // IMEM interface (to 1P SRAM via top-level bank-chaining mux)
    output wire [7:0]  imem_pc,
    output wire        imem_ren,
    input  wire [15:0] imem_rdata,

    // Circular buffer interfaces
    output wire        buf_tx_pop,
    input  wire [8:0]  buf_tx_data,
    input  wire        buf_tx_empty,
    input  wire        buf_tx_full,
    input  wire [6:0]  buf_tx_free,

    output wire        buf_rx_push,
    output wire [8:0]  buf_rx_data,
    input  wire        buf_rx_empty,
    input  wire        buf_rx_full,
    input  wire [6:0]  buf_rx_used,

    // Pin crossbar interface
    input  wire        rx_in,
    input  wire        aux_in,
    output wire        out_tx_d,
    output wire [1:0]  out_side,
    output wire        out_oe,

    // Config outputs needed outside core
    output wire        cfg_buf_split,
    output wire        cfg_buf_dir,
    output wire        cfg_buf_borrow,
    output wire        cfg_imem_chain,
    output wire [7:0]  cfg_pin_in_sel,
    output wire [7:0]  cfg_irq_wm,

    // Per-core CSR bus (0x00..0x17)
    input  wire        csr_wr,
    input  wire        csr_rd,
    input  wire [4:0]  csr_addr,
    input  wire [7:0]  csr_wdata,
    output reg  [7:0]  csr_rdata
);

  // Per-core CSRs
  reg [7:0]  exec_cfg;
  reg [7:0]  cond_cfg;
  reg [7:0]  pin_in_sel;
  reg [7:0]  mem_cfg;
  reg [15:0] clk_div;
  reg [7:0]  timeout_cfg;
  reg [7:0]  irq_wm;
  reg [7:0]  phy_cfg0, phy_cfg1, phy_cfg2, phy_cfg3;
  reg [2:0]  phy_cfg4;

  assign cfg_buf_split  = mem_cfg[0];
  assign cfg_buf_dir    = mem_cfg[1];
  assign cfg_buf_borrow = mem_cfg[2];
  assign cfg_imem_chain = mem_cfg[3];
  assign cfg_pin_in_sel = pin_in_sel;
  assign cfg_irq_wm     = irq_wm;

  wire [1:0] side_bits     = exec_cfg[1:0];
  wire       in_shift_dir  = exec_cfg[2]; // 0=left, 1=right
  wire       out_shift_dir = exec_cfg[3]; // 0=left, 1=right
  wire       autopush_en   = exec_cfg[4];
  wire       autopull_en   = exec_cfg[5];
  wire       jmp_pin_sel   = exec_cfg[6]; // 0=rx_in, 1=aux_in
  wire       hs_phy_en     = exec_cfg[7];

  wire [2:0] status_sel    = cond_cfg[2:0];
  wire       wait_edge_en  = cond_cfg[3];
  wire [4:0] shift_thresh  = (cond_cfg[7:4] == 4'd0) ? 5'd16 : {1'b0, cond_cfg[7:4]};

  // Core registers
  reg [7:0]  pc;
  reg [15:0] ir_hold;
  reg        use_ir_hold;
  reg        squash_next;
  reg        run_prev;

  reg [15:0] reg_x;
  reg [15:0] reg_y;
  reg [15:0] isr;
  reg [15:0] osr;
  reg [4:0]  isr_cnt;
  reg [4:0]  osr_cnt;

  reg        pio_tx_d;
  reg [1:0]  pio_side;
  reg        pio_oe;

  reg [15:0] div_cnt;
  reg [4:0]  delay_cnt;
  reg [7:0]  timer_cnt;
  reg        timer_en;
  reg        timer_expired;

  reg        rx_in_prev;
  reg        aux_in_prev;

  // Status sticky/live flags
  reg        st_ctl;
  reg        st_abort;
  reg        st_overrun;
  reg        st_timeout;
  reg        core_tx_pop;
  reg        core_rx_push;
  reg [8:0]  core_rx_data;

  // HS_PHY instance
  reg        phy_cmd_valid;
  reg [2:0]  phy_cmd_sub;
  reg [4:0]  phy_cmd_arg;

  wire       phy_tx_pop;
  wire       phy_rx_push;
  wire [8:0] phy_rx_data;
  wire       phy_tx_d_w;
  wire       phy_side0_w;
  wire       phy_oe_w;
  wire        phy_busy;
  wire        phy_crc_err;
  wire        phy_arb_lost;
  wire        phy_eof;
  wire [31:0] phy_crc_val;

  hs_phy u_hs_phy (
      .clk          (clk),
      .rst_n        (rst_n),
      .phy_cfg0     (phy_cfg0),
      .phy_cfg1     (phy_cfg1),
      .phy_cfg2     (phy_cfg2),
      .phy_cfg3     (phy_cfg3),
      .phy_cfg4     (phy_cfg4),
      .cmd_valid    (phy_cmd_valid),
      .cmd_sub      (phy_cmd_sub),
      .cmd_arg      (phy_cmd_arg),
      .crc_ext_bit  (out_shift_dir ? osr[0] : osr[15]),
      .tx_pop       (phy_tx_pop),
      .tx_data      (buf_tx_data),
      .tx_empty     (buf_tx_empty),
      .rx_push      (phy_rx_push),
      .rx_data      (phy_rx_data),
      .rx_full      (buf_rx_full),
      .rx_in        (rx_in),
      .aux_in       (aux_in),
      .phy_tx_d     (phy_tx_d_w),
      .phy_side0    (phy_side0_w),
      .phy_oe       (phy_oe_w),
      .phy_busy     (phy_busy),
      .phy_crc_err  (phy_crc_err),
      .phy_arb_lost (phy_arb_lost),
      .phy_eof      (phy_eof),
      .phy_crc_val  (phy_crc_val)
  );

  // Pin & buffer muxing between PIO and HS_PHY
  assign out_tx_d    = (hs_phy_en && phy_busy) ? phy_tx_d_w  : pio_tx_d;
  assign out_side    = (hs_phy_en && phy_busy) ? {pio_side[1], phy_side0_w} : pio_side;
  assign out_oe      = (hs_phy_en && phy_busy) ? phy_oe_w    : pio_oe;

  assign buf_tx_pop  = hs_phy_en ? (phy_tx_pop  | core_tx_pop)  : core_tx_pop;
  assign buf_rx_push = hs_phy_en ? (phy_rx_push | core_rx_push) : core_rx_push;
  assign buf_rx_data = (hs_phy_en && phy_rx_push) ? phy_rx_data : core_rx_data;

  // Unified 8-bit STATUS vector
  wire buf_flag = mem_cfg[0] ? (buf_rx_empty | buf_tx_full)
                             : (mem_cfg[1] ? buf_rx_empty : buf_tx_full);
  wire [7:0] status_vec = {
      st_ctl | phy_eof,
      st_abort | phy_arb_lost,
      phy_crc_err,
      phy_arb_lost,
      st_timeout | timer_expired,
      st_overrun,
      phy_busy,
      buf_flag
  };

  // Current instruction (ir_hold breaks long SRAM A_DOUT -> sram_addr paths)
  wire [15:0] instr = use_ir_hold ? ir_hold : imem_rdata;
  wire [2:0]  op    = instr[15:13];
  wire [4:0]  sd    = instr[12:8];
  wire [7:0]  oper  = instr[7:0];

  // Side-set & delay decode
  reg [1:0] cur_side;
  reg [4:0] cur_delay;
  always @(*) begin
    if (op == 3'b000) begin
      // JMP uses [12:11]
      case (side_bits)
        2'd0: begin cur_side = pio_side;          cur_delay = {3'b000, sd[4:3]}; end
        2'd1: begin cur_side = {pio_side[1], sd[4]}; cur_delay = {4'b0000, sd[3]}; end
        default: begin cur_side = sd[4:3];        cur_delay = 5'd0; end
      endcase
    end else begin
      case (side_bits)
        2'd0: begin cur_side = pio_side;          cur_delay = sd[4:0]; end
        2'd1: begin cur_side = {pio_side[1], sd[4]}; cur_delay = {1'b0, sd[3:0]}; end
        default: begin cur_side = sd[4:3];        cur_delay = {2'b00, sd[2:0]}; end
      endcase
    end
  end

  // Shared source mux for IN (oper[7:5]) and MOV (oper[2:0]); they differ only at index 4 (aux_in vs ts_val).
  wire       src_is_mov = (op == 3'b101);
  wire [2:0] src_sel    = src_is_mov ? oper[2:0] : oper[7:5];
  reg [15:0] shared_src_val;
  always @(*) begin
    case (src_sel)
      3'b000: shared_src_val = {15'd0, rx_in};
      3'b001: shared_src_val = reg_x;
      3'b010: shared_src_val = reg_y;
      3'b011: shared_src_val = 16'd0;
      3'b100: shared_src_val = src_is_mov ? ts_val : {15'd0, aux_in};
      3'b101: shared_src_val = {8'd0, status_vec};
      3'b110: shared_src_val = isr;
      3'b111: shared_src_val = osr;
    endcase
  end

  // Helper: bit-reverse 16b
  function [15:0] bitrev16;
    input [15:0] v;
    integer k;
    begin
      for (k = 0; k < 16; k = k + 1)
        bitrev16[k] = v[15 - k];
    end
  endfunction

  // IMEM fetch control
  wire run_rising = core_run && !run_prev;
  wire tick_en    = (div_cnt == 16'd0);

  // Stall / wait evaluation
  reg instr_stall;
  reg wait_cond;
  always @(*) begin
    wait_cond = 1'b0;
    if (op == 3'b001) begin // WAIT
      case (oper[6:5])
        2'b00: wait_cond = (wait_edge_en && oper[0]) ? ((rx_in != rx_in_prev) && (rx_in == oper[7]))
                                                     : (rx_in == oper[7]);
        2'b01: wait_cond = (wait_edge_en && oper[0]) ? ((aux_in != aux_in_prev) && (aux_in == oper[7]))
                                                     : (aux_in == oper[7]);
        2'b10: wait_cond = (status_vec[oper[2:0]] == oper[7]);
        2'b11: wait_cond = (timer_expired == oper[7]);
      endcase
    end
  end

  always @(*) begin
    instr_stall = 1'b0;
    if (op == 3'b001) begin
      instr_stall = !wait_cond;
    end else if (op == 3'b100) begin
      // PUSH/PULL blocking (also stall 1 cycle after core_tx_pop so FIFO head advances)
      if (!oper[7] && oper[5] && buf_rx_full)                      instr_stall = 1'b1; // PUSH BLK
      if ( oper[7] && (core_tx_pop || (oper[5] && buf_tx_empty)))  instr_stall = 1'b1; // PULL
    end else if (op == 3'b111 && oper[7:5] == 3'b101) begin
      // WAIT_PHY (also stall during 1-cycle handoff before hs_phy latches phy_busy)
      instr_stall = phy_busy || phy_cmd_valid;
    end else if (op == 3'b010 && autopush_en && (isr_cnt >= shift_thresh) && buf_rx_full) begin
      instr_stall = 1'b1;
    end else if (op == 3'b011 && autopull_en && (osr_cnt == 5'd0) && (core_tx_pop || buf_tx_empty)) begin
      instr_stall = 1'b1;
    end
  end

  wire exec_now = core_run && run_prev && !squash_next && tick_en && (delay_cnt == 5'd0) && !instr_stall;

  // Taken JMP evaluation
  reg jmp_take;
  always @(*) begin
    jmp_take = 1'b0;
    if (op == 3'b000) begin
      case (sd[2:0])
        3'b000: jmp_take = 1'b1;
        3'b001: jmp_take = (reg_x == 16'd0);
        3'b010: jmp_take = (reg_x != 16'd0);
        3'b011: jmp_take = (reg_y == 16'd0);
        3'b100: jmp_take = (reg_y != 16'd0);
        3'b101: jmp_take = (reg_x != reg_y);
        3'b110: jmp_take = (jmp_pin_sel ? aux_in : rx_in);
        3'b111: jmp_take = status_vec[status_sel];
      endcase
    end
  end

  wire out_exec_jump = exec_now && (op == 3'b011) && (oper[7:5] == 3'b111); // OUT PC
  wire take_branch   = exec_now && ((op == 3'b000 && jmp_take) || out_exec_jump);

  wire [7:0] next_pc_seq = pc + 8'd1;
  wire [7:0] branch_target = out_exec_jump ? osr[7:0] : oper;

  assign imem_pc  = run_rising ? 8'd0 : (take_branch ? branch_target : next_pc_seq);
  assign imem_ren = core_run && (run_rising || take_branch || (exec_now && !core_halted));

  // CSR Read mux
  always @(*) begin
    case (csr_addr)
      5'h00: csr_rdata = exec_cfg;
      5'h01: csr_rdata = cond_cfg;
      5'h02: csr_rdata = pin_in_sel;
      5'h03: csr_rdata = mem_cfg;
      5'h04: csr_rdata = clk_div[7:0];
      5'h05: csr_rdata = clk_div[15:8];
      5'h06: csr_rdata = timeout_cfg;
      5'h07: csr_rdata = pc;
      5'h08: csr_rdata = irq_wm;
      5'h09: csr_rdata = status_vec;
      5'h0A: csr_rdata = {1'b0, buf_tx_free};
      5'h0B: csr_rdata = {1'b0, buf_rx_used};
      5'h0C: csr_rdata = reg_x[7:0];
      5'h0D: csr_rdata = reg_x[15:8];
      5'h0E: csr_rdata = reg_y[7:0];
      5'h0F: csr_rdata = reg_y[15:8];
      5'h10: csr_rdata = isr[7:0];
      5'h11: csr_rdata = isr[15:8];
      5'h12: csr_rdata = osr[7:0];
      5'h13: csr_rdata = osr[15:8];
      5'h14: csr_rdata = phy_cfg0;
      5'h15: csr_rdata = phy_cfg1;
      5'h16: csr_rdata = phy_cfg2;
      5'h17: csr_rdata = phy_cfg3;
      5'h18: csr_rdata = phy_crc_val[7:0];
      5'h19: csr_rdata = phy_crc_val[15:8];
      5'h1A: csr_rdata = phy_crc_val[23:16];
      5'h1B: csr_rdata = phy_crc_val[31:24];
      5'h1C: csr_rdata = {5'd0, phy_cfg4};
      default: csr_rdata = 8'h00;
    endcase
  end

  wire _unused_csr_rd = &{csr_rd, 1'b0};

  // Sequential logic (all config CSRs reset cleanly to avoid 512 singleton tiehi cells on sg13cmos5l).
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      exec_cfg      <= 8'd0;
      cond_cfg      <= 8'd0;
      pin_in_sel    <= 8'd0;
      mem_cfg       <= 8'h01; // Default: split mode (16B TX + 16B RX)
      clk_div       <= 16'd0;
      timeout_cfg   <= 8'd0;
      irq_wm        <= 8'd0;
      phy_cfg0      <= 8'd0;
      phy_cfg1      <= 8'd0;
      phy_cfg2      <= 8'd0;
      phy_cfg3      <= 8'd0;
      phy_cfg4      <= 3'd0;

      pc            <= 8'd0;
      ir_hold       <= 16'd0;
      use_ir_hold   <= 1'b0;
      squash_next   <= 1'b0;
      run_prev      <= 1'b0;

      reg_x         <= 16'd0;
      reg_y         <= 16'd0;
      isr           <= 16'd0;
      osr           <= 16'd0;
      isr_cnt       <= 5'd0;
      osr_cnt       <= 5'd0;

      pio_tx_d      <= 1'b0;
      pio_side      <= 2'd0;
      pio_oe        <= 1'b0;

      div_cnt       <= 16'd0;
      delay_cnt     <= 5'd0;
      timer_cnt     <= 8'd0;
      timer_en      <= 1'b0;
      timer_expired <= 1'b0;

      rx_in_prev    <= 1'b0;
      aux_in_prev   <= 1'b0;

      st_ctl        <= 1'b0;
      st_abort      <= 1'b0;
      st_overrun    <= 1'b0;
      st_timeout    <= 1'b0;
      core_tx_pop   <= 1'b0;
      core_rx_push  <= 1'b0;
      core_rx_data  <= 9'd0;
      core_irq_set  <= 1'b0;
      core_halted   <= 1'b0;
      phy_cmd_valid <= 1'b0;
      phy_cmd_sub   <= 3'd0;
      phy_cmd_arg   <= 5'd0;
    end else begin
      core_tx_pop   <= 1'b0;
      core_rx_push  <= 1'b0;
      core_irq_set  <= 1'b0;
      phy_cmd_valid <= 1'b0;
      run_prev      <= core_run;
      rx_in_prev    <= rx_in;
      aux_in_prev   <= aux_in;

      // CSR Writes
      if (csr_wr) begin
        case (csr_addr)
          5'h00: exec_cfg       <= csr_wdata;
          5'h01: cond_cfg       <= csr_wdata;
          5'h02: pin_in_sel     <= csr_wdata;
          5'h03: mem_cfg        <= csr_wdata;
          5'h04: clk_div[7:0]   <= csr_wdata;
          5'h05: clk_div[15:8]  <= csr_wdata;
          5'h06: timeout_cfg    <= csr_wdata;
          5'h08: irq_wm         <= csr_wdata;
          5'h0C: reg_x[7:0]     <= csr_wdata;
          5'h0D: reg_x[15:8]    <= csr_wdata;
          5'h0E: reg_y[7:0]     <= csr_wdata;
          5'h0F: reg_y[15:8]    <= csr_wdata;
          5'h14: phy_cfg0       <= csr_wdata;
          5'h15: phy_cfg1       <= csr_wdata;
          5'h16: phy_cfg2       <= csr_wdata;
          5'h17: phy_cfg3       <= csr_wdata;
          5'h1C: phy_cfg4       <= csr_wdata[2:0];
          default: ;
        endcase
      end

      // Core Run & Pipeline
      if (!core_run) begin
        pc            <= 8'd0;
        use_ir_hold   <= 1'b0;
        squash_next   <= 1'b0;
        div_cnt       <= 16'd0;
        delay_cnt     <= 5'd0;
        core_halted   <= 1'b0;
      end else begin
        // Timeout counter
        if (timer_en) begin
          if (rx_in != rx_in_prev) begin
            timer_cnt     <= 8'd0;
            timer_expired <= 1'b0;
          end else if (timer_cnt >= timeout_cfg) begin
            timer_expired <= 1'b1;
            st_timeout    <= 1'b1;
          end else begin
            timer_cnt <= timer_cnt + 8'd1;
          end
        end

        // Clock divider
        if (div_cnt == 16'd0) begin
          div_cnt <= clk_div;
        end else begin
          div_cnt <= div_cnt - 16'd1;
        end

        // Prefetch & squash handling
        if (run_rising) begin
          pc          <= 8'd0;
          squash_next <= 1'b0;
          use_ir_hold <= 1'b0;
          div_cnt     <= 16'd0;
          delay_cnt   <= 5'd0;
          core_halted <= 1'b0;
        end else if (squash_next) begin
          squash_next <= 1'b0;
          use_ir_hold <= 1'b0;
        end else if (core_halted) begin
          // Halted until stopped
        end else begin
          // Hold IR if stalled or waiting on div/delay
          if (!exec_now && !use_ir_hold && run_prev) begin
            ir_hold     <= imem_rdata;
            use_ir_hold <= 1'b1;
          end

          // Delay countdown on clk_en tick
          if (tick_en && (delay_cnt != 5'd0)) begin
            delay_cnt <= delay_cnt - 5'd1;
          end

          // Execute instruction
          if (exec_now) begin
            use_ir_hold <= 1'b0;
            pio_side    <= cur_side;
            delay_cnt   <= cur_delay;

            if (take_branch) begin
              pc          <= branch_target;
              squash_next <= 1'b1;
            end else begin
              pc <= next_pc_seq;
            end

            case (op)
              3'b000: begin // JMP (decrement X-- / Y-- unconditionally per PIO semantics)
                if (sd[2:0] == 3'b010) reg_x <= reg_x - 16'd1;
                if (sd[2:0] == 3'b100) reg_y <= reg_y - 16'd1;
              end

              3'b001: begin // WAIT (already un-stalled)
                if (oper[6:5] == 2'b11) timer_expired <= 1'b0;
              end

              3'b010: begin // IN
                begin : blk_in
                  reg [4:0]  cnt;
                  reg [15:0] src_val;
                  reg [15:0] mask;
                  reg [15:0] shifted;
                  reg [4:0]  new_cnt;
                  cnt = (oper[4:0] == 5'd0) ? 5'd16 : oper[4:0];
                  src_val = shared_src_val;
                  mask = (cnt == 5'd16) ? 16'hFFFF : ((16'd1 << cnt) - 16'd1);
                  if (in_shift_dir == 1'b0) begin
                    shifted = (isr << cnt) | (src_val & mask);
                  end else begin
                    shifted = (isr >> cnt) | ((src_val & mask) << (5'd16 - cnt));
                  end
                  new_cnt = isr_cnt + cnt;
                  if (autopush_en && (new_cnt >= shift_thresh)) begin
                    if (!buf_rx_full) begin
                      core_rx_push <= 1'b1;
                      core_rx_data <= {1'b0, in_shift_dir ? shifted[15:8] : shifted[7:0]};
                    end else begin
                      st_overrun <= 1'b1;
                    end
                    isr     <= 16'd0;
                    isr_cnt <= 5'd0;
                  end else begin
                    isr     <= shifted;
                    isr_cnt <= (new_cnt > 5'd16) ? 5'd16 : new_cnt;
                  end
                end
              end

              3'b011: begin // OUT
                begin : blk_out
                  reg [4:0]  cnt;
                  reg [15:0] cur_osr;
                  reg [4:0]  cur_osr_cnt;
                  reg [15:0] out_val;
                  reg [15:0] mask;
                  cnt = (oper[4:0] == 5'd0) ? 5'd16 : oper[4:0];
                  cur_osr     = osr;
                  cur_osr_cnt = osr_cnt;
                  if (autopull_en && (cur_osr_cnt == 5'd0) && !buf_tx_empty) begin
                    core_tx_pop <= 1'b1;
                    cur_osr     = out_shift_dir ? {8'd0, buf_tx_data[7:0]} : {buf_tx_data[7:0], 8'd0};
                    st_ctl      <= buf_tx_data[8];
                    cur_osr_cnt = 5'd8;
                  end
                  mask = (cnt == 5'd16) ? 16'hFFFF : ((16'd1 << cnt) - 16'd1);
                  if (out_shift_dir == 1'b0) begin
                    out_val = (cur_osr >> (5'd16 - cnt)) & mask;
                    osr     <= cur_osr << cnt;
                  end else begin
                    out_val = cur_osr & mask;
                    osr     <= cur_osr >> cnt;
                  end
                  osr_cnt <= (cur_osr_cnt > cnt) ? (cur_osr_cnt - cnt) : 5'd0;

                  case (oper[7:5])
                    3'b000: begin // PINS
                      if (cnt == 5'd4) begin
                        pio_oe   <= out_val[3];
                        pio_side <= out_val[2:1];
                        pio_tx_d <= out_val[0];
                      end else begin
                        pio_tx_d <= out_val[0];
                      end
                    end
                    3'b001: reg_x <= out_val;
                    3'b010: reg_y <= out_val;
                    3'b011: ; // NULL
                    3'b100: ; // EXEC (reserved)
                    3'b101: pio_oe <= out_val[0];
                    3'b110: isr    <= out_val;
                    3'b111: ; // PC handled by take_branch
                  endcase
                end
              end

              3'b100: begin // PUSH / PULL
                if (!oper[7]) begin // PUSH
                  if (!oper[6] || (isr_cnt >= shift_thresh)) begin
                    if (!buf_rx_full) begin
                      core_rx_push <= 1'b1;
                      if (oper[4]) begin // CTL=1
                        core_rx_data <= {1'b1, (oper[3:0] == 4'd0) ? status_vec : {oper[3:0], 4'b0000}};
                      end else begin
                        core_rx_data <= {1'b0, in_shift_dir ? isr[15:8] : isr[7:0]};
                      end
                    end else begin
                      st_overrun <= 1'b1;
                    end
                    isr     <= 16'd0;
                    isr_cnt <= 5'd0;
                  end
                end else begin // PULL
                  if (!oper[6] || (osr_cnt == 5'd0)) begin
                    if (!buf_tx_empty) begin
                      core_tx_pop <= 1'b1;
                      osr         <= out_shift_dir ? {8'd0, buf_tx_data[7:0]} : {buf_tx_data[7:0], 8'd0};
                      st_ctl      <= buf_tx_data[8];
                      osr_cnt     <= 5'd8;
                    end else begin
                      osr     <= reg_x;
                      osr_cnt <= 5'd16;
                    end
                  end
                end
              end

              3'b101: begin // MOV
                begin : blk_mov
                  reg [15:0] m_val;
                  case (oper[4:3])
                    2'b00: m_val = shared_src_val;
                    2'b01: m_val = ~shared_src_val;
                    2'b10: m_val = bitrev16(shared_src_val);
                    2'b11: m_val = {shared_src_val[7:0], shared_src_val[15:8]};
                  endcase
                  case (oper[7:5])
                    3'b000: pio_tx_d <= m_val[0];
                    3'b001: reg_x    <= m_val;
                    3'b010: reg_y    <= m_val;
                    3'b011: ; // NULL
                    3'b100: ; // EXEC
                    3'b101: pio_oe   <= m_val[0];
                    3'b110: begin isr <= m_val; isr_cnt <= 5'd0; end
                    3'b111: begin osr <= m_val; osr_cnt <= 5'd0; end
                  endcase
                end
              end

              3'b110: begin // SET
                case (oper[7:5])
                  3'b000: pio_tx_d <= oper[0];
                  3'b001: reg_x    <= {11'd0, oper[4:0]};
                  3'b010: reg_y    <= {11'd0, oper[4:0]};
                  3'b011: pio_oe   <= oper[0];
                  3'b100: core_irq_set <= oper[0];
                  3'b101: begin
                    timer_en      <= oper[0];
                    timer_cnt     <= 8'd0;
                    timer_expired <= 1'b0;
                    if (!oper[0]) st_timeout <= 1'b0;
                  end
                  3'b110: begin isr <= {11'd0, oper[4:0]}; isr_cnt <= 5'd0; end
                  3'b111: begin osr <= {11'd0, oper[4:0]}; osr_cnt <= 5'd0; end
                endcase
              end

              3'b111: begin // PHY / SYS
                case (oper[7:5])
                  3'b000, 3'b001, 3'b011: begin
                    phy_cmd_valid <= 1'b1;
                    phy_cmd_sub   <= oper[7:5];
                    phy_cmd_arg   <= oper[4:0];
                  end
                  3'b010: begin // PHY_CRC (RD_LO/RD_HI handled locally in core -> ISR)
                    if (oper[4:0] == 5'h11) begin
                      isr     <= phy_crc_val[15:0];
                      isr_cnt <= 5'd16;
                    end else if (oper[4:0] == 5'h12) begin
                      isr     <= phy_crc_val[31:16];
                      isr_cnt <= 5'd16;
                    end else begin
                      phy_cmd_valid <= 1'b1;
                      phy_cmd_sub   <= 3'b010;
                      phy_cmd_arg   <= oper[4:0];
                    end
                  end
                  3'b100: begin // SYS (oper[1] clears sticky status flags; oper[0] reserved)
                    if (oper[1]) begin
                      st_ctl     <= 1'b0;
                      st_abort   <= 1'b0;
                      st_overrun <= 1'b0;
                      st_timeout <= 1'b0;
                    end
                  end
                  3'b101: ; // WAIT_PHY (handled by stall)
                  3'b110: ; // NOP
                  3'b111: core_halted <= 1'b1; // HALT
                endcase
              end
            endcase
          end
        end
      end
    end
  end


`ifdef FORMAL
  reg f_inited = 1'b0;
  reg f_past = 1'b0;
  reg f_prev_core_run = 1'b0;
  reg f_prev_core_halted = 1'b0;

  always @(posedge clk) begin
    f_inited <= 1'b1;
    if (!f_inited) assume (!rst_n);
  end

  always @(posedge clk) begin
    if (!rst_n) begin
      f_past <= 1'b0;
    end else begin
      // 1. Stopped core never fetches IMEM
      if (!core_run) assert (!imem_ren);

      if (f_past) begin
        // 2. While stopped, PC stays at 0, halted stays 0, and no IRQ pulse is emitted
        if (!f_prev_core_run) begin
          assert (pc == 8'd0);
          assert (!core_halted);
          assert (!core_irq_set);
        end
        // 3. HALT is sticky until core_run drops
        if (f_prev_core_run && f_prev_core_halted) begin
          assert (core_halted);
        end
      end

      f_prev_core_run    <= core_run;
      f_prev_core_halted <= core_halted;
      f_past             <= 1'b1;
    end
  end
`endif
endmodule
