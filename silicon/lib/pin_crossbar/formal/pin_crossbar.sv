/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator 12-Pin Crossbar:
 *   - 10 output-capable pads (uio[7:0], uo_out[7:6]), single owner per pad (25:1 mux)
 *   - 10 input-capable pads (uio[7:0], ui_in[7:6]), free fan-out to 8 cores (rx_in, aux_in)
 */

`default_nettype none

module pin_crossbar (
    input  wire [7:0]  uio_in,
    input  wire [1:0]  ui_in_hi,     // ui_in[7:6]

    output wire [7:0]  uio_out,
    output wire [7:0]  uio_oe,
    output wire [1:0]  uo_out_hi,    // uo_out[7:6]

    input  wire [7:0]  core_tx_d,
    input  wire [7:0]  core_side0,
    input  wire [7:0]  core_side1,
    input  wire [7:0]  core_oe,

    input  wire [79:0] pad_cfg       // 10 x 8b: [7]=INV, [6:5]=DRIVE_MODE, [4:0]=PIN_SEL
);

  wire _unused_in = &{uio_in, ui_in_hi, 1'b0};

  // Build 24-bit flat core signal vector + 24-bit core_oe vector for 25:1 output mux
  // Index 1..24 -> sig_idx 0..23: core k uses 3*k + 0 (tx_d), +1 (side0), +2 (side1)
  wire [23:0] flat_sig;
  wire [23:0] flat_oe;
  genvar c;
  generate
    for (c = 0; c < 8; c = c + 1) begin : gen_flat
      assign flat_sig[3*c + 0] = core_tx_d[c];
      assign flat_sig[3*c + 1] = core_side0[c];
      assign flat_sig[3*c + 2] = core_side1[c];
      assign flat_oe[3*c + 0]  = core_oe[c];
      assign flat_oe[3*c + 1]  = core_oe[c];
      assign flat_oe[3*c + 2]  = core_oe[c];
    end
  endgenerate

  // Output crossbar: 10 pads (0..7 = uio[0..7], 8..9 = uo_out[6..7])
  wire [9:0] pad_out_w;
  wire [9:0] pad_oe_w;

  genvar p;
  generate
    for (p = 0; p < 10; p = p + 1) begin : gen_out_xbar
      wire [7:0] cfg        = pad_cfg[p*8 +: 8];
      wire       inv        = cfg[7];
      wire [1:0] drive_mode = cfg[6:5];
      wire [4:0] pin_sel    = cfg[4:0];

      wire       sel_valid  = (pin_sel >= 5'd1) && (pin_sel <= 5'd24);
      wire [31:0] sig_padded = {7'd0, flat_sig, 1'b0};
      wire [31:0] oe_padded  = {7'd0, flat_oe,  1'b0};
      wire       raw_sig    = sel_valid ? sig_padded[pin_sel] : 1'b0;
      wire       sig        = raw_sig ^ inv;
      wire       c_oe       = sel_valid ? oe_padded[pin_sel]  : 1'b0;

      reg out_r;
      reg oe_r;
      always @(*) begin
        if (!sel_valid) begin
          out_r = 1'b0;
          oe_r  = 1'b0;
        end else begin
          case (drive_mode)
            2'b00: begin // Hi-Z
              out_r = 1'b0;
              oe_r  = 1'b0;
            end
            2'b01: begin // Push-pull
              out_r = sig;
              oe_r  = 1'b1;
            end
            2'b10: begin // Open-drain
              out_r = 1'b0;
              oe_r  = ~sig;
            end
            2'b11: begin // Core OE
              out_r = sig;
              oe_r  = c_oe;
            end
          endcase
        end
      end

      assign pad_out_w[p] = out_r;
      assign pad_oe_w[p]  = oe_r;
    end
  endgenerate

  assign uio_out   = pad_out_w[7:0];
  assign uio_oe    = pad_oe_w[7:0];
  assign uo_out_hi = pad_out_w[9:8];

  wire _unused_pad_oe_hi = &{pad_oe_w[9:8], 1'b0};


`ifdef FORMAL
  genvar fp;
  generate
    for (fp = 0; fp < 10; fp = fp + 1) begin : gen_formal_pad
      wire [7:0] f_cfg   = pad_cfg[fp*8 +: 8];
      wire [1:0] f_drive = f_cfg[6:5];
      wire [4:0] f_sel   = f_cfg[4:0];
      wire       f_valid = (f_sel >= 5'd1) && (f_sel <= 5'd24);
      wire       f_out   = (fp < 8) ? uio_out[fp] : uo_out_hi[fp - 8];
      wire       f_oe    = (fp < 8) ? uio_oe[fp]  : pad_oe_w[fp];

      always @(*) begin
        // 1. Out-of-range or unconnected selector NEVER drives out or oe
        if (!f_valid) begin
          assert (f_out == 1'b0);
          assert (f_oe  == 1'b0);
        end
        // 2. Hi-Z mode NEVER enables output driver
        if (f_drive == 2'b00) assert (f_oe == 1'b0);
        // 3. Open-drain mode NEVER actively drives logic high
        if (f_drive == 2'b10) assert (f_out == 1'b0);
        // 4. Push-pull with valid selector ALWAYS enables output driver
        if (f_valid && f_drive == 2'b01) assert (f_oe == 1'b1);
      end
    end
  endgenerate
`endif
endmodule
