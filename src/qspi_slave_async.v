/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator 4-bit Full-Duplex QSPI Slave with qspi_sclk-clocked front-end + async CDC FIFOs.
 * Drop-in replacement for src/qspi_slave.v:
 *   - Eliminates the clk/4 (15 MHz) oversampling ceiling on SCLK.
 *   - Drives qspi_dout directly from the qspi_sclk domain (~16 ns pad+FF round-trip).
 *   - Crosses bytes safely between qspi_sclk and system clk via two 4-entry Gray-pointer FIFOs.
 *   - Preserves identical wire protocol (POLL, BUF_WR, BUF_RD, BUF_XFER, IMEM_WR, CSR_WR, CSR_RD, CTRL).
 *
 * Note: requires SDC constraints:
 *   create_clock -name qspi_sclk -period <T> [get_ports ...]
 *   set_clock_groups -asynchronous -group [get_clocks clk] -group [get_clocks qspi_sclk]
 */

`default_nettype none

module qspi_slave_async (
    input  wire       clk,
    input  wire       rst_n,

    // QSPI physical pins
    input  wire       qspi_sclk,
    input  wire       qspi_cs_n,
    input  wire [3:0] qspi_din,
    output wire [3:0] qspi_dout,
    output wire       qspi_rdy,

    // Live 16-bit status snapshot
    input  wire [7:0] irq_snapshot,
    input  wire [7:0] err_snapshot,

    // Selected core buffer interface
    output reg  [2:0] sel_core,
    output reg        buf_tx_push,
    output reg  [8:0] buf_tx_data,
    input  wire       sel_tx_full,

    output reg        buf_rx_pop,
    input  wire [8:0] sel_rx_data,
    output wire       buf_rd_flen_en,
    output wire [6:0] buf_rd_max_len,
    input  wire [6:0] sel_rx_frame_len,
    input  wire       sel_rx_frame_eof,

    // IMEM write interface
    output wire       imem_lo_wr_en,
    output wire       imem_wr_en,
    output reg  [2:0] imem_wr_core,
    output reg  [5:0] imem_wr_addr,
    output wire [7:0] imem_wr_byte,

    // CSR interface
    output wire       csr_wr_en,
    output wire       csr_rd_en,
    output reg        csr_is_core,
    output reg  [2:0] csr_core,
    output wire [4:0] csr_addr,
    output wire [7:0] csr_wdata,
    input  wire [7:0] csr_rdata,

    // Atomic CTRL pulses (1-cycle)
    output wire [7:0] ctrl_start_mask,
    output wire [7:0] ctrl_stop_mask,
    output wire [7:0] ctrl_flush_mask,
    output wire [7:0] ctrl_clr_mask
);

  // ==========================================================================
  // 1. qspi_sclk clock domain (tiny nibble shifter + direct DOUT launch)
  // ==========================================================================
  wire sclk_rst_n = rst_n && !qspi_cs_n;

  reg       nibble_phase;
  reg [3:0] hi_nib;
  reg [7:0] tx_byte_sclk;

  wire [7:0] rx_fifo_wr_data = {hi_nib, qspi_din};
  wire       rx_fifo_full;
  wire       rx_fifo_wr_en   = nibble_phase && !rx_fifo_full;

  wire [7:0] tx_fifo_rd_data;
  wire       tx_fifo_empty;

  reg [1:0] hdr_byte_sclk; // 0=irq_snapshot, 1=err_snapshot, 2=payload from u_tx_cdc
  wire [7:0] active_tx_byte = (hdr_byte_sclk == 2'd0) ? irq_snapshot :
                              (hdr_byte_sclk == 2'd1) ? err_snapshot :
                                                        tx_byte_sclk;
  assign qspi_dout = nibble_phase ? active_tx_byte[3:0] : active_tx_byte[7:4];
  assign qspi_rdy  = !rx_fifo_full && !sel_tx_full;

  wire tx_fifo_rd_en = nibble_phase && (hdr_byte_sclk >= 2'd1) && !tx_fifo_empty;

  always @(posedge qspi_sclk or negedge sclk_rst_n) begin
    if (!sclk_rst_n) begin
      nibble_phase  <= 1'b0;
      hi_nib        <= 4'd0;
      tx_byte_sclk  <= 8'd0;
      hdr_byte_sclk <= 2'd0;
    end else if (!nibble_phase) begin
      hi_nib       <= qspi_din;
      nibble_phase <= 1'b1;
    end else begin
      nibble_phase <= 1'b0;
      if (hdr_byte_sclk < 2'd2) hdr_byte_sclk <= hdr_byte_sclk + 2'd1;
      if (hdr_byte_sclk >= 2'd1)
        tx_byte_sclk <= tx_fifo_empty ? 8'd0 : tx_fifo_rd_data;
    end
  end

  // ==========================================================================
  // 2. Async CDC FIFOs (qspi_sclk <-> system clk)
  // ==========================================================================
  wire [7:0] rx_fifo_rd_data;
  wire       rx_fifo_empty;
  wire       rx_fifo_rd_en;

  reg        tx_fifo_wr_en;
  reg  [7:0] tx_fifo_wr_data;
  wire       tx_fifo_full;

  qspi_cdc_fifo #(.WIDTH(8), .ADDR_BITS(2)) u_rx_cdc (
    .wr_clk  (qspi_sclk),
    .wr_rst_n(rst_n),
    .wr_en   (rx_fifo_wr_en),
    .wr_data (rx_fifo_wr_data),
    .wr_full (rx_fifo_full),
    .rd_clk  (clk),
    .rd_rst_n(rst_n),
    .rd_en   (rx_fifo_rd_en),
    .rd_data (rx_fifo_rd_data),
    .rd_empty(rx_fifo_empty)
  );

  qspi_cdc_fifo #(.WIDTH(8), .ADDR_BITS(2)) u_tx_cdc (
    .wr_clk  (clk),
    .wr_rst_n(sclk_rst_n),
    .wr_en   (tx_fifo_wr_en),
    .wr_data (tx_fifo_wr_data),
    .wr_full (tx_fifo_full),
    .rd_clk  (qspi_sclk),
    .rd_rst_n(sclk_rst_n),
    .rd_en   (tx_fifo_rd_en),
    .rd_data (tx_fifo_rd_data),
    .rd_empty(tx_fifo_empty)
  );

  // ==========================================================================
  // 3. System clock (60 MHz) protocol FSM (matches src/qspi_slave.v)
  // ==========================================================================
  reg [2:0] cs_sync;
  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) cs_sync <= 3'b111;
    else        cs_sync <= {cs_sync[1:0], qspi_cs_n};
  end

  wire cs_active = !cs_sync[1];
  wire cs_fall   = (cs_sync[2:1] == 2'b10);
  wire cs_rise   = (cs_sync[2:1] == 2'b01);

  reg [1:0] byte_idx;
  reg [2:0] cmd_op;
  reg [1:0] cmd_sub;
  reg [7:0] cmd_param;

  reg [6:0] rd_rem_payload;
  reg       rd_send_status;
  reg [6:0] xfer_tx_rem;
  reg       xfer_eof_pending;
  reg       xfer_eof_sent;

  reg       imem_lo_phase;
  reg [4:0] csr_addr_q;
  reg       csr_rd_pending;
  reg [1:0] csr_rd_wait;     // 0=idle, 1=wait cycle (let 4-pair chain settle), 2=capture
  reg [1:0] rd_flen_state;   // 0=idle, 1=wait cycle, 2=capture {eof, len}
  reg [6:0] rd_flen_max_q;
  reg [1:0] rd_data_state;   // 0=idle, 1=wait cycle, 2=capture payload byte
  reg [7:0] ctrl_mask_q;
  reg [3:0] ctrl_pulse_q;

  assign ctrl_start_mask = ctrl_pulse_q[0] ? ctrl_mask_q : 8'd0;
  assign ctrl_stop_mask  = ctrl_pulse_q[1] ? ctrl_mask_q : 8'd0;
  assign ctrl_flush_mask = ctrl_pulse_q[2] ? ctrl_mask_q : 8'd0;
  assign ctrl_clr_mask   = ctrl_pulse_q[3] ? ctrl_mask_q : 8'd0;

  // Pause popping RX CDC FIFO during 2-cycle daisy-chain readbacks (preserves 60 MHz timing)
  wire rd_busy         = (csr_rd_wait != 2'd0) || (rd_flen_state != 2'd0) || (rd_data_state != 2'd0);
  wire byte_tick       = !rx_fifo_empty && !rd_busy;
  assign rx_fifo_rd_en = byte_tick;

  assign buf_rd_flen_en = (rd_flen_state != 2'd0);
  assign buf_rd_max_len = rd_flen_max_q;
  assign csr_addr       = csr_addr_q;
  assign csr_rd_en      = csr_rd_pending;
  assign csr_wr_en      = byte_tick && (cmd_op == 3'b101) && (byte_idx >= 2'd2);
  assign csr_wdata      = rx_fifo_rd_data;
  assign imem_lo_wr_en  = byte_tick && (cmd_op == 3'b100) && (byte_idx >= 2'd2) && imem_lo_phase;
  assign imem_wr_en     = byte_tick && (cmd_op == 3'b100) && (byte_idx >= 2'd2) && !imem_lo_phase;
  assign imem_wr_byte   = rx_fifo_rd_data;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      byte_idx         <= 2'd0;
      cmd_op           <= 3'd0;
      sel_core         <= 3'd0;
      cmd_sub          <= 2'd0;
      cmd_param        <= 8'd0;
      buf_tx_push      <= 1'b0;
      buf_tx_data      <= 9'd0;
      buf_rx_pop       <= 1'b0;
      rd_rem_payload   <= 7'd0;
      rd_send_status   <= 1'b0;
      xfer_tx_rem      <= 7'd0;
      xfer_eof_pending <= 1'b0;
      xfer_eof_sent    <= 1'b0;
      imem_wr_core     <= 3'd0;
      imem_wr_addr     <= 6'd0;
      imem_lo_phase    <= 1'b1;
      csr_is_core      <= 1'b0;
      csr_core         <= 3'd0;
      csr_addr_q       <= 5'd0;
      csr_rd_pending   <= 1'b0;
      csr_rd_wait      <= 2'd0;
      rd_flen_state    <= 2'd0;
      rd_flen_max_q    <= 7'd0;
      rd_data_state    <= 2'd0;
      ctrl_mask_q      <= 8'd0;
      ctrl_pulse_q     <= 4'd0;
      tx_fifo_wr_en    <= 1'b0;
      tx_fifo_wr_data  <= 8'd0;
    end else begin
      buf_tx_push   <= 1'b0;
      buf_rx_pop    <= 1'b0;
      ctrl_pulse_q  <= 4'd0;
      tx_fifo_wr_en <= 1'b0;

      // Delayed EOF append for BUF_XFER when TX_LEN completes
      if (xfer_eof_pending) begin
        buf_tx_push      <= 1'b1;
        buf_tx_data      <= 9'h180;
        xfer_eof_pending <= 1'b0;
        xfer_eof_sent    <= 1'b1;
      end

      // 2-cycle pipelined CSR readback -> TX CDC FIFO (breaks 4-pair round-trip)
      if (csr_rd_wait == 2'd1) begin
        csr_rd_wait <= 2'd2;
      end else if (csr_rd_wait == 2'd2) begin
        if (!tx_fifo_full) begin
          tx_fifo_wr_en   <= 1'b1;
          tx_fifo_wr_data <= csr_rdata;
        end
        csr_addr_q     <= csr_addr_q + 5'd1;
        csr_rd_pending <= 1'b0;
        csr_rd_wait    <= 2'd0;
      end

      // 2-cycle pipelined BUF_RD/BUF_XFER frame-length readback -> TX CDC FIFO
      if (rd_flen_state == 2'd1) begin
        rd_flen_state <= 2'd2;
      end else if (rd_flen_state == 2'd2) begin
        if (!tx_fifo_full) begin
          tx_fifo_wr_en   <= 1'b1;
          tx_fifo_wr_data <= {sel_rx_frame_eof, sel_rx_frame_len};
        end
        rd_rem_payload <= sel_rx_frame_len;
        rd_send_status <= sel_rx_frame_eof;
        rd_flen_state  <= 2'd0;
      end

      // 2-cycle pipelined BUF_RD/BUF_XFER payload byte readback -> TX CDC FIFO
      if (rd_data_state == 2'd1) begin
        rd_data_state <= 2'd2;
      end else if (rd_data_state == 2'd2) begin
        if (!tx_fifo_full) begin
          tx_fifo_wr_en   <= 1'b1;
          tx_fifo_wr_data <= sel_rx_data[7:0];
        end
        buf_rx_pop    <= 1'b1;
        rd_data_state <= 2'd0;
      end

      if (byte_tick) begin
        begin : blk_byte
          reg [7:0] rx_byte;
          rx_byte  = rx_fifo_rd_data;
          byte_idx <= (byte_idx == 2'd2) ? 2'd2 : (byte_idx + 2'd1);

          if (byte_idx == 2'd0) begin
            cmd_op           <= rx_byte[7:5];
            sel_core         <= rx_byte[4:2];
            cmd_sub          <= rx_byte[1:0];
            csr_is_core      <= rx_byte[0];
            csr_core         <= rx_byte[4:2];
            imem_wr_core     <= rx_byte[4:2];
            xfer_eof_sent    <= 1'b0;
            xfer_eof_pending <= 1'b0;
          end else if (byte_idx == 2'd1) begin
            cmd_param <= rx_byte;
            case (cmd_op)
              3'b010: begin // BUF_RD
                rd_flen_max_q <= rx_byte[6:0];
                rd_flen_state <= 2'd1;
              end
              3'b011: begin // BUF_XFER
                xfer_tx_rem   <= rx_byte[6:0];
                rd_flen_max_q <= 7'd0;
                rd_flen_state <= 2'd1;
                if (rx_byte[6:0] == 7'd0 && cmd_sub[1]) begin
                  xfer_eof_pending <= 1'b1;
                end
              end
              3'b100: begin // IMEM_WR
                imem_wr_addr  <= rx_byte[5:0];
                imem_lo_phase <= 1'b1;
              end
              3'b101: begin // CSR_WR
                csr_addr_q <= rx_byte[4:0];
              end
              3'b110: begin // CSR_RD
                csr_addr_q     <= rx_byte[4:0];
                csr_rd_pending <= 1'b1;
                csr_rd_wait    <= 2'd1;
              end
              3'b111: begin // CTRL
                ctrl_mask_q  <= rx_byte;
                ctrl_pulse_q <= (4'b0001 << cmd_sub);
              end
              default: ;
            endcase
          end else begin
            // Payload bytes (byte_idx >= 2)
            case (cmd_op)
              3'b001: begin // BUF_WR
                buf_tx_push <= 1'b1;
                buf_tx_data <= {1'b0, rx_byte};
              end
              3'b010: begin // BUF_RD
                if (rd_rem_payload != 7'd0) begin
                  rd_data_state  <= 2'd1;
                  rd_rem_payload <= rd_rem_payload - 7'd1;
                end else if (rd_send_status) begin
                  rd_data_state  <= 2'd1;
                  rd_send_status <= 1'b0;
                end
              end
              3'b011: begin // BUF_XFER
                if (xfer_tx_rem != 7'd0) begin
                  buf_tx_push <= 1'b1;
                  buf_tx_data <= {1'b0, rx_byte};
                  xfer_tx_rem <= xfer_tx_rem - 7'd1;
                  if (xfer_tx_rem == 7'd1 && cmd_sub[1]) begin
                    xfer_eof_pending <= 1'b1;
                  end
                end
                if (rd_rem_payload != 7'd0) begin
                  rd_data_state  <= 2'd1;
                  rd_rem_payload <= rd_rem_payload - 7'd1;
                end else if (rd_send_status) begin
                  rd_data_state  <= 2'd1;
                  rd_send_status <= 1'b0;
                end
              end
              3'b100: begin // IMEM_WR
                if (imem_lo_phase) begin
                  imem_lo_phase <= 1'b0;
                end else begin
                  imem_wr_addr  <= imem_wr_addr + 6'd1;
                  imem_lo_phase <= 1'b1;
                end
              end
              3'b101: begin // CSR_WR
                csr_addr_q <= csr_addr_q + 5'd1;
              end
              3'b110: begin // CSR_RD
                csr_rd_pending <= 1'b1;
                csr_rd_wait    <= 2'd1;
              end
              default: ;
            endcase
          end
        end
      end else if (!cs_active && !rd_busy) begin
        byte_idx       <= 2'd0;
        csr_rd_pending <= 1'b0;
        if (cs_rise) begin
          if ((cmd_op == 3'b001) && (byte_idx >= 2'd2) && cmd_sub[1]) begin
            buf_tx_push <= 1'b1;
            buf_tx_data <= {1'b1, cmd_param};
          end else if ((cmd_op == 3'b011) && (byte_idx >= 2'd2) && cmd_sub[1] && !xfer_eof_sent && !xfer_eof_pending) begin
            buf_tx_push <= 1'b1;
            buf_tx_data <= 9'h180;
          end
        end
      end else if (cs_fall) begin
        byte_idx <= 2'd0;
      end
    end
  end

endmodule
