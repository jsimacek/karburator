open Hardcaml
open Signal
module Isa = Karburator_isa.Isa

(** Idiomatic Hardcaml implementation of the Karburator generalized HS_PHY.

    Structured as composable domain helpers:
      - [Config]: typed decode of [phy_cfg0..3] using [Karburator_isa.Isa]
      - [Crc]:    CRC-15/CAN, CRC-16/ARC, CRC-32 IEEE / 32C / MPEG-2
      - [Stuff]:  orthogonal ones-x6 (USB/HDLC) and same-x5 (CAN) bit-stuffing
      - [Line]:   differential Manchester / NRZI / NRZ encoder & decoder + J_POL
    External ports match the Karburator HS_PHY specification so emitted Verilog
    runs directly against [test/hs_phy_tb.v]. *)

module I = struct
  type 'a t =
    { clk : 'a
    ; rst_n : 'a
    ; phy_cfg0 : 'a [@bits 8]
    ; phy_cfg1 : 'a [@bits 8]
    ; phy_cfg2 : 'a [@bits 8]
    ; phy_cfg3 : 'a [@bits 8]
    ; cmd_valid : 'a
    ; cmd_sub : 'a [@bits 3]
    ; cmd_arg : 'a [@bits 5]
    ; tx_data : 'a [@bits 9]
    ; tx_empty : 'a
    ; rx_full : 'a
    ; rx_in : 'a
    ; aux_in : 'a
    }
  [@@deriving hardcaml]
end

module O = struct
  type 'a t =
    { tx_pop : 'a
    ; rx_push : 'a
    ; rx_data : 'a [@bits 9]
    ; phy_tx_d : 'a
    ; phy_side0 : 'a
    ; phy_oe : 'a
    ; phy_busy : 'a
    ; phy_crc_err : 'a
    ; phy_arb_lost : 'a
    ; phy_eof : 'a
    }
  [@@deriving hardcaml]
end

module Config = struct
  type t =
    { is_manch : Signal.t
    ; is_nrzi : Signal.t
    ; stuff_ones : Signal.t
    ; stuff_same : Signal.t
    ; crc_en : Signal.t
    ; crc_type : Signal.t
    ; crc_poly_ext : Signal.t
    ; use_crc32 : Signal.t
    ; crc_is_norm : Signal.t
    ; crc_xorout : Signal.t
    ; arb_loss_en : Signal.t
    ; lsb_first : Signal.t
    ; inv_tx : Signal.t
    ; diff_tx : Signal.t
    ; nrzi_idle : Signal.t
    ; rx_sig : Signal.t
    ; se0_active : Signal.t
    ; bit_div : Signal.t
    ; bit_div_m1 : Signal.t
    ; idle_to : Signal.t
    }

  let decode (i : _ I.t) : t =
    let mode = select i.phy_cfg0 1 0 in
    let is_manch = mode ==:. Isa.Phy_mode.(to_int Manch) in
    let is_nrzi = mode ==:. Isa.Phy_mode.(to_int Nrzi_space) in
    let is_nrz_stuff = mode ==:. Isa.Phy_mode.(to_int Nrz_stuff) in
    let stuff_cfg = select i.phy_cfg0 7 6 in
    let auto = stuff_cfg ==:. Isa.Stuff_cfg.(to_int Auto) in
    let stuff_ones = (stuff_cfg ==:. Isa.Stuff_cfg.(to_int Ones_x6)) |: (auto &: is_nrzi) in
    let stuff_same = (stuff_cfg ==:. Isa.Stuff_cfg.(to_int Same_x5)) |: (auto &: is_nrz_stuff) in
    let crc_poly_ext = select i.phy_cfg3 5 4 in
    let use_crc32 = crc_poly_ext <>:. Isa.Crc_poly_ext.(to_int Legacy_15_16) in
    let crc_type = bit i.phy_cfg0 3 in
    let mpeg2 = crc_poly_ext ==:. Isa.Crc_poly_ext.(to_int Crc32_mpeg2) in
    let inv_tx = bit i.phy_cfg3 0 in
    let inv_rx = bit i.phy_cfg3 1 in
    let rx_sig = i.rx_in ^: inv_rx in
    let aux_sig = i.aux_in ^: inv_rx in
    let bit_div = mux2 (i.phy_cfg1 ==:. 0) (of_int ~width:8 1) i.phy_cfg1 in
    { is_manch
    ; is_nrzi
    ; stuff_ones
    ; stuff_same
    ; crc_en = bit i.phy_cfg0 2
    ; crc_type
    ; crc_poly_ext
    ; use_crc32
    ; crc_is_norm = mux2 use_crc32 mpeg2 crc_type
    ; crc_xorout = mux2 use_crc32 (~: mpeg2) (~: crc_type)
    ; arb_loss_en = bit i.phy_cfg0 4
    ; lsb_first = bit i.phy_cfg0 5
    ; inv_tx
    ; diff_tx = is_manch |: is_nrzi |: bit i.phy_cfg3 2
    ; nrzi_idle = ~: (bit i.phy_cfg3 3)
    ; rx_sig
    ; se0_active = bit i.phy_cfg3 6 &: is_nrzi &: (~: rx_sig) &: (~: aux_sig)
    ; bit_div
    ; bit_div_m1 = bit_div -:. 1
    ; idle_to = mux2 (i.phy_cfg2 ==:. 0) (of_int ~width:8 12) i.phy_cfg2
    }
