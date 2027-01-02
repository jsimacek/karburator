// Behavioral simulation models for sg13cmos5l latch & ICG cells used by latch_bank_16x9.
// Used only in PDK-free RTL simulation (GATES!=yes); synthesis and gate-level sim use real PDK cells.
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

module sg13cmos5l_dlygate4sd3_1 (
    input  wire A,
    output wire X
);
  assign X = A;
endmodule

// Behavioral simulation model for the hardened dual_latch_bank_16x9 macro
// (matches latch_bank_16x9 timing: staging latch on !clk, word latch on +clk).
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
  latch_bank_16x9 u_bank_a (
      .clk  (clk),
      .rst_n(1'b1),
      .wen  (a_wen),
      .waddr(a_waddr),
      .wdata(a_wdata),
      .raddr(a_raddr),
      .rdata(a_rdata)
  );
  latch_bank_16x9 u_bank_b (
      .clk  (clk),
      .rst_n(1'b1),
      .wen  (b_wen),
      .waddr(b_waddr),
      .wdata(b_wdata),
      .raddr(b_raddr),
      .rdata(b_rdata)
  );
endmodule

`default_nettype wire
