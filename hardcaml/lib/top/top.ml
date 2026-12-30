open Base
open Hardcaml
open Signal
module Isa = Karburator_isa.Isa
module Qspi = Karburator_qspi.Qspi_slave_async
module Xbar = Karburator_crossbar.Pin_crossbar
module Core_pair = Karburator_core_pair.Core_pair

(** Idiomatic Hardcaml top-level ASIC ([tt_um_karburator]).

    Composes:
      - [Karburator_qspi.Qspi_slave_async]
      - Global CSRs ([Isa.Csr_global]) + 16-bit prescaled timestamp counter
      - [num_pairs] (1..4) × [core_pair] daisy-chained #W <-> #E
      - [Karburator_crossbar.Pin_crossbar]

    Set [~use_blackbox:true] when emitting Verilog for LibreLane to instantiate
    the hardened [core_pair] macros via [Instantiation.create].
    Set [~use_blackbox:false] for full-chip [Cyclesim] simulation. *)

module I = struct
  type 'a t =
    { ui_in : 'a [@bits 8]
    ; uio_in : 'a [@bits 8]
    ; ena : 'a
    ; clk : 'a
    ; rst_n : 'a
    }
  [@@deriving hardcaml]
end

module O = struct
  type 'a t =
    { uo_out : 'a [@bits 8]
    ; uio_out : 'a [@bits 8]
    ; uio_oe : 'a [@bits 8]
    }
  [@@deriving hardcaml]
end

let chip_id_val = 0x46 (* 'F' *)
let chip_rev_val = 0x01

let instantiate_pair_bb ~name (i : Signal.t Core_pair.I.t) : Signal.t Core_pair.O.t =
  let inst =
    Instantiation.create
      ~name:"core_pair"
      ~instance:name
      ~inputs:
        [ "clk", i.clk
        ; "rst_n_in", i.rst_n_in
        ; "core_run_in", i.core_run_in
        ; "flush_mask_in", i.flush_mask_in
        ; "pair_id_in", i.pair_id_in
        ; "ts_tick_in", i.ts_tick_in
        ; "ts_clr_in", i.ts_clr_in
        ; "pad_in", i.pad_in
        ; "host_addr_in", i.host_addr_in
        ; "host_wdata_in", i.host_wdata_in
        ; "qspi_pair_in", i.qspi_pair_in
        ; "qspi_c1_in", i.qspi_c1_in
        ; "qspi_buf_tx_push_in", i.qspi_buf_tx_push_in
        ; "qspi_buf_rx_pop_in", i.qspi_buf_rx_pop_in
        ; "qspi_rd_flen_in", i.qspi_rd_flen_in
        ; "imem_lo_wr_en_in", i.imem_lo_wr_en_in
        ; "imem_wr_en_in", i.imem_wr_en_in
        ; "imem_pair_in", i.imem_pair_in
        ; "imem_wr_c1_in", i.imem_wr_c1_in
        ; "csr_wr_en_in", i.csr_wr_en_in
        ; "csr_rd_en_in", i.csr_rd_en_in
        ; "csr_pair_in", i.csr_pair_in
        ; "csr_c1_in", i.csr_c1_in
        ; "host_rdata_in", i.host_rdata_in
        ; "core_irq_set_in", i.core_irq_set_in
        ; "buf_irq_in", i.buf_irq_in
        ; "sel_tx_full_in", i.sel_tx_full_in
        ; "sel_rx_feof_in", i.sel_rx_feof_in
        ]
      ~outputs:
        [ "out_tx_d", 2
        ; "out_side0", 2
        ; "out_side1", 2
        ; "out_oe", 2
        ; "rst_n_out", 1
        ; "core_run_out", 8
        ; "flush_mask_out", 8
        ; "pair_id_out", 2
        ; "ts_tick_out", 1
        ; "ts_clr_out", 1
        ; "pad_out", 10
        ; "host_addr_out", 7
        ; "host_wdata_out", 9
        ; "qspi_pair_out", 2
        ; "qspi_c1_out", 1
        ; "qspi_buf_tx_push_out", 1
        ; "qspi_buf_rx_pop_out", 1
        ; "qspi_rd_flen_out", 1
        ; "imem_lo_wr_en_out", 1
        ; "imem_wr_en_out", 1
        ; "imem_pair_out", 2
        ; "imem_wr_c1_out", 1
        ; "csr_wr_en_out", 1
        ; "csr_rd_en_out", 1
        ; "csr_pair_out", 2
        ; "csr_c1_out", 1
        ; "host_rdata_out", 9
        ; "core_irq_set_out", 8
        ; "buf_irq_out", 8
        ; "sel_tx_full_out", 1
        ; "sel_rx_feof_out", 1
        ]
      ()
  in
  let f = Map.find_exn inst in
  { Core_pair.O.out_tx_d = f "out_tx_d"
  ; out_side0 = f "out_side0"
  ; out_side1 = f "out_side1"
  ; out_oe = f "out_oe"
  ; rst_n_out = f "rst_n_out"
  ; core_run_out = f "core_run_out"
  ; flush_mask_out = f "flush_mask_out"
  ; pair_id_out = f "pair_id_out"
  ; ts_tick_out = f "ts_tick_out"
  ; ts_clr_out = f "ts_clr_out"
  ; pad_out = f "pad_out"
  ; host_addr_out = f "host_addr_out"
  ; host_wdata_out = f "host_wdata_out"
  ; qspi_pair_out = f "qspi_pair_out"
  ; qspi_c1_out = f "qspi_c1_out"
  ; qspi_buf_tx_push_out = f "qspi_buf_tx_push_out"
  ; qspi_buf_rx_pop_out = f "qspi_buf_rx_pop_out"
  ; qspi_rd_flen_out = f "qspi_rd_flen_out"
  ; imem_lo_wr_en_out = f "imem_lo_wr_en_out"
  ; imem_wr_en_out = f "imem_wr_en_out"
  ; imem_pair_out = f "imem_pair_out"
  ; imem_wr_c1_out = f "imem_wr_c1_out"
  ; csr_wr_en_out = f "csr_wr_en_out"
  ; csr_rd_en_out = f "csr_rd_en_out"
  ; csr_pair_out = f "csr_pair_out"
  ; csr_c1_out = f "csr_c1_out"
  ; host_rdata_out = f "host_rdata_out"
  ; core_irq_set_out = f "core_irq_set_out"
  ; buf_irq_out = f "buf_irq_out"
  ; sel_tx_full_out = f "sel_tx_full_out"
  ; sel_rx_feof_out = f "sel_rx_feof_out"
  }

