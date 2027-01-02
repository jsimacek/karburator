module latch_bank_16x9 (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       wen,
    input  wire [3:0] waddr,
    input  wire [8:0] wdata,
    input  wire [3:0] raddr,
    output wire [8:0] rdata
);
  wire [8:0] wdata_lat;
  genvar b, w;
  generate
    for (b = 0; b < 9; b = b + 1) begin : gen_stage
      sg13cmos5l_dllrq_1 u_stage (
          .D       (wdata[b]),
          .GATE_N  (clk),
          .RESET_B (rst_n),
          .Q       (wdata_lat[b])
      );
    end
  endgenerate
  wire [8:0] mem_q [0:15];
  generate
    for (w = 0; w < 16; w = w + 1) begin : gen_word
      wire wclk;
      wire word_en = wen && (waddr == w[3:0]);
      sg13cmos5l_lgcp_1 u_icg (.CLK(clk), .GATE(word_en), .GCLK(wclk));
      for (b = 0; b < 9; b = b + 1) begin : gen_bit
        sg13cmos5l_dlhrq_1 u_lat (.D(wdata_lat[b]), .GATE(wclk), .RESET_B(rst_n), .Q(mem_q[w][b]));
      end
    end
  endgenerate
  assign rdata = mem_q[raddr];
endmodule
