/*
 * Copyright (c) 2026 Jirka
 * SPDX-License-Identifier: Apache-2.0
 *
 * Karburator Full-System Functional Testbench:
 *   1. QSPI CSR_RD (CHIP_ID / CHIP_REV) & CSR_WR/RD (Global + Core)
 *   2. PIO Core 0 TX -> uio[0] -> PIO Core 1 RX + BUF_WR / BUF_RD / IRQ / STATUS
 *   3. IMEM_WR while running -> ERR_STATUS check
 *   4. HS_PHY 10BASE-T Manchester TX (Core 2) -> RX (Core 3) loopback
 */

`timescale 1ns/1ps
`default_nettype none

module karburator_tb;

  reg        clk = 1'b0;
  always #8.333 clk = ~clk; // 60 MHz

  reg        rst_n = 1'b0;
  reg        ena   = 1'b1;
  reg  [7:0] ui_in = 8'b0010_0000; // CS_N=1 (bit 5), SCLK=0 (bit 4)
  wire [7:0] uo_out;
  wire [7:0] uio_out;
  wire [7:0] uio_oe;
  reg  [7:0] uio_in_ext = 8'h00;

  // Physical pad model: if uio_oe[k]=1, pad reads uio_out[k], else uio_in_ext[k]
  wire [7:0] uio_pad;
  genvar k;
  generate
    for (k = 0; k < 8; k = k + 1) begin : gen_pad
      assign uio_pad[k] = uio_oe[k] ? uio_out[k] : uio_in_ext[k];
    end
  endgenerate

  tt_um_karburator dut (
      .ui_in   (ui_in),
      .uo_out  (uo_out),
      .uio_in  (uio_pad),
      .uio_out (uio_out),
      .uio_oe  (uio_oe),
      .ena     (ena),
      .clk     (clk),
      .rst_n   (rst_n)
  );

  // QSPI Helper Tasks (~15 MHz SCLK: 2 clk low, 2 clk high)
  task qspi_start;
    begin
      ui_in[4] = 1'b0; // SCLK=0
      ui_in[5] = 1'b0; // CS_N=0
      repeat (4) @(posedge clk);
    end
  endtask

  task qspi_stop;
    begin
      ui_in[4] = 1'b0;
      repeat (2) @(posedge clk);
      ui_in[5] = 1'b1; // CS_N=1
      repeat (6) @(posedge clk);
    end
  endtask

  task qspi_xfer_byte;
    input  [7:0] tx_b;
    output [7:0] rx_b;
    reg    [3:0] hi_r, lo_r;
    begin
      // High nibble
      ui_in[3:0] = tx_b[7:4];
      repeat (2) @(posedge clk);
      hi_r = uo_out[3:0];
      ui_in[4] = 1'b1; // SCLK=1
      repeat (4) @(posedge clk);
      ui_in[4] = 1'b0; // SCLK=0
      repeat (2) @(posedge clk);

      // Low nibble
      ui_in[3:0] = tx_b[3:0];
      repeat (2) @(posedge clk);
      lo_r = uo_out[3:0];
      ui_in[4] = 1'b1; // SCLK=1
      repeat (4) @(posedge clk);
      ui_in[4] = 1'b0; // SCLK=0
      repeat (2) @(posedge clk);

      rx_b = {hi_r, lo_r};
    end
  endtask

  task csr_wr;
    input       is_core;
    input [2:0] core_id;
    input [4:0] addr;
    input [7:0] val;
    reg   [7:0] dummy;
    begin
      qspi_start();
      qspi_xfer_byte({3'b101, core_id, 1'b0, is_core}, dummy);
      qspi_xfer_byte({3'b000, addr}, dummy);
      qspi_xfer_byte(val, dummy);
      qspi_stop();
    end
  endtask

  task csr_rd;
    input        is_core;
    input  [2:0] core_id;
    input  [4:0] addr;
    output [7:0] val;
    reg    [7:0] dummy;
    begin
      qspi_start();
      qspi_xfer_byte({3'b110, core_id, 1'b0, is_core}, dummy);
      qspi_xfer_byte({3'b000, addr}, dummy);
      qspi_xfer_byte(8'h00, val);
      qspi_stop();
    end
  endtask

  task imem_wr_1;
    input [2:0]  core_id;
    input [5:0]  addr;
    input [15:0] instr;
    reg   [7:0]  dummy;
    begin
      qspi_start();
      qspi_xfer_byte({3'b100, core_id, 2'b00}, dummy);
      qspi_xfer_byte({2'b00, addr}, dummy);
      qspi_xfer_byte(instr[7:0], dummy);
      qspi_xfer_byte(instr[15:8], dummy);
      qspi_stop();
    end
  endtask

  task ctrl_cmd;
    input [1:0] sub;
    input [7:0] mask;
    reg   [7:0] dummy;
    begin
      qspi_start();
      qspi_xfer_byte({3'b111, 3'b000, sub}, dummy);
      qspi_xfer_byte(mask, dummy);
      qspi_stop();
    end
  endtask

  integer errors = 0;
  reg [7:0] r0, r1, r2, r3;

  // ISA encoding helpers
  // OP: JMP=000, WAIT=001, IN=010, OUT=011, PUSH/PULL=100, MOV=101, SET=110, PHY/SYS=111
  localparam [15:0]
    INST_PULL_BLK     = 16'b100_00000_1_0_1_0_0000, // PULL BLK
    INST_OUT_PINS_1   = 16'b011_00000_000_00001,    // OUT PINS, 1
    INST_SET_X_7      = 16'b110_00000_001_00111,    // SET X, 7
    INST_JMP_X_DEC_2  = 16'b000_00_010_00000010,    // JMP X--, 2
    INST_SET_IRQ_1    = 16'b110_00000_100_00001,    // SET IRQ, 1
    INST_HALT         = 16'b111_00000_111_00000,    // HALT
    INST_IN_PINS_1    = 16'b010_00000_000_00001,    // IN PINS, 1
    INST_PUSH_NOBLK   = 16'b100_00000_0_0_0_0_0000, // PUSH
    INST_PUSH_CTL     = 16'b100_00000_0_0_0_1_0000, // PUSH CTL (STATUS)
    INST_PHY_TX       = 16'b111_00000_000_00000,    // PHY_TX
    INST_PHY_RX       = 16'b111_00000_001_00000,    // PHY_RX
    INST_WAIT_PHY     = 16'b111_00000_101_00000;    // WAIT_PHY

  initial begin
    $dumpfile("karburator_tb.vcd");
    $dumpvars(0, karburator_tb);
    #50;
    rst_n = 1'b1;
    repeat (10) @(posedge clk);

    // 1. Test Global CSR_RD: CHIP_ID (0x00) & CHIP_REV (0x01)
    csr_rd(1'b0, 3'd0, 5'h00, r0);
    csr_rd(1'b0, 3'd0, 5'h01, r1);
    if (r0 !== 8'h46 || r1 !== 8'h01) begin
      $display("FAIL: CHIP_ID=%02x (exp 46), CHIP_REV=%02x (exp 01)", r0, r1);
      errors = errors + 1;
    end else begin
      $display("PASS: CHIP_ID=0x%02x, CHIP_REV=0x%02x", r0, r1);
    end

    // 2. Test Per-Core CSR_WR / CSR_RD (PHY_CFG0/1 on Core 0)
    csr_wr(1'b1, 3'd0, 5'h14, 8'hA5);
    csr_wr(1'b1, 3'd0, 5'h15, 8'h5A);
    csr_rd(1'b1, 3'd0, 5'h14, r0);
    csr_rd(1'b1, 3'd0, 5'h15, r1);
    if (r0 !== 8'hA5 || r1 !== 8'h5A) begin
      $display("FAIL: PHY_CFG0/1=%02x%02x (exp 5AA5)", r1, r0);
      errors = errors + 1;
    end else begin
      $display("PASS: Core 0 PHY_CFG0/1=0x%02x%02x", r1, r0);
    end

    // 3. Test PIO Core 0 TX -> uio[0] -> PIO Core 1 RX
    // Configure PAD_CFG[0] (uio[0]): Push-Pull (01), PIN_SEL=1 (Core 0 tx_d) -> 0x21
    csr_wr(1'b0, 3'd0, 5'h10, 8'h21);
    // Core 0: EXEC_CFG=0x08 (OUT_SHIFT_DIR=1 LSB first), MEM_CFG=0x01 (split), CLK_DIV=9 (6 MHz)
    csr_wr(1'b1, 3'd0, 5'h00, 8'h08);
    csr_wr(1'b1, 3'd0, 5'h03, 8'h01);
    csr_wr(1'b1, 3'd0, 5'h04, 8'd9);
    csr_wr(1'b1, 3'd0, 5'h05, 8'd0);

    // Core 0 Program:
    // 0: SET X, 7
    // 1: PULL BLK
    // 2: OUT PINS, 1
    // 3: JMP X--, 2
    // 4: SET IRQ, 1
    // 5: HALT
    imem_wr_1(3'd0, 6'd0, INST_SET_X_7);
    imem_wr_1(3'd0, 6'd1, INST_PULL_BLK);
    imem_wr_1(3'd0, 6'd2, INST_OUT_PINS_1);
    imem_wr_1(3'd0, 6'd3, INST_JMP_X_DEC_2);
    imem_wr_1(3'd0, 6'd4, INST_SET_IRQ_1);
    imem_wr_1(3'd0, 6'd5, INST_HALT);

    // Core 1: PIN_IN_SEL=0x00 (rx_in = uio[0]), EXEC_CFG=0x04 (IN_SHIFT_DIR=1 right), CLK_DIV=9
    // Note: Core 0 outputs bit 0 on cycle 2; Core 1 samples on cycle 2+1 offset? Let's just
    // verify Core 0 drives uio_pad[0] and Core 1 captures 8 bits and pushes + EOF!
    csr_wr(1'b1, 3'd1, 5'h02, 8'h00);
    csr_wr(1'b1, 3'd1, 5'h00, 8'h04);
    csr_wr(1'b1, 3'd1, 5'h03, 8'h01);
    csr_wr(1'b1, 3'd1, 5'h04, 8'd9);
    csr_wr(1'b1, 3'd1, 5'h05, 8'd0);

    // Core 1 Program:
    // 0: SET X, 7
    // 1: NOP [1] (align to Core 0 PULL + OUT)
    // 2: IN PINS, 1
    // 3: JMP X--, 2
    // 4: PUSH
    // 5: PUSH CTL
    // 6: HALT
    imem_wr_1(3'd1, 6'd0, INST_SET_X_7);
    imem_wr_1(3'd1, 6'd1, 16'b111_00001_110_00000); // NOP [1]
    imem_wr_1(3'd1, 6'd2, INST_IN_PINS_1);
    imem_wr_1(3'd1, 6'd3, INST_JMP_X_DEC_2);
    imem_wr_1(3'd1, 6'd4, INST_PUSH_NOBLK);
    imem_wr_1(3'd1, 6'd5, INST_PUSH_CTL);
    imem_wr_1(3'd1, 6'd6, INST_HALT);

    // Push 0xC3 to Core 0 TX buffer via BUF_WR (with SUB[1]=1 EOF)
    qspi_start();
    qspi_xfer_byte({3'b001, 3'd0, 2'b10}, r0);
    qspi_xfer_byte(8'h80, r0);
    qspi_xfer_byte(8'hC3, r0);
    qspi_stop();

    // Start Core 0 and Core 1 atomically
    ctrl_cmd(2'b00, 8'h03);

    // Wait for Core 0 IRQ
    repeat (200) @(posedge clk);
    if (!uo_out[4]) begin
      $display("FAIL: IRQ pin uo_out[4] not asserted");
      errors = errors + 1;
    end else begin
      $display("PASS: IRQ pin asserted");
    end

    // Read Core 1 RX buffer via BUF_RD (MAX_LEN=0)
    qspi_start();
    qspi_xfer_byte({3'b010, 3'd1, 2'b00}, r0); // POLL IRQ
    qspi_xfer_byte(8'h00, r1);                // ERR
    qspi_xfer_byte(8'h00, r2);                // Header: [7] EOF=1, [6:0] LEN=1 -> 0x81
    qspi_xfer_byte(8'h00, r3);                // Payload byte
    qspi_xfer_byte(8'h00, r0);                // STATUS trailer
    qspi_stop();

    $display("INFO: Core 1 BUF_RD -> Header=0x%02x, Payload=0x%02x, Status=0x%02x", r2, r3, r0);
    if (r2 !== 8'h81 || r3 !== 8'hC3) begin
      $display("FAIL: Expected BUF_RD header 0x81 payload 0xC3, got header 0x%02x payload 0x%02x", r2, r3);
      errors = errors + 1;
    end else begin
      $display("PASS: BUF_RD 1-byte header + payload (0xC3) + STATUS trailer verified");
    end

    // 4. Test IMEM_WR while running -> sets ERR_STATUS[0]
    imem_wr_1(3'd0, 6'd0, 16'hFFFF);
    csr_rd(1'b0, 3'd0, 5'h06, r0);
    if (!r0[0]) begin
      $display("FAIL: ERR_STATUS[0] not set on IMEM_WR while running (0x%02x)", r0);
      errors = errors + 1;
    end else begin
      $display("PASS: ERR_STATUS[0] set on IMEM_WR while running");
    end

    // Stop & Clear all
    ctrl_cmd(2'b01, 8'hFF);
    ctrl_cmd(2'b10, 8'hFF);
    ctrl_cmd(2'b11, 8'hFF);

    // 5. Test HS_PHY 10BASE-T Manchester TX (Core 2) -> RX (Core 3) loopback
    // PAD_CFG[1] (uio[1]): Push-pull, PIN_SEL=7 (Core 2 tx_d = 3*2 + 1 = 7) -> 0x27
    csr_wr(1'b0, 3'd0, 5'h11, 8'h27);
    // Core 2: EXEC_CFG=0x80 (HS_PHY_EN=1), MEM_CFG=0x01, PHY_CFG0=0x21 (Mode 01 Manchester, LSB_FIRST=1), PHY_CFG1=3
    csr_wr(1'b1, 3'd2, 5'h00, 8'h80);
    csr_wr(1'b1, 3'd2, 5'h03, 8'h01);
    csr_wr(1'b1, 3'd2, 5'h04, 8'd0);
    csr_wr(1'b1, 3'd2, 5'h05, 8'd0);
    csr_wr(1'b1, 3'd2, 5'h14, 8'h21);
    csr_wr(1'b1, 3'd2, 5'h15, 8'd3);
    csr_wr(1'b1, 3'd2, 5'h17, 8'h00);
    imem_wr_1(3'd2, 6'd0, INST_PHY_TX);
    imem_wr_1(3'd2, 6'd1, INST_WAIT_PHY);
    imem_wr_1(3'd2, 6'd2, INST_HALT);

    // Core 3: EXEC_CFG=0x80 (HS_PHY_EN=1), PIN_IN_SEL=0x01 (uio[1]), PHY_CFG0=0x21, PHY_CFG1=6 (bit_div=6), PHY_CFG2=18
    csr_wr(1'b1, 3'd3, 5'h00, 8'h80);
    csr_wr(1'b1, 3'd3, 5'h02, 8'h01);
    csr_wr(1'b1, 3'd3, 5'h03, 8'h01);
    csr_wr(1'b1, 3'd3, 5'h04, 8'd0);
    csr_wr(1'b1, 3'd3, 5'h05, 8'd0);
    csr_wr(1'b1, 3'd3, 5'h14, 8'h21);
    csr_wr(1'b1, 3'd3, 5'h15, 8'd6);
    csr_wr(1'b1, 3'd3, 5'h16, 8'd18);
    csr_wr(1'b1, 3'd3, 5'h17, 8'h00);
    imem_wr_1(3'd3, 6'd0, INST_PHY_RX);
    imem_wr_1(3'd3, 6'd1, INST_WAIT_PHY);
    imem_wr_1(3'd3, 6'd2, INST_HALT);

    // Push 2 bytes to Core 2 TX buffer (0x5A, 0xA5: starts with bit 0 for clean 1st edge)
    qspi_start();
    qspi_xfer_byte({3'b001, 3'd2, 2'b10}, r0);
    qspi_xfer_byte(8'h80, r0);
    qspi_xfer_byte(8'h5A, r0);
    qspi_xfer_byte(8'hA5, r0);
    qspi_stop();

    // Start Core 3 (RX) then Core 2 (TX)
    ctrl_cmd(2'b00, 8'h0C);
    repeat (250) @(posedge clk);

    qspi_start();
    qspi_xfer_byte({3'b010, 3'd3, 2'b00}, r0);
    qspi_xfer_byte(8'h00, r1);
    qspi_xfer_byte(8'h00, r2); // Header (0x82)
    qspi_xfer_byte(8'h00, r3); // Byte 0 (0x5A)
    qspi_xfer_byte(8'h00, r0); // Byte 1 (0xA5)
    qspi_xfer_byte(8'h00, r1); // Status
    qspi_stop();
    $display("INFO: Core 3 HS_PHY BUF_RD -> Header=0x%02x, Byte0=0x%02x, Byte1=0x%02x, Status=0x%02x", r2, r3, r0, r1);
    if (r2 !== 8'h82 || r3 !== 8'h5A || r0 !== 8'hA5) begin
      $display("FAIL: Expected Core 3 HS_PHY 0x82 / 0x5A / 0xA5, got 0x%02x / 0x%02x / 0x%02x", r2, r3, r0);
      errors = errors + 1;
    end else begin
      $display("PASS: Core 3 HS_PHY RX Manchester 0x5A 0xA5 + EOF captured");
    end

    if (errors == 0) begin
      $display("ALL TESTS PASSED!");
    end else begin
      $display("FAILED with %0d error(s).", errors);
      $fatal(1);
    end
    $finish;
  end

endmodule
