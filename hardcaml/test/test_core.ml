open Base
open Stdio
open Hardcaml
module Isa = Karburator_isa.Isa
module Core_mod = Karburator_core.Core
module Sim = Cyclesim.With_interface (Core_mod.I) (Core_mod.O)

let enc op sd oper = Isa.encode_word ~op ~sd ~oper

let () =
  let sim = Sim.create (Core_mod.create ~has_hs_phy:true) in
  let inputs = Cyclesim.inputs sim in
  let outputs = Cyclesim.outputs sim in

  let step () = Cyclesim.cycle sim in

  let reset () =
    inputs.core_run := Bits.gnd;
    inputs.ts_val := Bits.zero 16;
    inputs.imem_rdata := Bits.zero 16;
    inputs.buf_tx_data := Bits.zero 9;
    inputs.buf_tx_empty := Bits.vdd;
    inputs.buf_tx_full := Bits.gnd;
    inputs.buf_tx_free := Bits.of_int ~width:7 16;
    inputs.buf_rx_empty := Bits.vdd;
    inputs.buf_rx_full := Bits.gnd;
    inputs.buf_rx_used := Bits.zero 7;
    inputs.rx_in := Bits.gnd;
    inputs.aux_in := Bits.gnd;
    inputs.csr_wr := Bits.gnd;
    inputs.csr_rd := Bits.gnd;
    inputs.csr_addr := Bits.zero 5;
    inputs.csr_wdata := Bits.zero 8;
    Cyclesim.reset sim;
    inputs.rst_n := Bits.vdd;
    step ();
    inputs.rst_n := Bits.gnd;
    step ();
    inputs.rst_n := Bits.vdd;
    step ()
  in

  let csr_wr addr data =
    inputs.csr_wr := Bits.vdd;
    inputs.csr_addr := Bits.of_int ~width:5 addr;
    inputs.csr_wdata := Bits.of_int ~width:8 data;
    step ();
    inputs.csr_wr := Bits.gnd
  in

  let outputs_before = Cyclesim.outputs ~clock_edge:Before sim in
  let csr_rd addr =
    inputs.csr_rd := Bits.vdd;
    inputs.csr_addr := Bits.of_int ~width:5 addr;
    Cyclesim.cycle_before_clock_edge sim;
    let v = Bits.to_int !(outputs_before.csr_rdata) in
    inputs.csr_rd := Bits.gnd;
    v
  in

  let fail msg =
    eprintf "FAIL: test_core: %s\n" msg;
    Stdlib.exit 1
  in

  (* 1. Reset defaults & CSR R/W *)
  reset ();
  let mem_cfg0 = csr_rd Isa.Csr_core.mem_cfg in
  if mem_cfg0 <> 0x01 then fail (Printf.sprintf "expected mem_cfg=0x01, got 0x%02x" mem_cfg0);

  csr_wr Isa.Csr_core.clk_div_l 0x05;
  csr_wr Isa.Csr_core.clk_div_h 0x01;
  if csr_rd Isa.Csr_core.clk_div_l <> 0x05 || csr_rd Isa.Csr_core.clk_div_h <> 0x01 then
    fail "clk_div CSR readback mismatch";
  csr_wr Isa.Csr_core.clk_div_l 0x00;
  csr_wr Isa.Csr_core.clk_div_h 0x00;

  (* 2. Program execution with 1-cycle registered IMEM:
        0: SET X, 3
        1: SET OE, 1
        2: SET PINS, 1
        3: JMP X--, 2
        4: SET IRQ, 1
        5: HALT
  *)
  let prog =
    [| enc Isa.Opcode.Set 0 ((1 lsl 5) lor 3)
     ; enc Isa.Opcode.Set 0 ((3 lsl 5) lor 1)
     ; enc Isa.Opcode.Set 0 ((0 lsl 5) lor 1)
     ; enc Isa.Opcode.Jmp Isa.Jmp_cond.(to_int X_dec) 2
     ; enc Isa.Opcode.Set 0 ((4 lsl 5) lor 1)
     ; enc Isa.Opcode.Phy_sys 0 (Isa.Phy_sub.(to_int Halt) lsl 5)
    |]
  in
  let sram_q = ref 0 in
  let seen_irq = ref false in
  let seen_oe = ref false in
  let seen_tx_d = ref false in
  inputs.core_run := Bits.vdd;
  for _ = 0 to 40 do
    inputs.imem_rdata := Bits.of_int ~width:16 !sram_q;
    Cyclesim.cycle_before_clock_edge sim;
    let pc = Bits.to_int !(outputs_before.imem_pc) in
    let ren = Bits.to_int !(outputs_before.imem_ren) = 1 in
    let next_q = if ren && pc < Array.length prog then prog.(pc) else !sram_q in
    Cyclesim.cycle_at_clock_edge sim;
    Cyclesim.cycle_after_clock_edge sim;
    sram_q := next_q;
    if Bits.to_int !(outputs.core_irq_set) = 1 then seen_irq := true;
    if Bits.to_int !(outputs.out_oe) = 1 then seen_oe := true;
    if Bits.to_int !(outputs.out_tx_d) = 1 then seen_tx_d := true
  done;

  if not !seen_oe then fail "SET OE, 1 did not assert out_oe";
  if not !seen_tx_d then fail "SET PINS, 1 did not assert out_tx_d";
  if not !seen_irq then fail "SET IRQ, 1 did not pulse core_irq_set";
  if Bits.to_int !(outputs.core_halted) <> 1 then fail "expected core_halted=1";
  inputs.core_run := Bits.gnd;
  step ();
  (* After JMP X-- exits when X==0, it still decrements X unconditionally (0 -> 0xFFFF) *)
  let x_lo = csr_rd Isa.Csr_core.x_l in
  let x_hi = csr_rd Isa.Csr_core.x_h in
  let x_val = (x_hi lsl 8) lor x_lo in
  if x_val <> 0xFFFF then fail (Printf.sprintf "expected X=0xFFFF after JMP X-- exit, got 0x%04x" x_val);

  (* 3. Verify PULL + MOV byte-swap + PUSH *)
  reset ();
  let prog2 =
    [| enc Isa.Opcode.Push_pull 0 0x80 (* PULL (no block) *)
     ; enc Isa.Opcode.Mov 0 ((1 lsl 5) lor (3 lsl 3) lor 7) (* MOV X, ::OSR (byte swap) *)
     ; enc Isa.Opcode.Mov 0 ((6 lsl 5) lor (0 lsl 3) lor 7) (* MOV ISR, OSR *)
     ; enc Isa.Opcode.Push_pull 0 0x00 (* PUSH (no block) *)
     ; enc Isa.Opcode.Phy_sys 0 (Isa.Phy_sub.(to_int Halt) lsl 5)
    |]
  in
  inputs.buf_tx_empty := Bits.gnd;
  inputs.buf_tx_data := Bits.of_int ~width:9 0x0A5;
  let sram_q2 = ref 0 in
  let pushed = ref None in
  let popped = ref false in
  inputs.core_run := Bits.vdd;
  for _ = 0 to 30 do
    inputs.imem_rdata := Bits.of_int ~width:16 !sram_q2;
    Cyclesim.cycle_before_clock_edge sim;
    let pc = Bits.to_int !(outputs_before.imem_pc) in
    let ren = Bits.to_int !(outputs_before.imem_ren) = 1 in
    let next_q = if ren && pc < Array.length prog2 then prog2.(pc) else !sram_q2 in
    Cyclesim.cycle_at_clock_edge sim;
    Cyclesim.cycle_after_clock_edge sim;
    sram_q2 := next_q;
    if Bits.to_int !(outputs.buf_tx_pop) = 1 then (
      popped := true;
      inputs.buf_tx_empty := Bits.vdd);
    if Bits.to_int !(outputs.buf_rx_push) = 1 then
      pushed := Some (Bits.to_int !(outputs.buf_rx_data))
  done;
  if not !popped then fail "PULL did not assert buf_tx_pop";
  (* out_shift_dir=0: PULL loads 0xA500 into OSR; MOV X, bswap(OSR) = 0x00A5 *)
  let x2 = (csr_rd Isa.Csr_core.x_h lsl 8) lor csr_rd Isa.Csr_core.x_l in
  if x2 <> 0x00A5 then fail (Printf.sprintf "expected MOV X, bswap(0xA500)=0x00A5, got 0x%04x" x2);
  (match !pushed with
   | Some v -> if v <> 0x00 then fail (Printf.sprintf "expected PUSH data[7:0]=0x00, got 0x%03x" v)
   | None -> fail "PUSH did not assert buf_rx_push");

  printf "PASS: test_core (CSR defaults/RW, SET/JMP X--/IRQ/HALT, PULL/MOV-bswap/PUSH)\n"
