(* blackbox *)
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
endmodule
