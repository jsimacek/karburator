open Base
open Stdio
open Hardcaml
module Isa = Karburator_isa.Isa
module Asm = Karburator_asm.Asm
module Core_mod = Karburator_core.Core
module Sim = Cyclesim.With_interface (Core_mod.I) (Core_mod.O)

let () =
  let fail msg =
    eprintf "FAIL: test_asm: %s\n" msg;
    Stdlib.exit 1
  in

  (* 1. Load & assemble real examples/profiles/uart_115200.yaml *)
  let prof_path = "/home/jirka/git/karburator/examples/profiles/uart_115200.yaml" in
  let bundle = Asm.build_bundle prof_path in
  if not (String.equal bundle.name "uart_115200") then
    fail (Printf.sprintf "unexpected bundle name %S" bundle.name);
  if List.length bundle.cores <> 2 then
    fail (Printf.sprintf "expected 2 cores, got %d" (List.length bundle.cores));

  let find_csr csrs addr = List.Assoc.find_exn csrs ~equal:Int.equal addr in
  (* Global irq_mask = bits 0 and 1 = 0x03 *)
  if find_csr bundle.global_csrs Isa.Csr_global.irq_mask <> 0x03 then
    fail "expected irq_mask=0x03";
  (* uo6 (pad idx 8 -> 0x18): core 0 tx_d (sig=1), push_pull (drv=1 -> 0x20), inv=0 => 0x21 *)
  if find_csr bundle.global_csrs (Isa.Csr_global.pad_cfg_base + 8) <> 0x21 then
    fail "expected uo6 pad_cfg=0x21";

  let tx = List.nth_exn bundle.cores 0 in
  let rx = List.nth_exn bundle.cores 1 in
  (* tick_hz = 230400 -> clk_div = round(60e6/230400)-1 = 259 = 0x0103 *)
  let tx_div =
    (find_csr tx.csrs Isa.Csr_core.clk_div_h lsl 8) lor find_csr tx.csrs Isa.Csr_core.clk_div_l
  in
  if tx_div <> 259 then fail (Printf.sprintf "expected uart_tx clk_div=259, got %d" tx_div);
  (* uart_tx has 9 instructions; uart_rx has 7 instructions *)
  if Array.length tx.words <> 9 then
    fail (Printf.sprintf "expected 9 words for uart_tx, got %d" (Array.length tx.words));
  if Array.length rx.words <> 7 then
    fail (Printf.sprintf "expected 7 words for uart_rx, got %d" (Array.length rx.words));
  (* uart_rx pins.rx = ui6 (index 8) *)
  if (find_csr rx.csrs Isa.Csr_core.pin_in_sel land 0xF) <> 8 then
    fail "expected uart_rx pin_in_sel[3:0]=8 (ui6)";

  (* 2. End-to-end: build program with typed OCaml eDSL and run on Core Cyclesim *)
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

  printf "PASS: test_asm (uart_115200.yaml bundle + eDSL->Core Cyclesim end-to-end)\n"
