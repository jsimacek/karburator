open Base
open Hardcaml
open Signal

(** Idiomatic Hardcaml implementation of [circ_buf_pair].

    Eliminates duplicate Verilog state via two reusable helpers:
      - [Ring]:          configurable-depth circular buffer pointers & count
      - [Frame_tracker]: incremental [frame_len] / [frame_eof] + EOF rescan

    Set [~use_blackbox:true] (default) when emitting Verilog for LibreLane to
    instantiate the hardened [dual_latch_bank_16x9] macros via
    [Instantiation.create]. Set [~use_blackbox:false] for pure [Cyclesim]
    verification. *)

module I = struct
  type 'a t =
    { clk : 'a
    ; rst_n : 'a
    ; c0_split : 'a
    ; c0_dir : 'a
    ; c0_borrow : 'a
    ; c0_irq_wm : 'a [@bits 8]
    ; c1_split : 'a
    ; c1_dir : 'a
    ; c1_borrow : 'a
    ; c1_irq_wm : 'a [@bits 8]
    ; c0_flush : 'a
    ; c1_flush : 'a
    ; c0_tx_pop : 'a
    ; c0_rx_push : 'a
    ; c0_rx_data : 'a [@bits 9]
    ; c1_tx_pop : 'a
    ; c1_rx_push : 'a
    ; c1_rx_data : 'a [@bits 9]
    ; qspi_c0_tx_push : 'a
    ; qspi_c0_tx_data : 'a [@bits 9]
    ; qspi_c0_rx_pop : 'a
    ; qspi_c0_max_len : 'a [@bits 7]
    ; qspi_c1_tx_push : 'a
    ; qspi_c1_tx_data : 'a [@bits 9]
    ; qspi_c1_rx_pop : 'a
    ; qspi_c1_max_len : 'a [@bits 7]
    }
  [@@deriving hardcaml]
end

module O = struct
  type 'a t =
    { c0_tx_data : 'a [@bits 9]
    ; c0_tx_empty : 'a
    ; c0_tx_full : 'a
    ; c0_tx_free : 'a [@bits 7]
    ; c0_rx_empty : 'a
    ; c0_rx_full : 'a
    ; c0_rx_used : 'a [@bits 7]
    ; c1_tx_data : 'a [@bits 9]
    ; c1_tx_empty : 'a
    ; c1_tx_full : 'a
    ; c1_tx_free : 'a [@bits 7]
    ; c1_rx_empty : 'a
    ; c1_rx_full : 'a
    ; c1_rx_used : 'a [@bits 7]
    ; qspi_c0_rx_data : 'a [@bits 9]
    ; qspi_c0_frame_len : 'a [@bits 7]
    ; qspi_c0_frame_eof : 'a
    ; qspi_c1_rx_data : 'a [@bits 9]
    ; qspi_c1_frame_len : 'a [@bits 7]
    ; qspi_c1_frame_eof : 'a
    ; c0_buf_irq : 'a
    ; c1_buf_irq : 'a
    }
  [@@deriving hardcaml]
end

let dual_bank ~use_blackbox ~name ~clk ~rst_n ~a_wen ~a_waddr ~a_wdata ~a_raddr
    ~b_wen ~b_waddr ~b_wdata ~b_raddr =
  if use_blackbox then
    let inst =
      Instantiation.create
        ~name:"dual_latch_bank_16x9"
        ~instance:name
        ~inputs:
          [ ("clk", clk)
          ; ("a_wen", a_wen)
          ; ("a_waddr", a_waddr)
          ; ("a_wdata", a_wdata)
          ; ("a_raddr", a_raddr)
          ; ("b_wen", b_wen)
          ; ("b_waddr", b_waddr)
          ; ("b_wdata", b_wdata)
          ; ("b_raddr", b_raddr)
          ]
        ~outputs:[ ("a_rdata", 9); ("b_rdata", 9) ]
        ()
    in
    (Map.find_exn inst "a_rdata", Map.find_exn inst "b_rdata")
  else
    let spec = Reg_spec.create ~clock:clk ~reset:rst_n () |> Reg_spec.override ~reset_edge:Falling in
    let mk_bank wen waddr wdata raddr =
      let mem =
        Array.init 16 ~f:(fun idx -> reg spec ~enable:(wen &: (waddr ==:. idx)) wdata)
      in
      mux raddr (Array.to_list mem)
    in
    (mk_bank a_wen a_waddr a_wdata a_raddr, mk_bank b_wen b_waddr b_wdata b_raddr)

