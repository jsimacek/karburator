open Base

(** Single-source-of-truth definitions for the Karburator 16-bit PIO ISA,
    HS_PHY enums, QSPI command opcodes, and CSR byte offsets.
    Mirrors [tools/asm.py], [tools/profile.py], and [src/*.v]. *)

module Opcode = struct
  type t =
    | Jmp
    | Wait
    | In
    | Out
    | Push_pull
    | Mov
    | Set
    | Phy_sys
  [@@deriving sexp_of, compare, equal, enumerate]

  let to_int = function
    | Jmp -> 0
    | Wait -> 1
    | In -> 2
    | Out -> 3
    | Push_pull -> 4
    | Mov -> 5
    | Set -> 6
    | Phy_sys -> 7

  let of_int = function
    | 0 -> Jmp
    | 1 -> Wait
    | 2 -> In
    | 3 -> Out
    | 4 -> Push_pull
    | 5 -> Mov
    | 6 -> Set
    | 7 -> Phy_sys
    | n -> invalid_arg (Printf.sprintf "Isa.Opcode.of_int: invalid opcode %d" n)
end

module Phy_sub = struct
  type t =
    | Phy_tx
    | Phy_rx
    | Phy_crc
    | Phy_special
    | Sys
    | Wait_phy
    | Nop
    | Halt
  [@@deriving sexp_of, compare, equal, enumerate]

  let to_int = function
    | Phy_tx -> 0
    | Phy_rx -> 1
    | Phy_crc -> 2
    | Phy_special -> 3
    | Sys -> 4
    | Wait_phy -> 5
    | Nop -> 6
    | Halt -> 7

  let of_int = function
    | 0 -> Phy_tx
    | 1 -> Phy_rx
    | 2 -> Phy_crc
    | 3 -> Phy_special
    | 4 -> Sys
    | 5 -> Wait_phy
    | 6 -> Nop
    | 7 -> Halt
    | n -> invalid_arg (Printf.sprintf "Isa.Phy_sub.of_int: invalid sub %d" n)
end

module Jmp_cond = struct
  type t =
    | Always
    | Not_x
    | X_dec
    | Not_y
    | Y_dec
    | X_ne_y
    | Pin
    | Status
  [@@deriving sexp_of, compare, equal, enumerate]

  let to_int = function
    | Always -> 0
    | Not_x -> 1
    | X_dec -> 2
    | Not_y -> 3
    | Y_dec -> 4
    | X_ne_y -> 5
    | Pin -> 6
    | Status -> 7

  let of_int = function
    | 0 -> Always
    | 1 -> Not_x
    | 2 -> X_dec
    | 3 -> Not_y
    | 4 -> Y_dec
    | 5 -> X_ne_y
    | 6 -> Pin
    | 7 -> Status
    | n -> invalid_arg (Printf.sprintf "Isa.Jmp_cond.of_int: invalid cond %d" n)
end

module Phy_mode = struct
  type t =
    | Nrz
    | Manch
    | Nrzi_space
    | Nrz_stuff
  [@@deriving sexp_of, compare, equal, enumerate]

  let to_int = function
    | Nrz -> 0
    | Manch -> 1
    | Nrzi_space -> 2
    | Nrz_stuff -> 3

  let of_int = function
    | 0 -> Nrz
    | 1 -> Manch
    | 2 -> Nrzi_space
    | 3 -> Nrz_stuff
    | n -> invalid_arg (Printf.sprintf "Isa.Phy_mode.of_int: invalid mode %d" n)
end

module Stuff_cfg = struct
  type t =
    | Auto
    | Off
    | Ones_x6
    | Same_x5
  [@@deriving sexp_of, compare, equal, enumerate]

  let to_int = function
    | Auto -> 0
    | Off -> 1
    | Ones_x6 -> 2
    | Same_x5 -> 3
end

module Crc_poly_ext = struct
  type t =
    | Legacy_15_16
    | Crc32_ieee
    | Crc32c_castagnoli
    | Crc32_mpeg2
  [@@deriving sexp_of, compare, equal, enumerate]

  let to_int = function
    | Legacy_15_16 -> 0
    | Crc32_ieee -> 1
    | Crc32c_castagnoli -> 2
    | Crc32_mpeg2 -> 3
end

module Qspi_op = struct
  type t =
    | Poll
    | Buf_wr
    | Buf_rd
    | Buf_xfer
    | Imem_wr
    | Csr_wr
    | Csr_rd
    | Ctrl
  [@@deriving sexp_of, compare, equal, enumerate]

  let to_int = function
    | Poll -> 0
    | Buf_wr -> 1
    | Buf_rd -> 2
    | Buf_xfer -> 3
    | Imem_wr -> 4
    | Csr_wr -> 5
    | Csr_rd -> 6
    | Ctrl -> 7

  let read_dummy_bytes = 2
end

module Csr_global = struct
  let chip_id = 0x00
  let chip_rev = 0x01
  let global_cfg = 0x02
  let core_run = 0x03
  let irq_status = 0x04
  let irq_mask = 0x05
  let err_status = 0x06
  let ts_cfg = 0x08
  let ts_l = 0x0A
  let ts_h = 0x0B
  let pad_cfg_base = 0x10
end

module Csr_core = struct
  let exec_cfg = 0x00
  let cond_cfg = 0x01
  let pin_in_sel = 0x02
  let mem_cfg = 0x03
  let clk_div_l = 0x04
  let clk_div_h = 0x05
  let timeout = 0x06
  let pc_dbg = 0x07
  let irq_wm = 0x08
  let status = 0x09
  let tx_free = 0x0A
  let rx_used = 0x0B
  let x_l = 0x0C
  let x_h = 0x0D
  let y_l = 0x0E
  let y_h = 0x0F
  let isr_l = 0x10
  let isr_h = 0x11
  let osr_l = 0x12
  let osr_h = 0x13
  let phy_cfg0 = 0x14
  let phy_cfg1 = 0x15
  let phy_cfg2 = 0x16
  let phy_cfg3 = 0x17
end

let encode_word ~op ~sd ~oper =
  ((Opcode.to_int op land 0x7) lsl 13)
  lor ((sd land 0x1F) lsl 8)
  lor (oper land 0xFF)

let decode_word w =
  let op = Opcode.of_int ((w lsr 13) land 0x7) in
  let sd = (w lsr 8) land 0x1F in
  let oper = w land 0xFF in
  (op, sd, oper)
