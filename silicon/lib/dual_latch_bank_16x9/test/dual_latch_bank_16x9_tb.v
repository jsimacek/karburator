// Self-checking standalone unit testbench for dual_latch_bank_16x9
// (tests both structural RTL and hardened gate-level netlist .nl.v).
`timescale 1ns/1ps
`default_nettype none

module sg13cmos5l_dlhrq_1 (
    input  wire D,
    input  wire GATE,
    input  wire RESET_B,
    output reg  Q
);
    always @(*) begin
        if (!RESET_B)
            Q <= 1'b0;
        else if (GATE)
            Q <= D;
    end
endmodule

module sg13cmos5l_dllrq_1 (
    input  wire D,
    input  wire GATE_N,
    input  wire RESET_B,
    output reg  Q
);
    always @(*) begin
        if (!RESET_B)
            Q <= 1'b0;
        else if (!GATE_N)
            Q <= D;
    end
endmodule

module sg13cmos5l_lgcp_1 (
    input  wire CLK,
    input  wire GATE,
    output wire GCLK
);
    reg int_gate;
    always @(*) begin
        if (!CLK)
            int_gate <= GATE;
    end
    assign GCLK = CLK & int_gate;
endmodule

module sg13cmos5l_tiehi (
    output wire L_HI
);
    assign L_HI = 1'b1;
endmodule

module sg13cmos5l_inv_1 (
    input  wire A,
    output wire Y
);
    assign Y = ~A;
endmodule

module sg13cmos5l_and3_1 (
    input  wire A,
    input  wire B,
    input  wire C,
    output wire X
);
    assign X = A & B & C;
endmodule

module sg13cmos5l_mux4_1 (
    input  wire A0,
    input  wire A1,
    input  wire A2,
    input  wire A3,
    input  wire S0,
    input  wire S1,
    output wire X
);
    assign X = S1 ? (S0 ? A3 : A2) : (S0 ? A1 : A0);
endmodule

module sg13cmos5l_dlygate4sd3_1 (
    input  wire A,
    output wire X
);
    assign X = A;
endmodule

// Physical-only filler/decap cells present in the hardened gate-level netlist (.nl.v).
module sg13cmos5l_decap_4 (); endmodule
module sg13cmos5l_decap_8 (); endmodule
module sg13cmos5l_fill_1  (); endmodule
module sg13cmos5l_fill_2  (); endmodule

