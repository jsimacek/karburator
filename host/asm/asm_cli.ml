open Base
open Stdio
module Asm = Karburator_asm.Asm

let () =
  match Sys.get_argv () with
  | [| _; "--profile"; path |] ->
    let bundle = Asm.build_bundle path in
    print_string (Asm.bundle_to_json bundle)
  | [| _; "--asm"; path |] ->
    let src = In_channel.read_all path in
    let res = Asm.assemble src in
    Array.iter res.words ~f:(fun w -> printf "%04x\n" w)
  | argv ->
    eprintf "Usage: %s --profile <profile.yaml> | --asm <prog.asm>\n" argv.(0);
    Stdlib.exit 1
