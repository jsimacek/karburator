open Base
open Stdio
open Hardcaml
module Asm = Karburator_asm.Asm
module Core_mod = Karburator_core.Core
module Sim = Cyclesim.With_interface (Core_mod.I) (Core_mod.O)

let () =
  let fail msg =
    eprintf "FAIL: test_asm: %s\n" msg;
    Stdlib.exit 1
  in
  let prog =
    Asm.Dsl.
      [| set `Oe 1
       ; set `Pins 1
       ; set `Irq 1
       ; halt ()
      |]
  in
  let sim = Sim.create (Core_mod.create ~has_hs_phy:true) in
  let inputs = Cyclesim.inputs sim in
  let outputs = Cyclesim.outputs sim in
  let outputs_before = Cyclesim.outputs ~clock_edge:Before sim in
  inputs.core_run := Bits.gnd;
  Cyclesim.reset sim;
  inputs.rst_n := Bits.vdd;
  Cyclesim.cycle sim;
  inputs.rst_n := Bits.gnd;
  Cyclesim.cycle sim;
  inputs.rst_n := Bits.vdd;
  Cyclesim.cycle sim;

  inputs.core_run := Bits.vdd;
  let sram_q = ref 0 in
  let seen_irq = ref false in
  for _ = 0 to 15 do
    inputs.imem_rdata := Bits.of_int ~width:16 !sram_q;
    Cyclesim.cycle_before_clock_edge sim;
    let pc = Bits.to_int !(outputs_before.imem_pc) in
    let ren = Bits.to_int !(outputs_before.imem_ren) = 1 in
    let next_q = if ren && pc < Array.length prog then prog.(pc) else !sram_q in
    Cyclesim.cycle_at_clock_edge sim;
    Cyclesim.cycle_after_clock_edge sim;
    sram_q := next_q;
    if Bits.to_int !(outputs.core_irq_set) = 1 then seen_irq := true
  done;
  if Bits.to_int !(outputs.out_oe) <> 1 || Bits.to_int !(outputs.out_tx_d) <> 1 || not !seen_irq
     || Bits.to_int !(outputs.core_halted) <> 1
  then fail "eDSL program failed on Core Cyclesim";

  printf "PASS: test_asm (eDSL->Core Cyclesim end-to-end)\n"
