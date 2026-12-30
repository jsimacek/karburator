open Hardcaml
open Signal
module Isa = Karburator_isa.Isa
module Hs_phy = Karburator_hs_phy.Hs_phy

(** Idiomatic Hardcaml implementation of the Karburator 16-bit PIO Core +
    attached [HS_PHY].

    Structured into cohesive combinational decoders ([decode_side_delay],
    [decode_src], [bitrev16], [eval_wait], [eval_jmp]) and a single
    [Always.compile] state update matching the specification of [src/core.v]. *)

module I = struct
  type 'a t =
    { clk : 'a
    ; rst_n : 'a
    ; core_run : 'a
    ; ts_val : 'a [@bits 16]
    ; imem_rdata : 'a [@bits 16]
    ; buf_tx_data : 'a [@bits 9]
    ; buf_tx_empty : 'a
    ; buf_tx_full : 'a
    ; buf_tx_free : 'a [@bits 7]
    ; buf_rx_empty : 'a
    ; buf_rx_full : 'a
    ; buf_rx_used : 'a [@bits 7]
    ; rx_in : 'a
    ; aux_in : 'a
    ; csr_wr : 'a
    ; csr_rd : 'a
    ; csr_addr : 'a [@bits 5]
    ; csr_wdata : 'a [@bits 8]
    }
  [@@deriving hardcaml]
end

module O = struct
  type 'a t =
    { core_irq_set : 'a
    ; core_halted : 'a
    ; imem_pc : 'a [@bits 8]
    ; imem_ren : 'a
    ; buf_tx_pop : 'a
    ; buf_rx_push : 'a
    ; buf_rx_data : 'a [@bits 9]
    ; out_tx_d : 'a
    ; out_side : 'a [@bits 2]
    ; out_oe : 'a
    ; cfg_buf_split : 'a
    ; cfg_buf_dir : 'a
    ; cfg_buf_borrow : 'a
    ; cfg_imem_chain : 'a
    ; cfg_pin_in_sel : 'a [@bits 8]
    ; cfg_irq_wm : 'a [@bits 8]
    ; csr_rdata : 'a [@bits 8]
    }
  [@@deriving hardcaml]
end

let bitrev16 v = concat_msb (Base.List.rev (bits_msb v))

let decode_side_delay ~op ~sd ~side_bits ~pio_side =
  let is_jmp = op ==:. Isa.Opcode.(to_int Jmp) in
  let sd4 = bit sd 4 in
  let sd4_3 = select sd 4 3 in
  let sd3 = bit sd 3 in
  let sd3_0 = select sd 3 0 in
  let sd2_0 = select sd 2 0 in
  let side =
    mux2
      (side_bits ==:. 0)
      pio_side
      (mux2 (side_bits ==:. 1) (concat_msb [ bit pio_side 1; sd4 ]) sd4_3)
  in
  let delay_jmp =
    mux2
      (side_bits ==:. 0)
      (uresize sd4_3 5)
      (mux2 (side_bits ==:. 1) (uresize sd3 5) (zero 5))
  in
  let delay_other =
    mux2
      (side_bits ==:. 0)
      sd
      (mux2 (side_bits ==:. 1) (uresize sd3_0 5) (uresize sd2_0 5))
  in
  side, mux2 is_jmp delay_jmp delay_other

let decode_src ~src_sel ~src_is_mov ~rx_in ~aux_in ~reg_x ~reg_y ~ts_val ~status_vec ~isr ~osr =
  mux
    src_sel
    [ uresize rx_in 16
    ; reg_x
    ; reg_y
    ; zero 16
    ; mux2 src_is_mov ts_val (uresize aux_in 16)
    ; uresize status_vec 16
    ; isr
    ; osr
    ]

let shift_mask cnt =
  mux2 (cnt ==:. 16) (ones 16) (log_shift sll (one 16) cnt -:. 1)

let eval_wait ~oper ~wait_edge_en ~rx_in ~rx_in_prev ~aux_in ~aux_in_prev ~status_vec ~timer_expired =
  let pol = bit oper 7 in
  let edge_flag = wait_edge_en &: bit oper 0 in
  let rx_hit =
    mux2 edge_flag ((rx_in ^: rx_in_prev) &: (rx_in ==: pol)) (rx_in ==: pol)
  in
  let aux_hit =
    mux2 edge_flag ((aux_in ^: aux_in_prev) &: (aux_in ==: pol)) (aux_in ==: pol)
  in
  let st_bit = mux (select oper 2 0) (bits_lsb status_vec) in
  mux
    (select oper 6 5)
    [ rx_hit; aux_hit; st_bit ==: pol; timer_expired ==: pol ]

