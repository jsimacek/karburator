open Base
open Stdio
open Hardcaml
module Fifo = Karburator_qspi.Cdc_fifo.Make (struct
  let width = 8
  let addr_bits = 2
end)
module Fifo_sim = Cyclesim.With_interface (Fifo.I) (Fifo.O)

let () =
  (* 1. Gray-pointer async FIFO basic fill / full / drain / empty *)
  let sim = Fifo_sim.create Fifo.create in
  let i = Cyclesim.inputs sim and o = Cyclesim.outputs sim in
  i.wr_rst_n := Bits.gnd;
  i.rd_rst_n := Bits.gnd;
  i.wr_en := Bits.gnd;
  i.rd_en := Bits.gnd;
  i.wr_data := Bits.zero 8;
  Cyclesim.cycle sim;
  i.wr_rst_n := Bits.vdd;
  i.rd_rst_n := Bits.vdd;
  Cyclesim.cycle sim;
  assert (Bits.to_int !(o.rd_empty) = 1);
  assert (Bits.to_int !(o.wr_full) = 0);

  (* Push 4 bytes *)
  let vals = [ 0xDE; 0xAD; 0xBE; 0xEF ] in
  List.iter vals ~f:(fun v ->
    i.wr_en := Bits.vdd;
    i.wr_data := Bits.of_int ~width:8 v;
    Cyclesim.cycle sim);
  i.wr_en := Bits.gnd;
  (* Allow 2-FF Gray sync to settle *)
  Cyclesim.cycle sim;
  Cyclesim.cycle sim;
  Cyclesim.cycle sim;
  assert (Bits.to_int !(o.wr_full) = 1);
  assert (Bits.to_int !(o.rd_empty) = 0);

  (* Drain and verify exact FIFO order *)
  let got = ref [] in
  while Bits.to_int !(o.rd_empty) = 0 do
    got := Bits.to_int !(o.rd_data) :: !got;
    i.rd_en := Bits.vdd;
    Cyclesim.cycle sim;
    i.rd_en := Bits.gnd;
    Cyclesim.cycle sim
  done;
  let got = List.rev !got in
  assert (List.equal Int.equal got vals);
  printf "PASS: test_qspi_cdc_fifo (4-entry Gray FIFO order=%d bytes)\n" (List.length got)
