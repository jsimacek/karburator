open Hardcaml
open Signal
module Isa = Karburator_isa.Isa

(** Idiomatic Hardcaml implementation of [qspi_slave_async].

    Architecture:
      1. [qspi_sclk] domain: tiny nibble shifter + direct [irq_snapshot] /
         [err_snapshot] header launch on [qspi_dout] (zero-latency status).
      2. Two 4 x 8b Gray-pointer async CDC FIFOs ([u_rx_cdc], [u_tx_cdc]).
      3. System [clk] domain: protocol FSM decoding [Isa.Qspi_op] commands.
         Reads ([BUF_RD], [BUF_XFER], [CSR_RD]) use [Isa.Qspi_op.read_dummy_bytes]
         (2) dummy turnaround bytes so [Byte 1] completes the CDC round-trip. *)

module Fifo8x4 = Cdc_fifo.Make (struct
  let width = 8
  let addr_bits = 2
end)

module I = struct
  type 'a t =
    { clk : 'a
    ; rst_n : 'a
    ; qspi_sclk : 'a
    ; qspi_cs_n : 'a
    ; qspi_din : 'a [@bits 4]
    ; irq_snapshot : 'a [@bits 8]
    ; err_snapshot : 'a [@bits 8]
    ; sel_tx_full : 'a
    ; sel_rx_data : 'a [@bits 9]
    ; sel_rx_frame_len : 'a [@bits 7]
    ; sel_rx_frame_eof : 'a
    ; csr_rdata : 'a [@bits 8]
    }
  [@@deriving hardcaml]
end

module O = struct
  type 'a t =
    { qspi_dout : 'a [@bits 4]
    ; qspi_rdy : 'a
    ; sel_core : 'a [@bits 3]
    ; buf_tx_push : 'a
    ; buf_tx_data : 'a [@bits 9]
    ; buf_rx_pop : 'a
    ; buf_rd_flen_en : 'a
    ; buf_rd_max_len : 'a [@bits 7]
    ; imem_lo_wr_en : 'a
    ; imem_wr_en : 'a
    ; imem_wr_core : 'a [@bits 3]
    ; imem_wr_addr : 'a [@bits 6]
    ; imem_wr_byte : 'a [@bits 8]
    ; csr_wr_en : 'a
    ; csr_rd_en : 'a
    ; csr_is_core : 'a
    ; csr_core : 'a [@bits 3]
    ; csr_addr : 'a [@bits 5]
    ; csr_wdata : 'a [@bits 8]
    ; ctrl_start_mask : 'a [@bits 8]
    ; ctrl_stop_mask : 'a [@bits 8]
    ; ctrl_flush_mask : 'a [@bits 8]
    ; ctrl_clr_mask : 'a [@bits 8]
    }
  [@@deriving hardcaml]
end

