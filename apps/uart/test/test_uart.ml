open Base
open Stdio
module Isa = Karburator_isa.Isa
module Asm = Karburator_asm.Asm

let () =
  let fail msg =
    eprintf "FAIL: test_uart: %s\n" msg;
    Stdlib.exit 1
  in
  let bundle = Asm.build_bundle "../uart_115200.yaml" in
  if not (String.equal bundle.name "uart_115200") then
    fail (Printf.sprintf "unexpected bundle name %S" bundle.name);
  if List.length bundle.cores <> 2 then
    fail (Printf.sprintf "expected 2 cores, got %d" (List.length bundle.cores));

  let find_csr csrs addr = List.Assoc.find_exn csrs ~equal:Int.equal addr in
  if find_csr bundle.global_csrs Isa.Csr_global.irq_mask <> 0x03 then
    fail "expected irq_mask=0x03";
  if find_csr bundle.global_csrs (Isa.Csr_global.pad_cfg_base + 8) <> 0x21 then
    fail "expected uo6 pad_cfg=0x21";

  let tx = List.nth_exn bundle.cores 0 in
  let rx = List.nth_exn bundle.cores 1 in
  let tx_div =
    (find_csr tx.csrs Isa.Csr_core.clk_div_h lsl 8) lor find_csr tx.csrs Isa.Csr_core.clk_div_l
  in
  if tx_div <> 259 then fail (Printf.sprintf "expected uart_tx clk_div=259, got %d" tx_div);
  if Array.length tx.words <> 9 then
    fail (Printf.sprintf "expected 9 words for uart_tx, got %d" (Array.length tx.words));
  if Array.length rx.words <> 7 then
    fail (Printf.sprintf "expected 7 words for uart_rx, got %d" (Array.length rx.words));
  if (find_csr rx.csrs Isa.Csr_core.pin_in_sel land 0xF) <> 8 then
    fail "expected uart_rx pin_in_sel[3:0]=8 (ui6)";

  printf "PASS: test_uart (uart_115200.yaml bundle)\n"
