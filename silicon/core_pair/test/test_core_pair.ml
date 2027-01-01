open Base
open Stdio
open Hardcaml
module Isa = Karburator_isa.Isa
module Cp = Karburator_core_pair.Core_pair
module Sim = Cyclesim.With_interface (Cp.I) (Cp.O)

let enc op sd oper = Isa.encode_word ~op ~sd ~oper

let () =
  let sim = Sim.create (Cp.create ~use_blackbox:false ~has_hs_phy:true) in
  let inputs = Cyclesim.inputs sim in
  let outputs = Cyclesim.outputs sim in
  let outputs_before = Cyclesim.outputs ~clock_edge:Before sim in
  let step () = Cyclesim.cycle sim in

  let fail msg =
    eprintf "FAIL: test_core_pair: %s\n" msg;
    Stdlib.exit 1
  in

  (* Clear all inputs & apply clean falling-edge reset *)
  inputs.core_run_in := Bits.zero 8;
  inputs.flush_mask_in := Bits.zero 8;
  inputs.pair_id_in := Bits.of_int ~width:2 1;
  inputs.ts_tick_in := Bits.gnd;
  inputs.ts_clr_in := Bits.gnd;
  inputs.pad_in := Bits.zero 10;
  inputs.host_addr_in := Bits.zero 7;
  inputs.host_wdata_in := Bits.zero 9;
  inputs.qspi_pair_in := Bits.zero 2;
  inputs.qspi_c1_in := Bits.gnd;
  inputs.qspi_buf_tx_push_in := Bits.gnd;
  inputs.qspi_buf_rx_pop_in := Bits.gnd;
  inputs.qspi_rd_flen_in := Bits.gnd;
  inputs.imem_lo_wr_en_in := Bits.gnd;
  inputs.imem_wr_en_in := Bits.gnd;
  inputs.imem_pair_in := Bits.zero 2;
  inputs.imem_wr_c1_in := Bits.gnd;
  inputs.csr_wr_en_in := Bits.gnd;
  inputs.csr_rd_en_in := Bits.gnd;
  inputs.csr_pair_in := Bits.zero 2;
  inputs.csr_c1_in := Bits.gnd;
  inputs.host_rdata_in := Bits.of_int ~width:9 0x1AB;
  inputs.core_irq_set_in := Bits.zero 8;
  inputs.buf_irq_in := Bits.zero 8;
  inputs.sel_tx_full_in := Bits.gnd;
  inputs.sel_rx_feof_in := Bits.gnd;

  Cyclesim.reset sim;
  inputs.rst_n_in := Bits.vdd;
  step ();
  inputs.rst_n_in := Bits.gnd;
  step ();
  inputs.rst_n_in := Bits.vdd;
  step ();

  (* 1. Daisy-chain feedthrough checks *)
  if Bits.to_int !(outputs.pair_id_out) <> 2 then
    fail (Printf.sprintf "expected pair_id_out=2, got %d" (Bits.to_int !(outputs.pair_id_out)));
  inputs.host_rdata_in := Bits.of_int ~width:9 0x1AB;
  Cyclesim.cycle_before_clock_edge sim;
  if Bits.to_int !(outputs_before.host_rdata_out) <> 0x1AB then
    fail "host_rdata_in did not pass through when pair not selected";

  (* 2. CSR write & readback on core 0 of pair 1 *)
  let csr_wr ~c1 ~addr ~data =
    inputs.csr_pair_in := Bits.of_int ~width:2 1;
    inputs.csr_c1_in := if c1 then Bits.vdd else Bits.gnd;
    inputs.csr_wr_en_in := Bits.vdd;
    inputs.host_addr_in := Bits.of_int ~width:7 addr;
    inputs.host_wdata_in := Bits.of_int ~width:9 data;
    step ();
    inputs.csr_wr_en_in := Bits.gnd;
    step ()
  in
  let csr_rd ~c1 ~addr =
    inputs.csr_pair_in := Bits.of_int ~width:2 1;
    inputs.csr_c1_in := if c1 then Bits.vdd else Bits.gnd;
    inputs.csr_rd_en_in := Bits.vdd;
    inputs.host_addr_in := Bits.of_int ~width:7 addr;
    Cyclesim.cycle_before_clock_edge sim;
    let v = Bits.to_int !(outputs_before.host_rdata_out) in
    inputs.csr_rd_en_in := Bits.gnd;
    v
  in
  if csr_rd ~c1:false ~addr:Isa.Csr_core.mem_cfg <> 0x01 then
    fail "expected core0 mem_cfg reset=0x01";
  csr_wr ~c1:true ~addr:Isa.Csr_core.x_l ~data:0x34;
  csr_wr ~c1:true ~addr:Isa.Csr_core.x_h ~data:0x12;
  let c1_x =
    (csr_rd ~c1:true ~addr:Isa.Csr_core.x_h lsl 8) lor csr_rd ~c1:true ~addr:Isa.Csr_core.x_l
  in
  if c1_x <> 0x1234 then fail (Printf.sprintf "expected core1 X=0x1234, got 0x%04x" c1_x);

  (* 3. Write tiny program into SRAM 0 and run Core 0:
        0: SET OE, 1
        1: SET PINS, 1
        2: SET IRQ, 1
        3: HALT
  *)
  let write_imem ~c1 ~addr ~word =
    inputs.imem_pair_in := Bits.of_int ~width:2 1;
    inputs.imem_wr_c1_in := if c1 then Bits.vdd else Bits.gnd;
    inputs.host_addr_in := Bits.of_int ~width:7 addr;
    inputs.host_wdata_in := Bits.of_int ~width:9 (word land 0xFF);
    inputs.imem_lo_wr_en_in := Bits.vdd;
    step ();
    inputs.imem_lo_wr_en_in := Bits.gnd;
    step ();
    inputs.host_wdata_in := Bits.of_int ~width:9 ((word lsr 8) land 0xFF);
    inputs.imem_wr_en_in := Bits.vdd;
    step ();
    inputs.imem_wr_en_in := Bits.gnd;
    step ()
  in
  write_imem ~c1:false ~addr:0 ~word:(enc Isa.Opcode.Set 0 ((3 lsl 5) lor 1));
  write_imem ~c1:false ~addr:1 ~word:(enc Isa.Opcode.Set 0 ((0 lsl 5) lor 1));
  write_imem ~c1:false ~addr:2 ~word:(enc Isa.Opcode.Set 0 ((4 lsl 5) lor 1));
  write_imem ~c1:false ~addr:3 ~word:(enc Isa.Opcode.Phy_sys 0 (Isa.Phy_sub.(to_int Halt) lsl 5));

  inputs.core_run_in := Bits.of_int ~width:8 0x01;
  let seen_irq = ref false in
  let seen_oe = ref false in
  let seen_tx = ref false in
  for _ = 0 to 20 do
    step ();
    if (Bits.to_int !(outputs.core_irq_set_out) land 1) = 1 then seen_irq := true;
    if (Bits.to_int !(outputs.out_oe) land 1) = 1 then seen_oe := true;
    if (Bits.to_int !(outputs.out_tx_d) land 1) = 1 then seen_tx := true
  done;
  if not (!seen_oe && !seen_tx && !seen_irq) then
    fail (Printf.sprintf "core0 run failed (oe=%b tx=%b irq=%b)" !seen_oe !seen_tx !seen_irq);

  printf "PASS: test_core_pair (daisy-chain, CSR R/W, IMEM write+run on behavioral SRAM)\n"
