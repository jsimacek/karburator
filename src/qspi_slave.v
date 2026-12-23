/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator 4-bit Full-Duplex QSPI Slave + 60 MHz Oversampling CDC.
 *   - 2 SCLK cycles per byte, high nibble first
 *   - 2-byte command header + 16-bit live status snapshot on DOUT
 *   - Supports POLL, BUF_WR, BUF_RD, BUF_XFER, IMEM_WR, CSR_WR, CSR_RD, CTRL
 */

`default_nettype none

module qspi_slave (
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
    output wire        imem_lo_wr_en,
    output wire        imem_wr_en,
    output reg  [2:0] imem_wr_core,
    output reg  [5:0] imem_wr_addr,
    output wire [7:0] imem_wr_byte,

    // CSR interface
    output wire        csr_wr_en,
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

  // 2-FF Synchronizers (plus 1 FF for edge detect)
  reg [2:0] sclk_sync;
  reg [2:0] cs_sync;
  reg [3:0] din_sync0;
  reg [3:0] din_sync1;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      sclk_sync <= 3'b000;
      cs_sync   <= 3'b111;
      din_sync0 <= 4'd0;
      din_sync1 <= 4'd0;
    end else begin
      sclk_sync <= {sclk_sync[1:0], qspi_sclk};
      cs_sync   <= {cs_sync[1:0],   qspi_cs_n};
      din_sync0 <= qspi_din;
      din_sync1 <= din_sync0;
    end
  end

  wire cs_active = !cs_sync[1];
  wire cs_fall   = (cs_sync[2:1] == 2'b10);
  wire cs_rise   = (cs_sync[2:1] == 2'b01);
  wire sclk_rise = (sclk_sync[2:1] == 2'b01);

  // Protocol state
  reg       nibble_phase;
  reg [3:0] hi_nib;
  reg [1:0] byte_idx; // Saturating: 0=header0, 1=header1, 2=payload
  reg [7:0] tx_byte;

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
  reg [7:0] ctrl_mask_q;
  reg [3:0] ctrl_pulse_q;

  assign ctrl_start_mask = ctrl_pulse_q[0] ? ctrl_mask_q : 8'd0;
  assign ctrl_stop_mask  = ctrl_pulse_q[1] ? ctrl_mask_q : 8'd0;
  assign ctrl_flush_mask = ctrl_pulse_q[2] ? ctrl_mask_q : 8'd0;
  assign ctrl_clr_mask   = ctrl_pulse_q[3] ? ctrl_mask_q : 8'd0;

  wire [7:0] rx_byte_comb = {hi_nib, din_sync1};
  wire       byte_tick    = cs_active && sclk_rise && nibble_phase;

  assign qspi_dout      = nibble_phase ? tx_byte[3:0] : tx_byte[7:4];
  assign qspi_rdy       = !((cmd_op == 3'b001 || cmd_op == 3'b011) && (byte_idx >= 2'd2) && sel_tx_full);
  assign buf_rd_flen_en = (cmd_op == 3'b010 || cmd_op == 3'b011) && (byte_idx == 2'd1);
  assign buf_rd_max_len = (cmd_op == 3'b010) ? rx_byte_comb[6:0] : 7'd0;
  assign csr_addr       = csr_addr_q;
  assign csr_rd_en      = csr_rd_pending;
  assign csr_wr_en      = byte_tick && (cmd_op == 3'b101) && (byte_idx >= 2'd2);
  assign csr_wdata      = rx_byte_comb;
  assign imem_lo_wr_en  = byte_tick && (cmd_op == 3'b100) && (byte_idx >= 2'd2) && imem_lo_phase;
  assign imem_wr_en     = byte_tick && (cmd_op == 3'b100) && (byte_idx >= 2'd2) && !imem_lo_phase;
  assign imem_wr_byte   = rx_byte_comb;

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      nibble_phase     <= 1'b0;
      hi_nib           <= 4'd0;
      byte_idx         <= 2'd0;
      tx_byte          <= 8'd0;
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
      ctrl_mask_q      <= 8'd0;
      ctrl_pulse_q     <= 4'd0;
    end else begin
      buf_tx_push     <= 1'b0;
      buf_rx_pop      <= 1'b0;
      ctrl_pulse_q    <= 4'd0;

      // Delayed EOF append for BUF_XFER when TX_LEN completes
      if (xfer_eof_pending) begin
        buf_tx_push      <= 1'b1;
        buf_tx_data      <= 9'h180; // {1'b1, EOF=0x80}
        xfer_eof_pending <= 1'b0;
        xfer_eof_sent    <= 1'b1;
      end

      // 1-cycle pipelined CSR readback (breaks QSPI -> 8-core mux -> tx_byte critical path)
      if (csr_rd_pending) begin
        tx_byte        <= csr_rdata;
        csr_addr_q     <= csr_addr_q + 5'd1;
        csr_rd_pending <= 1'b0;
      end

      if (!cs_active) begin
        nibble_phase   <= 1'b0;
        byte_idx       <= 2'd0;
        csr_rd_pending <= 1'b0;
        tx_byte        <= irq_snapshot;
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
        nibble_phase <= 1'b0;
        byte_idx     <= 2'd0;
        tx_byte      <= irq_snapshot;
      end else if (sclk_rise) begin
        if (!nibble_phase) begin
          hi_nib       <= din_sync1;
          nibble_phase <= 1'b1;
        end else begin
          begin : blk_byte
            reg [7:0] rx_byte;
            rx_byte      = {hi_nib, din_sync1};
            nibble_phase <= 1'b0;
            byte_idx     <= (byte_idx == 2'd2) ? 2'd2 : (byte_idx + 2'd1);

            if (byte_idx == 2'd0) begin
              cmd_op           <= rx_byte[7:5];
              sel_core         <= rx_byte[4:2];
              cmd_sub          <= rx_byte[1:0];
              csr_is_core      <= rx_byte[0];
              csr_core         <= rx_byte[4:2];
              imem_wr_core     <= rx_byte[4:2];
              tx_byte          <= err_snapshot;
              xfer_eof_sent    <= 1'b0;
              xfer_eof_pending <= 1'b0;
            end else if (byte_idx == 2'd1) begin
              cmd_param <= rx_byte;
              case (cmd_op)
                3'b000: tx_byte <= 8'h00; // POLL
                3'b001: tx_byte <= 8'h00; // BUF_WR
                3'b010: begin // BUF_RD
                  tx_byte        <= {sel_rx_frame_eof, sel_rx_frame_len};
                  rd_rem_payload <= sel_rx_frame_len;
                  rd_send_status <= sel_rx_frame_eof;
                end
                3'b011: begin // BUF_XFER
                  xfer_tx_rem    <= rx_byte[6:0];
                  tx_byte        <= {sel_rx_frame_eof, sel_rx_frame_len};
                  rd_rem_payload <= sel_rx_frame_len;
                  rd_send_status <= sel_rx_frame_eof;
                  if (rx_byte[6:0] == 7'd0 && cmd_sub[1]) begin
                    xfer_eof_pending <= 1'b1;
                  end
                end
                3'b100: begin // IMEM_WR
                  imem_wr_addr  <= rx_byte[5:0];
                  imem_lo_phase <= 1'b1;
                  tx_byte       <= 8'h00;
                end
                3'b101: begin // CSR_WR
                  csr_addr_q <= rx_byte[4:0];
                  tx_byte    <= 8'h00;
                end
                3'b110: begin // CSR_RD
                  csr_addr_q     <= rx_byte[4:0];
                  csr_rd_pending <= 1'b1;
                end
                3'b111: begin // CTRL
                  tx_byte      <= 8'h00;
                  ctrl_mask_q  <= rx_byte;
                  ctrl_pulse_q <= (4'b0001 << cmd_sub);
                end
              endcase
            end else begin
              // Payload bytes (byte_idx >= 2)
              case (cmd_op)
                3'b001: begin // BUF_WR
                  buf_tx_push <= 1'b1;
                  buf_tx_data <= {1'b0, rx_byte};
                  tx_byte     <= 8'h00;
                end
                3'b010: begin // BUF_RD
                  if (rd_rem_payload != 7'd0) begin
                    tx_byte        <= sel_rx_data[7:0];
                    buf_rx_pop     <= 1'b1;
                    rd_rem_payload <= rd_rem_payload - 7'd1;
                  end else if (rd_send_status) begin
                    tx_byte        <= sel_rx_data[7:0];
                    buf_rx_pop     <= 1'b1;
                    rd_send_status <= 1'b0;
                  end else begin
                    tx_byte <= 8'h00;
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
                    tx_byte        <= sel_rx_data[7:0];
                    buf_rx_pop     <= 1'b1;
                    rd_rem_payload <= rd_rem_payload - 7'd1;
                  end else if (rd_send_status) begin
                    tx_byte        <= sel_rx_data[7:0];
                    buf_rx_pop     <= 1'b1;
                    rd_send_status <= 1'b0;
                  end else begin
                    tx_byte <= 8'h00;
                  end
                end
                3'b100: begin // IMEM_WR
                  if (imem_lo_phase) begin
                    imem_lo_phase <= 1'b0;
                  end else begin
                    imem_wr_addr  <= imem_wr_addr + 6'd1;
                    imem_lo_phase <= 1'b1;
                  end
                  tx_byte <= 8'h00;
                end
                3'b101: begin // CSR_WR
                  csr_addr_q <= csr_addr_q + 5'd1;
                  tx_byte    <= 8'h00;
                end
                3'b110: begin // CSR_RD
                  csr_rd_pending <= 1'b1;
                end
                default: tx_byte <= 8'h00;
              endcase
            end
          end
        end
      end
    end
  end

endmodule
