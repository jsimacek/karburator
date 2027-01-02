open Base
open Hardcaml

module Hs_phy_c = Circuit.With_interface (Karburator_hs_phy.Hs_phy.I) (Karburator_hs_phy.Hs_phy.O)
module Qspi_c =
  Circuit.With_interface
    (Karburator_qspi.Qspi_slave_async.I)
    (Karburator_qspi.Qspi_slave_async.O)

module Xb_c =
  Circuit.With_interface
    (Karburator_crossbar.Pin_crossbar.I)
    (Karburator_crossbar.Pin_crossbar.O)

module Bp_c =
  Circuit.With_interface
    (Karburator_buf_pair.Circ_buf_pair.I)
    (Karburator_buf_pair.Circ_buf_pair.O)

module Core_c =
  Circuit.With_interface (Karburator_core.Core.I) (Karburator_core.Core.O)

module Cp_c =
  Circuit.With_interface
    (Karburator_core_pair.Core_pair.I)
    (Karburator_core_pair.Core_pair.O)

module Top_c =
  Circuit.With_interface (Karburator_top.Top.I) (Karburator_top.Top.O)

let print_blackbox ~name (module I : Interface.S) (module O : Interface.S) =
  let fmt_port dir (p, w) =
    if w = 1 then Printf.sprintf "    %s wire        %s" dir p
    else Printf.sprintf "    %s wire [%d:0]  %s" dir (w - 1) p
  in
  let ports =
    List.map (I.to_list I.port_names_and_widths) ~f:(fmt_port "input ")
    @ List.map (O.to_list O.port_names_and_widths) ~f:(fmt_port "output")
  in
  Stdio.printf "(* blackbox *)\nmodule %s (\n%s\n);\nendmodule\n" name (String.concat ~sep:",\n" ports)

let () =
  match Sys.get_argv () with
  | [| _; "top" |] ->
    let c =
      Top_c.create_exn
        ~name:"tt_um_karburator"
        (Karburator_top.Top.create ~num_pairs:4 ~use_blackbox:true)
    in
    Rtl.print Verilog c
  | [| _; "core_pair_bb" |] ->
    print_blackbox
      ~name:"core_pair"
      (module Karburator_core_pair.Core_pair.I)
      (module Karburator_core_pair.Core_pair.O)
  | [| _; "core_pair" |] ->
    let c =
      Cp_c.create_exn
        ~name:"core_pair"
        (Karburator_core_pair.Core_pair.create ~use_blackbox:true ~has_hs_phy:true)
    in
    Rtl.print Verilog c
  | [| _; "core" |] ->
    let c = Core_c.create_exn ~name:"core" (Karburator_core.Core.create ~has_hs_phy:true) in
    Rtl.print Verilog c
  | [| _; "circ_buf_pair" |] ->
    let c =
      Bp_c.create_exn ~name:"circ_buf_pair" (Karburator_buf_pair.Circ_buf_pair.create ~use_blackbox:true)
    in
    Rtl.print Verilog c
  | [| _; "pin_crossbar" |] ->
    let c = Xb_c.create_exn ~name:"pin_crossbar" Karburator_crossbar.Pin_crossbar.create in
    Rtl.print Verilog c
  | [| _; "qspi_slave_async" |] ->
    let c = Qspi_c.create_exn ~name:"qspi_slave_async" Karburator_qspi.Qspi_slave_async.create in
    Rtl.print Verilog c
  | [| _; "hs_phy" |] | [| _ |] ->
    let c = Hs_phy_c.create_exn ~name:"hs_phy" Karburator_hs_phy.Hs_phy.create in
    Rtl.print Verilog c
  | argv ->
    failwith (Printf.sprintf "Usage: %s [hs_phy|qspi_slave_async|pin_crossbar|circ_buf_pair]" argv.(0))
