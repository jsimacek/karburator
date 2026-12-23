/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Parameterized High-Speed PHY-Assist (HS_PHY).
 * Supports:
 *   - Mode 00: Bypass / Raw
 *   - Mode 01: 10BASE-T Manchester (TX/RX, TP_IDL edge-timeout, NLP/Preamble+SFD)
 *   - Mode 10: USB NRZI + Bit-Stuffing + SE0 EOP + CRC-16
 *   - Mode 11: CAN NRZ + Bit-Stuffing + Arb-Loss + CRC-15
 */

`default_nettype none

module hs_phy #(
    parameter HAS_HS_PHY   = 1,
    parameter HAS_TX_ENC   = 1,
    parameter HAS_RX_DEC   = 1,
    parameter HAS_CRC15_16 = 1
) (
    input  wire       clk,
    input  wire       rst_n,

    // Configuration CSRs (PHY_CFG0..3)
    input  wire [7:0] phy_cfg0, // [1:0]=MODE, [2]=CRC_EN, [3]=CRC_TYPE(0:16,1:15), [4]=ARB_LOSS_EN, [5]=LSB_FIRST
    input  wire [7:0] phy_cfg1, // BIT_DIV (in 60 MHz cycles, e.g. 3=10BT half-bit, 5=FS-USB, 60=CAN)
    input  wire [7:0] phy_cfg2, // PREAMBLE_LEN / RX_IDLE_TO
    input  wire [7:0] phy_cfg3, // [0]=INV_TX, [1]=INV_RX, [2]=DIFF_TX_EN, [3]=J_POL(0:D+=1,D-=0)

    // Core command interface (from ISA 111 PHY/SYS)
    input  wire       cmd_valid,
    input  wire [2:0] cmd_sub,  // 000=PHY_TX, 001=PHY_RX, 010=PHY_CRC, 011=PHY_SPECIAL
    input  wire [4:0] cmd_arg,

    // Buffer interfaces (shared with core when HS_PHY active)
    output reg        tx_pop,
    input  wire [8:0] tx_data,
    input  wire       tx_empty,

    output reg        rx_push,
    output wire [8:0] rx_data,
    input  wire       rx_full,

    // Physical pin interface
    input  wire       rx_in,
    output reg        phy_tx_d,
    output reg        phy_side0,
    output reg        phy_oe,

    // Status flags
    output reg        phy_busy,
    output reg        phy_crc_err,
    output reg        phy_arb_lost,
    output reg        phy_eof
);

  generate
    if (HAS_HS_PHY == 0) begin : gen_no_phy
      assign rx_data = 9'd0;
      always @(*) begin
        tx_pop       = 1'b0;
        rx_push      = 1'b0;
        phy_tx_d     = 1'b0;
        phy_side0    = 1'b0;
        phy_oe       = 1'b0;
        phy_busy     = 1'b0;
        phy_crc_err  = 1'b0;
        phy_arb_lost = 1'b0;
        phy_eof      = 1'b0;
      end
    end else begin : gen_phy

      // Config decode
      wire [1:0] mode        = phy_cfg0[1:0];
      wire       crc_en      = phy_cfg0[2] && (HAS_CRC15_16 != 0);
      wire       crc_type    = phy_cfg0[3]; // 0 = CRC-16 (USB), 1 = CRC-15 (CAN)
      wire       arb_loss_en = phy_cfg0[4];
      wire       lsb_first   = phy_cfg0[5];
      wire       inv_tx      = phy_cfg3[0];
      wire       inv_rx      = phy_cfg3[1];
      wire       rx_sig      = rx_in ^ inv_rx;

      wire [7:0] bit_div     = (phy_cfg1 == 8'd0) ? 8'd1 : phy_cfg1;
      wire [7:0] idle_to     = (phy_cfg2 == 8'd0) ? 8'd12 : phy_cfg2;

      // FSM States
      localparam [3:0]
        ST_IDLE      = 4'd0,
        ST_TX_FETCH  = 4'd1,
        ST_TX_BIT    = 4'd2,
        ST_TX_CRC    = 4'd3,
        ST_TX_EOP    = 4'd4,
        ST_RX_WAIT   = 4'd5,
        ST_RX_BIT    = 4'd6,
        ST_RX_EOF    = 4'd7,
        ST_SPECIAL   = 4'd8;

      reg [3:0]  state;
      reg [7:0]  div_cnt;
      reg [7:0]  to_cnt;
      reg [7:0]  shift_reg;
      reg [4:0]  bit_cnt;     // bit / step counter (shared by TX/RX/CRC/EOP/SPECIAL)
      reg        half_phase;  // For Manchester
      reg        nrzi_state;  // Current NRZI level (1=J, 0=K)
      reg [2:0]  ones_cnt;    // Stuffing counter
      reg        last_bit;    // For CAN stuffing
      reg        stuff_bit;
      reg        tx_eof_seen;
      reg [15:0] crc_reg;
      reg        rx_prev;
      reg        rx_is_eof;

      // Drive RX FIFO data directly from shift_reg (saves 8 flops per hs_phy instance).
      assign rx_data = rx_is_eof ? {1'b1, 1'b1, 1'b0, phy_crc_err, 5'b00000}
                                 : {1'b0, shift_reg};

      // CRC update helper (1 bit)
      function [15:0] next_crc16;
        input [15:0] c;
        input        b;
        reg          fb;
        begin
          // USB CRC-16 reflected (x^16 + x^15 + x^2 + 1 -> 0xA001)
          fb = c[0] ^ b;
          next_crc16 = {1'b0, c[15:1]} ^ (fb ? 16'hA001 : 16'h0000);
        end
      endfunction

      function [14:0] next_crc15;
        input [14:0] c;
        input        b;
        reg          fb;
        begin
          // CAN CRC-15 (x^15 + x^14 + x^10 + x^8 + x^7 + x^4 + x^3 + 1 -> 0x4599)
          fb = c[14] ^ b;
          next_crc15 = {c[13:0], 1'b0} ^ (fb ? 15'h4599 : 15'h0000);
        end
      endfunction

      wire [15:0] crc_init = crc_type ? 16'h0000 : 16'hFFFF;

      always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          state        <= ST_IDLE;
          div_cnt      <= 8'd0;
          to_cnt       <= 8'd0;
          shift_reg    <= 8'd0;
          bit_cnt      <= 5'd0;
          half_phase   <= 1'b0;
          nrzi_state   <= 1'b1;
          ones_cnt     <= 3'd0;
          last_bit     <= 1'b1;
          stuff_bit    <= 1'b0;
          tx_eof_seen  <= 1'b0;
          crc_reg      <= 16'hFFFF;
          rx_prev      <= 1'b0;
          rx_is_eof    <= 1'b0;
          tx_pop       <= 1'b0;
          rx_push      <= 1'b0;
          phy_tx_d     <= 1'b0;
          phy_side0    <= 1'b0;
          phy_oe       <= 1'b0;
          phy_busy     <= 1'b0;
          phy_crc_err  <= 1'b0;
          phy_arb_lost <= 1'b0;
          phy_eof      <= 1'b0;
        end else begin
          tx_pop   <= 1'b0;
          rx_push  <= 1'b0;
          rx_prev  <= rx_sig;

          case (state)
            ST_IDLE: begin
              phy_busy <= 1'b0;
              if (cmd_valid) begin
                case (cmd_sub)
                  3'b000: begin // PHY_TX
                    if (HAS_TX_ENC != 0) begin
                      phy_busy     <= 1'b1;
                      phy_crc_err  <= 1'b0;
                      phy_arb_lost <= 1'b0;
                      phy_eof      <= 1'b0;
                      tx_eof_seen  <= 1'b0;
                      crc_reg      <= crc_init;
                      ones_cnt     <= 3'd0;
                      last_bit     <= 1'b1;
                      nrzi_state   <= 1'b1;
                      stuff_bit    <= 1'b0;
                      phy_oe       <= 1'b1;
                      state        <= ST_TX_FETCH;
                    end
                  end
                  3'b001: begin // PHY_RX
                    if (HAS_RX_DEC != 0) begin
                      phy_busy     <= 1'b1;
                      phy_crc_err  <= 1'b0;
                      phy_arb_lost <= 1'b0;
                      phy_eof      <= 1'b0;
                      crc_reg      <= crc_init;
                      ones_cnt     <= 3'd0;
                      last_bit     <= 1'b1;
                      nrzi_state   <= 1'b1;
                      bit_cnt      <= 5'd0;
                      to_cnt       <= 8'd0;
                      phy_oe       <= 1'b0;
                      state        <= ST_RX_WAIT;
                    end
                  end
                  3'b010: begin // PHY_CRC
                    if (cmd_arg[0]) begin
                      crc_reg <= crc_init;
                    end else begin
                      // Feed byte from tx_data if available, or arg
                      crc_reg <= crc_type ? {1'b0, next_crc15(crc_reg[14:0], cmd_arg[1])}
                                          : next_crc16(crc_reg, cmd_arg[1]);
                    end
                  end
                  3'b011: begin // PHY_SPECIAL
                    phy_busy   <= 1'b1;
                    bit_cnt    <= 5'd0;
                    div_cnt    <= 8'd0;
                    half_phase <= 1'b0;
                    state      <= ST_SPECIAL;
                  end
                  default: ;
                endcase
              end
            end

            ST_TX_FETCH: begin
              if (!tx_empty) begin
                tx_pop <= 1'b1;
                if (tx_data[8]) begin
                  // Control/EOF entry
                  tx_eof_seen <= 1'b1;
                  if (crc_en) begin
                    bit_cnt    <= crc_type ? 5'd15 : 5'd16;
                    div_cnt    <= bit_div - 8'd1;
                    half_phase <= 1'b0;
                    state      <= ST_TX_CRC;
                  end else begin
                    bit_cnt <= 5'd2;
                    div_cnt <= bit_div - 8'd1;
                    state   <= ST_TX_EOP;
                  end
                end else begin
                  shift_reg  <= tx_data[7:0];
                  bit_cnt    <= 5'd8;
                  div_cnt    <= bit_div - 8'd1;
                  half_phase <= 1'b0;
                  state      <= ST_TX_BIT;
                end
              end else begin
                // Underrun / wait
                state <= ST_IDLE;
              end
            end

            ST_TX_BIT: begin
              // Current bit
              begin : blk_tx_bit
                reg cur_b;
                cur_b = stuff_bit ? ((mode == 2'b10) ? 1'b0 : ~last_bit)
                                  : (lsb_first ? shift_reg[0] : shift_reg[7]);

                if (mode == 2'b01) begin
                  // 10BASE-T Manchester: bit 0 -> (10, 01), bit 1 -> (01, 10)
                  if (!half_phase) begin
                    phy_tx_d  <= (~cur_b) ^ inv_tx;
                    phy_side0 <= ( cur_b) ^ inv_tx;
                  end else begin
                    phy_tx_d  <= ( cur_b) ^ inv_tx;
                    phy_side0 <= (~cur_b) ^ inv_tx;
                  end
                end else if (mode == 2'b10) begin
                  // USB NRZI
                  phy_tx_d  <= nrzi_state ^ inv_tx;
                  phy_side0 <= (~nrzi_state) ^ inv_tx;
                end else begin
                  // CAN / Raw NRZ
                  phy_tx_d  <= cur_b ^ inv_tx;
                  phy_side0 <= 1'b0;
                end

                // Arbitration check (CAN)
                if (arb_loss_en && (div_cnt == 8'd0) && (cur_b == 1'b1) && (rx_sig == 1'b0)) begin
                  phy_arb_lost <= 1'b1;
                  phy_oe       <= 1'b0;
                  phy_busy     <= 1'b0;
                  state        <= ST_IDLE;
                end else if (div_cnt != 8'd0) begin
                  div_cnt <= div_cnt - 8'd1;
                end else begin
                  div_cnt <= bit_div - 8'd1;
                  if (mode == 2'b01 && !half_phase) begin
                    half_phase <= 1'b1;
                  end else begin
                    half_phase <= 1'b0;
                    // Advance bit
                    if (stuff_bit) begin
                      stuff_bit <= 1'b0;
                      ones_cnt  <= 3'd0;
                      last_bit  <= cur_b;
                      if (mode == 2'b10 && !cur_b) nrzi_state <= ~nrzi_state;
                    end else begin
                      // Update CRC on unstuffed data bit
                      if (crc_en) begin
                        crc_reg <= crc_type ? {1'b0, next_crc15(crc_reg[14:0], cur_b)}
                                            : next_crc16(crc_reg, cur_b);
                      end
                      // Update stuffing state
                      if (mode == 2'b10) begin
                        if (!cur_b) nrzi_state <= ~nrzi_state;
                        if (cur_b) begin
                          if (ones_cnt == 3'd5) stuff_bit <= 1'b1;
                          ones_cnt <= ones_cnt + 3'd1;
                        end else begin
                          ones_cnt <= 3'd0;
                        end
                      end else if (mode == 2'b11) begin
                        if (cur_b == last_bit) begin
                          if (ones_cnt == 3'd4) stuff_bit <= 1'b1;
                          ones_cnt <= ones_cnt + 3'd1;
                        end else begin
                          ones_cnt <= 3'd1;
                        end
                        last_bit <= cur_b;
                      end

                      shift_reg <= lsb_first ? {1'b0, shift_reg[7:1]} : {shift_reg[6:0], 1'b0};
                      if (bit_cnt == 5'd1) begin
                        // Seamless back-to-back byte load (eliminates 1-cycle inter-byte drift)
                        if (!tx_empty && !tx_data[8]) begin
                          tx_pop    <= 1'b1;
                          shift_reg <= tx_data[7:0];
                          bit_cnt   <= 5'd8;
                        end else begin
                          state <= ST_TX_FETCH;
                        end
                      end else begin
                        bit_cnt <= bit_cnt - 5'd1;
                      end
                    end
                  end
                end
              end
            end

            ST_TX_CRC: begin
              begin : blk_tx_crc
                reg crc_b;
                crc_b = crc_type ? crc_reg[14] : ~crc_reg[0];
                if (mode == 2'b10) begin
                  phy_tx_d  <= nrzi_state ^ inv_tx;
                  phy_side0 <= (~nrzi_state) ^ inv_tx;
                end else begin
                  phy_tx_d  <= crc_b ^ inv_tx;
                  phy_side0 <= 1'b0;
                end
                if (div_cnt != 8'd0) begin
                  div_cnt <= div_cnt - 8'd1;
                end else begin
                  div_cnt <= bit_div - 8'd1;
                  if (mode == 2'b10 && !crc_b) nrzi_state <= ~nrzi_state;
                  crc_reg <= crc_type ? {crc_reg[13:0], 1'b0} : {1'b0, crc_reg[15:1]};
                  if (bit_cnt == 5'd1) begin
                    bit_cnt <= 5'd2;
                    state   <= ST_TX_EOP;
                  end else begin
                    bit_cnt <= bit_cnt - 5'd1;
                  end
                end
              end
            end

            ST_TX_EOP: begin
              if (mode == 2'b01) begin
                // 10BASE-T TP_IDL: '+' (10)
                phy_tx_d  <= 1'b1 ^ inv_tx;
                phy_side0 <= 1'b0 ^ inv_tx;
              end else if (mode == 2'b10) begin
                // USB SE0 (00) then J (10)
                if (bit_cnt > 5'd1) begin
                  phy_tx_d  <= 1'b0 ^ inv_tx;
                  phy_side0 <= 1'b0 ^ inv_tx;
                end else begin
                  phy_tx_d  <= 1'b1 ^ inv_tx;
                  phy_side0 <= 1'b0 ^ inv_tx;
                end
              end else begin
                phy_tx_d  <= 1'b1 ^ inv_tx;
                phy_side0 <= 1'b0;
              end

              if (div_cnt != 8'd0) begin
                div_cnt <= div_cnt - 8'd1;
              end else begin
                div_cnt <= bit_div - 8'd1;
                if (bit_cnt == 5'd0) begin
                  phy_tx_d  <= 1'b0;
                  phy_side0 <= 1'b0;
                  phy_oe    <= 1'b0;
                  phy_eof   <= 1'b1;
                  phy_busy  <= 1'b0;
                  state     <= ST_IDLE;
                end else begin
                  bit_cnt <= bit_cnt - 5'd1;
                end
              end
            end

            ST_RX_WAIT: begin
              // Wait indefinitely for first active edge before arming TP_IDL edge-timeout
              if (rx_sig != rx_prev) begin
                div_cnt <= (mode == 2'b01) ? (bit_div >> 2) : (bit_div >> 1); // Sample mid-half-bit / mid-bit
                to_cnt  <= 8'd0;
                state   <= ST_RX_BIT;
              end
            end

            ST_RX_BIT: begin
              // Edge-resync DPLL + edge-timeout (skip sampling on the EOF timeout cycle)
              if (rx_sig != rx_prev) begin
                to_cnt <= 8'd0;
              end else if (to_cnt >= idle_to) begin
                state <= ST_RX_EOF;
              end else begin
                to_cnt <= to_cnt + 8'd1;
              end

              if ((rx_sig != rx_prev) || (to_cnt < idle_to)) begin
                if (div_cnt != 8'd0) begin
                  div_cnt <= div_cnt - 8'd1;
                end else begin
                  div_cnt <= bit_div - 8'd1;
                  begin : blk_rx_sample
                    reg dec_b;
                    if (mode == 2'b10) begin
                      dec_b = (rx_sig == nrzi_state);
                      nrzi_state <= rx_sig;
                    end else if (mode == 2'b01) begin
                      dec_b = ~rx_sig; // Sampled in 1st half-bit (~cur_b)
                    end else begin
                      dec_b = rx_sig;
                    end

                    // Unstuffing check
                    if (stuff_bit) begin
                      stuff_bit <= 1'b0;
                      ones_cnt  <= 3'd0;
                    end else begin
                      if (mode == 2'b10 && dec_b) begin
                        if (ones_cnt == 3'd5) stuff_bit <= 1'b1;
                        ones_cnt <= ones_cnt + 3'd1;
                      end else if (mode == 2'b10) begin
                        ones_cnt <= 3'd0;
                      end

                      if (crc_en) begin
                        crc_reg <= crc_type ? {1'b0, next_crc15(crc_reg[14:0], dec_b)}
                                            : next_crc16(crc_reg, dec_b);
                      end

                      if (lsb_first) begin
                        shift_reg <= {dec_b, shift_reg[7:1]};
                      end else begin
                        shift_reg <= {shift_reg[6:0], dec_b};
                      end

                      if (bit_cnt == 5'd7) begin
                        bit_cnt <= 5'd0;
                        if (!rx_full) begin
                          rx_push   <= 1'b1;
                          rx_is_eof <= 1'b0;
                        end
                      end else begin
                        bit_cnt <= bit_cnt + 5'd1;
                      end
                    end
                  end
                end
              end
            end

            ST_RX_EOF: begin
              phy_eof <= 1'b1;
              if (crc_en) begin
                phy_crc_err <= crc_type ? (crc_reg[14:0] != 15'd0)
                                        : (crc_reg != 16'h800D);
              end
              if (!rx_full) begin
                rx_push   <= 1'b1;
                rx_is_eof <= 1'b1;
              end
              phy_busy <= 1'b0;
              state    <= ST_IDLE;
            end

            ST_SPECIAL: begin
              // cmd_arg: 0=10BT NLP (6 cycles '+'), 1=SE0 (2 bit-times), 2=Reset/Idle
              if (cmd_arg == 5'd0) begin
                phy_oe    <= 1'b1;
                phy_tx_d  <= 1'b1 ^ inv_tx;
                phy_side0 <= 1'b0 ^ inv_tx;
                if (bit_cnt == 5'd5) begin
                  phy_tx_d  <= 1'b0;
                  phy_side0 <= 1'b0;
                  phy_oe    <= 1'b0;
                  phy_busy  <= 1'b0;
                  state     <= ST_IDLE;
                end else begin
                  bit_cnt <= bit_cnt + 5'd1;
                end
              end else if (cmd_arg == 5'd1) begin
                // SE0 for 2 * bit_div cycles without 8-bit shift overflow (handles bit_div=1..255)
                phy_oe    <= 1'b1;
                phy_tx_d  <= 1'b0 ^ inv_tx;
                phy_side0 <= 1'b0 ^ inv_tx;
                if (div_cnt + 8'd1 >= bit_div) begin
                  div_cnt <= 8'd0;
                  if (half_phase) begin
                    phy_oe     <= 1'b0;
                    phy_busy   <= 1'b0;
                    half_phase <= 1'b0;
                    state      <= ST_IDLE;
                  end else begin
                    half_phase <= 1'b1;
                  end
                end else begin
                  div_cnt <= div_cnt + 8'd1;
                end
              end else begin
                phy_tx_d  <= 1'b0;
                phy_side0 <= 1'b0;
                phy_oe    <= 1'b0;
                phy_busy  <= 1'b0;
                state     <= ST_IDLE;
              end
            end

            default: state <= ST_IDLE;
          endcase
        end
      end

    end
  endgenerate

endmodule