let make_ring ~spec ~ptr_bits ~depth ~en ~flush ~push_req ~pop_req =
  let open Always in
  let cnt_bits = ptr_bits + 1 in
  let wr = Variable.reg spec ~width:ptr_bits in
  let rd = Variable.reg spec ~width:ptr_bits in
  let cnt = Variable.reg spec ~width:cnt_bits in
  let mask = sel_bottom (depth -:. 1) ptr_bits in
  let do_push = en &: push_req &: (cnt.value <: depth) in
  let do_pop = en &: pop_req &: (cnt.value <>:. 0) in
  let update =
    if_
      flush
      [ wr <-- zero ptr_bits; rd <-- zero ptr_bits; cnt <-- zero cnt_bits ]
      [ when_ do_push [ wr <-- ((wr.value +:. 1) &: mask) ]
      ; when_ do_pop [ rd <-- ((rd.value +:. 1) &: mask) ]
      ; cnt <-- cnt.value +: uresize do_push cnt_bits -: uresize do_pop cnt_bits
      ]
  in
  (wr.value, rd.value, cnt.value, mask, do_push, do_pop, update)

let make_frame_tracker ~spec ~cnt_bits ~flush ~do_push ~do_pop ~push_eof ~cnt
    ~rd_eof =
  let open Always in
  let flen = Variable.reg spec ~width:cnt_bits in
  let feof = Variable.reg spec ~width:1 in
  let rescan = Variable.reg spec ~width:1 in
  let scan_idx = Variable.reg spec ~width:cnt_bits in
  let update =
    if_
      flush
      [ flen <-- zero cnt_bits
      ; feof <-- gnd
      ; rescan <-- gnd
      ; scan_idx <-- zero cnt_bits
      ]
      [ if_
          (do_pop &: rd_eof)
          [ flen <-- zero cnt_bits
          ; feof <-- gnd
          ; if_
              ((cnt >:. 1) |: do_push)
              [ rescan <-- vdd; scan_idx <-- zero cnt_bits ]
              [ rescan <-- gnd ]
          ]
          [ if_
              rescan.value
              [ if_
                  (scan_idx.value >=: cnt)
                  [ rescan <-- gnd ]
                  [ if_
                      rd_eof
                      [ feof <-- vdd; rescan <-- gnd ]
                      [ flen <-- flen.value +:. 1
                      ; scan_idx <-- scan_idx.value +:. 1
                      ]
                  ]
              ]
              [ flen
                <-- flen.value
                    +: uresize (do_push &: (~: (feof.value)) &: (~: push_eof)) cnt_bits
                    -: uresize (do_pop &: (flen.value <>:. 0)) cnt_bits
              ; when_ (do_push &: (~: (feof.value)) &: push_eof) [ feof <-- vdd ]
              ]
          ]
      ]
  in
  (flen.value, feof.value, rescan.value, scan_idx.value, update)