end

module Crc = struct
  let lfsr_ref ~width ~poly crc b =
    let shifted = srl crc 1 in
    mux2 (b ^: lsb crc) (shifted ^: of_int ~width poly) shifted

  let lfsr_norm ~width ~poly crc b =
    let shifted = sll crc 1 in
    mux2 (b ^: msb crc) (shifted ^: of_int ~width poly) shifted

  let lfsr_ref32 ~poly crc b =
    let shifted = srl crc 1 in
    mux2 (b ^: lsb crc) (shifted ^: of_int32 ~width:32 poly) shifted

  let lfsr_norm32 ~poly crc b =
    let shifted = sll crc 1 in
    mux2 (b ^: msb crc) (shifted ^: of_int32 ~width:32 poly) shifted

  let init (cfg : Config.t) =
    mux2
      cfg.use_crc32
      (of_int32 ~width:32 0xFFFF_FFFFl)
      (mux2 cfg.crc_type (zero 32) (of_int ~width:32 0x0000_FFFF))

  let tx_bits (cfg : Config.t) =
    mux2 cfg.use_crc32 (of_int ~width:6 32) (mux2 cfg.crc_type (of_int ~width:6 15) (of_int ~width:6 16))

  let step (cfg : Config.t) crc b =
    let legacy =
      mux2
        cfg.crc_type
        (uresize (lfsr_norm ~width:15 ~poly:0x4599 (sel_bottom crc 15) b) 32)
        (uresize (lfsr_ref ~width:16 ~poly:0xA001 (sel_bottom crc 16) b) 32)
    in
    mux
      cfg.crc_poly_ext
      [ legacy
      ; lfsr_ref32 ~poly:0xEDB88320l crc b
      ; lfsr_ref32 ~poly:0x82F63B78l crc b
      ; lfsr_norm32 ~poly:0x04C11DB7l crc b
      ]

  let tx_bit (cfg : Config.t) crc =
    let ref_b = lsb crc ^: cfg.crc_xorout in
    mux2
      cfg.use_crc32
      (mux2 cfg.crc_is_norm (msb crc) ref_b)
      (mux2 cfg.crc_is_norm (bit crc 14) ref_b)

  let residue_ok (cfg : Config.t) crc =
    let legacy =
      mux2 cfg.crc_type (sel_bottom crc 15 ==:. 0) (sel_bottom crc 16 ==:. 0xB001)
    in
    mux
      cfg.crc_poly_ext
      [ legacy
      ; crc ==: of_int32 ~width:32 0xDEBB20E3l
      ; crc ==: of_int32 ~width:32 0xB798B438l
      ; crc ==:. 0
      ]
end

