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
  reg [8:0] mem_a [0:15];
  reg [8:0] mem_b [0:15];
  always @(posedge clk) begin
    if (a_wen) mem_a[a_waddr] <= a_wdata;
    if (b_wen) mem_b[b_waddr] <= b_wdata;
  end
  assign a_rdata = mem_a[a_raddr];
  assign b_rdata = mem_b[b_raddr];
endmodule