let eval_jmp ~cond ~reg_x ~reg_y ~jmp_pin_sel ~rx_in ~aux_in ~status_vec ~status_sel =
  let st_bit = mux status_sel (bits_lsb status_vec) in
  mux
    cond
    [ vdd
    ; reg_x ==:. 0
    ; reg_x <>:. 0
    ; reg_y ==:. 0
    ; reg_y <>:. 0
    ; reg_x <>: reg_y
    ; mux2 jmp_pin_sel aux_in rx_in
    ; st_bit
    ]

let create ?(has_hs_phy = true) (i : _ I.t) : _ O.t =
  let spec = Reg_spec.create ~clock:i.clk ~reset:i.rst_n () |> Reg_spec.override ~reset_edge:Falling in
  let spec_mem_cfg = Reg_spec.override spec ~reset_to:(of_int ~width:8 0x01) in

  (* Per-core CSRs *)
  let exec_cfg = Always.Variable.reg spec ~width:8 in
  let cond_cfg = Always.Variable.reg spec ~width:8 in
  let pin_in_sel = Always.Variable.reg spec ~width:8 in
  let mem_cfg = Always.Variable.reg spec_mem_cfg ~width:8 in
  let clk_div = Always.Variable.reg spec ~width:16 in
  let timeout_cfg = Always.Variable.reg spec ~width:8 in
  let irq_wm = Always.Variable.reg spec ~width:8 in
  let phy_cfg0 = Always.Variable.reg spec ~width:8 in
  let phy_cfg1 = Always.Variable.reg spec ~width:8 in
  let phy_cfg2 = Always.Variable.reg spec ~width:8 in
  let phy_cfg3 = Always.Variable.reg spec ~width:8 in

  let side_bits = select exec_cfg.value 1 0 in
  let in_shift_dir = bit exec_cfg.value 2 in
  let out_shift_dir = bit exec_cfg.value 3 in
  let autopush_en = bit exec_cfg.value 4 in
  let autopull_en = bit exec_cfg.value 5 in
  let jmp_pin_sel = bit exec_cfg.value 6 in
  let hs_phy_en = if has_hs_phy then bit exec_cfg.value 7 else gnd in

  let status_sel = select cond_cfg.value 2 0 in
  let wait_edge_en = bit cond_cfg.value 3 in
  let shift_thresh =
    let n = select cond_cfg.value 7 4 in
    mux2 (n ==:. 0) (of_int ~width:5 16) (uresize n 5)
  in

  (* Core state registers *)
  let pc = Always.Variable.reg spec ~width:8 in
  let ir_hold = Always.Variable.reg spec ~width:16 in
  let use_ir_hold = Always.Variable.reg spec ~width:1 in
  let squash_next = Always.Variable.reg spec ~width:1 in
  let run_prev = Always.Variable.reg spec ~width:1 in

  let reg_x = Always.Variable.reg spec ~width:16 in
  let reg_y = Always.Variable.reg spec ~width:16 in
  let isr = Always.Variable.reg spec ~width:16 in
  let osr = Always.Variable.reg spec ~width:16 in
  let isr_cnt = Always.Variable.reg spec ~width:5 in
  let osr_cnt = Always.Variable.reg spec ~width:5 in

  let pio_tx_d = Always.Variable.reg spec ~width:1 in
  let pio_side = Always.Variable.reg spec ~width:2 in
  let pio_oe = Always.Variable.reg spec ~width:1 in

  let div_cnt = Always.Variable.reg spec ~width:16 in
  let delay_cnt = Always.Variable.reg spec ~width:5 in
  let timer_cnt = Always.Variable.reg spec ~width:8 in
  let timer_en = Always.Variable.reg spec ~width:1 in
  let timer_expired = Always.Variable.reg spec ~width:1 in

  let rx_in_prev = Always.Variable.reg spec ~width:1 in
  let aux_in_prev = Always.Variable.reg spec ~width:1 in

  (* Status & interface pulse registers *)
  let st_ctl = Always.Variable.reg spec ~width:1 in
  let st_abort = Always.Variable.reg spec ~width:1 in
  let st_overrun = Always.Variable.reg spec ~width:1 in
  let st_timeout = Always.Variable.reg spec ~width:1 in
  let core_tx_pop = Always.Variable.reg spec ~width:1 in
  let core_rx_push = Always.Variable.reg spec ~width:1 in
  let core_rx_data = Always.Variable.reg spec ~width:9 in
  let core_irq_set = Always.Variable.reg spec ~width:1 in
  let core_halted = Always.Variable.reg spec ~width:1 in

  let phy_cmd_valid = Always.Variable.reg spec ~width:1 in
  let phy_cmd_sub = Always.Variable.reg spec ~width:3 in
  let phy_cmd_arg = Always.Variable.reg spec ~width:5 in

  let phy =
    Hs_phy.create
      { clk = i.clk
      ; rst_n = i.rst_n
      ; phy_cfg0 = phy_cfg0.value
      ; phy_cfg1 = phy_cfg1.value
      ; phy_cfg2 = phy_cfg2.value
      ; phy_cfg3 = phy_cfg3.value
      ; cmd_valid = phy_cmd_valid.value
      ; cmd_sub = phy_cmd_sub.value
      ; cmd_arg = phy_cmd_arg.value
      ; tx_data = i.buf_tx_data
      ; tx_empty = i.buf_tx_empty
      ; rx_full = i.buf_rx_full
      ; rx_in = i.rx_in
      ; aux_in = i.aux_in
      }
  in

  (* Pin & buffer muxing between PIO and HS_PHY *)
  let phy_owns_pins = hs_phy_en &: phy.phy_busy in
  let out_tx_d = mux2 phy_owns_pins phy.phy_tx_d pio_tx_d.value in
  let out_side = mux2 phy_owns_pins (concat_msb [ bit pio_side.value 1; phy.phy_side0 ]) pio_side.value in
  let out_oe = mux2 phy_owns_pins phy.phy_oe pio_oe.value in

  let buf_tx_pop = mux2 hs_phy_en (phy.tx_pop |: core_tx_pop.value) core_tx_pop.value in
  let buf_rx_push = mux2 hs_phy_en (phy.rx_push |: core_rx_push.value) core_rx_push.value in
  let buf_rx_data = mux2 (hs_phy_en &: phy.rx_push) phy.rx_data core_rx_data.value in

  (* Unified 8-bit STATUS vector *)
  let buf_flag =
    mux2
      (bit mem_cfg.value 0)
      (i.buf_rx_empty |: i.buf_tx_full)
      (mux2 (bit mem_cfg.value 1) i.buf_rx_empty i.buf_tx_full)
  in
  let status_vec =
    concat_msb
      [ st_ctl.value |: phy.phy_eof
      ; st_abort.value |: phy.phy_arb_lost
      ; phy.phy_crc_err
      ; phy.phy_arb_lost
      ; st_timeout.value |: timer_expired.value
      ; st_overrun.value
      ; phy.phy_busy
      ; buf_flag
      ]
  in

  (* Instruction decode *)
  let instr = mux2 use_ir_hold.value ir_hold.value i.imem_rdata in
  let op = select instr 15 13 in
  let sd = select instr 12 8 in
  let oper = select instr 7 0 in
  let oper_hi = select oper 7 5 in
  let cur_side, cur_delay = decode_side_delay ~op ~sd ~side_bits ~pio_side:pio_side.value in

  let src_is_mov = op ==:. Isa.Opcode.(to_int Mov) in
  let src_sel = mux2 src_is_mov (select oper 2 0) oper_hi in
  let shared_src_val =
    decode_src
      ~src_sel
      ~src_is_mov
      ~rx_in:i.rx_in
      ~aux_in:i.aux_in
      ~reg_x:reg_x.value
      ~reg_y:reg_y.value
      ~ts_val:i.ts_val
      ~status_vec
      ~isr:isr.value
      ~osr:osr.value
  in

  (* Pipeline control *)
  let run_rising = i.core_run &: ~:(run_prev.value) in
  let tick_en = div_cnt.value ==:. 0 in
  let wait_cond =
    eval_wait
      ~oper
      ~wait_edge_en
      ~rx_in:i.rx_in
      ~rx_in_prev:rx_in_prev.value
      ~aux_in:i.aux_in
      ~aux_in_prev:aux_in_prev.value
      ~status_vec
      ~timer_expired:timer_expired.value
  in
  let instr_stall =
    let is_wait = op ==:. Isa.Opcode.(to_int Wait) in
    let is_pp = op ==:. Isa.Opcode.(to_int Push_pull) in
    let is_in = op ==:. Isa.Opcode.(to_int In) in
    let is_out = op ==:. Isa.Opcode.(to_int Out) in
    let is_wait_phy =
      (op ==:. Isa.Opcode.(to_int Phy_sys)) &: (oper_hi ==:. Isa.Phy_sub.(to_int Wait_phy))
    in
    let push_blk = is_pp &: ~:(bit oper 7) &: bit oper 5 &: i.buf_rx_full in
    let pull_blk = is_pp &: bit oper 7 &: (core_tx_pop.value |: (bit oper 5 &: i.buf_tx_empty)) in
    let ap_blk = is_in &: autopush_en &: (isr_cnt.value >=: shift_thresh) &: i.buf_rx_full in
    let apl_blk =
      is_out &: autopull_en &: (osr_cnt.value ==:. 0) &: (core_tx_pop.value |: i.buf_tx_empty)
    in
    (is_wait &: ~:wait_cond)
    |: push_blk
    |: pull_blk
    |: (is_wait_phy &: (phy.phy_busy |: phy_cmd_valid.value))
    |: ap_blk
    |: apl_blk
  in

  let exec_now =
    i.core_run
    &: run_prev.value
    &: ~:(squash_next.value)
    &: tick_en
    &: (delay_cnt.value ==:. 0)
    &: ~:instr_stall
  in
  let jmp_take =
    (op ==:. Isa.Opcode.(to_int Jmp))
    &: eval_jmp
         ~cond:(select sd 2 0)
         ~reg_x:reg_x.value
         ~reg_y:reg_y.value
         ~jmp_pin_sel
         ~rx_in:i.rx_in
         ~aux_in:i.aux_in
         ~status_vec
         ~status_sel
  in
  let out_exec_jump = exec_now &: (op ==:. Isa.Opcode.(to_int Out)) &: (oper_hi ==:. 7) in
  let take_branch = exec_now &: (jmp_take |: out_exec_jump) in
  let next_pc_seq = pc.value +:. 1 in
  let branch_target = mux2 out_exec_jump (select osr.value 7 0) oper in

  let imem_pc = mux2 run_rising (zero 8) (mux2 take_branch branch_target next_pc_seq) in
  let imem_ren = i.core_run &: (run_rising |: take_branch |: (exec_now &: ~:(core_halted.value))) in

  (* CSR Read mux *)
  let csr_rdata =
    let entries =
      [ Isa.Csr_core.exec_cfg, exec_cfg.value
      ; Isa.Csr_core.cond_cfg, cond_cfg.value
      ; Isa.Csr_core.pin_in_sel, pin_in_sel.value
      ; Isa.Csr_core.mem_cfg, mem_cfg.value
      ; Isa.Csr_core.clk_div_l, select clk_div.value 7 0
      ; Isa.Csr_core.clk_div_h, select clk_div.value 15 8
      ; Isa.Csr_core.timeout, timeout_cfg.value
      ; Isa.Csr_core.pc_dbg, pc.value
      ; Isa.Csr_core.irq_wm, irq_wm.value
      ; Isa.Csr_core.status, status_vec
      ; Isa.Csr_core.tx_free, uresize i.buf_tx_free 8
      ; Isa.Csr_core.rx_used, uresize i.buf_rx_used 8
      ; Isa.Csr_core.x_l, select reg_x.value 7 0
      ; Isa.Csr_core.x_h, select reg_x.value 15 8
      ; Isa.Csr_core.y_l, select reg_y.value 7 0
      ; Isa.Csr_core.y_h, select reg_y.value 15 8
      ; Isa.Csr_core.isr_l, select isr.value 7 0
      ; Isa.Csr_core.isr_h, select isr.value 15 8
      ; Isa.Csr_core.osr_l, select osr.value 7 0
      ; Isa.Csr_core.osr_h, select osr.value 15 8
      ; Isa.Csr_core.phy_cfg0, phy_cfg0.value
      ; Isa.Csr_core.phy_cfg1, phy_cfg1.value
      ; Isa.Csr_core.phy_cfg2, phy_cfg2.value
      ; Isa.Csr_core.phy_cfg3, phy_cfg3.value
      ]
    in
    Base.List.fold_right entries ~init:(zero 8) ~f:(fun (addr, value) acc ->
      mux2 (i.csr_addr ==:. addr) value acc)
  in

  (* Combinational helpers for IN/OUT/MOV *)
  let io_cnt =
    let raw = select oper 4 0 in
    mux2 (raw ==:. 0) (of_int ~width:5 16) raw
  in
  let io_mask = shift_mask io_cnt in
  let in_shifted =
    let masked = shared_src_val &: io_mask in
    mux2
      in_shift_dir
      (log_shift srl isr.value io_cnt |: log_shift sll masked (of_int ~width:5 16 -: io_cnt))
      (log_shift sll isr.value io_cnt |: masked)
  in
  let in_new_cnt = isr_cnt.value +: io_cnt in
  let in_ap_fire = autopush_en &: (in_new_cnt >=: shift_thresh) in

  let out_do_autopull = autopull_en &: (osr_cnt.value ==:. 0) &: ~:(i.buf_tx_empty) in
  let out_cur_osr =
    mux2
      out_do_autopull
      (mux2
         out_shift_dir
         (concat_msb [ zero 8; select i.buf_tx_data 7 0 ])
         (concat_msb [ select i.buf_tx_data 7 0; zero 8 ]))
      osr.value
  in
  let out_cur_osr_cnt = mux2 out_do_autopull (of_int ~width:5 8) osr_cnt.value in
  let out_val =
    mux2
      out_shift_dir
      (out_cur_osr &: io_mask)
      (log_shift srl out_cur_osr (of_int ~width:5 16 -: io_cnt) &: io_mask)
  in
  let out_next_osr =
    mux2 out_shift_dir (log_shift srl out_cur_osr io_cnt) (log_shift sll out_cur_osr io_cnt)
  in
  let out_next_osr_cnt =
    mux2 (out_cur_osr_cnt >: io_cnt) (out_cur_osr_cnt -: io_cnt) (zero 5)
  in
  let mov_val =
    mux
      (select oper 4 3)
      [ shared_src_val
      ; ~:shared_src_val
      ; bitrev16 shared_src_val
      ; concat_msb [ select shared_src_val 7 0; select shared_src_val 15 8 ]
      ]
  in

  Always.(
    compile
      [ core_tx_pop <-- gnd
      ; core_rx_push <-- gnd
      ; core_irq_set <-- gnd
      ; phy_cmd_valid <-- gnd
      ; run_prev <-- i.core_run
      ; rx_in_prev <-- i.rx_in
      ; aux_in_prev <-- i.aux_in
      ; (* CSR writes *)
        when_
          i.csr_wr
          [ switch
              i.csr_addr
              [ of_int ~width:5 Isa.Csr_core.exec_cfg, [ exec_cfg <-- i.csr_wdata ]
              ; of_int ~width:5 Isa.Csr_core.cond_cfg, [ cond_cfg <-- i.csr_wdata ]
              ; of_int ~width:5 Isa.Csr_core.pin_in_sel, [ pin_in_sel <-- i.csr_wdata ]
              ; of_int ~width:5 Isa.Csr_core.mem_cfg, [ mem_cfg <-- i.csr_wdata ]
              ; ( of_int ~width:5 Isa.Csr_core.clk_div_l
                , [ clk_div <-- concat_msb [ select clk_div.value 15 8; i.csr_wdata ] ] )
              ; ( of_int ~width:5 Isa.Csr_core.clk_div_h
                , [ clk_div <-- concat_msb [ i.csr_wdata; select clk_div.value 7 0 ] ] )
              ; of_int ~width:5 Isa.Csr_core.timeout, [ timeout_cfg <-- i.csr_wdata ]
              ; of_int ~width:5 Isa.Csr_core.irq_wm, [ irq_wm <-- i.csr_wdata ]
              ; ( of_int ~width:5 Isa.Csr_core.x_l
                , [ reg_x <-- concat_msb [ select reg_x.value 15 8; i.csr_wdata ] ] )
              ; ( of_int ~width:5 Isa.Csr_core.x_h
                , [ reg_x <-- concat_msb [ i.csr_wdata; select reg_x.value 7 0 ] ] )
              ; ( of_int ~width:5 Isa.Csr_core.y_l
                , [ reg_y <-- concat_msb [ select reg_y.value 15 8; i.csr_wdata ] ] )
              ; ( of_int ~width:5 Isa.Csr_core.y_h
                , [ reg_y <-- concat_msb [ i.csr_wdata; select reg_y.value 7 0 ] ] )
              ; of_int ~width:5 Isa.Csr_core.phy_cfg0, [ phy_cfg0 <-- i.csr_wdata ]
              ; of_int ~width:5 Isa.Csr_core.phy_cfg1, [ phy_cfg1 <-- i.csr_wdata ]
              ; of_int ~width:5 Isa.Csr_core.phy_cfg2, [ phy_cfg2 <-- i.csr_wdata ]
              ; of_int ~width:5 Isa.Csr_core.phy_cfg3, [ phy_cfg3 <-- i.csr_wdata ]
              ]
          ]
      ; (* Core Run & Pipeline *)
        if_
          ~:(i.core_run)
          [ pc <--. 0
          ; use_ir_hold <-- gnd
          ; squash_next <-- gnd
          ; div_cnt <--. 0
          ; delay_cnt <--. 0
          ; core_halted <-- gnd
          ]
          [ (* Timeout counter *)
            when_
              timer_en.value
              [ if_
                  (i.rx_in <>: rx_in_prev.value)
                  [ timer_cnt <--. 0; timer_expired <-- gnd ]
                  [ if_
                      (timer_cnt.value >=: timeout_cfg.value)
                      [ timer_expired <-- vdd; st_timeout <-- vdd ]
                      [ timer_cnt <-- timer_cnt.value +:. 1 ]
                  ]
              ]
          ; (* Clock divider *)
            if_ (div_cnt.value ==:. 0) [ div_cnt <-- clk_div.value ] [ div_cnt <-- div_cnt.value -:. 1 ]
          ; (* Prefetch / squash / execute *)
            if_
              run_rising
              [ pc <--. 0
              ; squash_next <-- gnd
              ; use_ir_hold <-- gnd
              ; div_cnt <--. 0
              ; delay_cnt <--. 0
              ; core_halted <-- gnd
              ]
              [ if_
                  squash_next.value
                  [ squash_next <-- gnd; use_ir_hold <-- gnd ]
                  [ unless
                      core_halted.value
                      [ when_
                          (~:exec_now &: ~:(use_ir_hold.value) &: run_prev.value)
                          [ ir_hold <-- i.imem_rdata; use_ir_hold <-- vdd ]
                      ; when_
                          (tick_en &: (delay_cnt.value <>:. 0))
                          [ delay_cnt <-- delay_cnt.value -:. 1 ]
                      ; when_
                          exec_now
                          [ use_ir_hold <-- gnd
                          ; pio_side <-- cur_side
                          ; delay_cnt <-- cur_delay
                          ; if_
                              take_branch
                              [ pc <-- branch_target; squash_next <-- vdd ]
                              [ pc <-- next_pc_seq ]
                          ; switch
                              op
                              [ (* JMP *)
                                ( of_int ~width:3 Isa.Opcode.(to_int Jmp)
                                , [ when_
                                      (select sd 2 0 ==:. Isa.Jmp_cond.(to_int X_dec))
                                      [ reg_x <-- reg_x.value -:. 1 ]
                                  ; when_
                                      (select sd 2 0 ==:. Isa.Jmp_cond.(to_int Y_dec))
                                      [ reg_y <-- reg_y.value -:. 1 ]
                                  ] )
                              ; (* WAIT *)
                                ( of_int ~width:3 Isa.Opcode.(to_int Wait)
                                , [ when_ (select oper 6 5 ==:. 3) [ timer_expired <-- gnd ] ] )
                              ; (* IN *)
                                ( of_int ~width:3 Isa.Opcode.(to_int In)
                                , [ if_
                                      in_ap_fire
                                      [ if_
                                          ~:(i.buf_rx_full)
                                          [ core_rx_push <-- vdd
                                          ; core_rx_data
                                            <-- concat_msb
                                                  [ gnd
                                                  ; mux2
                                                      in_shift_dir
                                                      (select in_shifted 15 8)
                                                      (select in_shifted 7 0)
                                                  ]
                                          ]
                                          [ st_overrun <-- vdd ]
                                      ; isr <--. 0
                                      ; isr_cnt <--. 0
                                      ]
                                      [ isr <-- in_shifted
                                      ; isr_cnt
                                        <-- mux2
                                              (in_new_cnt >:. 16)
                                              (of_int ~width:5 16)
                                              in_new_cnt
                                      ]
                                  ] )
                              ; (* OUT *)
                                ( of_int ~width:3 Isa.Opcode.(to_int Out)
                                , [ when_
                                      out_do_autopull
                                      [ core_tx_pop <-- vdd
                                      ; st_ctl <-- bit i.buf_tx_data 8
                                      ]
                                  ; osr <-- out_next_osr
                                  ; osr_cnt <-- out_next_osr_cnt
                                  ; switch
                                      oper_hi
                                      [ ( of_int ~width:3 0
                                        , [ if_
                                              (io_cnt ==:. 4)
                                              [ pio_oe <-- bit out_val 3
                                              ; pio_side <-- select out_val 2 1
                                              ; pio_tx_d <-- bit out_val 0
                                              ]
                                              [ pio_tx_d <-- bit out_val 0 ]
                                          ] )
                                      ; of_int ~width:3 1, [ reg_x <-- out_val ]
                                      ; of_int ~width:3 2, [ reg_y <-- out_val ]
                                      ; of_int ~width:3 5, [ pio_oe <-- bit out_val 0 ]
                                      ; of_int ~width:3 6, [ isr <-- out_val ]
                                      ]
                                  ] )
                              ; (* PUSH / PULL *)
                                ( of_int ~width:3 Isa.Opcode.(to_int Push_pull)
                                , [ if_
                                      ~:(bit oper 7)
                                      [ (* PUSH *)
                                        when_
                                          (~:(bit oper 6) |: (isr_cnt.value >=: shift_thresh))
                                          [ if_
                                              ~:(i.buf_rx_full)
                                              [ core_rx_push <-- vdd
                                              ; core_rx_data
                                                <-- mux2
                                                      (bit oper 4)
                                                      (concat_msb
                                                         [ vdd
                                                         ; mux2
                                                             (select oper 3 0 ==:. 0)
                                                             status_vec
                                                             (concat_msb
                                                                [ select oper 3 0; zero 4 ])
                                                         ])
                                                      (concat_msb
                                                         [ gnd
                                                         ; mux2
                                                             in_shift_dir
                                                             (select isr.value 15 8)
                                                             (select isr.value 7 0)
                                                         ])
                                              ]
                                              [ st_overrun <-- vdd ]
                                          ; isr <--. 0
                                          ; isr_cnt <--. 0
                                          ]
                                      ]
                                      [ (* PULL *)
                                        when_
                                          (~:(bit oper 6) |: (osr_cnt.value ==:. 0))
                                          [ if_
                                              ~:(i.buf_tx_empty)
                                              [ core_tx_pop <-- vdd
                                              ; osr
                                                <-- mux2
                                                      out_shift_dir
                                                      (concat_msb
                                                         [ zero 8; select i.buf_tx_data 7 0 ])
                                                      (concat_msb
                                                         [ select i.buf_tx_data 7 0; zero 8 ])
                                              ; st_ctl <-- bit i.buf_tx_data 8
                                              ; osr_cnt <--. 8
                                              ]
                                              [ osr <-- reg_x.value; osr_cnt <--. 16 ]
                                          ]
                                      ]
                                  ] )
                              ; (* MOV *)
                                ( of_int ~width:3 Isa.Opcode.(to_int Mov)
                                , [ switch
                                      oper_hi
                                      [ of_int ~width:3 0, [ pio_tx_d <-- bit mov_val 0 ]
                                      ; of_int ~width:3 1, [ reg_x <-- mov_val ]
                                      ; of_int ~width:3 2, [ reg_y <-- mov_val ]
                                      ; of_int ~width:3 5, [ pio_oe <-- bit mov_val 0 ]
                                      ; of_int ~width:3 6, [ isr <-- mov_val; isr_cnt <--. 0 ]
                                      ; of_int ~width:3 7, [ osr <-- mov_val; osr_cnt <--. 0 ]
                                      ]
                                  ] )
                              ; (* SET *)
                                ( of_int ~width:3 Isa.Opcode.(to_int Set)
                                , [ switch
                                      oper_hi
                                      [ of_int ~width:3 0, [ pio_tx_d <-- bit oper 0 ]
                                      ; ( of_int ~width:3 1
                                        , [ reg_x <-- uresize (select oper 4 0) 16 ] )
                                      ; ( of_int ~width:3 2
                                        , [ reg_y <-- uresize (select oper 4 0) 16 ] )
                                      ; of_int ~width:3 3, [ pio_oe <-- bit oper 0 ]
                                      ; of_int ~width:3 4, [ core_irq_set <-- bit oper 0 ]
                                      ; ( of_int ~width:3 5
                                        , [ timer_en <-- bit oper 0
                                          ; timer_cnt <--. 0
                                          ; timer_expired <-- gnd
                                          ; when_ ~:(bit oper 0) [ st_timeout <-- gnd ]
                                          ] )
                                      ; ( of_int ~width:3 6
                                        , [ isr <-- uresize (select oper 4 0) 16; isr_cnt <--. 0 ] )
                                      ; ( of_int ~width:3 7
                                        , [ osr <-- uresize (select oper 4 0) 16; osr_cnt <--. 0 ] )
                                      ]
                                  ] )
                              ; (* PHY / SYS *)
                                ( of_int ~width:3 Isa.Opcode.(to_int Phy_sys)
                                , [ switch
                                      oper_hi
                                      [ ( of_int ~width:3 Isa.Phy_sub.(to_int Phy_tx)
                                        , [ phy_cmd_valid <-- vdd
                                          ; phy_cmd_sub <-- oper_hi
                                          ; phy_cmd_arg <-- select oper 4 0
                                          ] )
                                      ; ( of_int ~width:3 Isa.Phy_sub.(to_int Phy_rx)
                                        , [ phy_cmd_valid <-- vdd
                                          ; phy_cmd_sub <-- oper_hi
                                          ; phy_cmd_arg <-- select oper 4 0
                                          ] )
                                      ; ( of_int ~width:3 Isa.Phy_sub.(to_int Phy_crc)
                                        , [ phy_cmd_valid <-- vdd
                                          ; phy_cmd_sub <-- oper_hi
                                          ; phy_cmd_arg <-- select oper 4 0
                                          ] )
                                      ; ( of_int ~width:3 Isa.Phy_sub.(to_int Phy_special)
                                        , [ phy_cmd_valid <-- vdd
                                          ; phy_cmd_sub <-- oper_hi
                                          ; phy_cmd_arg <-- select oper 4 0
                                          ] )
                                      ; ( of_int ~width:3 Isa.Phy_sub.(to_int Sys)
                                        , [ when_
                                              (bit oper 1)
                                              [ st_ctl <-- gnd
                                              ; st_abort <-- gnd
                                              ; st_overrun <-- gnd
                                              ; st_timeout <-- gnd
                                              ]
                                          ] )
                                      ; ( of_int ~width:3 Isa.Phy_sub.(to_int Halt)
                                        , [ core_halted <-- vdd ] )
                                      ]
                                  ] )
                              ]
                          ]
                      ]
                  ]
              ]
          ]
      ]);

  { O.core_irq_set = core_irq_set.value
  ; core_halted = core_halted.value
  ; imem_pc
  ; imem_ren
  ; buf_tx_pop
  ; buf_rx_push
  ; buf_rx_data
  ; out_tx_d
  ; out_side
  ; out_oe
  ; cfg_buf_split = bit mem_cfg.value 0
  ; cfg_buf_dir = bit mem_cfg.value 1
  ; cfg_buf_borrow = bit mem_cfg.value 2
  ; cfg_imem_chain = bit mem_cfg.value 3
  ; cfg_pin_in_sel = pin_in_sel.value
  ; cfg_irq_wm = irq_wm.value
  ; csr_rdata
  }
