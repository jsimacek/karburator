open Hardcaml
open Signal

(** Parameterized Gray-pointer asynchronous FIFO (e.g. 4 x 8b for QSPI CDC).
    Uses async active-low resets on both clock domains and combinational
    read-head output ([rd_data = mem[rd_bin]]) for zero-bubble pop timing. *)

module Make (Cfg : sig
  val width : int
  val addr_bits : int
end) =
struct
  let depth = 1 lsl Cfg.addr_bits
  let ptr_bits = Cfg.addr_bits + 1

  module I = struct
    type 'a t =
      { wr_clk : 'a
      ; wr_rst_n : 'a
      ; wr_en : 'a
      ; wr_data : 'a [@bits Cfg.width]
      ; rd_clk : 'a
      ; rd_rst_n : 'a
      ; rd_en : 'a
      }
    [@@deriving hardcaml]
  end

  module O = struct
    type 'a t =
      { wr_full : 'a
      ; rd_data : 'a [@bits Cfg.width]
      ; rd_empty : 'a
      }
    [@@deriving hardcaml]
  end

  let bin2gray b = b ^: srl b 1

  let create (i : _ I.t) : _ O.t =
    let wr_spec =
      Reg_spec.create ~clock:i.wr_clk ~reset:i.wr_rst_n ()
      |> Reg_spec.override ~reset_edge:Falling
    in
    let rd_spec =
      Reg_spec.create ~clock:i.rd_clk ~reset:i.rd_rst_n ()
      |> Reg_spec.override ~reset_edge:Falling
    in

    let wr_bin = wire ptr_bits in
    let wr_gray = wire ptr_bits in
    let rd_bin = wire ptr_bits in
    let rd_gray = wire ptr_bits in

    (* 2-FF Gray pointer synchronizers across clock domains *)
    let rd_gray_sync1 = pipeline wr_spec ~n:2 rd_gray in
    let wr_gray_sync1 = pipeline rd_spec ~n:2 wr_gray in

    (* Full when wr_gray matches rd_gray_sync1 with top 2 bits inverted *)
    let full_cmp =
      ~: (select rd_gray_sync1 (ptr_bits - 1) (ptr_bits - 2))
      @: select rd_gray_sync1 (ptr_bits - 3) 0
    in
    let wr_full = wr_gray ==: full_cmp in
    let rd_empty = rd_gray ==: wr_gray_sync1 in

    let do_wr = i.wr_en &: (~: wr_full) in
    let do_rd = i.rd_en &: (~: rd_empty) in

    let wr_bin_next = mux2 do_wr (wr_bin +:. 1) wr_bin in
    let rd_bin_next = mux2 do_rd (rd_bin +:. 1) rd_bin in

    wr_bin <== reg wr_spec wr_bin_next;
    wr_gray <== reg wr_spec (bin2gray wr_bin_next);
    rd_bin <== reg rd_spec rd_bin_next;
    rd_gray <== reg rd_spec (bin2gray rd_bin_next);

    let wr_addr = sel_bottom wr_bin Cfg.addr_bits in
    let rd_addr = sel_bottom rd_bin Cfg.addr_bits in

    (* Depth-parameterized flop array for portable ASIC/FPGA synthesis *)
    let mem =
      Base.Array.init depth ~f:(fun idx ->
        let en = do_wr &: (wr_addr ==:. idx) in
        reg wr_spec ~enable:en i.wr_data)
    in
    let rd_data = mux rd_addr (Base.Array.to_list mem) in

    { O.wr_full; rd_data; rd_empty }
end
