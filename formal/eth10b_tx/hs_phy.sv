/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Generalized High-Speed PHY-Assist (HS_PHY) — v2.
 * Pure orthogonal primitives (no legacy aliases, no hardcoded CRC polynomials):
 *   - Line coding (phy_cfg0[1:0]):
 *       00 = NRZ
 *       01 = Manchester (10BASE-T, DALI, IEEE 802.3)
 *       10 = NRZI-Space (0 toggles, 1 holds — USB, HDLC/SDLC)
 *       11 = NRZI-Mark  (1 toggles, 0 holds)
 *   - Bit-stuffing (phy_cfg0[7:6], TX & RX):
 *       00 = Disabled
 *       01 = Ones-only x6 (USB / HDLC)
 *       10 = Same-level x5 (CAN)
 *       11 = Reserved (disabled)
 *   - 8-preset CRC engine (phy_cfg0[2]=EN, crc_sel={phy_cfg4[2], phy_cfg0[4:3]},
 *     phy_cfg3[7]=REFLECT, phy_cfg4[0]=INIT1, phy_cfg4[1]=XOROUT1):
 *       000 = CRC-15-CAN   (15-bit, 0x4599 / ref 0x4CD1)
 *       001 = CRC-16-USB   (16-bit, 0x8005 / ref 0xA001)
 *       010 = CRC-32-IEEE  (32-bit, 0x04C11DB7 / ref 0xEDB88320)
 *       011 = CRC-16-CCITT (16-bit, 0x1021 / ref 0x8408)
 *       100 = CRC-5-USB    ( 5-bit, 0x05 / ref 0x14)
 *       101 = CRC-17-CANFD (17-bit, 0x1685B / ref 0x1B42D)
 *       110 = CRC-21-CANFD (21-bit, 0x102899 / ref 0x132281)
 *       111 = CRC-8-SMBus  ( 8-bit, 0x07 / ref 0xE0)
 *       REFLECT: 0 = normal (MSB-first), 1 = reflected (LSB-first)
 *       INIT1: 0 = 0x0000_0000, 1 = all-1s for selected width
 *       XOROUT1: 0 = no invert, 1 = invert output
 *       Residue check (`PHY_CRC CHECK` / RX EOF): checks masked crc_reg == 0
 *       (for xorout=1 CRCs, SW reads raw CRC0..3 at 0x18..0x1B directly).
 */

