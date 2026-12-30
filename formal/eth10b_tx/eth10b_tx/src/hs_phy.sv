/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Generalized High-Speed PHY-Assist (HS_PHY).
 * Composable orthogonal primitives (100% backward-compatible with legacy mode encodings):
 *   - Line coding (phy_cfg0[1:0]):
 *       00 = NRZ (Bypass / Raw / UART / HDLC / CAN)
 *       01 = Manchester (10BASE-T, DALI, IEEE 802.3)
 *       10 = NRZI (USB, HDLC/SDLC)
 *       11 = NRZ (legacy CAN alias)
 *   - Bit-stuffing (phy_cfg0[7:6], TX & RX):
 *       00 = Auto (legacy default: 10->ones x6, 11->same x5, else off)
 *       01 = Disabled
 *       10 = Ones-only x6 (USB / HDLC)
 *       11 = Same-level x5 (CAN)
 *   - CRC engine (phy_cfg0[2]=EN, phy_cfg0[3]=CRC_TYPE, phy_cfg3[5:4]=CRC_POLY_EXT):
 *       ext=00, type=0 : CRC-16/ARC (USB, reflected, 0xA001, init 0xFFFF, xorout 0xFFFF)
 *       ext=00, type=1 : CRC-15/CAN (normal,    0x4599, init 0x0000, xorout 0x0000)
 *       ext=01         : CRC-32/IEEE 802.3 (reflected, 0xEDB88320, init ~0, xorout ~0)
 *       ext=10         : CRC-32C Castagnoli (reflected, 0x82F63B78, init ~0, xorout ~0)
 *       ext=11         : CRC-32/MPEG-2 (normal, 0x04C11DB7, init ~0, xorout 0)
 *   - Arbitration / collision detect (phy_cfg0[4]): works on any NRZ/NRZI mode.
 */