module Stuff = struct
  let bit_val (cfg : Config.t) ~last_bit = mux2 cfg.stuff_ones gnd (~: last_bit)

  let will_stuff (cfg : Config.t) ~ones_cnt ~last_bit b =
    (cfg.stuff_ones &: b &: (ones_cnt ==:. 5))
    |: (cfg.stuff_same &: (b ==: last_bit) &: (ones_cnt ==:. 4))

  let update (cfg : Config.t) ~(stuff_bit : Always.Variable.t) ~(ones_cnt : Always.Variable.t)
      ~(last_bit : Always.Variable.t) b =
    let open Always in
    proc
      [ if_
          cfg.stuff_ones
          [ if_
              b
              [ when_ (ones_cnt.value ==:. 5) [ stuff_bit <-- vdd ]
              ; ones_cnt <-- ones_cnt.value +:. 1
              ]
              [ ones_cnt <-- zero 3 ]
          ]
          [ when_
              cfg.stuff_same
              [ if_
                  (b ==: last_bit.value)
                  [ when_ (ones_cnt.value ==:. 4) [ stuff_bit <-- vdd ]
                  ; ones_cnt <-- ones_cnt.value +:. 1
                  ]
                  [ ones_cnt <-- of_int ~width:3 1 ]
              ]
          ]
      ; last_bit <-- b
      ]
end

module Line = struct
  let encode (cfg : Config.t) ~nrzi_state ~half_phase b =
    let next_nrzi = mux2 b nrzi_state (~: nrzi_state) in
    let manch_p = mux2 half_phase b (~: b) in
    let tx_p =
      mux2
        cfg.is_manch
        (manch_p ^: cfg.inv_tx)
        (mux2 cfg.is_nrzi (next_nrzi ^: cfg.inv_tx) (b ^: cfg.inv_tx))
    in
    let tx_n =
      mux2
        cfg.is_manch
        ((~: manch_p) ^: cfg.inv_tx)
        (mux2
           cfg.is_nrzi
           ((~: next_nrzi) ^: cfg.inv_tx)
           (mux2 cfg.diff_tx ((~: b) ^: cfg.inv_tx) gnd))
    in
    (tx_p, tx_n, next_nrzi)

  let decode (cfg : Config.t) ~nrzi_state rx_sig =
    mux2 cfg.is_nrzi (rx_sig ==: nrzi_state) (mux2 cfg.is_manch (~: rx_sig) rx_sig)
end

module State = struct
  type t =
    | Idle
    | Tx_fetch
    | Tx_bit
    | Tx_crc
    | Tx_eop
    | Rx_wait
    | Rx_bit
    | Rx_eof
    | Special
  [@@deriving sexp_of, compare, enumerate]
end

