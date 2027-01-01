open Base
open Stdio
open Hardcaml
module Top_mod = Karburator_top.Top
module Sim = Cyclesim.With_interface (Top_mod.I) (Top_mod.O)
module Top_c = Circuit.With_interface (Top_mod.I) (Top_mod.O)

let () =
  (* 1. Verify full 4-pair blackbox elaboration (exact macro hierarchy for LibreLane) *)
  let c_bb = Top_c.create_exn ~name:"tt_um_karburator" (Top_mod.create ~num_pairs:4 ~use_blackbox:true) in
  let bb_names = List.length (Circuit.instantiations c_bb) in
  if bb_names <> 4 then (
    eprintf "FAIL: test_top: expected 4 core_pair blackboxes, got %d\n" bb_names;
    Stdlib.exit 1);

  (* 2. Full-chip Cyclesim reset & idle sanity (single-clock domain; dual-clock QSPI
        CSR_RD is verified on emitted Verilog in iverilog) *)
  let sim = Sim.create (Top_mod.create ~num_pairs:1 ~use_blackbox:false) in
  let inputs = Cyclesim.inputs sim in
  let outputs = Cyclesim.outputs sim in

  inputs.ena := Bits.vdd;
  inputs.uio_in := Bits.zero 8;
  inputs.ui_in := Bits.of_int ~width:8 (1 lsl 5); (* cs_n=1, sclk=0, din=0 *)
  Cyclesim.reset sim;
  inputs.rst_n := Bits.vdd;
  Cyclesim.cycle sim;
  inputs.rst_n := Bits.gnd;
  Cyclesim.cycle sim;
  inputs.rst_n := Bits.vdd;
  for _ = 1 to 4 do
    Cyclesim.cycle sim
  done;

  let uo = Bits.to_int !(outputs.uo_out) in
  let uio_oe = Bits.to_int !(outputs.uio_oe) in
  let uio_out = Bits.to_int !(outputs.uio_out) in
  let rdy = (uo lsr 5) land 1 in
  let irq = (uo lsr 4) land 1 in
  let uo_hi = (uo lsr 6) land 3 in
  if rdy <> 1 || irq <> 0 || uo_hi <> 0 || uio_oe <> 0 || uio_out <> 0 then (
    eprintf "FAIL: test_top: unexpected reset state uo=0x%02x uio_oe=0x%02x uio_out=0x%02x\n" uo uio_oe uio_out;
    Stdlib.exit 1);

  printf "PASS: test_top (4x core_pair blackbox elaboration + full-chip reset/idle sanity)\n"