`default_nettype none

module hs_phy (
    input  wire        clk,
    input  wire        rst_n,

    // Configuration CSRs
    input  wire [7:0]  phy_cfg0, // [1:0]=LINE_MODE, [2]=CRC_EN, [4:3]=CRC_SEL[1:0], [5]=LSB_FIRST, [7:6]=STUFF_CFG(00:off,01:ones x6,10:same x5)
    input  wire [7:0]  phy_cfg1, // BIT_DIV (in 60 MHz cycles, 0->1)
    input  wire [7:0]  phy_cfg2, // RX_IDLE_TO (in bit-times, 0->12)
    input  wire [7:0]  phy_cfg3, // [0]=INV_TX, [1]=INV_RX, [2]=DIFF_TX_EN, [3]=J_POL, [4]=ARB_LOSS_EN, [5]=SE0_EOF_EN, [6]=DPLL_EN, [7]=CRC_REFLECT
    input  wire [2:0]  phy_cfg4, // [0]=CRC_INIT1, [1]=CRC_XOROUT1, [2]=CRC_SEL[2]

    // Core command interface (from ISA 111 PHY/SYS)
    input  wire        cmd_valid,
    input  wire [2:0]  cmd_sub,  // 000=PHY_TX, 001=PHY_RX, 010=PHY_CRC, 011=PHY_SPECIAL
    input  wire [4:0]  cmd_arg,
    input  wire        crc_ext_bit, // External bit source for PHY_CRC cmd_arg[3:2]=2'b10 (OSR shift-out bit)

    // Buffer interfaces (shared with core when HS_PHY active)
    output wire        tx_pop,
    input  wire [8:0]  tx_data,
    input  wire        tx_empty,

    output wire        rx_push,
    output wire [8:0]  rx_data,
    input  wire        rx_full,

    // Physical pin interface
    input  wire        rx_in,
    input  wire        aux_in,
    output wire        phy_tx_d,
    output wire        phy_side0,
    output wire        phy_oe,

    // Status flags
    output wire        phy_busy,
    output wire        phy_crc_err,
    output wire        phy_arb_lost,
    output wire        phy_eof,
    output wire [31:0] phy_crc_val
);

  // Orthogonal configuration decode
  wire [1:0] mode        = phy_cfg0[1:0];
  wire       is_manch    = (mode == 2'b01);
  wire       is_nrzi     = mode[1]; // 10 = NRZI-Space, 11 = NRZI-Mark
  wire       nrzi_mark   = mode[0]; // 0 = Space (0 toggles), 1 = Mark (1 toggles)

  wire       crc_en      = phy_cfg0[2];
  wire [2:0] crc_sel     = {phy_cfg4[2], phy_cfg0[4:3]};

  wire       lsb_first   = phy_cfg0[5];
  wire [1:0] stuff_cfg   = phy_cfg0[7:6];
  wire       stuff_ones  = (stuff_cfg == 2'b01);
  wire       stuff_same  = (stuff_cfg == 2'b10);

  wire       inv_tx      = phy_cfg3[0];
  wire       inv_rx      = phy_cfg3[1];
  wire       diff_tx     = is_manch || is_nrzi || phy_cfg3[2];
  wire       j_pol       = phy_cfg3[3]; // 0: J=1, K=0 (USB FS/HS); 1: J=0, K=1 (USB LS / inverted NRZI)
  wire       nrzi_j      = ~j_pol;
  wire       nrzi_k      =  j_pol;
  wire       arb_loss_en = phy_cfg3[4];
  wire       se0_eof_en  = phy_cfg3[5];
  wire       dpll_en     = phy_cfg3[6]; // 1: soft-sync early/late +-1 nudge on RX edges (NRZ/NRZI)
  wire       crc_reflect = phy_cfg3[7]; // 1: reflected (LSB-first), 0: normal (MSB-first)
  wire       crc_init1   = phy_cfg4[0];
  wire       crc_xorout  = phy_cfg4[1];

  wire       rx_sig      = rx_in ^ inv_rx;
  wire       aux_sig     = aux_in ^ inv_rx;
  wire       se0_active  = se0_eof_en && is_nrzi && !rx_sig && !aux_sig;

  wire [7:0] bit_div     = (phy_cfg1 == 8'd0) ? 8'd1 : phy_cfg1;
  wire [7:0] idle_to     = (phy_cfg2 == 8'd0) ? 8'd12 : phy_cfg2;

  reg [5:0]  crc_tx_bits;
  reg [31:0] crc_mask;
  reg [31:0] crc_poly_norm;
  reg [31:0] crc_poly_ref;
  always @(*) begin
    case (crc_sel)
      3'b000: begin crc_tx_bits = 6'd15; crc_mask = 32'h0000_7FFF; crc_poly_norm = 32'h0000_4599; crc_poly_ref = 32'h0000_4CD1; end // CAN-15
      3'b001: begin crc_tx_bits = 6'd16; crc_mask = 32'h0000_FFFF; crc_poly_norm = 32'h0000_8005; crc_poly_ref = 32'h0000_A001; end // USB-16
      3'b010: begin crc_tx_bits = 6'd32; crc_mask = 32'hFFFF_FFFF; crc_poly_norm = 32'h04C1_1DB7; crc_poly_ref = 32'hEDB8_8320; end // IEEE-32
      3'b011: begin crc_tx_bits = 6'd16; crc_mask = 32'h0000_FFFF; crc_poly_norm = 32'h0000_1021; crc_poly_ref = 32'h0000_8408; end // CCITT-16
      3'b100: begin crc_tx_bits = 6'd5;  crc_mask = 32'h0000_001F; crc_poly_norm = 32'h0000_0005; crc_poly_ref = 32'h0000_0014; end // USB-5
      3'b101: begin crc_tx_bits = 6'd17; crc_mask = 32'h0001_FFFF; crc_poly_norm = 32'h0001_685B; crc_poly_ref = 32'h0001_B42D; end // CANFD-17
      3'b110: begin crc_tx_bits = 6'd21; crc_mask = 32'h001F_FFFF; crc_poly_norm = 32'h0010_2899; crc_poly_ref = 32'h0013_2281; end // CANFD-21
      default:begin crc_tx_bits = 6'd8;  crc_mask = 32'h0000_00FF; crc_poly_norm = 32'h0000_0007; crc_poly_ref = 32'h0000_00E0; end // SMBus-8
    endcase
  end
  wire [31:0] crc_init = crc_init1 ? crc_mask : 32'h0000_0000;

  // FSM States
  localparam [3:0]
    ST_IDLE     = 4'd0,
    ST_TX_FETCH = 4'd1,
    ST_TX_BIT   = 4'd2,
    ST_TX_CRC   = 4'd3,
    ST_TX_EOP   = 4'd4,
    ST_RX_WAIT  = 4'd5,
    ST_RX_BIT   = 4'd6,
    ST_RX_EOF   = 4'd7,
    ST_SPECIAL  = 4'd8,
    ST_CRC_BYTE = 4'd9;

  reg [3:0]  state;
  reg [7:0]  div_cnt;
  reg [7:0]  to_cnt;
  reg [7:0]  shift_reg;
  reg [5:0]  bit_cnt;     // bit / step counter (up to 32 for CRC-32)
  reg        half_phase;  // For Manchester & SE0
  reg        nrzi_state;  // Current NRZI level (default nrzi_j)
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
  assign phy_crc_val  = crc_reg;

  // Drive RX FIFO data directly from shift_reg (saves 8 flops per hs_phy instance).
  // EOF header mirrors STATUS[7:5] = {EOF, ABORT/STUFF_ERR, CRC_ERR}.
  assign rx_data = rx_is_eof ? {1'b1, 1'b1, phy_arb_lost_r, phy_crc_err_r, 5'b00000}
                             : {1'b0, shift_reg};

  // Single shared 8-preset CRC update instance
  wire crc_msb = (crc_sel == 3'b000) ? crc_reg[14]
               : (crc_sel == 3'b001 || crc_sel == 3'b011) ? crc_reg[15]
               : (crc_sel == 3'b010) ? crc_reg[31]
               : (crc_sel == 3'b100) ? crc_reg[4]
               : (crc_sel == 3'b101) ? crc_reg[16]
               : (crc_sel == 3'b110) ? crc_reg[20]
                                     : crc_reg[7];

  wire crc_rx_dec_bit = is_nrzi ? ((rx_sig == nrzi_state) ^ nrzi_mark)
                                : (is_manch ? ~rx_sig : rx_sig);
  wire crc_shift_bit  = lsb_first ? shift_reg[0] : shift_reg[7];
  wire crc_cmd_bit    = (cmd_arg[3:2] == 2'b01) ? rx_sig
                      : (cmd_arg[3:2] == 2'b10) ? crc_ext_bit
                                                : cmd_arg[1];
  wire crc_step_bit   = (state == ST_TX_BIT || state == ST_CRC_BYTE) ? crc_shift_bit
                      : (state == ST_RX_BIT)                         ? crc_rx_dec_bit
                                                                     : crc_cmd_bit;
  wire crc_fb         = (crc_reflect ? crc_reg[0] : crc_msb) ^ crc_step_bit;
  wire [31:0] crc_next = crc_reflect
                       ? ({1'b0, crc_reg[31:1]} ^ (crc_fb ? crc_poly_ref : 32'd0))
                       : (({crc_reg[30:0], 1'b0} & crc_mask) ^ (crc_fb ? crc_poly_norm : 32'd0));
  wire crc_is_zero    = ((crc_reg & crc_mask) == 32'd0);
  wire crc_next_zero  = ((crc_next & crc_mask) == 32'd0);

  always @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state          <= ST_IDLE;
      div_cnt        <= 8'd0;
      to_cnt         <= 8'd0;
      shift_reg      <= 8'd0;
      bit_cnt        <= 6'd0;
      half_phase     <= 1'b0;
      nrzi_state     <= 1'b1;
      ones_cnt       <= 3'd0;
      last_bit       <= 1'b1;
      stuff_bit      <= 1'b0;
      tx_eof_seen    <= 1'b0;
      crc_reg        <= 32'd0;
      rx_prev        <= 1'b0;
      rx_is_eof      <= 1'b0;
      rx_crc_ok      <= 1'b0;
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
      tx_pop_r  <= 1'b0;
      rx_push_r <= 1'b0;
      rx_prev   <= rx_sig;

      case (state)
        ST_IDLE: begin
          phy_busy_r <= 1'b0;
          if (cmd_valid) begin
            case (cmd_sub)
              3'b000: begin // PHY_TX
                phy_busy_r     <= 1'b1;
                phy_crc_err_r  <= 1'b0;
                phy_arb_lost_r <= 1'b0;
                phy_eof_r      <= 1'b0;
                tx_eof_seen    <= 1'b0;
                crc_reg        <= crc_init;
                ones_cnt       <= 3'd0;
                last_bit       <= 1'b1;
                nrzi_state     <= nrzi_j;
                stuff_bit      <= 1'b0;
                phy_oe_r       <= 1'b0;
                state          <= ST_TX_FETCH;
              end
              3'b001: begin // PHY_RX
                phy_busy_r     <= 1'b1;
                phy_crc_err_r  <= 1'b0;
                phy_arb_lost_r <= 1'b0;
                phy_eof_r      <= 1'b0;
                crc_reg        <= crc_init;
                rx_crc_ok      <= 1'b0;
                ones_cnt       <= 3'd0;
                last_bit       <= 1'b1;
                nrzi_state     <= nrzi_j;
                stuff_bit      <= 1'b0;
                bit_cnt        <= 6'd0;
                to_cnt         <= 8'd0;
                phy_oe_r       <= 1'b0;
                state          <= ST_RX_WAIT;
              end
              3'b010: begin // PHY_CRC
                // cmd_arg[4]  : 1 = zero-residue check trigger (updates phy_crc_err_r)
                // cmd_arg[0]  : 1 = init crc_reg (when cmd_arg[4]==0)
                // cmd_arg[3:2]: data source (00=literal cmd_arg[1], 01=live rx_sig,
                //                            10=crc_ext_bit (OSR), 11=ST_CRC_BYTE 8-cycle fold)
                if (cmd_arg[4]) begin
                  phy_crc_err_r <= !crc_is_zero;
                end else if (cmd_arg[0]) begin
                  crc_reg <= crc_init;
                end else if (cmd_arg[3:2] == 2'b11) begin
                  if (!tx_empty && !tx_data[8]) begin
                    tx_pop_r  <= 1'b1;
                    shift_reg <= tx_data[7:0];
                  end
                  bit_cnt    <= 6'd8;
                  phy_busy_r <= 1'b1;
                  state      <= ST_CRC_BYTE;
                end else begin
                  crc_reg <= crc_next;
                end
              end
              3'b011: begin // PHY_SPECIAL (latch cmd_arg into shift_reg[4:0]; 0 new FFs)
                phy_busy_r     <= 1'b1;
                shift_reg[4:0] <= cmd_arg;
                bit_cnt        <= 6'd0;
                div_cnt        <= 8'd0;
                half_phase     <= 1'b0;
                state          <= ST_SPECIAL;
              end
              default: ;
            endcase
          end
        end

        ST_TX_FETCH: begin
          if (!tx_empty) begin
            phy_oe_r <= 1'b1;
            if (is_nrzi && !tx_data[8]) begin
              phy_tx_d_r  <= nrzi_j ^ inv_tx;
              phy_side0_r <= nrzi_k ^ inv_tx;
            end
            tx_pop_r <= 1'b1;
            if (tx_data[8]) begin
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
            phy_oe_r   <= 1'b0;
            phy_busy_r <= 1'b0;
            state      <= ST_IDLE;
          end
        end

        ST_TX_BIT: begin
          begin : blk_tx_bit
            reg cur_b;
            reg next_nrzi;
            cur_b = stuff_bit ? (stuff_ones ? 1'b0 : ~last_bit)
                              : (lsb_first ? shift_reg[0] : shift_reg[7]);
            next_nrzi = (cur_b ^ nrzi_mark) ? nrzi_state : ~nrzi_state;

            if (is_manch) begin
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
              phy_tx_d_r  <= cur_b ^ inv_tx;
              phy_side0_r <= diff_tx ? ((~cur_b) ^ inv_tx) : 1'b0;
            end

            if (arb_loss_en && !is_manch && (div_cnt == 8'd0) && (cur_b == 1'b1) && (rx_sig == 1'b0)) begin
              phy_arb_lost_r <= 1'b1;
              phy_oe_r       <= 1'b0;
              phy_busy_r     <= 1'b0;
              state          <= ST_IDLE;
            end else if (div_cnt != 8'd0) begin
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
                  if (crc_en) begin
                    crc_reg <= crc_next;
                  end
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
                      bit_cnt <= 6'd0;
                    end else if (!tx_empty && !tx_data[8]) begin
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
            end else if (crc_reflect) begin
              crc_b = crc_reg[0] ^ crc_xorout;
            end else begin
              crc_b = crc_msb ^ crc_xorout;
            end
            next_nrzi = (crc_b ^ nrzi_mark) ? nrzi_state : ~nrzi_state;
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
                  if (crc_reflect) begin
                    crc_reg <= {1'b0, crc_reg[31:1]};
                  end else begin
                    crc_reg <= {crc_reg[30:0], 1'b0};
                  end
                  if (bit_cnt == 6'd1) begin
                    if ((stuff_ones && crc_b && ones_cnt == 3'd5) ||
                        (stuff_same && (crc_b == last_bit) && ones_cnt == 3'd4)) begin
                      bit_cnt <= 6'd0;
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
            phy_tx_d_r  <= 1'b1 ^ inv_tx;
            phy_side0_r <= 1'b0 ^ inv_tx;
          end else if (is_nrzi) begin
            if (bit_cnt > 6'd1) begin
              phy_tx_d_r  <= 1'b0 ^ inv_tx;
              phy_side0_r <= 1'b0 ^ inv_tx;
            end else begin
              phy_tx_d_r  <= nrzi_j ^ inv_tx;
              phy_side0_r <= nrzi_k ^ inv_tx;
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
              state       <= ST_IDLE;
            end else begin
              bit_cnt <= bit_cnt - 6'd1;
            end
          end
        end

        ST_RX_WAIT: begin
          if (rx_sig != rx_prev) begin
            div_cnt <= is_manch ? (bit_div >> 2) : (bit_div >> 1);
            to_cnt  <= 8'd0;
            state   <= ST_RX_BIT;
          end
        end

        ST_RX_BIT: begin
          // Always counts idle timeout in bit-times (div_cnt == 0)
          if (se0_active) begin
            state <= ST_RX_EOF;
          end else if (rx_sig != rx_prev) begin
            to_cnt <= 8'd0;
          end else if (to_cnt >= idle_to) begin
            state <= ST_RX_EOF;
          end else if (div_cnt == 8'd0) begin
            to_cnt <= to_cnt + 8'd1;
          end

          if (!se0_active && ((rx_sig != rx_prev) || (to_cnt < idle_to))) begin
            if (div_cnt != 8'd0) begin
              if (dpll_en && !is_manch && (rx_sig != rx_prev)) begin
                if (div_cnt < (bit_div >> 1))
                  div_cnt <= div_cnt;
                else if (div_cnt > (bit_div >> 1))
                  div_cnt <= div_cnt - 8'd2;
                else
                  div_cnt <= div_cnt - 8'd1;
              end else begin
                div_cnt <= div_cnt - 8'd1;
              end
            end else begin
              div_cnt <= bit_div - 8'd1;
              begin : blk_rx_sample
                reg dec_b;
                reg [31:0] next_c;
                if (is_nrzi) begin
                  dec_b = (rx_sig == nrzi_state) ^ nrzi_mark;
                  nrzi_state <= rx_sig;
                end else if (is_manch) begin
                  dec_b = ~rx_sig;
                end else begin
                  dec_b = rx_sig;
                end

                if (stuff_bit) begin
                  stuff_bit <= 1'b0;
                  ones_cnt  <= 3'd0;
                  last_bit  <= dec_b;
                  if (stuff_ones && dec_b) begin
                    phy_arb_lost_r <= 1'b1;
                    state          <= ST_RX_EOF;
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

                  if (crc_en) begin
                    crc_reg   <= crc_next;
                    rx_crc_ok <= crc_next_zero;
                  end

                  if (lsb_first) begin
                    shift_reg <= {dec_b, shift_reg[7:1]};
                  end else begin
                    shift_reg <= {shift_reg[6:0], dec_b};
                  end

                  if (bit_cnt == 6'd7) begin
                    bit_cnt <= 6'd0;
                    if (!rx_full) begin
                      rx_push_r <= 1'b1;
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
            rx_push_r <= 1'b1;
            rx_is_eof <= 1'b1;
          end
          phy_busy_r <= 1'b0;
          state      <= ST_IDLE;
        end

        ST_SPECIAL: begin
          // Latched symbol arg in shift_reg[4:0]:
          //   0 = 10BT NLP (6 cycles '+')
          //   1 = SE0 (2 bit-times)
          //   2 = Reset / Idle
          //   3 = USB K chirp (1 bit-time, respects J_POL)
          //   4 = USB J chirp (1 bit-time, respects J_POL)
          //   5 = CAN dominant ACK (1 bit-time)
          //   6 = UART BREAK (10 bit-times)
          //   7 = 1-Wire reset pulse (8 bit-times)
          //   8 = USB EOP (2 bit-times SE0 + 1 bit-time J, respects J_POL)
          if (shift_reg[4:0] == 5'd0) begin
            phy_oe_r    <= 1'b1;
            phy_tx_d_r  <= 1'b1 ^ inv_tx;
            phy_side0_r <= 1'b0 ^ inv_tx;
            if (bit_cnt == 6'd5) begin
              phy_tx_d_r  <= 1'b0;
              phy_side0_r <= 1'b0;
              phy_oe_r    <= 1'b0;
              phy_busy_r  <= 1'b0;
              state       <= ST_IDLE;
            end else begin
              bit_cnt <= bit_cnt + 6'd1;
            end
          end else if (shift_reg[4:0] == 5'd1) begin
            phy_oe_r    <= 1'b1;
            phy_tx_d_r  <= 1'b0 ^ inv_tx;
            phy_side0_r <= 1'b0 ^ inv_tx;
            if (div_cnt + 8'd1 >= bit_div) begin
              div_cnt <= 8'd0;
              if (half_phase) begin
                phy_tx_d_r  <= 1'b0;
                phy_side0_r <= 1'b0;
                phy_oe_r    <= 1'b0;
                phy_busy_r  <= 1'b0;
                half_phase  <= 1'b0;
                state       <= ST_IDLE;
              end else begin
                half_phase <= 1'b1;
              end
            end else begin
              div_cnt <= div_cnt + 8'd1;
            end
          end else if (shift_reg[4:0] >= 5'd3 && shift_reg[4:0] <= 5'd8) begin : blk_special_ext
            reg [5:0] target_last;
            case (shift_reg[4:0])
              5'd3: begin
                phy_oe_r    <= 1'b1;
                phy_tx_d_r  <= nrzi_k ^ inv_tx;
                phy_side0_r <= nrzi_j ^ inv_tx;
                target_last  = 6'd0;
              end
              5'd4: begin
                phy_oe_r    <= 1'b1;
                phy_tx_d_r  <= nrzi_j ^ inv_tx;
                phy_side0_r <= nrzi_k ^ inv_tx;
                target_last  = 6'd0;
              end
              5'd5: begin
                phy_oe_r    <= 1'b1;
                phy_tx_d_r  <= 1'b0 ^ inv_tx;
                phy_side0_r <= 1'b0;
                target_last  = 6'd0;
              end
              5'd6: begin
                phy_oe_r    <= 1'b1;
                phy_tx_d_r  <= 1'b0 ^ inv_tx;
                phy_side0_r <= 1'b0;
                target_last  = 6'd9;
              end
              5'd7: begin
                phy_oe_r    <= 1'b1;
                phy_tx_d_r  <= 1'b0 ^ inv_tx;
                phy_side0_r <= 1'b0;
                target_last  = 6'd7;
              end
              default: begin
                phy_oe_r    <= 1'b1;
                if (bit_cnt < 6'd2) begin
                  phy_tx_d_r  <= 1'b0 ^ inv_tx;
                  phy_side0_r <= 1'b0 ^ inv_tx;
                end else begin
                  phy_tx_d_r  <= nrzi_j ^ inv_tx;
                  phy_side0_r <= nrzi_k ^ inv_tx;
                end
                target_last  = 6'd2;
              end
            endcase
            if (div_cnt + 8'd1 >= bit_div) begin
              div_cnt <= 8'd0;
              if (bit_cnt == target_last) begin
                phy_tx_d_r  <= 1'b0;
                phy_side0_r <= 1'b0;
                phy_oe_r    <= 1'b0;
                phy_busy_r  <= 1'b0;
                state       <= ST_IDLE;
              end else begin
                bit_cnt <= bit_cnt + 6'd1;
              end
            end else begin
              div_cnt <= div_cnt + 8'd1;
            end
          end else begin
            phy_tx_d_r  <= 1'b0;
            phy_side0_r <= 1'b0;
            phy_oe_r    <= 1'b0;
            phy_busy_r  <= 1'b0;
            state       <= ST_IDLE;
          end
        end

        ST_CRC_BYTE: begin
          begin : blk_crc_byte
            reg b;
            b = lsb_first ? shift_reg[0] : shift_reg[7];
            crc_reg   <= crc_next;
            shift_reg <= lsb_first ? {1'b0, shift_reg[7:1]} : {shift_reg[6:0], 1'b0};
            if (bit_cnt == 6'd1) begin
              phy_busy_r <= 1'b0;
              state      <= ST_IDLE;
            end else begin
              bit_cnt <= bit_cnt - 6'd1;
            end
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

endmodule
