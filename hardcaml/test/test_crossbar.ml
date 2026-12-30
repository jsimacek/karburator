open Base
open Stdio
open Hardcaml
module Xb = Karburator_crossbar.Pin_crossbar
module Sim = Cyclesim.With_interface (Xb.I) (Xb.O)

let pack_cfg ~inv ~drive ~sel =
  ((if inv then 1 else 0) lsl 7)
  lor ((Xb.Drive_mode.to_int drive) lsl 5)
  lor (sel land 0x1F)

let set_pad_cfg (i : _ Xb.I.t) bytes =
  i.pad_cfg := Bits.concat_lsb (List.map bytes ~f:(Bits.of_int ~width:8))

let () =
  let sim = Sim.create Xb.create in
  let i = Cyclesim.inputs sim and o = Cyclesim.outputs sim in

  (* Core 0: tx_d=1, side0=0, side1=1, oe=1; Core 2: tx_d=1, oe=0 *)
  i.core_tx_d := Bits.of_int ~width:8 0b0000_0101;
  i.core_side0 := Bits.of_int ~width:8 0b0000_0000;
  i.core_side1 := Bits.of_int ~width:8 0b0000_0001;
  i.core_oe := Bits.of_int ~width:8 0b0000_0001;

  let cfgs =
    [ pack_cfg ~inv:false ~drive:Push_pull ~sel:1   (* pad 0: core0.tx_d=1 -> out=1, oe=1 *)
    ; pack_cfg ~inv:true  ~drive:Push_pull ~sel:1   (* pad 1: ~core0.tx_d=0 -> out=0, oe=1 *)
    ; pack_cfg ~inv:false ~drive:Open_drain ~sel:2  (* pad 2: core0.side0=0 -> out=0, oe=1 *)
    ; pack_cfg ~inv:false ~drive:Open_drain ~sel:1  (* pad 3: core0.tx_d=1 -> out=0, oe=0 *)
    ; pack_cfg ~inv:false ~drive:Core_oe ~sel:3     (* pad 4: core0.side1=1, oe=1 -> out=1, oe=1 *)
    ; pack_cfg ~inv:false ~drive:Core_oe ~sel:7     (* pad 5: core2.tx_d=1, oe=0 -> out=1, oe=0 *)
    ; pack_cfg ~inv:false ~drive:Hi_z ~sel:1        (* pad 6: Hi-Z -> out=0, oe=0 *)
    ; pack_cfg ~inv:false ~drive:Push_pull ~sel:25  (* pad 7: invalid sel=25 -> out=0, oe=0 *)
    ; pack_cfg ~inv:false ~drive:Push_pull ~sel:1   (* pad 8 (uo6): core0.tx_d=1 -> out=1 *)
    ; pack_cfg ~inv:false ~drive:Push_pull ~sel:2   (* pad 9 (uo7): core0.side0=0 -> out=0 *)
    ]
  in
  set_pad_cfg i cfgs;
  Cyclesim.cycle sim;

  let uio_out = Bits.to_int !(o.uio_out) in
  let uio_oe = Bits.to_int !(o.uio_oe) in
  let uo_hi = Bits.to_int !(o.uo_out_hi) in

  assert (uio_out = 0b0011_0001);
  assert (uio_oe  = 0b0001_0111);
  assert (uo_hi   = 0b01);
  printf "PASS: test_crossbar (uio_out=0x%02X, uio_oe=0x%02X, uo_hi=%d)\n" uio_out uio_oe uo_hi
