open Base
open Hardcaml
open Signal
module Core = Karburator_core.Core
module Circ_buf_pair = Karburator_buf_pair.Circ_buf_pair

(** Idiomatic Hardcaml implementation of the [core_pair] hard-macro unit.

    Composes:
      - 2 × [Karburator_core.Core] (+ [HS_PHY])
      - 1 × [Karburator_buf_pair.Circ_buf_pair]
      - 2 × [RM_IHPSG13_1P_64x16_c2] 1P SRAMs (with 2-way IMEM chaining from Core 0)

    Set [~use_blackbox:true] when emitting Verilog for LibreLane so both SRAMs
    and both [dual_latch_bank_16x9] banks instantiate the real hardened macros.
    Set [~use_blackbox:false] for pure [Cyclesim] verification. *)

module I = struct
  type 'a t =
    { clk : 'a
    ; (* #W -> #E Daisy-Chain Feedthrough Bus *)
      rst_n_in : 'a
    ; core_run_in : 'a [@bits 8]
    ; flush_mask_in : 'a [@bits 8]
    ; pair_id_in : 'a [@bits 2]
    ; ts_tick_in : 'a
    ; ts_clr_in : 'a
    ; pad_in : 'a [@bits 10]
    ; host_addr_in : 'a [@bits 7]
    ; host_wdata_in : 'a [@bits 9]
    ; qspi_pair_in : 'a [@bits 2]
    ; qspi_c1_in : 'a
    ; qspi_buf_tx_push_in : 'a
    ; qspi_buf_rx_pop_in : 'a
    ; qspi_rd_flen_in : 'a
    ; imem_lo_wr_en_in : 'a
    ; imem_wr_en_in : 'a
    ; imem_pair_in : 'a [@bits 2]
    ; imem_wr_c1_in : 'a
    ; csr_wr_en_in : 'a
    ; csr_rd_en_in : 'a
    ; csr_pair_in : 'a [@bits 2]
    ; csr_c1_in : 'a
    ; (* #E -> #W Return Chain *)
      host_rdata_in : 'a [@bits 9]
    ; core_irq_set_in : 'a [@bits 8]
    ; buf_irq_in : 'a [@bits 8]
    ; sel_tx_full_in : 'a
    ; sel_rx_feof_in : 'a
    }
  [@@deriving hardcaml]
end

module O = struct
  type 'a t =
    { (* Pin Crossbar outputs (#N / #S) *)
      out_tx_d : 'a [@bits 2]
    ; out_side0 : 'a [@bits 2]
    ; out_side1 : 'a [@bits 2]
    ; out_oe : 'a [@bits 2]
    ; (* #W -> #E Feedthrough outputs *)
      rst_n_out : 'a
    ; core_run_out : 'a [@bits 8]
    ; flush_mask_out : 'a [@bits 8]
    ; pair_id_out : 'a [@bits 2]
    ; ts_tick_out : 'a
    ; ts_clr_out : 'a
    ; pad_out : 'a [@bits 10]
    ; host_addr_out : 'a [@bits 7]
    ; host_wdata_out : 'a [@bits 9]
    ; qspi_pair_out : 'a [@bits 2]
    ; qspi_c1_out : 'a
    ; qspi_buf_tx_push_out : 'a
    ; qspi_buf_rx_pop_out : 'a
    ; qspi_rd_flen_out : 'a
    ; imem_lo_wr_en_out : 'a
    ; imem_wr_en_out : 'a
    ; imem_pair_out : 'a [@bits 2]
    ; imem_wr_c1_out : 'a
    ; csr_wr_en_out : 'a
    ; csr_rd_en_out : 'a
    ; csr_pair_out : 'a [@bits 2]
    ; csr_c1_out : 'a
    ; (* #E -> #W Return Chain outputs *)
      host_rdata_out : 'a [@bits 9]
    ; core_irq_set_out : 'a [@bits 8]
    ; buf_irq_out : 'a [@bits 8]
    ; sel_tx_full_out : 'a
    ; sel_rx_feof_out : 'a
    }
  [@@deriving hardcaml]
end

let sram_64x16 ~use_blackbox ~name ~clk ~men ~wen ~ren ~addr ~din =
  if use_blackbox then
    let inst =
      Instantiation.create
        ~name:"RM_IHPSG13_1P_64x16_c2"
        ~instance:name
        ~inputs:
          [ "A_CLK", clk
          ; "A_MEN", men
          ; "A_WEN", wen
          ; "A_REN", ren
          ; "A_ADDR", addr
          ; "A_DIN", din
          ; "A_DLY", vdd
          ]
        ~outputs:[ "A_DOUT", 16 ]
        ()
    in
    Map.find_exn inst "A_DOUT"
  else
    let arr =
      memory
        64
        ~write_port:
          { write_clock = clk
          ; write_address = addr
          ; write_enable = men &: wen
          ; write_data = din
          }
        ~read_address:addr
    in
    reg (Reg_spec.create ~clock:clk ()) ~enable:(men &: ren) arr

let pad_mux10 ~pad_in ~sel =
  let bit_arr = bits_lsb pad_in in
  mux2 (sel <:. 10) (mux sel bit_arr) gnd

let create ?(use_blackbox = true) ?(has_hs_phy = true) (i : _ I.t) : _ O.t =
  let rst_n = i.rst_n_in in
  let spec = Reg_spec.create ~clock:i.clk ~reset:rst_n () |> Reg_spec.override ~reset_edge:Falling in

  (* Local pair-select decode *)
  let qspi_pair_hit = i.qspi_pair_in ==: i.pair_id_in in
  let qspi_sel_c0 = qspi_pair_hit &: ~:(i.qspi_c1_in) in
  let qspi_sel_c1 = qspi_pair_hit &: i.qspi_c1_in in
  let imem_pair_hit = i.imem_pair_in ==: i.pair_id_in in
  let csr_pair_hit = i.csr_pair_in ==: i.pair_id_in in
  let csr_rd_en = i.csr_rd_en_in &: csr_pair_hit in
  let core_run = select i.core_run_in 1 0 in
  let flush_mask = select i.flush_mask_in 1 0 in

  (* Registered local write slice per core_pair *)
  let local_any_wr =
    (i.csr_wr_en_in &: csr_pair_hit)
    |: ((i.imem_lo_wr_en_in |: i.imem_wr_en_in) &: imem_pair_hit)
    |: (i.qspi_buf_tx_push_in &: qspi_pair_hit)
  in
  let csr_wr_en_q = reg spec (i.csr_wr_en_in &: csr_pair_hit) in
  let csr_wr_c1_q = reg spec i.csr_c1_in in
  let imem_lo_wr_en_q = reg spec (i.imem_lo_wr_en_in &: imem_pair_hit) in
  let imem_wr_en_q = reg spec (i.imem_wr_en_in &: imem_pair_hit) in
  let imem_wr_c1_q = reg spec i.imem_wr_c1_in in
  let qspi_tx_push_q = reg spec (i.qspi_buf_tx_push_in &: qspi_pair_hit) in
  let qspi_tx_c1_q = reg spec i.qspi_c1_in in
  let wr_data_q = reg spec ~enable:local_any_wr i.host_wdata_in in
  let wr_addr_q = reg spec ~enable:local_any_wr (select i.host_addr_in 5 0) in

  (* Local 16-bit timestamp counter *)
  let ts_counter = Always.Variable.reg spec ~width:16 in
  Always.(
    compile
      [ if_
          i.ts_clr_in
          [ ts_counter <--. 0 ]
          [ when_ i.ts_tick_in [ ts_counter <-- ts_counter.value +:. 1 ] ]
      ]);

  (* Local low-byte latch for 2-byte IMEM word assembly *)
  let imem_lo_byte = reg spec ~enable:imem_lo_wr_en_q (select wr_data_q 7 0) in
  let imem_wr_word = concat_msb [ select wr_data_q 7 0; imem_lo_byte ] in

  (* Forward wires for core -> buf_pair / SRAM feedback *)
  let core_imem_pc0_w = wire 8 in
  let core_imem_ren0_w = wire 1 in
  let core_imem_pc1_w = wire 8 in
  let core_imem_ren1_w = wire 1 in
  let core_cfg_chain0_w = wire 1 in

  let core_buf_tx_pop0_w = wire 1 in
  let core_buf_tx_pop1_w = wire 1 in
  let core_buf_rx_push0_w = wire 1 in
  let core_buf_rx_push1_w = wire 1 in
  let core_buf_rx_data0_w = wire 9 in
  let core_buf_rx_data1_w = wire 9 in
  let core_cfg_split0_w = wire 1 in
  let core_cfg_split1_w = wire 1 in
  let core_cfg_dir0_w = wire 1 in
  let core_cfg_dir1_w = wire 1 in
  let core_cfg_borrow0_w = wire 1 in
  let core_cfg_borrow1_w = wire 1 in
  let core_irq_wm0_w = wire 8 in
  let core_irq_wm1_w = wire 8 in

  let bp =
    Circ_buf_pair.create
      ~use_blackbox
      { clk = i.clk
      ; rst_n
      ; c0_split = core_cfg_split0_w
      ; c0_dir = core_cfg_dir0_w
      ; c0_borrow = core_cfg_borrow0_w
      ; c0_irq_wm = core_irq_wm0_w
      ; c1_split = core_cfg_split1_w
      ; c1_dir = core_cfg_dir1_w
      ; c1_borrow = core_cfg_borrow1_w
      ; c1_irq_wm = core_irq_wm1_w
      ; c0_flush = bit flush_mask 0
      ; c1_flush = bit flush_mask 1
      ; c0_tx_pop = core_buf_tx_pop0_w
      ; c0_rx_push = core_buf_rx_push0_w
      ; c0_rx_data = core_buf_rx_data0_w
      ; c1_tx_pop = core_buf_tx_pop1_w
      ; c1_rx_push = core_buf_rx_push1_w
      ; c1_rx_data = core_buf_rx_data1_w
      ; qspi_c0_tx_push = qspi_tx_push_q &: ~:qspi_tx_c1_q
      ; qspi_c0_tx_data = wr_data_q
      ; qspi_c0_rx_pop = i.qspi_buf_rx_pop_in &: qspi_sel_c0
      ; qspi_c0_max_len = i.host_addr_in
      ; qspi_c1_tx_push = qspi_tx_push_q &: qspi_tx_c1_q
      ; qspi_c1_tx_data = wr_data_q
      ; qspi_c1_rx_pop = i.qspi_buf_rx_pop_in &: qspi_sel_c1
      ; qspi_c1_max_len = i.host_addr_in
      }
  in

  (* 2 x RM_IHPSG13_1P_64x16_c2 SRAMs with asymmetric IMEM chaining (Core 0 -> SRAM 1) *)
  let chain0_active = core_cfg_chain0_w &: bit core_imem_pc0_w 6 in
  let partner_reads_1 = bit core_run 0 &: chain0_active &: core_imem_ren0_w in

  let qspi_writes_0 = ~:(bit core_run 0) &: imem_wr_en_q &: ~:imem_wr_c1_q in
  let self_reads_0 = bit core_run 0 &: ~:chain0_active &: core_imem_ren0_w in
  let sram_dout0 =
    sram_64x16
      ~use_blackbox
      ~name:"u_sram0"
      ~clk:i.clk
      ~men:(rst_n &: (qspi_writes_0 |: self_reads_0))
      ~wen:qspi_writes_0
      ~ren:(~:qspi_writes_0 &: self_reads_0)
      ~addr:(mux2 qspi_writes_0 wr_addr_q (select core_imem_pc0_w 5 0))
      ~din:imem_wr_word
  in

  let qspi_writes_1 = ~:(bit core_run 1) &: imem_wr_en_q &: imem_wr_c1_q in
  let self_reads_1 = bit core_run 1 &: core_imem_ren1_w in
  let sram_dout1 =
    sram_64x16
      ~use_blackbox
      ~name:"u_sram1"
      ~clk:i.clk
      ~men:(rst_n &: (qspi_writes_1 |: partner_reads_1 |: self_reads_1))
      ~wen:qspi_writes_1
      ~ren:(~:qspi_writes_1 &: (partner_reads_1 |: self_reads_1))
      ~addr:
        (mux2
           qspi_writes_1
           wr_addr_q
           (mux2 partner_reads_1 (select core_imem_pc0_w 5 0) (select core_imem_pc1_w 5 0)))
      ~din:imem_wr_word
  in

  let imem_from_partner_q0 = reg spec ~enable:core_imem_ren0_w chain0_active in
  let c0_imem_rdata = mux2 imem_from_partner_q0 sram_dout1 sram_dout0 in

  let pin_sel0_w = wire 8 in
  let pin_sel1_w = wire 8 in

  let c0_csr_wr = csr_wr_en_q &: ~:csr_wr_c1_q in
  let c1_csr_wr = csr_wr_en_q &: csr_wr_c1_q in
  let c0_csr_rd = csr_rd_en &: ~:(i.csr_c1_in) in
  let c1_csr_rd = csr_rd_en &: i.csr_c1_in in

  let c0 =
    Core.create
      ~has_hs_phy
      { clk = i.clk
      ; rst_n
      ; core_run = bit core_run 0
      ; ts_val = ts_counter.value
      ; imem_rdata = c0_imem_rdata
      ; buf_tx_data = bp.c0_tx_data
      ; buf_tx_empty = bp.c0_tx_empty
      ; buf_tx_full = bp.c0_tx_full
      ; buf_tx_free = bp.c0_tx_free
      ; buf_rx_empty = bp.c0_rx_empty
      ; buf_rx_full = bp.c0_rx_full
      ; buf_rx_used = bp.c0_rx_used
      ; rx_in = pad_mux10 ~pad_in:i.pad_in ~sel:(select pin_sel0_w 3 0)
      ; aux_in = pad_mux10 ~pad_in:i.pad_in ~sel:(select pin_sel0_w 7 4)
      ; csr_wr = c0_csr_wr
      ; csr_rd = c0_csr_rd
      ; csr_addr = mux2 c0_csr_wr (select wr_addr_q 4 0) (select i.host_addr_in 4 0)
      ; csr_wdata = select wr_data_q 7 0
      }
  in
  let c1 =
    Core.create
      ~has_hs_phy
      { clk = i.clk
      ; rst_n
      ; core_run = bit core_run 1
      ; ts_val = ts_counter.value
      ; imem_rdata = sram_dout1
      ; buf_tx_data = bp.c1_tx_data
      ; buf_tx_empty = bp.c1_tx_empty
      ; buf_tx_full = bp.c1_tx_full
      ; buf_tx_free = bp.c1_tx_free
      ; buf_rx_empty = bp.c1_rx_empty
      ; buf_rx_full = bp.c1_rx_full
      ; buf_rx_used = bp.c1_rx_used
      ; rx_in = pad_mux10 ~pad_in:i.pad_in ~sel:(select pin_sel1_w 3 0)
      ; aux_in = pad_mux10 ~pad_in:i.pad_in ~sel:(select pin_sel1_w 7 4)
      ; csr_wr = c1_csr_wr
      ; csr_rd = c1_csr_rd
      ; csr_addr = mux2 c1_csr_wr (select wr_addr_q 4 0) (select i.host_addr_in 4 0)
      ; csr_wdata = select wr_data_q 7 0
      }
  in

  core_imem_pc0_w <== c0.imem_pc;
  core_imem_ren0_w <== c0.imem_ren;
  core_imem_pc1_w <== c1.imem_pc;
  core_imem_ren1_w <== c1.imem_ren;
  core_cfg_chain0_w <== c0.cfg_imem_chain;

  core_buf_tx_pop0_w <== c0.buf_tx_pop;
  core_buf_tx_pop1_w <== c1.buf_tx_pop;
  core_buf_rx_push0_w <== c0.buf_rx_push;
  core_buf_rx_push1_w <== c1.buf_rx_push;
  core_buf_rx_data0_w <== c0.buf_rx_data;
  core_buf_rx_data1_w <== c1.buf_rx_data;
  core_cfg_split0_w <== c0.cfg_buf_split;
  core_cfg_split1_w <== c1.cfg_buf_split;
  core_cfg_dir0_w <== c0.cfg_buf_dir;
  core_cfg_dir1_w <== c1.cfg_buf_dir;
  core_cfg_borrow0_w <== c0.cfg_buf_borrow;
  core_cfg_borrow1_w <== c1.cfg_buf_borrow;
  core_irq_wm0_w <== c0.cfg_irq_wm;
  core_irq_wm1_w <== c1.cfg_irq_wm;
  pin_sel0_w <== c0.cfg_pin_in_sel;
  pin_sel1_w <== c1.cfg_pin_in_sel;

  (* Return-chain host readback mux *)
  let rx_data_mux = mux2 qspi_sel_c1 bp.qspi_c1_rx_data bp.qspi_c0_rx_data in
  let rx_flen_mux = mux2 qspi_sel_c1 bp.qspi_c1_frame_len bp.qspi_c0_frame_len in
  let csr_mux = mux2 i.csr_c1_in c1.csr_rdata c0.csr_rdata in
  let local_host_rdata =
    mux2
      csr_rd_en
      (uresize csr_mux 9)
      (mux2 i.qspi_rd_flen_in (uresize rx_flen_mux 9) rx_data_mux)
  in
  let local_rdata_active = csr_rd_en |: qspi_sel_c0 |: qspi_sel_c1 in

  { O.out_tx_d = concat_msb [ c1.out_tx_d; c0.out_tx_d ]
  ; out_side0 = concat_msb [ bit c1.out_side 0; bit c0.out_side 0 ]
  ; out_side1 = concat_msb [ bit c1.out_side 1; bit c0.out_side 1 ]
  ; out_oe = concat_msb [ c1.out_oe; c0.out_oe ]
  ; rst_n_out = i.rst_n_in
  ; core_run_out = concat_msb [ zero 2; select i.core_run_in 7 2 ]
  ; flush_mask_out = concat_msb [ zero 2; select i.flush_mask_in 7 2 ]
  ; pair_id_out = i.pair_id_in +:. 1
  ; ts_tick_out = i.ts_tick_in
  ; ts_clr_out = i.ts_clr_in
  ; pad_out = i.pad_in
  ; host_addr_out = i.host_addr_in
  ; host_wdata_out = i.host_wdata_in
  ; qspi_pair_out = i.qspi_pair_in
  ; qspi_c1_out = i.qspi_c1_in
  ; qspi_buf_tx_push_out = i.qspi_buf_tx_push_in
  ; qspi_buf_rx_pop_out = i.qspi_buf_rx_pop_in
  ; qspi_rd_flen_out = i.qspi_rd_flen_in
  ; imem_lo_wr_en_out = i.imem_lo_wr_en_in
  ; imem_wr_en_out = i.imem_wr_en_in
  ; imem_pair_out = i.imem_pair_in
  ; imem_wr_c1_out = i.imem_wr_c1_in
  ; csr_wr_en_out = i.csr_wr_en_in
  ; csr_rd_en_out = i.csr_rd_en_in
  ; csr_pair_out = i.csr_pair_in
  ; csr_c1_out = i.csr_c1_in
  ; host_rdata_out = mux2 local_rdata_active local_host_rdata i.host_rdata_in
  ; core_irq_set_out = concat_msb [ select i.core_irq_set_in 5 0; c1.core_irq_set; c0.core_irq_set ]
  ; buf_irq_out = concat_msb [ select i.buf_irq_in 5 0; bp.c1_buf_irq; bp.c0_buf_irq ]
  ; sel_tx_full_out =
      mux2 qspi_pair_hit (mux2 i.qspi_c1_in bp.c1_tx_full bp.c0_tx_full) i.sel_tx_full_in
  ; sel_rx_feof_out =
      mux2
        qspi_pair_hit
        (mux2 i.qspi_c1_in bp.qspi_c1_frame_eof bp.qspi_c0_frame_eof)
        i.sel_rx_feof_in
  }
