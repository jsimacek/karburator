open Base
open Hardcaml
open Signal

(** Idiomatic Hardcaml implementation of the 12-pin Karburator output crossbar.
    Maps 8 cores x 3 signals ({tx_d, side0, side1}) onto 10 output-capable pads
    ([uio_out[7:0]], [uo_out_hi[1:0]]) with per-pad [INV] and 4 drive modes. *)

module Drive_mode = struct
  type t =
    | Hi_z
    | Push_pull
    | Open_drain
    | Core_oe
  [@@deriving sexp_of, compare, equal, enumerate]

  let to_int = function
    | Hi_z -> 0
    | Push_pull -> 1
    | Open_drain -> 2
    | Core_oe -> 3
end

module I = struct
  type 'a t =
    { uio_in : 'a [@bits 8]
    ; ui_in_hi : 'a [@bits 2]
    ; core_tx_d : 'a [@bits 8]
    ; core_side0 : 'a [@bits 8]
    ; core_side1 : 'a [@bits 8]
    ; core_oe : 'a [@bits 8]
    ; pad_cfg : 'a [@bits 80]
    }
  [@@deriving hardcaml]
end

module O = struct
  type 'a t =
    { uio_out : 'a [@bits 8]
    ; uio_oe : 'a [@bits 8]
    ; uo_out_hi : 'a [@bits 2]
    }
  [@@deriving hardcaml]
end

let create (i : _ I.t) : _ O.t =
  (* Index 0 = unconnected (0); indices 1..24 = core c * 3 + {tx_d, side0, side1} *)
  let sig_choices =
    gnd
    :: List.concat
         (List.init 8 ~f:(fun c ->
            [ bit i.core_tx_d c; bit i.core_side0 c; bit i.core_side1 c ]))
  in
  let oe_choices =
    gnd
    :: List.concat
         (List.init 8 ~f:(fun c ->
            let oe = bit i.core_oe c in
            [ oe; oe; oe ]))
  in

  let mux_pad p =
    let cfg = select i.pad_cfg ((p * 8) + 7) (p * 8) in
    let inv = bit cfg 7 in
    let drive = select cfg 6 5 in
    let pin_sel = select cfg 4 0 in
    let sel_valid = (pin_sel >=:. 1) &: (pin_sel <=:. 24) in
    let raw_sig = mux pin_sel sig_choices in
    let sig_ = raw_sig ^: inv in
    let c_oe = mux pin_sel oe_choices in
    let out_v =
      mux2
        sel_valid
        (mux drive [ gnd; sig_; gnd; sig_ ])
        gnd
    in
    let oe_v =
      mux2
        sel_valid
        (mux drive [ gnd; vdd; ~: sig_; c_oe ])
        gnd
    in
    (out_v, oe_v)
  in

  let pads = List.init 10 ~f:mux_pad in
  let outs = List.map pads ~f:fst in
  let oes = List.map pads ~f:snd in
  { O.uio_out = concat_lsb (List.take outs 8)
  ; uio_oe = concat_lsb (List.take oes 8)
  ; uo_out_hi = concat_lsb (List.drop outs 8)
  }
