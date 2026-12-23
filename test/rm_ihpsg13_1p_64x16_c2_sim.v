// Behavioral simulation model of RM_IHPSG13_1P_64x16_c2 for PDK-free RTL cocotb tests.
// Gate-level simulation (GATES=yes) uses the real PDK model from $(PDK_ROOT).
`default_nettype none

module RM_IHPSG13_1P_64x16_c2 (
    input  wire        A_CLK,
    input  wire        A_MEN,
    input  wire        A_WEN,
    input  wire        A_REN,
    input  wire [5:0]  A_ADDR,
    input  wire [15:0] A_DIN,
    input  wire        A_DLY,
    output reg  [15:0] A_DOUT
);
  reg [15:0] mem [0:63];
  wire _unused = A_DLY;

  always @(posedge A_CLK) begin
    if (A_MEN) begin
      if (A_WEN) begin
        mem[A_ADDR] <= A_DIN;
      end else if (A_REN) begin
        A_DOUT <= mem[A_ADDR];
      end
    end
  end
endmodule