let create (i : _ I.t) : _ O.t =
  let open Always in
  let sclk_rst_n = i.rst_n &: (~: (i.qspi_cs_n)) in
  let sclk_spec =
    Reg_spec.create ~clock:i.qspi_sclk ~reset:sclk_rst_n ()
    |> Reg_spec.override ~reset_edge:Falling
  in
  let clk_spec =
    Reg_spec.create ~clock:i.clk ~reset:i.rst_n ()
    |> Reg_spec.override ~reset_edge:Falling
  in
  let clk_spec_hi = Reg_spec.override clk_spec ~reset_to:vdd in

  (* ======================================================================== *)
  (* 1. qspi_sclk front-end                                                   *)
  (* ======================================================================== *)
  let nibble_phase = Variable.reg sclk_spec ~width:1 in
  let hi_nib = Variable.reg sclk_spec ~width:4 in
  let tx_byte_sclk = Variable.reg sclk_spec ~width:8 in
  let hdr_byte_sclk = Variable.reg sclk_spec ~width:2 in

  let rx_fifo_wr_data = hi_nib.value @: i.qspi_din in
  let tx_fifo_rd_data = wire 8 in
  let tx_fifo_empty = wire 1 in
  let rx_fifo_full = wire 1 in

  let active_tx_byte =
    mux
      hdr_byte_sclk.value
      [ i.irq_snapshot; i.err_snapshot; tx_byte_sclk.value; tx_byte_sclk.value ]
  in
  let qspi_dout =
    mux2
      nibble_phase.value
      (sel_bottom active_tx_byte 4)
      (sel_top active_tx_byte 4)
  in
  let qspi_rdy = (~: rx_fifo_full) &: (~: (i.sel_tx_full)) in

  let rx_fifo_wr_en = nibble_phase.value &: (~: rx_fifo_full) in
  let tx_fifo_rd_en =
    nibble_phase.value &: (hdr_byte_sclk.value >=:. 1) &: (~: tx_fifo_empty)
  in

  compile
    [ if_
        (~: (nibble_phase.value))
        [ hi_nib <-- i.qspi_din; nibble_phase <-- vdd ]
        [ nibble_phase <-- gnd
        ; when_ (hdr_byte_sclk.value <:. 2) [ hdr_byte_sclk <-- hdr_byte_sclk.value +:. 1 ]
        ; when_
            (hdr_byte_sclk.value >=:. 1)
            [ tx_byte_sclk <-- mux2 tx_fifo_empty (zero 8) tx_fifo_rd_data ]
        ]
    ];

  (* ======================================================================== *)
  (* 2. Async Gray-pointer CDC FIFOs                                          *)
  (* ======================================================================== *)
  let rx_fifo_rd_en = wire 1 in
  let rx_fifo =
    Fifo8x4.create
      { Fifo8x4.I.wr_clk = i.qspi_sclk
      ; wr_rst_n = i.rst_n
      ; wr_en = rx_fifo_wr_en
      ; wr_data = rx_fifo_wr_data
      ; rd_clk = i.clk
      ; rd_rst_n = i.rst_n
      ; rd_en = rx_fifo_rd_en
      }
  in
  rx_fifo_full <== rx_fifo.wr_full;

  let tx_fifo_wr_en = Variable.reg clk_spec ~width:1 in
  let tx_fifo_wr_data = Variable.reg clk_spec ~width:8 in
  let tx_fifo =
    Fifo8x4.create
      { Fifo8x4.I.wr_clk = i.clk
      ; wr_rst_n = sclk_rst_n
      ; wr_en = tx_fifo_wr_en.value
      ; wr_data = tx_fifo_wr_data.value
      ; rd_clk = i.qspi_sclk
      ; rd_rst_n = sclk_rst_n
      ; rd_en = tx_fifo_rd_en
      }
  in
  tx_fifo_rd_data <== tx_fifo.rd_data;
  tx_fifo_empty <== tx_fifo.rd_empty;

  (* ======================================================================== *)
  (* 3. System clk protocol FSM                                               *)
  (* ======================================================================== *)
  let cs_s0 = reg clk_spec_hi i.qspi_cs_n in
  let cs_s1 = reg clk_spec_hi cs_s0 in
  let cs_s2 = reg clk_spec_hi cs_s1 in
  let cs_active = ~: cs_s1 in
  let cs_fall = cs_s2 &: (~: cs_s1) in
  let cs_rise = (~: cs_s2) &: cs_s1 in

  let byte_idx = Variable.reg clk_spec ~width:2 in
  let cmd_op = Variable.reg clk_spec ~width:3 in
  let cmd_sub = Variable.reg clk_spec ~width:2 in
  let cmd_param = Variable.reg clk_spec ~width:8 in
  let sel_core = Variable.reg clk_spec ~width:3 in
  let buf_tx_push = Variable.reg clk_spec ~width:1 in
  let buf_tx_data = Variable.reg clk_spec ~width:9 in
  let buf_rx_pop = Variable.reg clk_spec ~width:1 in
  let rd_rem_payload = Variable.reg clk_spec ~width:7 in
  let rd_send_status = Variable.reg clk_spec ~width:1 in
  let xfer_tx_rem = Variable.reg clk_spec ~width:7 in
  let xfer_eof_pending = Variable.reg clk_spec ~width:1 in
  let xfer_eof_sent = Variable.reg clk_spec ~width:1 in
  let imem_wr_core = Variable.reg clk_spec ~width:3 in
  let imem_wr_addr = Variable.reg clk_spec ~width:6 in
  let imem_lo_phase = Variable.reg clk_spec_hi ~width:1 in
  let csr_is_core = Variable.reg clk_spec ~width:1 in
  let csr_core = Variable.reg clk_spec ~width:3 in
  let csr_addr_q = Variable.reg clk_spec ~width:5 in
  let csr_rd_pending = Variable.reg clk_spec ~width:1 in
  let ctrl_mask_q = Variable.reg clk_spec ~width:8 in
  let ctrl_pulse_q = Variable.reg clk_spec ~width:4 in

  let op_buf_wr = of_int ~width:3 Isa.Qspi_op.(to_int Buf_wr) in
  let op_buf_rd = of_int ~width:3 Isa.Qspi_op.(to_int Buf_rd) in
  let op_buf_xfer = of_int ~width:3 Isa.Qspi_op.(to_int Buf_xfer) in
  let op_imem_wr = of_int ~width:3 Isa.Qspi_op.(to_int Imem_wr) in
  let op_csr_wr = of_int ~width:3 Isa.Qspi_op.(to_int Csr_wr) in
  let op_csr_rd = of_int ~width:3 Isa.Qspi_op.(to_int Csr_rd) in
  let op_ctrl = of_int ~width:3 Isa.Qspi_op.(to_int Ctrl) in

  let byte_tick = ~: (rx_fifo.rd_empty) in
  rx_fifo_rd_en <== byte_tick;
  let rx_byte = rx_fifo.rd_data in

  let push_tx_if_room d =
    when_ (~: (tx_fifo.wr_full)) [ tx_fifo_wr_en <-- vdd; tx_fifo_wr_data <-- d ]
  in

  let rx_rd_step =
    if_
      (rd_rem_payload.value <>:. 0)
      [ push_tx_if_room (sel_bottom i.sel_rx_data 8)
      ; buf_rx_pop <-- vdd
      ; rd_rem_payload <-- rd_rem_payload.value -:. 1
      ]
      [ when_
          rd_send_status.value
          [ push_tx_if_room (sel_bottom i.sel_rx_data 8)
          ; buf_rx_pop <-- vdd
          ; rd_send_status <-- gnd
          ]
      ]
  in

  compile
    [ buf_tx_push <-- gnd
    ; buf_rx_pop <-- gnd
    ; ctrl_pulse_q <-- zero 4
    ; tx_fifo_wr_en <-- gnd
    ; when_
        xfer_eof_pending.value
        [ buf_tx_push <-- vdd
        ; buf_tx_data <-- of_int ~width:9 0x180
        ; xfer_eof_pending <-- gnd
        ; xfer_eof_sent <-- vdd
        ]
    ; when_
        csr_rd_pending.value
        [ push_tx_if_room i.csr_rdata
        ; csr_addr_q <-- csr_addr_q.value +:. 1
        ; csr_rd_pending <-- gnd
        ]
    ; if_
        byte_tick
        [ byte_idx <-- mux2 (byte_idx.value ==:. 2) (of_int ~width:2 2) (byte_idx.value +:. 1)
        ; if_
            (byte_idx.value ==:. 0)
            [ cmd_op <-- select rx_byte 7 5
            ; sel_core <-- select rx_byte 4 2
            ; cmd_sub <-- select rx_byte 1 0
            ; csr_is_core <-- lsb rx_byte
            ; csr_core <-- select rx_byte 4 2
            ; imem_wr_core <-- select rx_byte 4 2
            ; xfer_eof_sent <-- gnd
            ; xfer_eof_pending <-- gnd
            ]
            [ if_
                (byte_idx.value ==:. 1)
                [ cmd_param <-- rx_byte
                ; switch
                    cmd_op.value
                    [ ( op_buf_rd
                      , [ push_tx_if_room (i.sel_rx_frame_eof @: i.sel_rx_frame_len)
                        ; rd_rem_payload <-- i.sel_rx_frame_len
                        ; rd_send_status <-- i.sel_rx_frame_eof
                        ] )
                    ; ( op_buf_xfer
                      , [ xfer_tx_rem <-- sel_bottom rx_byte 7
                        ; push_tx_if_room (i.sel_rx_frame_eof @: i.sel_rx_frame_len)
                        ; rd_rem_payload <-- i.sel_rx_frame_len
                        ; rd_send_status <-- i.sel_rx_frame_eof
                        ; when_
                            ((sel_bottom rx_byte 7 ==:. 0) &: bit cmd_sub.value 1)
                            [ xfer_eof_pending <-- vdd ]
                        ] )
                    ; ( op_imem_wr
                      , [ imem_wr_addr <-- sel_bottom rx_byte 6; imem_lo_phase <-- vdd ] )
                    ; (op_csr_wr, [ csr_addr_q <-- sel_bottom rx_byte 5 ])
                    ; ( op_csr_rd
                      , [ csr_addr_q <-- sel_bottom rx_byte 5; csr_rd_pending <-- vdd ] )
                    ; ( op_ctrl
                      , [ ctrl_mask_q <-- rx_byte
                        ; ctrl_pulse_q <-- log_shift sll (of_int ~width:4 1) cmd_sub.value
                        ] )
                    ]
                ]
                [ switch
                    cmd_op.value
                    [ ( op_buf_wr
                      , [ buf_tx_push <-- vdd; buf_tx_data <-- gnd @: rx_byte ] )
                    ; (op_buf_rd, [ rx_rd_step ])
                    ; ( op_buf_xfer
                      , [ when_
                            (xfer_tx_rem.value <>:. 0)
                            [ buf_tx_push <-- vdd
                            ; buf_tx_data <-- gnd @: rx_byte
                            ; xfer_tx_rem <-- xfer_tx_rem.value -:. 1
                            ; when_
                                ((xfer_tx_rem.value ==:. 1) &: bit cmd_sub.value 1)
                                [ xfer_eof_pending <-- vdd ]
                            ]
                        ; rx_rd_step
                        ] )
                    ; ( op_imem_wr
                      , [ if_
                            imem_lo_phase.value
                            [ imem_lo_phase <-- gnd ]
                            [ imem_wr_addr <-- imem_wr_addr.value +:. 1
                            ; imem_lo_phase <-- vdd
                            ]
                        ] )
                    ; (op_csr_wr, [ csr_addr_q <-- csr_addr_q.value +:. 1 ])
                    ; (op_csr_rd, [ csr_rd_pending <-- vdd ])
                    ]
                ]
            ]
        ]
        [ if_
            (~: cs_active)
            [ byte_idx <-- zero 2
            ; csr_rd_pending <-- gnd
            ; when_
                cs_rise
                [ if_
                    ((cmd_op.value ==: op_buf_wr)
                     &: (byte_idx.value >=:. 2)
                     &: bit cmd_sub.value 1)
                    [ buf_tx_push <-- vdd; buf_tx_data <-- vdd @: cmd_param.value ]
                    [ when_
                        ((cmd_op.value ==: op_buf_xfer)
                         &: (byte_idx.value >=:. 2)
                         &: bit cmd_sub.value 1
                         &: (~: (xfer_eof_sent.value))
                         &: (~: (xfer_eof_pending.value)))
                        [ buf_tx_push <-- vdd; buf_tx_data <-- of_int ~width:9 0x180 ]
                    ]
                ]
            ]
            [ when_ cs_fall [ byte_idx <-- zero 2 ] ]
        ]
    ];

  { O.qspi_dout
  ; qspi_rdy
  ; sel_core = sel_core.value
  ; buf_tx_push = buf_tx_push.value
  ; buf_tx_data = buf_tx_data.value
  ; buf_rx_pop = buf_rx_pop.value
  ; buf_rd_flen_en =
      ((cmd_op.value ==: op_buf_rd) |: (cmd_op.value ==: op_buf_xfer))
      &: (byte_idx.value ==:. 1)
  ; buf_rd_max_len = mux2 (cmd_op.value ==: op_buf_rd) (sel_bottom rx_byte 7) (zero 7)
  ; imem_lo_wr_en =
      byte_tick
      &: (cmd_op.value ==: op_imem_wr)
      &: (byte_idx.value >=:. 2)
      &: imem_lo_phase.value
  ; imem_wr_en =
      byte_tick
      &: (cmd_op.value ==: op_imem_wr)
      &: (byte_idx.value >=:. 2)
      &: (~: (imem_lo_phase.value))
  ; imem_wr_core = imem_wr_core.value
  ; imem_wr_addr = imem_wr_addr.value
  ; imem_wr_byte = rx_byte
  ; csr_wr_en = byte_tick &: (cmd_op.value ==: op_csr_wr) &: (byte_idx.value >=:. 2)
  ; csr_rd_en = csr_rd_pending.value
  ; csr_is_core = csr_is_core.value
  ; csr_core = csr_core.value
  ; csr_addr = csr_addr_q.value
  ; csr_wdata = rx_byte
  ; ctrl_start_mask = mux2 (bit ctrl_pulse_q.value 0) ctrl_mask_q.value (zero 8)
  ; ctrl_stop_mask = mux2 (bit ctrl_pulse_q.value 1) ctrl_mask_q.value (zero 8)
  ; ctrl_flush_mask = mux2 (bit ctrl_pulse_q.value 2) ctrl_mask_q.value (zero 8)
  ; ctrl_clr_mask = mux2 (bit ctrl_pulse_q.value 3) ctrl_mask_q.value (zero 8)
  }