`default_nettype none

module hs_phy #(
    parameter HAS_HS_PHY   = 1,
    parameter HAS_TX_ENC   = 1,
    parameter HAS_RX_DEC   = 1,
    parameter HAS_CRC15_16 = 1,
    parameter HAS_CRC32    = 1
) (
    input  wire       clk,
    input  wire       rst_n,

    // Configuration CSRs (PHY_CFG0..3)
    input  wire [7:0] phy_cfg0, // [1:0]=LINE_MODE, [2]=CRC_EN, [3]=CRC_TYPE(0:16,1:15), [4]=ARB_LOSS_EN, [5]=LSB_FIRST, [7:6]=STUFF_CFG
    input  wire [7:0] phy_cfg1, // BIT_DIV (in 60 MHz cycles, e.g. 3=10BT half-bit, 5=FS-USB, 60=CAN)
    input  wire [7:0] phy_cfg2, // PREAMBLE_LEN / RX_IDLE_TO
    input  wire [7:0] phy_cfg3, // [0]=INV_TX, [1]=INV_RX, [2]=DIFF_TX_EN, [3]=J_POL, [5:4]=CRC_POLY_EXT, [6]=SE0_EOF_EN

    // Core command interface (from ISA 111 PHY/SYS)
    input  wire       cmd_valid,
    input  wire [2:0] cmd_sub,  // 000=PHY_TX, 001=PHY_RX, 010=PHY_CRC, 011=PHY_SPECIAL
    input  wire [4:0] cmd_arg,

    // Buffer interfaces (shared with core when HS_PHY active)
    output wire       tx_pop,
    input  wire [8:0] tx_data,
    input  wire       tx_empty,

    output wire       rx_push,
    output wire [8:0] rx_data,
    input  wire       rx_full,

    // Physical pin interface
    input  wire       rx_in,
    input  wire       aux_in,
    output wire       phy_tx_d,
    output wire       phy_side0,
    output wire       phy_oe,

    // Status flags
    output wire       phy_busy,
    output wire       phy_crc_err,
    output wire       phy_arb_lost,
    output wire       phy_eof
);

  generate
    if (HAS_HS_PHY == 0) begin : gen_no_phy
      assign rx_data = 9'd0;
      assign tx_pop       = 1'b0;
      assign rx_push      = 1'b0;
      assign phy_tx_d     = 1'b0;
      assign phy_side0    = 1'b0;
      assign phy_oe       = 1'b0;
      assign phy_busy     = 1'b0;
      assign phy_crc_err  = 1'b0;
      assign phy_arb_lost = 1'b0;
      assign phy_eof      = 1'b0;
    end else begin : gen_phy

      // Orthogonal configuration decode
      wire [1:0] mode         = phy_cfg0[1:0];
      wire       is_manch     = (mode == 2'b01);
      wire       is_nrzi      = (mode == 2'b10);
      wire [1:0] stuff_cfg    = phy_cfg0[7:6];
      wire       stuff_ones   = (stuff_cfg == 2'b10) || ((stuff_cfg == 2'b00) && is_nrzi);
      wire       stuff_same   = (stuff_cfg == 2'b11) || ((stuff_cfg == 2'b00) && (mode == 2'b11));

      wire [1:0] crc_poly_ext = (HAS_CRC32 != 0) ? phy_cfg3[5:4] : 2'b00;
      wire       use_crc32    = (HAS_CRC32 != 0) && (crc_poly_ext != 2'b00);
      wire       crc_type     = phy_cfg0[3]; // ext=00: 0=CRC-16 (USB), 1=CRC-15 (CAN)
      wire       crc_en       = phy_cfg0[2] && ((HAS_CRC15_16 != 0) || use_crc32);
      wire       crc_is_norm  = use_crc32 ? (crc_poly_ext == 2'b11) : crc_type; // MSB-first: CAN-15, MPEG-2
      wire       crc_xorout   = use_crc32 ? (crc_poly_ext != 2'b11) : (!crc_type);

      wire       arb_loss_en  = phy_cfg0[4];
      wire       lsb_first    = phy_cfg0[5];
      wire       inv_tx       = phy_cfg3[0];
      wire       inv_rx       = phy_cfg3[1];
      wire       diff_tx      = is_manch || is_nrzi || phy_cfg3[2];
      wire       se0_eof_en   = phy_cfg3[6];
      wire       rx_sig       = rx_in ^ inv_rx;
      wire       aux_sig      = aux_in ^ inv_rx;
      wire       se0_active   = se0_eof_en && is_nrzi && !rx_sig && !aux_sig;

      wire [7:0] bit_div      = (phy_cfg1 == 8'd0) ? 8'd1 : phy_cfg1;
      wire [7:0] idle_to      = (phy_cfg2 == 8'd0) ? 8'd12 : phy_cfg2;

      wire [5:0] crc_tx_bits  = use_crc32 ? 6'd32 : (crc_type ? 6'd15 : 6'd16);
      wire [31:0] crc_init    = use_crc32 ? 32'hFFFF_FFFF
                                          : (crc_type ? 32'h0000_0000 : 32'h0000_FFFF);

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
      reg [5:0]  bit_cnt;     // bit / step counter (up to 32 for CRC-32)
      reg        half_phase;  // For Manchester
      reg        nrzi_state;  // Current NRZI level (1=J, 0=K)
      reg [2:0]  ones_cnt;    // Stuffing run-length counter
      reg        last_bit;    // For same-level (CAN) stuffing
      reg        stuff_bit;
      reg        tx_eof_seen;
      reg [31:0] crc_reg;
      reg        rx_prev;
      reg        rx_is_eof;
      reg        rx_crc_ok;

      reg        tx_pop_r;
      reg        rx_push_r;
      reg        phy_tx_d_r;
      reg        phy_side0_r;
      reg        phy_oe_r;
      reg        phy_busy_r;
      reg        phy_crc_err_r;
      reg        phy_arb_lost_r;
      reg        phy_eof_r;

      assign tx_pop       = tx_pop_r;
      assign rx_push      = rx_push_r;
      assign phy_tx_d     = phy_tx_d_r;
      assign phy_side0    = phy_side0_r;
      assign phy_oe       = phy_oe_r;
      assign phy_busy     = phy_busy_r;
      assign phy_crc_err  = phy_crc_err_r;
      assign phy_arb_lost = phy_arb_lost_r;
      assign phy_eof      = phy_eof_r;

      // Drive RX FIFO data directly from shift_reg (saves 8 flops per hs_phy instance).
      assign rx_data = rx_is_eof ? {1'b1, 1'b1, 1'b0, phy_crc_err_r, 5'b00000}
                                 : {1'b0, shift_reg};

      // CRC update helpers (1 bit)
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

      function [31:0] next_crc32_ref;
        input [31:0] c;
        input        b;
        input [31:0] poly;
        reg          fb;
        begin
          fb = c[0] ^ b;
          next_crc32_ref = {1'b0, c[31:1]} ^ (fb ? poly : 32'h0000_0000);
        end
      endfunction

      function [31:0] next_crc32_norm;
        input [31:0] c;
        input        b;
        input [31:0] poly;
        reg          fb;
        begin
          fb = c[31] ^ b;
          next_crc32_norm = {c[30:0], 1'b0} ^ (fb ? poly : 32'h0000_0000);
        end
      endfunction

      function [31:0] next_crc_any;
        input [31:0] c;
        input        b;
        input [1:0]  poly_ext;
        input        legacy_type;
        begin
          if (HAS_CRC32 != 0 && poly_ext == 2'b01) begin
            next_crc_any = next_crc32_ref(c, b, 32'hEDB8_8320); // CRC-32/IEEE 802.3
          end else if (HAS_CRC32 != 0 && poly_ext == 2'b10) begin
            next_crc_any = next_crc32_ref(c, b, 32'h82F6_3B78); // CRC-32C (Castagnoli)
          end else if (HAS_CRC32 != 0 && poly_ext == 2'b11) begin
            next_crc_any = next_crc32_norm(c, b, 32'h04C1_1DB7); // CRC-32/MPEG-2
          end else if (legacy_type) begin
            next_crc_any = {17'd0, next_crc15(c[14:0], b)};
          end else begin
            next_crc_any = {16'd0, next_crc16(c[15:0], b)};
          end
        end
      endfunction

      function is_crc_residue_ok;
        input [31:0] c;
        input [1:0]  poly_ext;
        input        legacy_type;
        begin
          if (HAS_CRC32 != 0 && poly_ext == 2'b01) begin
            is_crc_residue_ok = (c == 32'hDEBB_20E3); // IEEE 802.3
          end else if (HAS_CRC32 != 0 && poly_ext == 2'b10) begin
            is_crc_residue_ok = (c == 32'hB798_B438); // Castagnoli (CRC-32C)
          end else if (HAS_CRC32 != 0 && poly_ext == 2'b11) begin
            is_crc_residue_ok = (c == 32'h0000_0000); // MPEG-2
          end else if (legacy_type) begin
            is_crc_residue_ok = (c[14:0] == 15'd0);   // CAN CRC-15
          end else begin
            is_crc_residue_ok = (c[15:0] == 16'hB001); // USB CRC-16
          end
        end
      endfunction

      always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
          state        <= ST_IDLE;
          div_cnt      <= 8'd0;
          to_cnt       <= 8'd0;
          shift_reg    <= 8'd0;
          bit_cnt      <= 6'd0;
          half_phase   <= 1'b0;
          nrzi_state   <= 1'b1;
          ones_cnt     <= 3'd0;
          last_bit     <= 1'b1;
          stuff_bit    <= 1'b0;
          tx_eof_seen  <= 1'b0;
          crc_reg      <= 32'h0000_FFFF;
          rx_prev      <= 1'b0;
          rx_is_eof    <= 1'b0;
          rx_crc_ok    <= 1'b0;
          tx_pop_r       <= 1'b0;
          rx_push_r      <= 1'b0;
          phy_tx_d_r     <= 1'b0;
          phy_side0_r    <= 1'b0;
          phy_oe_r       <= 1'b0;
          phy_busy_r     <= 1'b0;
          phy_crc_err_r  <= 1'b0;
          phy_arb_lost_r <= 1'b0;
          phy_eof_r      <= 1'b0;
        end else begin
          tx_pop_r   <= 1'b0;
          rx_push_r  <= 1'b0;
          rx_prev  <= rx_sig;

          case (state)
            ST_IDLE: begin
              phy_busy_r <= 1'b0;
              if (cmd_valid) begin
                case (cmd_sub)
                  3'b000: begin // PHY_TX
                    if (HAS_TX_ENC != 0) begin
                      phy_busy_r     <= 1'b1;
                      phy_crc_err_r  <= 1'b0;
                      phy_arb_lost_r <= 1'b0;
                      phy_eof_r      <= 1'b0;
                      tx_eof_seen  <= 1'b0;
                      crc_reg      <= crc_init;
                      ones_cnt     <= 3'd0;
                      last_bit     <= 1'b1;
                      nrzi_state   <= 1'b1;
                      stuff_bit    <= 1'b0;
                      phy_oe_r       <= 1'b0;
                      state        <= ST_TX_FETCH;
                    end
                  end
                  3'b001: begin // PHY_RX
                    if (HAS_RX_DEC != 0) begin
                      phy_busy_r     <= 1'b1;
                      phy_crc_err_r  <= 1'b0;
                      phy_arb_lost_r <= 1'b0;
                      phy_eof_r      <= 1'b0;
                      crc_reg      <= crc_init;
                      rx_crc_ok    <= 1'b0;
                      ones_cnt     <= 3'd0;
                      last_bit     <= 1'b1;
                      nrzi_state   <= 1'b1;
                      stuff_bit    <= 1'b0;
                      bit_cnt      <= 6'd0;
                      to_cnt       <= 8'd0;
                      phy_oe_r       <= 1'b0;
                      state        <= ST_RX_WAIT;
                    end
                  end
                  3'b010: begin // PHY_CRC
                    if (cmd_arg[0]) begin
                      crc_reg <= crc_init;
                    end else begin
                      crc_reg <= next_crc_any(crc_reg, cmd_arg[1], crc_poly_ext, crc_type);
                    end
                  end
                  3'b011: begin // PHY_SPECIAL
                    phy_busy_r   <= 1'b1;
                    bit_cnt    <= 6'd0;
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
                phy_oe_r <= 1'b1;
                if (is_nrzi && !tx_data[8]) begin
                  phy_tx_d_r  <= 1'b1 ^ inv_tx;
                  phy_side0_r <= 1'b0 ^ inv_tx;
                end
                tx_pop_r <= 1'b1;
                if (tx_data[8]) begin
                  // Control/EOF entry
                  tx_eof_seen <= 1'b1;
                  if (crc_en) begin
                    bit_cnt    <= crc_tx_bits;
                    div_cnt    <= bit_div - 8'd1;
                    half_phase <= 1'b0;
                    state      <= ST_TX_CRC;
                  end else begin
                    bit_cnt <= 6'd2;
                    div_cnt <= bit_div - 8'd1;
                    state   <= ST_TX_EOP;
                  end
                end else begin : blk_tx_fetch_data
                  reg first_b;
                  first_b = lsb_first ? tx_data[0] : tx_data[7];
                  if (is_manch) begin
                    phy_tx_d_r  <= (~first_b) ^ inv_tx;
                    phy_side0_r <= ( first_b) ^ inv_tx;
                  end else if (!is_nrzi) begin
                    phy_tx_d_r  <= first_b ^ inv_tx;
                    phy_side0_r <= diff_tx ? ((~first_b) ^ inv_tx) : 1'b0;
                  end
                  shift_reg  <= tx_data[7:0];
                  bit_cnt    <= 6'd8;
                  div_cnt    <= bit_div - 8'd1;
                  half_phase <= 1'b0;
                  state      <= ST_TX_BIT;
                end
              end else begin
                // Underrun / wait
                phy_oe_r   <= 1'b0;
                phy_busy_r <= 1'b0;
                state    <= ST_IDLE;
              end
            end

            ST_TX_BIT: begin
              begin : blk_tx_bit
                reg cur_b;
                reg next_nrzi;
                cur_b = stuff_bit ? (stuff_ones ? 1'b0 : ~last_bit)
                                  : (lsb_first ? shift_reg[0] : shift_reg[7]);
                next_nrzi = cur_b ? nrzi_state : ~nrzi_state;

                if (is_manch) begin
                  // Manchester: bit 0 -> (10, 01), bit 1 -> (01, 10)
                  if (!half_phase) begin
                    phy_tx_d_r  <= (~cur_b) ^ inv_tx;
                    phy_side0_r <= ( cur_b) ^ inv_tx;
                  end else begin
                    phy_tx_d_r  <= ( cur_b) ^ inv_tx;
                    phy_side0_r <= (~cur_b) ^ inv_tx;
                  end
                end else if (is_nrzi) begin
                  phy_tx_d_r  <= next_nrzi ^ inv_tx;
                  phy_side0_r <= (~next_nrzi) ^ inv_tx;
                end else begin
                  // NRZ (with optional differential complement via phy_cfg3[2])
                  phy_tx_d_r  <= cur_b ^ inv_tx;
                  phy_side0_r <= diff_tx ? ((~cur_b) ^ inv_tx) : 1'b0;
                end

                // Arbitration / collision check (any NRZ/NRZI mode)
                if (arb_loss_en && !is_manch && (div_cnt == 8'd0) && (cur_b == 1'b1) && (rx_sig == 1'b0)) begin
                  phy_arb_lost_r <= 1'b1;
                  phy_oe_r       <= 1'b0;
                  phy_busy_r     <= 1'b0;
                  state        <= ST_IDLE;
                end else if (div_cnt != 8'd0) begin
                  div_cnt <= div_cnt - 8'd1;
                end else begin
                  div_cnt <= bit_div - 8'd1;
                  if (is_manch && !half_phase) begin
                    half_phase <= 1'b1;
                  end else begin
                    half_phase <= 1'b0;
                    // Advance bit
                    if (is_nrzi) nrzi_state <= next_nrzi;
                    if (stuff_bit) begin
                      stuff_bit <= 1'b0;
                      ones_cnt  <= 3'd0;
                      last_bit  <= cur_b;
                      if (bit_cnt == 6'd0) begin
                        if (!tx_empty && !tx_data[8]) begin
                          tx_pop_r  <= 1'b1;
                          shift_reg <= tx_data[7:0];
                          bit_cnt   <= 6'd8;
                        end else begin
                          state <= ST_TX_FETCH;
                        end
                      end
                    end else begin
                      // Update CRC on unstuffed data bit
                      if (crc_en) begin
                        crc_reg <= next_crc_any(crc_reg, cur_b, crc_poly_ext, crc_type);
                      end
                      // Update orthogonal bit-stuffing state
                      if (stuff_ones) begin
                        if (cur_b) begin
                          if (ones_cnt == 3'd5) stuff_bit <= 1'b1;
                          ones_cnt <= ones_cnt + 3'd1;
                        end else begin
                          ones_cnt <= 3'd0;
                        end
                      end else if (stuff_same) begin
                        if (cur_b == last_bit) begin
                          if (ones_cnt == 3'd4) stuff_bit <= 1'b1;
                          ones_cnt <= ones_cnt + 3'd1;
                        end else begin
                          ones_cnt <= 3'd1;
                        end
                      end
                      last_bit <= cur_b;

                      shift_reg <= lsb_first ? {1'b0, shift_reg[7:1]} : {shift_reg[6:0], 1'b0};
                      if (bit_cnt == 6'd1) begin
                        if ((stuff_ones && cur_b && ones_cnt == 3'd5) ||
                            (stuff_same && (cur_b == last_bit) && ones_cnt == 3'd4)) begin
                          bit_cnt <= 6'd0; // Emit pending stuff bit, then advance in stuff_bit branch
                        end else if (!tx_empty && !tx_data[8]) begin
                          // Seamless back-to-back byte load (eliminates 1-cycle inter-byte drift)
                          tx_pop_r  <= 1'b1;
                          shift_reg <= tx_data[7:0];
                          bit_cnt   <= 6'd8;
                        end else begin
                          state <= ST_TX_FETCH;
                        end
                      end else begin
                        bit_cnt <= bit_cnt - 6'd1;
                      end
                    end
                  end
                end
              end
            end

            ST_TX_CRC: begin
              begin : blk_tx_crc
                reg crc_b;
                reg next_nrzi;
                if (stuff_bit) begin
                  crc_b = stuff_ones ? 1'b0 : ~last_bit;
                end else if (use_crc32) begin
                  crc_b = crc_is_norm ? crc_reg[31] : (crc_reg[0] ^ crc_xorout);
                end else begin
                  crc_b = crc_is_norm ? crc_reg[14] : (crc_reg[0] ^ crc_xorout);
                end
                next_nrzi = crc_b ? nrzi_state : ~nrzi_state;
                if (is_manch) begin
                  if (!half_phase) begin
                    phy_tx_d_r  <= (~crc_b) ^ inv_tx;
                    phy_side0_r <= ( crc_b) ^ inv_tx;
                  end else begin
                    phy_tx_d_r  <= ( crc_b) ^ inv_tx;
                    phy_side0_r <= (~crc_b) ^ inv_tx;
                  end
                end else if (is_nrzi) begin
                  phy_tx_d_r  <= next_nrzi ^ inv_tx;
                  phy_side0_r <= (~next_nrzi) ^ inv_tx;
                end else begin
                  phy_tx_d_r  <= crc_b ^ inv_tx;
                  phy_side0_r <= diff_tx ? ((~crc_b) ^ inv_tx) : 1'b0;
                end
                if (div_cnt != 8'd0) begin
                  div_cnt <= div_cnt - 8'd1;
                end else begin
                  div_cnt <= bit_div - 8'd1;
                  if (is_manch && !half_phase) begin
                    half_phase <= 1'b1;
                  end else begin
                    half_phase <= 1'b0;
                    if (is_nrzi) nrzi_state <= next_nrzi;
                    if (stuff_bit) begin
                      stuff_bit <= 1'b0;
                      ones_cnt  <= 3'd0;
                      last_bit  <= crc_b;
                      if (bit_cnt == 6'd0) begin
                        bit_cnt <= 6'd2;
                        state   <= ST_TX_EOP;
                      end
                    end else begin
                      if (stuff_ones) begin
                        if (crc_b) begin
                          if (ones_cnt == 3'd5) stuff_bit <= 1'b1;
                          ones_cnt <= ones_cnt + 3'd1;
                        end else begin
                          ones_cnt <= 3'd0;
                        end
                      end else if (stuff_same) begin
                        if (crc_b == last_bit) begin
                          if (ones_cnt == 3'd4) stuff_bit <= 1'b1;
                          ones_cnt <= ones_cnt + 3'd1;
                        end else begin
                          ones_cnt <= 3'd1;
                        end
                      end
                      last_bit <= crc_b;
                      if (crc_is_norm) begin
                        crc_reg <= {crc_reg[30:0], 1'b0};
                      end else begin
                        crc_reg <= {1'b0, crc_reg[31:1]};
                      end
                      if (bit_cnt == 6'd1) begin
                        if ((stuff_ones && crc_b && ones_cnt == 3'd5) ||
                            (stuff_same && (crc_b == last_bit) && ones_cnt == 3'd4)) begin
                          bit_cnt <= 6'd0; // Emit pending stuff bit, then enter ST_TX_EOP
                        end else begin
                          bit_cnt <= 6'd2;
                          state   <= ST_TX_EOP;
                        end
                      end else begin
                        bit_cnt <= bit_cnt - 6'd1;
                      end
                    end
                  end
                end
              end
            end

            ST_TX_EOP: begin
              if (is_manch) begin
                // 10BASE-T TP_IDL: '+' (10)
                phy_tx_d_r  <= 1'b1 ^ inv_tx;
                phy_side0_r <= 1'b0 ^ inv_tx;
              end else if (is_nrzi) begin
                // USB SE0 (00) then J (10)
                if (bit_cnt > 6'd1) begin
                  phy_tx_d_r  <= 1'b0 ^ inv_tx;
                  phy_side0_r <= 1'b0 ^ inv_tx;
                end else begin
                  phy_tx_d_r  <= 1'b1 ^ inv_tx;
                  phy_side0_r <= 1'b0 ^ inv_tx;
                end
              end else begin
                phy_tx_d_r  <= 1'b1 ^ inv_tx;
                phy_side0_r <= 1'b0;
              end

              if (div_cnt != 8'd0) begin
                div_cnt <= div_cnt - 8'd1;
              end else begin
                div_cnt <= bit_div - 8'd1;
                if (bit_cnt == 6'd0) begin
                  phy_tx_d_r  <= 1'b0;
                  phy_side0_r <= 1'b0;
                  phy_oe_r    <= 1'b0;
                  phy_eof_r   <= 1'b1;
                  phy_busy_r  <= 1'b0;
                  state     <= ST_IDLE;
                end else begin
                  bit_cnt <= bit_cnt - 6'd1;
                end
              end
            end

            ST_RX_WAIT: begin
              // Wait indefinitely for first active edge before arming edge-timeout
              if (rx_sig != rx_prev) begin
                div_cnt <= is_manch ? (bit_div >> 2) : (bit_div >> 1);
                to_cnt  <= 8'd0;
                state   <= ST_RX_BIT;
              end
            end

            ST_RX_BIT: begin
              // True USB SE0 EOF (when se0_eof_en=1 and aux_in carries D-) or edge-timeout
              if (se0_active) begin
                state <= ST_RX_EOF;
              end else if (rx_sig != rx_prev) begin
                to_cnt <= 8'd0;
              end else if (to_cnt >= idle_to) begin
                state <= ST_RX_EOF;
              end else begin
                to_cnt <= to_cnt + 8'd1;
              end

              if (!se0_active && ((rx_sig != rx_prev) || (to_cnt < idle_to))) begin
                if (div_cnt != 8'd0) begin
                  div_cnt <= div_cnt - 8'd1;
                end else begin
                  div_cnt <= bit_div - 8'd1;
                  begin : blk_rx_sample
                    reg dec_b;
                    reg [31:0] next_c;
                    if (is_nrzi) begin
                      dec_b = (rx_sig == nrzi_state);
                      nrzi_state <= rx_sig;
                    end else if (is_manch) begin
                      dec_b = ~rx_sig; // Sampled in 1st half-bit (~cur_b)
                    end else begin
                      dec_b = rx_sig;
                    end

                    // Orthogonal RX unstuffing (both ones-only x6 and same-level x5)
                    if (stuff_bit) begin
                      stuff_bit <= 1'b0;
                      ones_cnt  <= 3'd0;
                      last_bit  <= dec_b;
                      if (stuff_ones && dec_b) begin
                        // Mandatory 0 stuff-bit missing -> idle/EOP (no bogus trailing byte)
                        state <= ST_RX_EOF;
                      end
                    end else begin
                      if (stuff_ones) begin
                        if (dec_b) begin
                          if (ones_cnt == 3'd5) stuff_bit <= 1'b1;
                          ones_cnt <= ones_cnt + 3'd1;
                        end else begin
                          ones_cnt <= 3'd0;
                        end
                      end else if (stuff_same) begin
                        if (dec_b == last_bit) begin
                          if (ones_cnt == 3'd4) stuff_bit <= 1'b1;
                          ones_cnt <= ones_cnt + 3'd1;
                        end else begin
                          ones_cnt <= 3'd1;
                        end
                      end
                      last_bit <= dec_b;

                      next_c = next_crc_any(crc_reg, dec_b, crc_poly_ext, crc_type);
                      if (crc_en) begin
                        crc_reg <= next_c;
                      end

                      if (lsb_first) begin
                        shift_reg <= {dec_b, shift_reg[7:1]};
                      end else begin
                        shift_reg <= {shift_reg[6:0], dec_b};
                      end

                      if (bit_cnt == 6'd7) begin
                        bit_cnt <= 6'd0;
                        if (crc_en) begin
                          rx_crc_ok <= is_crc_residue_ok(next_c, crc_poly_ext, crc_type);
                        end
                        if (!rx_full) begin
                          rx_push_r   <= 1'b1;
                          rx_is_eof <= 1'b0;
                        end
                      end else begin
                        bit_cnt <= bit_cnt + 6'd1;
                      end
                    end
                  end
                end
              end
            end

            ST_RX_EOF: begin
              phy_eof_r <= 1'b1;
              if (crc_en) begin
                phy_crc_err_r <= !rx_crc_ok;
              end
              if (!rx_full) begin
                rx_push_r   <= 1'b1;
                rx_is_eof <= 1'b1;
              end
              phy_busy_r <= 1'b0;
              state    <= ST_IDLE;
            end

            ST_SPECIAL: begin
              // cmd_arg: 0=10BT NLP (6 cycles '+'), 1=SE0 (2 bit-times), 2=Reset/Idle
              if (cmd_arg == 5'd0) begin
                phy_oe_r    <= 1'b1;
                phy_tx_d_r  <= 1'b1 ^ inv_tx;
                phy_side0_r <= 1'b0 ^ inv_tx;
                if (bit_cnt == 6'd5) begin
                  phy_tx_d_r  <= 1'b0;
                  phy_side0_r <= 1'b0;
                  phy_oe_r    <= 1'b0;
                  phy_busy_r  <= 1'b0;
                  state     <= ST_IDLE;
                end else begin
                  bit_cnt <= bit_cnt + 6'd1;
                end
              end else if (cmd_arg == 5'd1) begin
                // SE0 for 2 * bit_div cycles without 8-bit shift overflow (handles bit_div=1..255)
                phy_oe_r    <= 1'b1;
                phy_tx_d_r  <= 1'b0 ^ inv_tx;
                phy_side0_r <= 1'b0 ^ inv_tx;
                if (div_cnt + 8'd1 >= bit_div) begin
                  div_cnt <= 8'd0;
                  if (half_phase) begin
                    phy_oe_r     <= 1'b0;
                    phy_busy_r   <= 1'b0;
                    half_phase <= 1'b0;
                    state      <= ST_IDLE;
                  end else begin
                    half_phase <= 1'b1;
                  end
                end else begin
                  div_cnt <= div_cnt + 8'd1;
                end
              end else begin
                phy_tx_d_r  <= 1'b0;
                phy_side0_r <= 1'b0;
                phy_oe_r    <= 1'b0;
                phy_busy_r  <= 1'b0;
                state     <= ST_IDLE;
              end
            end

            default: state <= ST_IDLE;
          endcase
        end
      end


`ifdef FORMAL
      reg f_inited = 1'b0;
      reg f_past = 1'b0;
      reg f_prev_tx_empty = 1'b1;
      reg [3:0] f_prev_state = 4'd0;
      reg [3:0] f_prev2_state = 4'd0;
      reg f_prev_half = 1'b0;
      reg f_prev2_half = 1'b0;
      reg f_prev_tx_d = 1'b0;
      always @(posedge clk) begin
        f_inited <= 1'b1;
        if (!f_inited) assume (!rst_n);
      end
      always @(posedge clk) begin
        assume (phy_cfg0 == 8'h21);
        assume (phy_cfg1 == 8'd3);
        assume (phy_cfg2 == 8'd18);
        assume (phy_cfg3 == 8'h04);
        if (!rst_n) f_past <= 1'b0;
        else begin
          if (f_past) begin
            if (!phy_busy) assert (!phy_oe);
            // STRICT cycle-0 differential complementarity (no startup skew!)
            if (state == ST_TX_BIT && phy_oe) assert (phy_tx_d == ~phy_side0);
            // Exact Manchester mid-bit transition across all 256 byte values
            if (f_prev2_state == ST_TX_BIT && f_prev_state == ST_TX_BIT && state == ST_TX_BIT &&
                f_prev2_half == 1'b0 && f_prev_half == 1'b1) begin
              assert (phy_tx_d == ~f_prev_tx_d);
            end
            if (f_prev_tx_empty) assert (!tx_pop);
          end
          f_prev_tx_empty <= tx_empty;
          f_prev2_state   <= f_prev_state;
          f_prev_state    <= state;
          f_prev2_half    <= f_prev_half;
          f_prev_half     <= half_phase;
          f_prev_tx_d     <= phy_tx_d;
          f_past          <= 1'b1;
        end
      end
`endif

    end
  endgenerate

endmodule