let create ?(num_pairs = 4) ?(use_blackbox = true) (i : _ I.t) : _ O.t =
  let spec = Reg_spec.create ~clock:i.clk ~reset:i.rst_n () |> Reg_spec.override ~reset_edge:Falling in
  let spec_ff = Reg_spec.override spec ~reset_to:(of_int ~width:8 0xFF) in
  let spec_01 = Reg_spec.override spec ~reset_to:(of_int ~width:8 0x01) in

  (* Global CSRs *)
  let global_cfg = Always.Variable.reg spec ~width:8 in
  let core_run = Always.Variable.reg spec ~width:8 in
  let irq_status = Always.Variable.reg spec ~width:8 in
  let irq_mask = Always.Variable.reg spec_ff ~width:8 in
  let err_status = Always.Variable.reg spec ~width:8 in
  let ts_cfg = Always.Variable.reg spec_01 ~width:8 in
  let ts_counter = Always.Variable.reg spec ~width:16 in
  let ts_prescale_cnt = Always.Variable.reg spec ~width:10 in
  let ts_latch_hi = Always.Variable.reg spec ~width:8 in

  (* Forward wires for QSPI <-> chain feedback *)
  let host_rdata_chain_w = wire 9 in
  let core_irq_set_w = wire 8 in
  let core_buf_irq_w = wire 8 in
  let sel_tx_full_chain_w = wire 1 in
  let sel_rx_feof_chain_w = wire 1 in
  let global_csr_rdata_w = wire 8 in

  let irq_pending = irq_status.value |: core_buf_irq_w in
  let irq_pin = reduce ~f:( |: ) (bits_lsb (irq_pending &: irq_mask.value)) in

  let qspi_csr_is_core_w = wire 1 in
  let csr_rdata_mux =
    mux2 qspi_csr_is_core_w (select host_rdata_chain_w 7 0) global_csr_rdata_w
  in

  let qspi =
    Qspi.create
      { clk = i.clk
      ; rst_n = i.rst_n
      ; qspi_sclk = bit i.ui_in 4
      ; qspi_cs_n = bit i.ui_in 5
      ; qspi_din = select i.ui_in 3 0
      ; irq_snapshot = irq_pending
      ; err_snapshot = err_status.value
      ; sel_tx_full = sel_tx_full_chain_w
      ; sel_rx_data = host_rdata_chain_w
      ; sel_rx_frame_len = select host_rdata_chain_w 6 0
      ; sel_rx_frame_eof = sel_rx_feof_chain_w
      ; csr_rdata = csr_rdata_mux
      }
  in
  qspi_csr_is_core_w <== qspi.csr_is_core;

  let global_wr = qspi.csr_wr_en &: ~:(qspi.csr_is_core) in
  let global_rd = qspi.csr_rd_en &: ~:(qspi.csr_is_core) in

  let pad_cfg_regs =
    Array.init 10 ~f:(fun idx ->
      reg
        spec
        ~enable:(global_wr &: (qspi.csr_addr ==:. (Isa.Csr_global.pad_cfg_base + idx)))
        qspi.csr_wdata)
  in
  let pad_cfg_bus = concat_msb (List.rev (Array.to_list pad_cfg_regs)) in

  (* Global CSR read mux *)
  let global_csr_rdata =
    let entries =
      [ Isa.Csr_global.chip_id, of_int ~width:8 chip_id_val
      ; Isa.Csr_global.chip_rev, of_int ~width:8 chip_rev_val
      ; Isa.Csr_global.global_cfg, global_cfg.value
      ; Isa.Csr_global.core_run, core_run.value
      ; Isa.Csr_global.irq_status, irq_pending
      ; Isa.Csr_global.irq_mask, irq_mask.value
      ; Isa.Csr_global.err_status, err_status.value
      ; Isa.Csr_global.ts_cfg, ts_cfg.value
      ; Isa.Csr_global.ts_l, select ts_counter.value 7 0
      ; Isa.Csr_global.ts_h, ts_latch_hi.value
      ]
      @ List.init 10 ~f:(fun idx -> Isa.Csr_global.pad_cfg_base + idx, pad_cfg_regs.(idx))
    in
    List.fold_right entries ~init:(zero 8) ~f:(fun (addr, value) acc ->
      mux2 (qspi.csr_addr ==:. addr) value acc)
  in
  global_csr_rdata_w <== global_csr_rdata;

  (* Timestamp prescaler *)
  let ts_prescale_max =
    mux
      (select ts_cfg.value 2 1)
      [ of_int ~width:10 0
      ; of_int ~width:10 5
      ; of_int ~width:10 59
      ; of_int ~width:10 599
      ]
  in
  let host_ts_clr =
    global_wr &: (qspi.csr_addr ==:. Isa.Csr_global.ts_cfg) &: bit qspi.csr_wdata 3
  in
  let ts_tick_w = bit ts_cfg.value 0 &: (ts_prescale_cnt.value >=: ts_prescale_max) in

  let imem_wr_core_mask =
    mux2
      (qspi.imem_wr_en &: mux qspi.imem_wr_core (bits_lsb core_run.value))
      (log_shift sll (of_int ~width:8 1) qspi.imem_wr_core)
      (zero 8)
  in

  Always.(
    compile
      [ (* Timestamp counter *)
        if_
          host_ts_clr
          [ ts_counter <--. 0; ts_prescale_cnt <--. 0 ]
          [ when_
              (bit ts_cfg.value 0)
              [ if_
                  (ts_prescale_cnt.value >=: ts_prescale_max)
                  [ ts_prescale_cnt <--. 0; ts_counter <-- ts_counter.value +:. 1 ]
                  [ ts_prescale_cnt <-- ts_prescale_cnt.value +:. 1 ]
              ]
          ]
      ; when_
          (global_rd &: (qspi.csr_addr ==:. Isa.Csr_global.ts_l))
          [ ts_latch_hi <-- select ts_counter.value 15 8 ]
      ; (* Run / IRQ / ERR defaults *)
        core_run <-- ((core_run.value |: qspi.ctrl_start_mask) &: ~:(qspi.ctrl_stop_mask))
      ; irq_status <-- ((irq_status.value |: core_irq_set_w) &: ~:(qspi.ctrl_clr_mask))
      ; err_status <-- ((err_status.value |: imem_wr_core_mask) &: ~:(qspi.ctrl_clr_mask))
      ; (* Global CSR writes *)
        when_
          global_wr
          [ switch
              qspi.csr_addr
              [ of_int ~width:5 Isa.Csr_global.global_cfg, [ global_cfg <-- qspi.csr_wdata ]
              ; of_int ~width:5 Isa.Csr_global.core_run, [ core_run <-- qspi.csr_wdata ]
              ; ( of_int ~width:5 Isa.Csr_global.irq_status
                , [ irq_status <-- (irq_status.value &: ~:(qspi.csr_wdata)) ] )
              ; of_int ~width:5 Isa.Csr_global.irq_mask, [ irq_mask <-- qspi.csr_wdata ]
              ; ( of_int ~width:5 Isa.Csr_global.err_status
                , [ err_status <-- (err_status.value &: ~:(qspi.csr_wdata)) ] )
              ; ( of_int ~width:5 Isa.Csr_global.ts_cfg
                , [ ts_cfg <-- uresize (select qspi.csr_wdata 2 0) 8 ] )
              ]
          ]
      ]);

  (* Shared host address / wdata buses *)
  let imem_any_wr = qspi.imem_lo_wr_en |: qspi.imem_wr_en in
  let csr_any = qspi.csr_wr_en |: qspi.csr_rd_en in
  let shared_host_addr =
    mux2
      imem_any_wr
      (uresize qspi.imem_wr_addr 7)
      (mux2 csr_any (uresize qspi.csr_addr 7) qspi.buf_rd_max_len)
  in
  let shared_host_wdata =
    mux2
      imem_any_wr
      (uresize qspi.imem_wr_byte 9)
      (mux2 qspi.csr_wr_en (uresize qspi.csr_wdata 9) qspi.buf_tx_data)
  in
  let pad_in_bus = concat_msb [ select i.ui_in 7 6; i.uio_in ] in

  (* Daisy-chained core_pair instances (0 .. num_pairs-1) *)
  let ret_host_rdata = Array.init 5 ~f:(fun _ -> wire 9) in
  let ret_core_irq = Array.init 5 ~f:(fun _ -> wire 8) in
  let ret_buf_irq = Array.init 5 ~f:(fun _ -> wire 8) in
  let ret_tx_full = Array.init 5 ~f:(fun _ -> wire 1) in
  let ret_rx_feof = Array.init 5 ~f:(fun _ -> wire 1) in

  ret_host_rdata.(4) <== zero 9;
  ret_core_irq.(4) <== zero 8;
  ret_buf_irq.(4) <== zero 8;
  ret_tx_full.(4) <== gnd;
  ret_rx_feof.(4) <== gnd;

  let fwd_rst_n = ref i.rst_n in
  let fwd_core_run = ref core_run.value in
  let fwd_flush_mask = ref qspi.ctrl_flush_mask in
  let fwd_pair_id = ref (zero 2) in
  let fwd_ts_tick = ref ts_tick_w in
  let fwd_ts_clr = ref host_ts_clr in
  let fwd_pad = ref pad_in_bus in
  let fwd_host_addr = ref shared_host_addr in
  let fwd_host_wdata = ref shared_host_wdata in
  let fwd_qspi_pair = ref (select qspi.sel_core 2 1) in
  let fwd_qspi_c1 = ref (bit qspi.sel_core 0) in
  let fwd_qspi_tx_push = ref qspi.buf_tx_push in
  let fwd_qspi_rx_pop = ref qspi.buf_rx_pop in
  let fwd_qspi_rd_flen = ref qspi.buf_rd_flen_en in
  let fwd_imem_lo_wr = ref qspi.imem_lo_wr_en in
  let fwd_imem_wr = ref qspi.imem_wr_en in
  let fwd_imem_pair = ref (select qspi.imem_wr_core 2 1) in
  let fwd_imem_c1 = ref (bit qspi.imem_wr_core 0) in
  let fwd_csr_wr = ref (qspi.csr_wr_en &: qspi.csr_is_core) in
  let fwd_csr_rd = ref (qspi.csr_rd_en &: qspi.csr_is_core) in
  let fwd_csr_pair = ref (select qspi.csr_core 2 1) in
  let fwd_csr_c1 = ref (bit qspi.csr_core 0) in

  let pair_tx_d = Array.init 4 ~f:(fun _ -> zero 2) in
  let pair_side0 = Array.init 4 ~f:(fun _ -> zero 2) in
  let pair_side1 = Array.init 4 ~f:(fun _ -> zero 2) in
  let pair_oe = Array.init 4 ~f:(fun _ -> zero 2) in

  for p = 0 to 3 do
    if p < num_pairs then (
      let pi : Signal.t Core_pair.I.t =
        { clk = i.clk
        ; rst_n_in = !fwd_rst_n
        ; core_run_in = !fwd_core_run
        ; flush_mask_in = !fwd_flush_mask
        ; pair_id_in = !fwd_pair_id
        ; ts_tick_in = !fwd_ts_tick
        ; ts_clr_in = !fwd_ts_clr
        ; pad_in = !fwd_pad
        ; host_addr_in = !fwd_host_addr
        ; host_wdata_in = !fwd_host_wdata
        ; qspi_pair_in = !fwd_qspi_pair
        ; qspi_c1_in = !fwd_qspi_c1
        ; qspi_buf_tx_push_in = !fwd_qspi_tx_push
        ; qspi_buf_rx_pop_in = !fwd_qspi_rx_pop
        ; qspi_rd_flen_in = !fwd_qspi_rd_flen
        ; imem_lo_wr_en_in = !fwd_imem_lo_wr
        ; imem_wr_en_in = !fwd_imem_wr
        ; imem_pair_in = !fwd_imem_pair
        ; imem_wr_c1_in = !fwd_imem_c1
        ; csr_wr_en_in = !fwd_csr_wr
        ; csr_rd_en_in = !fwd_csr_rd
        ; csr_pair_in = !fwd_csr_pair
        ; csr_c1_in = !fwd_csr_c1
        ; host_rdata_in = ret_host_rdata.(p + 1)
        ; core_irq_set_in = ret_core_irq.(p + 1)
        ; buf_irq_in = ret_buf_irq.(p + 1)
        ; sel_tx_full_in = ret_tx_full.(p + 1)
        ; sel_rx_feof_in = ret_rx_feof.(p + 1)
        }
      in
      let po =
        if use_blackbox then instantiate_pair_bb ~name:(Printf.sprintf "u_pair%d" p) pi
        else Core_pair.create ~use_blackbox:false ~has_hs_phy:true pi
      in
      pair_tx_d.(p) <- po.out_tx_d;
      pair_side0.(p) <- po.out_side0;
      pair_side1.(p) <- po.out_side1;
      pair_oe.(p) <- po.out_oe;
      fwd_rst_n := po.rst_n_out;
      fwd_core_run := po.core_run_out;
      fwd_flush_mask := po.flush_mask_out;
      fwd_pair_id := po.pair_id_out;
      fwd_ts_tick := po.ts_tick_out;
      fwd_ts_clr := po.ts_clr_out;
      fwd_pad := po.pad_out;
      fwd_host_addr := po.host_addr_out;
      fwd_host_wdata := po.host_wdata_out;
      fwd_qspi_pair := po.qspi_pair_out;
      fwd_qspi_c1 := po.qspi_c1_out;
      fwd_qspi_tx_push := po.qspi_buf_tx_push_out;
      fwd_qspi_rx_pop := po.qspi_buf_rx_pop_out;
      fwd_qspi_rd_flen := po.qspi_rd_flen_out;
      fwd_imem_lo_wr := po.imem_lo_wr_en_out;
      fwd_imem_wr := po.imem_wr_en_out;
      fwd_imem_pair := po.imem_pair_out;
      fwd_imem_c1 := po.imem_wr_c1_out;
      fwd_csr_wr := po.csr_wr_en_out;
      fwd_csr_rd := po.csr_rd_en_out;
      fwd_csr_pair := po.csr_pair_out;
      fwd_csr_c1 := po.csr_c1_out;
      ret_host_rdata.(p) <== po.host_rdata_out;
      ret_core_irq.(p) <== po.core_irq_set_out;
      ret_buf_irq.(p) <== po.buf_irq_out;
      ret_tx_full.(p) <== po.sel_tx_full_out;
      ret_rx_feof.(p) <== po.sel_rx_feof_out)
    else (
      ret_host_rdata.(p) <== zero 9;
      ret_core_irq.(p) <== concat_msb [ select ret_core_irq.(p + 1) 5 0; zero 2 ];
      ret_buf_irq.(p) <== concat_msb [ select ret_buf_irq.(p + 1) 5 0; zero 2 ];
      ret_tx_full.(p) <== ret_tx_full.(p + 1);
      ret_rx_feof.(p) <== ret_rx_feof.(p + 1))
  done;

  host_rdata_chain_w <== ret_host_rdata.(0);
  core_irq_set_w <== ret_core_irq.(0);
  core_buf_irq_w <== ret_buf_irq.(0);
  sel_tx_full_chain_w <== ret_tx_full.(0);
  sel_rx_feof_chain_w <== ret_rx_feof.(0);

  let core_out_tx_d = concat_lsb (Array.to_list pair_tx_d) in
  let core_out_side0 = concat_lsb (Array.to_list pair_side0) in
  let core_out_side1 = concat_lsb (Array.to_list pair_side1) in
  let core_out_oe = concat_lsb (Array.to_list pair_oe) in

  let xbar =
    Xbar.create
      { uio_in = i.uio_in
      ; ui_in_hi = select i.ui_in 7 6
      ; core_tx_d = core_out_tx_d
      ; core_side0 = core_out_side0
      ; core_side1 = core_out_side1
      ; core_oe = core_out_oe
      ; pad_cfg = pad_cfg_bus
      }
  in

  { O.uo_out = concat_msb [ xbar.uo_out_hi; qspi.qspi_rdy; irq_pin; qspi.qspi_dout ]
  ; uio_out = xbar.uio_out
  ; uio_oe = xbar.uio_oe
  }
