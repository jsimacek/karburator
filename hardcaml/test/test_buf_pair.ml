open Base
open Stdio
open Hardcaml
module Bp = Karburator_buf_pair.Circ_buf_pair
module Sim = Cyclesim.With_interface (Bp.I) (Bp.O)

let () =
  let sim = Sim.create (Bp.create ~use_blackbox:false) in
  let i = Cyclesim.inputs sim and o = Cyclesim.outputs sim in

  (* Reset in split mode (16 TX / 16 RX per core) *)
  i.rst_n := Bits.gnd;
  i.c0_split := Bits.vdd;
  i.c0_dir := Bits.gnd;
  i.c0_borrow := Bits.gnd;
  i.c0_irq_wm := Bits.of_int ~width:8 2;
  i.c1_split := Bits.vdd;
  i.c1_dir := Bits.gnd;
  i.c1_borrow := Bits.gnd;
  i.c1_irq_wm := Bits.zero 8;
  Cyclesim.cycle sim;
  i.rst_n := Bits.vdd;
  Cyclesim.cycle sim;

  assert (Bits.to_int !(o.c0_tx_free) = 16);
  assert (Bits.to_int !(o.c0_rx_empty) = 1);

  (* Push 2 payload bytes + EOF into Core 0 RX and verify frame_len/eof/irq *)
  let frame = [ 0xDE; 0xAD; 0x180 ] in
  List.iter frame ~f:(fun w ->
    i.c0_rx_push := Bits.vdd;
    i.c0_rx_data := Bits.of_int ~width:9 w;
    Cyclesim.cycle sim);
  i.c0_rx_push := Bits.gnd;
  Cyclesim.cycle sim;
  assert (Bits.to_int !(o.c0_rx_used) = 3);
  assert (Bits.to_int !(o.qspi_c0_frame_len) = 2);
  assert (Bits.to_int !(o.qspi_c0_frame_eof) = 1);
  assert (Bits.to_int !(o.c0_buf_irq) = 1);

  (* Drain frame and verify exact order *)
  let got = ref [] in
  for _ = 1 to 3 do
    got := Bits.to_int !(o.qspi_c0_rx_data) :: !got;
    i.qspi_c0_rx_pop := Bits.vdd;
    Cyclesim.cycle sim
  done;
  i.qspi_c0_rx_pop := Bits.gnd;
  Cyclesim.cycle sim;
  assert (List.equal Int.equal (List.rev !got) frame);
  assert (Bits.to_int !(o.c0_rx_empty) = 1);

  printf "PASS: test_buf_pair (split 16/16, frame_len=2, eof=1, irq=1, exact drain)\n"