module dual_latch_bank_16x9_tb;
    reg        clk;
    reg        a_wen, b_wen;
    reg  [3:0] a_waddr, a_raddr, b_waddr, b_raddr;
    reg  [8:0] a_wdata, b_wdata;
    wire [8:0] a_rdata, b_rdata;

    dual_latch_bank_16x9 dut (
        .clk    (clk),
        .a_wen  (a_wen),
        .a_waddr(a_waddr),
        .a_wdata(a_wdata),
        .a_raddr(a_raddr),
        .a_rdata(a_rdata),
        .b_wen  (b_wen),
        .b_waddr(b_waddr),
        .b_wdata(b_wdata),
        .b_raddr(b_raddr),
        .b_rdata(b_rdata)
    );

    reg [8:0] ref_a [0:15];
    reg [8:0] ref_b [0:15];

    integer i, errs, checks;
    reg [31:0] lfsr;

    initial clk = 1'b0;

    task step_cycle(
        input       tw_a_wen,
        input [3:0] tw_a_waddr,
        input [8:0] tw_a_wdata,
        input [3:0] tw_a_raddr,
        input       tw_b_wen,
        input [3:0] tw_b_waddr,
        input [8:0] tw_b_wdata,
        input [3:0] tw_b_raddr,
        input       chk_a,
        input       chk_b
    );
        begin
            // Setup inputs while clk is low (mirrors synchronous driver on posedge clk).
            a_wen   = tw_a_wen;
            a_waddr = tw_a_waddr;
            a_wdata = tw_a_wdata;
            a_raddr = tw_a_raddr;
            b_wen   = tw_b_wen;
            b_waddr = tw_b_waddr;
            b_wdata = tw_b_wdata;
            b_raddr = tw_b_raddr;
            #5;
            if (chk_a) begin
                checks = checks + 1;
                if (a_rdata !== ref_a[tw_a_raddr]) begin
                    $display("FAIL A[pre] @%0t addr=%0d got=%03x exp=%03x",
                             $time, tw_a_raddr, a_rdata, ref_a[tw_a_raddr]);
                    errs = errs + 1;
                end
            end
            if (chk_b) begin
                checks = checks + 1;
                if (b_rdata !== ref_b[tw_b_raddr]) begin
                    $display("FAIL B[pre] @%0t addr=%0d got=%03x exp=%03x",
                             $time, tw_b_raddr, b_rdata, ref_b[tw_b_raddr]);
                    errs = errs + 1;
                end
            end

            // Rising edge latches staged write data into addressed word.
            clk = 1'b1;
            if (tw_a_wen) ref_a[tw_a_waddr] = tw_a_wdata;
            if (tw_b_wen) ref_b[tw_b_waddr] = tw_b_wdata;
            #5;
            if (chk_a) begin
                checks = checks + 1;
                if (a_rdata !== ref_a[tw_a_raddr]) begin
                    $display("FAIL A[post] @%0t addr=%0d got=%03x exp=%03x",
                             $time, tw_a_raddr, a_rdata, ref_a[tw_a_raddr]);
                    errs = errs + 1;
                end
            end
            if (chk_b) begin
                checks = checks + 1;
                if (b_rdata !== ref_b[tw_b_raddr]) begin
                    $display("FAIL B[post] @%0t addr=%0d got=%03x exp=%03x",
                             $time, tw_b_raddr, b_rdata, ref_b[tw_b_raddr]);
                    errs = errs + 1;
                end
            end

            clk = 1'b0;
        end
    endtask

    function [31:0] next_lfsr(input [31:0] s);
        next_lfsr = {s[30:0], s[31] ^ s[21] ^ s[1] ^ s[0]};
    endfunction

    initial begin
        errs   = 0;
        checks = 0;
        lfsr   = 32'h1357_9BDF;
        a_wen  = 1'b0; b_wen  = 1'b0;
        a_waddr = 4'd0; a_raddr = 4'd0; a_wdata = 9'd0;
        b_waddr = 4'd0; b_raddr = 4'd0; b_wdata = 9'd0;
        for (i = 0; i < 16; i = i + 1) begin
            ref_a[i] = 9'hxxx;
            ref_b[i] = 9'hxxx;
        end
        #5;

        // 1. Initialize all 16x9 entries in both banks with distinct patterns.
        for (i = 0; i < 16; i = i + 1) begin
            step_cycle(
                1'b1, i[3:0], (9'h155 ^ (i * 9'h013)), i[3:0],
                1'b1, i[3:0], (9'h0AA ^ (i * 9'h027)), (4'd15 - i[3:0]),
                1'b0, 1'b0
            );
        end

        // 2. Verify full 16x9 readback with wen=0 and noisy waddr/wdata.
        for (i = 0; i < 16; i = i + 1) begin
            step_cycle(
                1'b0, 4'd15 - i[3:0], 9'h1FF, i[3:0],
                1'b0, i[3:0],         9'h000, 4'd15 - i[3:0],
                1'b1, 1'b1
            );
        end

        // 3. Walking-1 and walking-0 across all 9 bits (checks bit ordering & mux4 wiring).
        for (i = 0; i < 9; i = i + 1) begin
            step_cycle(1'b1, i[3:0], (9'h001 << i), i[3:0],
                       1'b1, i[3:0], ~(9'h001 << i), i[3:0],
                       1'b1, 1'b1);
        end
        for (i = 0; i < 16; i = i + 1) begin
            step_cycle(1'b0, 4'd0, 9'd0, i[3:0],
                       1'b0, 4'd0, 9'd0, i[3:0],
                       1'b1, 1'b1);
        end

        // 4. Bank A/B isolation: write only A, then only B.
        for (i = 0; i < 16; i = i + 1) begin
            step_cycle(1'b1, i[3:0], (9'h100 + i), (i > 0) ? (i[3:0] - 4'd1) : 4'd15,
                       1'b0, i[3:0], 9'h1FF,       i[3:0],
                       1'b1, 1'b1);
        end
        for (i = 0; i < 16; i = i + 1) begin
            step_cycle(1'b0, i[3:0], 9'h000,       i[3:0],
                       1'b1, i[3:0], (9'h080 + i), (i > 0) ? (i[3:0] - 4'd1) : 4'd15,
                       1'b1, 1'b1);
        end

        // 5. Same-cycle read-during-write on same address (checks pre-edge old, post-edge new).
        for (i = 0; i < 16; i = i + 1) begin
            step_cycle(1'b1, i[3:0], (9'h1F0 ^ i[3:0]), i[3:0],
                       1'b1, i[3:0], (9'h00F ^ (i[3:0] << 4)), i[3:0],
                       1'b1, 1'b1);
        end

        // 6. 200-cycle pseudo-random stress test against golden model.
        for (i = 0; i < 200; i = i + 1) begin
            lfsr = next_lfsr(lfsr);
            step_cycle(
                lfsr[0],  lfsr[4:1],   lfsr[13:5],  lfsr[17:14],
                lfsr[18], lfsr[22:19], lfsr[31:23], lfsr[12:9],
                1'b1, 1'b1
            );
        end

        if (errs == 0)
            $display("PASS: dual_latch_bank_16x9_tb (%0d checks, 0 errors)", checks);
        else
            $display("FAIL: dual_latch_bank_16x9_tb (%0d checks, %0d errors)", checks, errs);

        if (errs != 0) $fatal(1);
        $finish;
    end
endmodule

`default_nettype wire