let create ?(use_blackbox = true) (i : _ I.t) : _ O.t =
  let open Always in
  let spec =
    Reg_spec.create ~clock:i.clk ~reset:i.rst_n ()
    |> Reg_spec.override ~reset_edge:Falling
  in

  let tx0_depth =
    mux2
      (~: (i.c0_split))
      (mux2 i.c0_borrow (of_int ~width:7 64) (of_int ~width:7 32))
      (mux2 i.c0_borrow (of_int ~width:7 32) (of_int ~width:7 16))
  in
  let rx0_depth = tx0_depth in
  let tx1_depth = mux2 (~: (i.c1_split)) (of_int ~width:6 32) (of_int ~width:6 16) in
  let rx1_depth = tx1_depth in

  let tx0_en = i.c0_split |: (~: (i.c0_dir)) in
  let rx0_en = i.c0_split |: i.c0_dir in
  let tx1_en = (~: (i.c0_borrow)) &: (i.c1_split |: (~: (i.c1_dir))) in
  let rx1_en = (~: (i.c0_borrow)) &: (i.c1_split |: i.c1_dir) in

  let tx0_wr, tx0_rd, tx0_cnt, _, tx0_do_push, _, tx0_upd =
    make_ring ~spec ~ptr_bits:6 ~depth:tx0_depth ~en:tx0_en ~flush:i.c0_flush
      ~push_req:i.qspi_c0_tx_push ~pop_req:i.c0_tx_pop
  in
  let rx0_wr, rx0_rd, rx0_cnt, rx0_mask, rx0_do_push, rx0_do_pop, rx0_upd =
    make_ring ~spec ~ptr_bits:6 ~depth:rx0_depth ~en:rx0_en ~flush:i.c0_flush
      ~push_req:i.c0_rx_push ~pop_req:i.qspi_c0_rx_pop
  in
  let tx1_wr, tx1_rd, tx1_cnt, _, tx1_do_push, _, tx1_upd =
    make_ring ~spec ~ptr_bits:5 ~depth:tx1_depth ~en:tx1_en ~flush:i.c1_flush
      ~push_req:i.qspi_c1_tx_push ~pop_req:i.c1_tx_pop
  in
  let rx1_wr, rx1_rd, rx1_cnt, rx1_mask, rx1_do_push, rx1_do_pop, rx1_upd =
    make_ring ~spec ~ptr_bits:5 ~depth:rx1_depth ~en:rx1_en ~flush:i.c1_flush
      ~push_req:i.c1_rx_push ~pop_req:i.qspi_c1_rx_pop
  in

  let qspi_c0_rx_data = wire 9 in
  let qspi_c1_rx_data = wire 9 in

  let rx0_flen, rx0_feof, rx0_rescan, rx0_scan_idx, rx0_ft_upd =
    make_frame_tracker ~spec ~cnt_bits:7 ~flush:i.c0_flush ~do_push:rx0_do_push
      ~do_pop:rx0_do_pop ~push_eof:(msb i.c0_rx_data) ~cnt:rx0_cnt
      ~rd_eof:(msb qspi_c0_rx_data)
  in
  let rx1_flen, rx1_feof, rx1_rescan, rx1_scan_idx, rx1_ft_upd =
    make_frame_tracker ~spec ~cnt_bits:6 ~flush:i.c1_flush ~do_push:rx1_do_push
      ~do_pop:rx1_do_pop ~push_eof:(msb i.c1_rx_data) ~cnt:rx1_cnt
      ~rd_eof:(msb qspi_c1_rx_data)
  in

  compile [ tx0_upd; rx0_upd; rx0_ft_upd; tx1_upd; rx1_upd; rx1_ft_upd ];

  (* Bank address mapping *)
  let map_rx0 ptr =
    mux2
      (~: (i.c0_split))
      ptr
      (mux2
         i.c0_borrow
         ((of_int ~width:2 2 +: (gnd @: bit ptr 4)) @: sel_bottom ptr 4)
         (of_int ~width:2 1 @: sel_bottom ptr 4))
  in
  let tx0_wr_ba = tx0_wr in
  let rx0_wr_ba = map_rx0 rx0_wr in
  let tx0_rd_ba = tx0_rd in
  let rx0_rd_eff =
    mux2 rx0_rescan ((rx0_rd +: sel_bottom rx0_scan_idx 6) &: rx0_mask) rx0_rd
  in
  let rx0_rd_ba = map_rx0 rx0_rd_eff in
  let rx1_rd_eff =
    mux2 rx1_rescan ((rx1_rd +: sel_bottom rx1_scan_idx 5) &: rx1_mask) rx1_rd
  in
  let rx1_rd_b3 = i.c1_split |: msb rx1_rd_eff in

  (* Read address muxes per bank *)
  let b0_raddr =
    mux2 (rx0_en &: (select rx0_rd_ba 5 4 ==:. 0)) (sel_bottom rx0_rd_ba 4) (sel_bottom tx0_rd_ba 4)
  in
  let b1_raddr =
    mux2 (tx0_en &: (select tx0_rd_ba 5 4 ==:. 1)) (sel_bottom tx0_rd_ba 4) (sel_bottom rx0_rd_ba 4)
  in
  let b2_raddr =
    mux2
      i.c0_borrow
      (mux2 (rx0_en &: (select rx0_rd_ba 5 4 ==:. 2)) (sel_bottom rx0_rd_ba 4) (sel_bottom tx0_rd_ba 4))
      (mux2 (rx1_en &: (~: rx1_rd_b3)) (sel_bottom rx1_rd_eff 4) (sel_bottom tx1_rd 4))
  in
  let b3_raddr =
    mux2
      i.c0_borrow
      (mux2 (tx0_en &: (select tx0_rd_ba 5 4 ==:. 3)) (sel_bottom tx0_rd_ba 4) (sel_bottom rx0_rd_ba 4))
      (mux2 (tx1_en &: msb tx1_rd) (sel_bottom tx1_rd 4) (sel_bottom rx1_rd_eff 4))
  in

  (* Single write port mux per bank *)
  let b_wen b =
    (tx0_do_push &: (select tx0_wr_ba 5 4 ==:. b))
    |: (rx0_do_push &: (select rx0_wr_ba 5 4 ==:. b))
    |: (if b = 2 then
          (tx1_do_push &: (~: (msb tx1_wr)))
          |: (rx1_do_push &: (~: (i.c1_split |: msb rx1_wr)))
        else if b = 3 then
          (tx1_do_push &: msb tx1_wr) |: (rx1_do_push &: (i.c1_split |: msb rx1_wr))
        else gnd)
  in
  let b_waddr b =
    let a =
      mux2
        (rx0_do_push &: (select rx0_wr_ba 5 4 ==:. b))
        (sel_bottom rx0_wr_ba 4)
        (sel_bottom tx0_wr_ba 4)
    in
    if b = 2 then
      mux2
        (rx1_do_push &: (~: (i.c1_split |: msb rx1_wr)))
        (sel_bottom rx1_wr 4)
        (mux2 (tx1_do_push &: (~: (msb tx1_wr))) (sel_bottom tx1_wr 4) a)
    else if b = 3 then
      mux2
        (rx1_do_push &: (i.c1_split |: msb rx1_wr))
        (sel_bottom rx1_wr 4)
        (mux2 (tx1_do_push &: msb tx1_wr) (sel_bottom tx1_wr 4) a)
    else a
  in
  let b_wdata b =
    let d =
      mux2
        (rx0_do_push &: (select rx0_wr_ba 5 4 ==:. b))
        i.c0_rx_data
        i.qspi_c0_tx_data
    in
    if b = 2 then
      mux2
        (rx1_do_push &: (~: (i.c1_split |: msb rx1_wr)))
        i.c1_rx_data
        (mux2 (tx1_do_push &: (~: (msb tx1_wr))) i.qspi_c1_tx_data d)
    else if b = 3 then
      mux2
        (rx1_do_push &: (i.c1_split |: msb rx1_wr))
        i.c1_rx_data
        (mux2 (tx1_do_push &: msb tx1_wr) i.qspi_c1_tx_data d)
    else d
  in

  let b0_rdata, b1_rdata =
    dual_bank ~use_blackbox ~name:"u_bank01" ~clk:i.clk ~rst_n:i.rst_n
      ~a_wen:(b_wen 0) ~a_waddr:(b_waddr 0) ~a_wdata:(b_wdata 0) ~a_raddr:b0_raddr
      ~b_wen:(b_wen 1) ~b_waddr:(b_waddr 1) ~b_wdata:(b_wdata 1) ~b_raddr:b1_raddr
  in
  let b2_rdata, b3_rdata =
    dual_bank ~use_blackbox ~name:"u_bank23" ~clk:i.clk ~rst_n:i.rst_n
      ~a_wen:(b_wen 2) ~a_waddr:(b_waddr 2) ~a_wdata:(b_wdata 2) ~a_raddr:b2_raddr
      ~b_wen:(b_wen 3) ~b_waddr:(b_waddr 3) ~b_wdata:(b_wdata 3) ~b_raddr:b3_raddr
  in

  let bank_list = [ b0_rdata; b1_rdata; b2_rdata; b3_rdata ] in
  let c0_tx_data = mux (select tx0_rd_ba 5 4) bank_list in
  qspi_c0_rx_data <== mux (select rx0_rd_ba 5 4) bank_list;
  let c1_tx_data = mux2 (msb tx1_rd) b3_rdata b2_rdata in
  qspi_c1_rx_data <== mux2 rx1_rd_b3 b3_rdata b2_rdata;

  let c0_tx_free = mux2 tx0_en (tx0_depth -: tx0_cnt) (zero 7) in
  let c0_rx_used = mux2 rx0_en rx0_cnt (zero 7) in
  let c1_tx_free = mux2 tx1_en (gnd @: (tx1_depth -: tx1_cnt)) (zero 7) in
  let c1_rx_used = mux2 rx1_en (gnd @: rx1_cnt) (zero 7) in

  let c0_capped = (i.qspi_c0_max_len <>:. 0) &: (rx0_flen >: i.qspi_c0_max_len) in
  let c1_capped = (i.qspi_c1_max_len <>:. 0) &: ((gnd @: rx1_flen) >: i.qspi_c1_max_len) in

  let wm_irq wm rx_e tx_e rx_u tx_f =
    (wm <>:. 0)
    &: ((rx_e &: (uresize rx_u 8 >=: wm))
        |: ((~: rx_e) &: tx_e &: (uresize tx_f 8 >=: wm)))
  in

  { O.c0_tx_data
  ; c0_tx_empty = (~: tx0_en) |: (tx0_cnt ==:. 0)
  ; c0_tx_full = (~: tx0_en) |: (tx0_cnt >=: tx0_depth)
  ; c0_tx_free
  ; c0_rx_empty = (~: rx0_en) |: (rx0_cnt ==:. 0)
  ; c0_rx_full = (~: rx0_en) |: (rx0_cnt >=: rx0_depth)
  ; c0_rx_used
  ; c1_tx_data
  ; c1_tx_empty = (~: tx1_en) |: (tx1_cnt ==:. 0)
  ; c1_tx_full = (~: tx1_en) |: (tx1_cnt >=: tx1_depth)
  ; c1_tx_free
  ; c1_rx_empty = (~: rx1_en) |: (rx1_cnt ==:. 0)
  ; c1_rx_full = (~: rx1_en) |: (rx1_cnt >=: rx1_depth)
  ; c1_rx_used
  ; qspi_c0_rx_data
  ; qspi_c0_frame_len = mux2 (~: rx0_en) (zero 7) (mux2 c0_capped i.qspi_c0_max_len rx0_flen)
  ; qspi_c0_frame_eof = rx0_en &: rx0_feof &: (~: c0_capped)
  ; qspi_c1_rx_data
  ; qspi_c1_frame_len =
      mux2 (~: rx1_en) (zero 7) (mux2 c1_capped i.qspi_c1_max_len (gnd @: rx1_flen))
  ; qspi_c1_frame_eof = rx1_en &: rx1_feof &: (~: c1_capped)
  ; c0_buf_irq = wm_irq i.c0_irq_wm rx0_en tx0_en c0_rx_used c0_tx_free
  ; c1_buf_irq = wm_irq i.c1_irq_wm rx1_en tx1_en c1_rx_used c1_tx_free
  }
