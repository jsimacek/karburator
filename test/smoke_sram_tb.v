`default_nettype none
`timescale 1ns / 1ps

module smoke_sram_tb;
  reg clk = 1'b0;
  reg rst_n = 1'b0;
  reg ena = 1'b1;
  reg [7:0] ui_in = 8'h00;
  reg [7:0] uio_in = 8'h00;
  wire [7:0] uo_out;
  wire [7:0] uio_out;
  wire [7:0] uio_oe;

  tt_um_karburator dut (
      .ui_in  (ui_in),
      .uo_out (uo_out),
      .uio_in (uio_in),
      .uio_out(uio_out),
      .uio_oe (uio_oe),
      .ena    (ena),
      .clk    (clk),
      .rst_n  (rst_n)
  );

  // 60 MHz clock (~16.67 ns period)
  always #8.333 clk = ~clk;

  integer b;
  reg [5:0] addr;
  reg [7:0] exp_lo, exp_hi;

  initial begin
    rst_n = 1'b0;
    repeat (4) @(posedge clk);
    @(negedge clk);
    rst_n = 1'b1;

    // Write a unique word to each of the 8 SRAM banks
    for (b = 0; b < 8; b = b + 1) begin
      addr = (b * 7 + 3) & 6'h3F;
      @(negedge clk);
      ui_in  = {1'b0, 1'b1, addr}; // wen=1
      uio_in = {5'b10101, b[2:0]};
      @(posedge clk);
    end

    // Read back both low and high bytes from each of the 8 SRAM banks
    for (b = 0; b < 8; b = b + 1) begin
      addr   = (b * 7 + 3) & 6'h3F;
      exp_lo = {1'b0, 1'b1, addr};
      exp_hi = {5'b10101, b[2:0]};

      // Read low byte (dout_hi = 0)
      @(negedge clk);
      ui_in  = {1'b0, 1'b0, addr};
      uio_in = {5'b10101, b[2:0]};
      @(posedge clk);
      #1;
      if (uo_out !== exp_lo) begin
        $display("FAIL bank %0d lo: got %02x, expected %02x", b, uo_out, exp_lo);
        $fatal(1);
      end

      // Read high byte (dout_hi = 1)
      @(negedge clk);
      ui_in  = {1'b1, 1'b0, addr};
      uio_in = {5'b10101, b[2:0]};
      @(posedge clk);
      #1;
      if (uo_out !== exp_hi) begin
        $display("FAIL bank %0d hi: got %02x, expected %02x", b, uo_out, exp_hi);
        $fatal(1);
      end
    end

    $display("PASS: All 8 RM_IHPSG13_1P_64x16_c2 SRAM banks verified at 60 MHz.");
    $finish;
  end
endmodule
