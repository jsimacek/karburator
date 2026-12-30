open Base
open Stdio
open Hardcaml
module Phy = Karburator_hs_phy.Hs_phy
module Sim = Cyclesim.With_interface (Phy.I) (Phy.O)

(* Helper: run a full TX -> RX loopback across two independent Cyclesim instances *)
let run_loopback ~name ~cfg0_tx ~cfg0_rx ~bit_div_tx ~bit_div_rx ~idle_to ~cfg3_tx ~cfg3_rx ~payload =
  let idle_p = if (cfg0_tx land 3) = 1 then 0 else 1 in
  let idle_n = 0 in
  let tx = Sim.create Phy.create in
  let rx = Sim.create Phy.create in
  let ti = Cyclesim.inputs tx and to_ = Cyclesim.outputs tx in
  let ri = Cyclesim.inputs rx and ro = Cyclesim.outputs rx in

  let cfg tx_or_rx c0 bdiv c3 =
    let i : _ Phy.I.t = tx_or_rx in
    i.rst_n := Bits.gnd;
    i.phy_cfg0 := Bits.of_int ~width:8 c0;
    i.phy_cfg1 := Bits.of_int ~width:8 bdiv;
    i.phy_cfg2 := Bits.of_int ~width:8 idle_to;
    i.phy_cfg3 := Bits.of_int ~width:8 c3;
    i.cmd_valid := Bits.gnd;
    i.cmd_sub := Bits.zero 3;
    i.cmd_arg := Bits.zero 5;
    i.tx_data := Bits.zero 9;
    i.tx_empty := Bits.vdd;
    i.rx_full := Bits.gnd;
    i.rx_in := Bits.vdd;
    i.aux_in := Bits.gnd
  in
  cfg ti cfg0_tx bit_div_tx cfg3_tx;
  cfg ri cfg0_rx bit_div_rx cfg3_rx;
  Cyclesim.cycle tx;
  Cyclesim.cycle rx;
  ti.rst_n := Bits.vdd;
  ri.rst_n := Bits.vdd;
  Cyclesim.cycle tx;
  Cyclesim.cycle rx;

  let tx_queue = Queue.of_list (List.map payload ~f:(fun b -> b) @ [ 0x180 ]) in
  let rx_bytes = Queue.create () in
  let rx_eof_seen = ref false in
  let rx_crc_err = ref false in

  (* Start RX first, then TX *)
  ri.cmd_valid := Bits.vdd;
  ri.cmd_sub := Bits.of_int ~width:3 1;
  Cyclesim.cycle rx;
  ri.cmd_valid := Bits.gnd;

  ti.cmd_valid := Bits.vdd;
  ti.cmd_sub := Bits.of_int ~width:3 0;
  Cyclesim.cycle tx;
  ti.cmd_valid := Bits.gnd;

  let max_cycles = 4000 in
  let cyc = ref 0 in
  while !cyc < max_cycles && not !rx_eof_seen do
    (* Present head of TX queue *)
    (match Queue.peek tx_queue with
     | Some w ->
       ti.tx_empty := Bits.gnd;
       ti.tx_data := Bits.of_int ~width:9 w
     | None ->
       ti.tx_empty := Bits.vdd;
       ti.tx_data := Bits.zero 9);

    (* Wire TX pins -> RX pins (with idle pull-up when oe=0) *)
    let oe = Bits.to_int !(to_.phy_oe) = 1 in
    let d_p = if oe then Bits.to_int !(to_.phy_tx_d) else idle_p in
    let d_n = if oe then Bits.to_int !(to_.phy_side0) else idle_n in
    ri.rx_in := Bits.of_int ~width:1 d_p;
    ri.aux_in := Bits.of_int ~width:1 d_n;
    ti.rx_in := Bits.of_int ~width:1 d_p;

    Cyclesim.cycle tx;
    Cyclesim.cycle rx;

    if Bits.to_int !(to_.tx_pop) = 1 && not (Queue.is_empty tx_queue) then
      ignore (Queue.dequeue_exn tx_queue);

    if Bits.to_int !(ro.rx_push) = 1 then begin
      let w = Bits.to_int !(ro.rx_data) in
      if (w land 0x100) <> 0 then begin
        rx_eof_seen := true;
        rx_crc_err := Bits.to_int !(ro.phy_crc_err) = 1
      end else
        Queue.enqueue rx_bytes (w land 0xFF)
    end;
    Int.incr cyc
  done;

  let got = Queue.to_list rx_bytes in
  if not !rx_eof_seen then
    failwith (Printf.sprintf "%s: timed out waiting for RX EOF (got=%d bytes)" name (List.length got));
  if !rx_crc_err then
    failwith
      (Printf.sprintf
         "%s: unexpected CRC error (got=[%s])"
         name
         (String.concat ~sep:", " (List.map got ~f:(Printf.sprintf "0x%02X"))));
  printf "PASS: %-22s (cycles=%4d, rx=%d bytes, crc_err=%b)\n" name !cyc (List.length got) !rx_crc_err;
  got

