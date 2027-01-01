/*
 * dual_latch_bank_16x9.v -- Fully structural, 100% explicit dual 16x9 latch SCM macro.
 *
 * Exact 2x horizontal tile of the signoff-clean latch_bank_16x9_v7:
 *   - Bank A: x = 1.92..92.64 um   (264 explicit cells, R0..R22)
 *   - Bank B: x = 92.64..183.36 um (264 explicit cells, R0..R22)
 *   - Die:    185.28 x 94.50 um    (17,509 um^2, 87.2% core / 78.6% die fill)
 *   - No rst_n port (per-row sg13cmos5l_tiehi + 1 stage tiehi per bank)
 *   - Metal1-Metal3 only (Metal4 100% free above macro)
 *   - #E and #S have 0 pins (0 halo on top level)
 */

`default_nettype none

module dual_latch_bank_16x9_bank (
    input  wire       clk,
    input  wire       wen,
    input  wire [3:0] waddr,
    input  wire [8:0] wdata,
    input  wire [3:0] raddr,
    output wire [8:0] rdata
);

    wire [3:0]  waddr_n;
    wire [3:0]  blk_en;
    wire [15:0] word_en;
    wire [15:0] word_clk;
    wire [8:0]  wdata_lat;
    wire [8:0]  wdata_dly;
    wire [8:0]  mem_q [0:15];
    wire [8:0]  grp_q [0:3];
    wire        stage_tie_hi;

    sg13cmos5l_tiehi u_stage_tiehi (.L_HI(stage_tie_hi));

    sg13cmos5l_inv_1 u_inv_wa0 (.A(waddr[0]), .Y(waddr_n[0]));
    sg13cmos5l_inv_1 u_inv_wa1 (.A(waddr[1]), .Y(waddr_n[1]));
    sg13cmos5l_inv_1 u_inv_wa2 (.A(waddr[2]), .Y(waddr_n[2]));
    sg13cmos5l_inv_1 u_inv_wa3 (.A(waddr[3]), .Y(waddr_n[3]));

    sg13cmos5l_and3_1 u_blk_dec0 (.A(wen), .B(waddr_n[3]), .C(waddr_n[2]), .X(blk_en[0]));
    sg13cmos5l_and3_1 u_blk_dec1 (.A(wen), .B(waddr_n[3]), .C(waddr[2]),   .X(blk_en[1]));
    sg13cmos5l_and3_1 u_blk_dec2 (.A(wen), .B(waddr[3]),   .C(waddr_n[2]), .X(blk_en[2]));
    sg13cmos5l_and3_1 u_blk_dec3 (.A(wen), .B(waddr[3]),   .C(waddr[2]),   .X(blk_en[3]));

    genvar g, lw, k;
    generate
        for (g = 0; g < 4; g = g + 1) begin : gen_grp
            sg13cmos5l_and3_1 u_dec0 (.A(blk_en[g]), .B(waddr_n[1]), .C(waddr_n[0]), .X(word_en[g*4 + 0]));
            sg13cmos5l_and3_1 u_dec1 (.A(blk_en[g]), .B(waddr_n[1]), .C(waddr[0]),   .X(word_en[g*4 + 1]));
            sg13cmos5l_and3_1 u_dec2 (.A(blk_en[g]), .B(waddr[1]),   .C(waddr_n[0]), .X(word_en[g*4 + 2]));
            sg13cmos5l_and3_1 u_dec3 (.A(blk_en[g]), .B(waddr[1]),   .C(waddr[0]),   .X(word_en[g*4 + 3]));

            for (lw = 0; lw < 4; lw = lw + 1) begin : gen_word
                wire row_tie_hi;
                sg13cmos5l_tiehi u_tiehi (.L_HI(row_tie_hi));

                sg13cmos5l_lgcp_1 u_icg (
                    .CLK (clk),
                    .GATE(word_en[g*4 + lw]),
                    .GCLK(word_clk[g*4 + lw])
                );

                for (k = 0; k < 9; k = k + 1) begin : gen_bit
                    sg13cmos5l_dlhrq_1 u_lat (
                        .D      (wdata_dly[k]),
                        .GATE   (word_clk[g*4 + lw]),
                        .RESET_B(row_tie_hi),
                        .Q      (mem_q[g*4 + lw][k])
                    );
                end
            end

            for (k = 0; k < 9; k = k + 1) begin : gen_gmux
                sg13cmos5l_mux4_1 u_mux (
                    .A0(mem_q[g*4 + 0][k]),
                    .A1(mem_q[g*4 + 1][k]),
                    .A2(mem_q[g*4 + 2][k]),
                    .A3(mem_q[g*4 + 3][k]),
                    .S0(raddr[0]),
                    .S1(raddr[1]),
                    .X (grp_q[g][k])
                );
            end
        end

        for (k = 0; k < 9; k = k + 1) begin : gen_col
            sg13cmos5l_dllrq_1 u_stage (
                .D      (wdata[k]),
                .GATE_N (clk),
                .RESET_B(stage_tie_hi),
                .Q      (wdata_lat[k])
            );

            sg13cmos5l_dlygate4sd3_1 u_hold (
                .A(wdata_lat[k]),
                .X(wdata_dly[k])
            );

            sg13cmos5l_mux4_1 u_fmux (
                .A0(grp_q[0][k]),
                .A1(grp_q[1][k]),
                .A2(grp_q[2][k]),
                .A3(grp_q[3][k]),
                .S0(raddr[2]),
                .S1(raddr[3]),
                .X (rdata[k])
            );
        end
    endgenerate

endmodule

module dual_latch_bank_16x9 (
    input  wire       clk,
    input  wire       a_wen,
    input  wire [3:0] a_waddr,
    input  wire [8:0] a_wdata,
    input  wire [3:0] a_raddr,
    output wire [8:0] a_rdata,
    input  wire       b_wen,
    input  wire [3:0] b_waddr,
    input  wire [8:0] b_wdata,
    input  wire [3:0] b_raddr,
    output wire [8:0] b_rdata
);

    dual_latch_bank_16x9_bank u_bank_a (
        .clk  (clk),
        .wen  (a_wen),
        .waddr(a_waddr),
        .wdata(a_wdata),
        .raddr(a_raddr),
        .rdata(a_rdata)
    );

    dual_latch_bank_16x9_bank u_bank_b (
        .clk  (clk),
        .wen  (b_wen),
        .waddr(b_waddr),
        .wdata(b_wdata),
        .raddr(b_raddr),
        .rdata(b_rdata)
    );

endmodule

`default_nettype wire