let create (i : _ I.t) : _ O.t =
  let open Always in
  let cfg = Config.decode i in
  let spec = Reg_spec.create ~clock:i.clk ~reset:(~: (i.rst_n)) () in
  let spec_hi = Reg_spec.override spec ~reset_to:vdd in
  let spec_crc = Reg_spec.override spec ~reset_to:(of_int ~width:32 0x0000_FFFF) in

  let sm = State_machine.create (module State) spec in
  let div_cnt = Variable.reg spec ~width:8 in
  let to_cnt = Variable.reg spec ~width:8 in
  let shift_reg = Variable.reg spec ~width:8 in
  let bit_cnt = Variable.reg spec ~width:6 in
  let half_phase = Variable.reg spec ~width:1 in
  let nrzi_state = Variable.reg spec_hi ~width:1 in
  let ones_cnt = Variable.reg spec ~width:3 in
  let last_bit = Variable.reg spec_hi ~width:1 in
  let stuff_bit = Variable.reg spec ~width:1 in
  let crc_reg = Variable.reg spec_crc ~width:32 in
  let rx_prev = Variable.reg spec ~width:1 in
  let rx_is_eof = Variable.reg spec ~width:1 in
  let rx_crc_ok = Variable.reg spec ~width:1 in
  let tx_pop_r = Variable.reg spec ~width:1 in
  let rx_push_r = Variable.reg spec ~width:1 in
  let phy_tx_d_r = Variable.reg spec ~width:1 in
  let phy_side0_r = Variable.reg spec ~width:1 in
  let phy_oe_r = Variable.reg spec ~width:1 in
  let phy_busy_r = Variable.reg spec ~width:1 in
  let phy_crc_err_r = Variable.reg spec ~width:1 in
  let phy_arb_lost_r = Variable.reg spec ~width:1 in
  let phy_eof_r = Variable.reg spec ~width:1 in

  let tx_is_eof = bit i.tx_data 8 in
  let tx_byte = sel_bottom i.tx_data 8 in

  (* Shared bit-advance helper used by both Tx_bit and Tx_crc *)
  let tx_step ~is_crc ~bit_val ~on_bit ~on_done =
    let tx_p, tx_n, next_nrzi =
      Line.encode cfg ~nrzi_state:nrzi_state.value ~half_phase:half_phase.value bit_val
    in
    let arb_hit =
      (not is_crc |> Signal.of_bool)
      &: cfg.arb_loss_en
      &: (~: (cfg.is_manch))
      &: (div_cnt.value ==:. 0)
      &: bit_val
      &: (~: (cfg.rx_sig))
    in
    proc
      [ phy_tx_d_r <-- tx_p
      ; phy_side0_r <-- tx_n
      ; if_
          arb_hit
          [ phy_arb_lost_r <-- vdd
          ; phy_oe_r <-- gnd
          ; phy_busy_r <-- gnd
          ; sm.set_next Idle
          ]
          [ if_
              (div_cnt.value <>:. 0)
              [ div_cnt <-- div_cnt.value -:. 1 ]
              [ div_cnt <-- cfg.bit_div_m1
              ; if_
                  (cfg.is_manch &: (~: (half_phase.value)))
                  [ half_phase <-- vdd ]
                  [ half_phase <-- gnd
                  ; when_ cfg.is_nrzi [ nrzi_state <-- next_nrzi ]
                  ; if_
                      stuff_bit.value
                      [ stuff_bit <-- gnd
                      ; ones_cnt <-- zero 3
                      ; last_bit <-- bit_val
                      ; when_ (bit_cnt.value ==:. 0) [ on_done ]
                      ]
                      [ on_bit
                      ; Stuff.update cfg ~stuff_bit ~ones_cnt ~last_bit bit_val
                      ; if_
                          (bit_cnt.value ==:. 1)
                          [ if_
                              (Stuff.will_stuff
                                 cfg
                                 ~ones_cnt:ones_cnt.value
                                 ~last_bit:last_bit.value
                                 bit_val)
                              [ bit_cnt <-- zero 6 ]
                              [ on_done ]
                          ]
                          [ bit_cnt <-- bit_cnt.value -:. 1 ]
                      ]
                  ]
              ]
          ]
      ]
  in

  let data_b =
    mux2
      stuff_bit.value
      (Stuff.bit_val cfg ~last_bit:last_bit.value)
      (mux2 cfg.lsb_first (lsb shift_reg.value) (msb shift_reg.value))
  in
  let crc_b =
    mux2
      stuff_bit.value
      (Stuff.bit_val cfg ~last_bit:last_bit.value)
      (Crc.tx_bit cfg crc_reg.value)
  in
  let dec_b = Line.decode cfg ~nrzi_state:nrzi_state.value cfg.rx_sig in
  let next_c_rx = Crc.step cfg crc_reg.value dec_b in

  let crc_cmd_bit =
    mux (select i.cmd_arg 3 2) [ bit i.cmd_arg 1; cfg.rx_sig; lsb tx_byte; gnd ]
  in
  let reset_common =
    proc
      [ phy_busy_r <-- vdd
      ; phy_crc_err_r <-- gnd
      ; phy_arb_lost_r <-- gnd
      ; phy_eof_r <-- gnd
      ; crc_reg <-- Crc.init cfg
      ; ones_cnt <-- zero 3
      ; last_bit <-- vdd
      ; nrzi_state <-- cfg.nrzi_idle
      ; stuff_bit <-- gnd
      ; phy_oe_r <-- gnd
      ]
  in

  compile
    [ tx_pop_r <-- gnd
    ; rx_push_r <-- gnd
    ; rx_prev <-- cfg.rx_sig
    ; sm.switch
        [ ( Idle
          , [ phy_busy_r <-- gnd
            ; when_
                i.cmd_valid
                [ switch
                    i.cmd_sub
                    [ ( of_int ~width:3 Isa.Phy_sub.(to_int Phy_tx)
                      , [ reset_common; sm.set_next Tx_fetch ] )
                    ; ( of_int ~width:3 Isa.Phy_sub.(to_int Phy_rx)
                      , [ reset_common
                        ; rx_crc_ok <-- gnd
                        ; bit_cnt <-- zero 6
                        ; to_cnt <-- zero 8
                        ; sm.set_next Rx_wait
                        ] )
                    ; ( of_int ~width:3 Isa.Phy_sub.(to_int Phy_crc)
                      , [ if_
                            (bit i.cmd_arg 0)
                            [ crc_reg <-- Crc.init cfg; phy_crc_err_r <-- gnd ]
                            [ if_
                                (bit i.cmd_arg 4)
                                [ phy_crc_err_r <-- ~: (Crc.residue_ok cfg crc_reg.value) ]
                                [ crc_reg <-- Crc.step cfg crc_reg.value crc_cmd_bit ]
                            ]
                        ] )
                    ; ( of_int ~width:3 Isa.Phy_sub.(to_int Phy_special)
                      , [ phy_busy_r <-- vdd
                        ; bit_cnt <-- zero 6
                        ; div_cnt <-- zero 8
                        ; half_phase <-- gnd
                        ; sm.set_next Special
                        ] )
                    ]
                ]
            ] )
        ; ( Tx_fetch
          , [ if_
                (~: (i.tx_empty))
                [ phy_oe_r <-- vdd
                ; when_
                    (cfg.is_nrzi &: (~: tx_is_eof))
                    [ phy_tx_d_r <-- (cfg.nrzi_idle ^: cfg.inv_tx)
                    ; phy_side0_r <-- ((~: (cfg.nrzi_idle)) ^: cfg.inv_tx)
                    ]
                ; tx_pop_r <-- vdd
                ; if_
                    tx_is_eof
                    [ if_
                        cfg.crc_en
                        [ bit_cnt <-- Crc.tx_bits cfg
                        ; div_cnt <-- cfg.bit_div_m1
                        ; half_phase <-- gnd
                        ; sm.set_next Tx_crc
                        ]
                        [ bit_cnt <-- of_int ~width:6 2
                        ; div_cnt <-- cfg.bit_div_m1
                        ; sm.set_next Tx_eop
                        ]
                    ]
                    [ (let first_b = mux2 cfg.lsb_first (bit tx_byte 0) (bit tx_byte 7) in
                       if_
                         cfg.is_manch
                         [ phy_tx_d_r <-- ((~: first_b) ^: cfg.inv_tx)
                         ; phy_side0_r <-- (first_b ^: cfg.inv_tx)
                         ]
                         [ unless
                             cfg.is_nrzi
                             [ phy_tx_d_r <-- (first_b ^: cfg.inv_tx)
                             ; phy_side0_r
                               <-- mux2 cfg.diff_tx ((~: first_b) ^: cfg.inv_tx) gnd
                             ]
                         ])
                    ; shift_reg <-- tx_byte
                    ; bit_cnt <-- of_int ~width:6 8
                    ; div_cnt <-- cfg.bit_div_m1
                    ; half_phase <-- gnd
                    ; sm.set_next Tx_bit
                    ]
                ]
                [ phy_oe_r <-- gnd; phy_busy_r <-- gnd; sm.set_next Idle ]
            ] )
        ; ( Tx_bit
          , [ tx_step
                ~is_crc:false
                ~bit_val:data_b
                ~on_bit:
                  (proc
                     [ when_ cfg.crc_en [ crc_reg <-- Crc.step cfg crc_reg.value data_b ]
                     ; shift_reg
                       <-- mux2
                             cfg.lsb_first
                             (srl shift_reg.value 1)
                             (sll shift_reg.value 1)
                     ])
                ~on_done:
                  (if_
                     ((~: (i.tx_empty)) &: (~: tx_is_eof))
                     [ tx_pop_r <-- vdd
                     ; shift_reg <-- tx_byte
                     ; bit_cnt <-- of_int ~width:6 8
                     ]
                     [ sm.set_next Tx_fetch ])
            ] )
        ; ( Tx_crc
          , [ tx_step
                ~is_crc:true
                ~bit_val:crc_b
                ~on_bit:
                  (crc_reg
                   <-- mux2 cfg.crc_is_norm (sll crc_reg.value 1) (srl crc_reg.value 1))
                ~on_done:(proc [ bit_cnt <-- of_int ~width:6 2; sm.set_next Tx_eop ])
            ] )
        ; ( Tx_eop
          , [ if_
                cfg.is_manch
                [ phy_tx_d_r <-- (vdd ^: cfg.inv_tx); phy_side0_r <-- cfg.inv_tx ]
                [ if_
                    cfg.is_nrzi
                    [ if_
                        (bit_cnt.value >:. 1)
                        [ phy_tx_d_r <-- cfg.inv_tx; phy_side0_r <-- cfg.inv_tx ]
                        [ phy_tx_d_r <-- (cfg.nrzi_idle ^: cfg.inv_tx)
                        ; phy_side0_r <-- ((~: (cfg.nrzi_idle)) ^: cfg.inv_tx)
                        ]
                    ]
                    [ phy_tx_d_r <-- (vdd ^: cfg.inv_tx); phy_side0_r <-- gnd ]
                ]
            ; if_
                (div_cnt.value <>:. 0)
                [ div_cnt <-- div_cnt.value -:. 1 ]
                [ div_cnt <-- cfg.bit_div_m1
                ; if_
                    (bit_cnt.value ==:. 0)
                    [ phy_tx_d_r <-- gnd
                    ; phy_side0_r <-- gnd
                    ; phy_oe_r <-- gnd
                    ; phy_eof_r <-- vdd
                    ; phy_busy_r <-- gnd
                    ; sm.set_next Idle
                    ]
                    [ bit_cnt <-- bit_cnt.value -:. 1 ]
                ]
            ] )
        ; ( Rx_wait
          , [ when_
                (cfg.rx_sig <>: rx_prev.value)
                [ div_cnt <-- mux2 cfg.is_manch (srl cfg.bit_div 2) (srl cfg.bit_div 1)
                ; to_cnt <-- zero 8
                ; sm.set_next Rx_bit
                ]
            ] )
        ; ( Rx_bit
          , [ if_
                cfg.se0_active
                [ sm.set_next Rx_eof ]
                [ if_
                    (cfg.rx_sig <>: rx_prev.value)
                    [ to_cnt <-- zero 8 ]
                    [ if_
                        (to_cnt.value >=: cfg.idle_to)
                        [ sm.set_next Rx_eof ]
                        [ to_cnt <-- to_cnt.value +:. 1 ]
                    ]
                ]
            ; when_
                ((~: (cfg.se0_active))
                 &: ((cfg.rx_sig <>: rx_prev.value) |: (to_cnt.value <: cfg.idle_to)))
                [ if_
                    (div_cnt.value <>:. 0)
                    [ div_cnt <-- div_cnt.value -:. 1 ]
                    [ div_cnt <-- cfg.bit_div_m1
                    ; when_ cfg.is_nrzi [ nrzi_state <-- cfg.rx_sig ]
                    ; if_
                        stuff_bit.value
                        [ stuff_bit <-- gnd
                        ; ones_cnt <-- zero 3
                        ; last_bit <-- dec_b
                        ; when_ (cfg.stuff_ones &: dec_b) [ sm.set_next Rx_eof ]
                        ]
                        [ Stuff.update cfg ~stuff_bit ~ones_cnt ~last_bit dec_b
                        ; when_ cfg.crc_en [ crc_reg <-- next_c_rx ]
                        ; shift_reg
                          <-- mux2
                                cfg.lsb_first
                                (dec_b @: select shift_reg.value 7 1)
                                (select shift_reg.value 6 0 @: dec_b)
                        ; when_
                            (cfg.crc_en
                             &: (bit_cnt.value
                                 ==: mux2
                                       (cfg.crc_type &: (~: (cfg.use_crc32)))
                                       (of_int ~width:6 6)
                                       (of_int ~width:6 7)))
                            [ rx_crc_ok <-- Crc.residue_ok cfg next_c_rx ]
                        ; if_
                            (bit_cnt.value ==:. 7)
                            [ bit_cnt <-- zero 6
                            ; when_
                                (~: (i.rx_full))
                                [ rx_push_r <-- vdd; rx_is_eof <-- gnd ]
                            ]
                            [ bit_cnt <-- bit_cnt.value +:. 1 ]
                        ]
                    ]
                ]
            ] )
        ; ( Rx_eof
          , [ phy_eof_r <-- vdd
            ; when_ cfg.crc_en [ phy_crc_err_r <-- ~: (rx_crc_ok.value) ]
            ; when_ (~: (i.rx_full)) [ rx_push_r <-- vdd; rx_is_eof <-- vdd ]
            ; phy_busy_r <-- gnd
            ; sm.set_next Idle
            ] )
        ; ( Special
          , [ switch
                i.cmd_arg
                [ ( of_int ~width:5 0
                  , (* 10BASE-T NLP: 6 cycles '+' *)
                    [ phy_oe_r <-- vdd
                    ; phy_tx_d_r <-- (vdd ^: cfg.inv_tx)
                    ; phy_side0_r <-- cfg.inv_tx
                    ; if_
                        (bit_cnt.value ==:. 5)
                        [ phy_tx_d_r <-- gnd
                        ; phy_side0_r <-- gnd
                        ; phy_oe_r <-- gnd
                        ; phy_busy_r <-- gnd
                        ; sm.set_next Idle
                        ]
                        [ bit_cnt <-- bit_cnt.value +:. 1 ]
                    ] )
                ; ( of_int ~width:5 1
                  , (* USB SE0: 2 * bit_div cycles *)
                    [ phy_oe_r <-- vdd
                    ; phy_tx_d_r <-- cfg.inv_tx
                    ; phy_side0_r <-- cfg.inv_tx
                    ; if_
                        ((div_cnt.value +:. 1) >=: cfg.bit_div)
                        [ div_cnt <-- zero 8
                        ; if_
                            half_phase.value
                            [ phy_oe_r <-- gnd
                            ; phy_busy_r <-- gnd
                            ; half_phase <-- gnd
                            ; sm.set_next Idle
                            ]
                            [ half_phase <-- vdd ]
                        ]
                        [ div_cnt <-- div_cnt.value +:. 1 ]
                    ] )
                ]
            ; when_
                ((i.cmd_arg <>:. 0) &: (i.cmd_arg <>:. 1))
                [ phy_tx_d_r <-- gnd
                ; phy_side0_r <-- gnd
                ; phy_oe_r <-- gnd
                ; phy_busy_r <-- gnd
                ; sm.set_next Idle
                ]
            ] )
        ]
    ];

  let rx_data =
    mux2
      rx_is_eof.value
      (of_int ~width:2 0b11 @: gnd @: phy_crc_err_r.value @: zero 5)
      (gnd @: shift_reg.value)
  in
  { O.tx_pop = tx_pop_r.value
  ; rx_push = rx_push_r.value
  ; rx_data
  ; phy_tx_d = phy_tx_d_r.value
  ; phy_side0 = phy_side0_r.value
  ; phy_oe = phy_oe_r.value
  ; phy_busy = phy_busy_r.value
  ; phy_crc_err = phy_crc_err_r.value
  ; phy_arb_lost = phy_arb_lost_r.value
  ; phy_eof = phy_eof_r.value
  }