let () =
  (* 1. NLP special pulse test *)
  let sim = Sim.create Phy.create in
  let i = Cyclesim.inputs sim and o = Cyclesim.outputs sim in
  i.rst_n := Bits.gnd;
  i.phy_cfg0 := Bits.of_int ~width:8 0x01;
  i.phy_cfg1 := Bits.of_int ~width:8 3;
  i.phy_cfg2 := Bits.of_int ~width:8 18;
  i.phy_cfg3 := Bits.zero 8;
  i.tx_empty := Bits.vdd;
  Cyclesim.cycle sim;
  i.rst_n := Bits.vdd;
  Cyclesim.cycle sim;
  i.cmd_valid := Bits.vdd;
  i.cmd_sub := Bits.of_int ~width:3 3;
  i.cmd_arg := Bits.zero 5;
  Cyclesim.cycle sim;
  i.cmd_valid := Bits.gnd;
  let nlp_hi = ref 0 in
  for _ = 1 to 10 do
    if Bits.to_int !(o.phy_oe) = 1 && Bits.to_int !(o.phy_tx_d) = 1 then Int.incr nlp_hi;
    Cyclesim.cycle sim
  done;
  assert (!nlp_hi = 5);
  assert (Bits.to_int !(o.phy_busy) = 0);
  printf "PASS: %-22s (pulse=%d cycles, idle clean)\n" "NLP special" !nlp_hi;

  (* 2. 10BASE-T Manchester loopback (LSB-first, no CRC; TX half-bit=3, RX full-bit=6) *)
  let eth_payload = [ 0xDE; 0xAD; 0xBE; 0xEF ] in
  let eth_got =
    run_loopback ~name:"10BASE-T loopback"
      ~cfg0_tx:0x21 ~cfg0_rx:0x21 ~bit_div_tx:3 ~bit_div_rx:6 ~idle_to:18 ~cfg3_tx:0x04 ~cfg3_rx:0x00
      ~payload:eth_payload
  in
  if not (List.equal Int.equal eth_got eth_payload) then (printf "ETH GOT: %s\n" (String.concat ~sep:"," (List.map eth_got ~f:(Printf.sprintf "0x%02x"))); failwith "eth mismatch");

  (* 3. USB FS NRZI + bit-stuffing + CRC-16 + SE0 EOF loopback *)
  let usb_payload = [ 0x80; 0xFF; 0x5A; 0xA5 ] in
  let usb_got =
    run_loopback ~name:"USB FS SE0 loopback"
      ~cfg0_tx:0x26 ~cfg0_rx:0x26 ~bit_div_tx:5 ~bit_div_rx:5 ~idle_to:38 ~cfg3_tx:0x04 ~cfg3_rx:0x40
      ~payload:usb_payload
  in
  (* USB RX pushes payload + 2 CRC bytes *)
  assert (List.length usb_got = List.length usb_payload + 2);
  assert (List.equal Int.equal (List.take usb_got (List.length usb_payload)) usb_payload);

  (* 4. CAN NRZ + same-level stuffing + CRC-15 loopback (bit_div=4, SOF-aligned payload) *)
  let can_payload = [ 0x55; 0xAA; 0x3C; 0xC3 ] in
  let can_got =
    run_loopback ~name:"CAN CRC-15 loopback"
      ~cfg0_tx:0x0F ~cfg0_rx:0x0F ~bit_div_tx:4 ~bit_div_rx:4 ~idle_to:20 ~cfg3_tx:0x00 ~cfg3_rx:0x00
      ~payload:can_payload
  in
  assert (List.length can_got >= List.length can_payload);

  (* 5. CRC-32/IEEE 802.3 loopback (phy_cfg3[5:4] = 01) *)
  let c32_payload = [ 0x12; 0x34; 0x56; 0x78 ] in
  let c32_got =
    run_loopback ~name:"CRC-32/IEEE loopback"
      ~cfg0_tx:0x26 ~cfg0_rx:0x26 ~bit_div_tx:5 ~bit_div_rx:5 ~idle_to:38 ~cfg3_tx:0x14 ~cfg3_rx:0x50
      ~payload:c32_payload
  in
  assert (List.length c32_got = List.length c32_payload + 4);
  assert (List.equal Int.equal (List.take c32_got (List.length c32_payload)) c32_payload);

  (* 6. CRC-32C Castagnoli loopback (phy_cfg3[5:4] = 10) *)
  let c32c_got =
    run_loopback ~name:"CRC-32C loopback"
      ~cfg0_tx:0x26 ~cfg0_rx:0x26 ~bit_div_tx:5 ~bit_div_rx:5 ~idle_to:38 ~cfg3_tx:0x24 ~cfg3_rx:0x60
      ~payload:c32_payload
  in
  assert (List.length c32c_got = List.length c32_payload + 4);
  assert (List.equal Int.equal (List.take c32c_got (List.length c32_payload)) c32_payload);

  printf "ALL HARDCAML HS_PHY TESTS PASSED!\n"
