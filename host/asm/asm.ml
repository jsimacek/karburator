open Base
module Isa = Karburator_isa.Isa

(** Prototype native OCaml Assembler, eDSL, and Profile Loader built directly on
    [Karburator_isa.Isa]. Zero external dependencies beyond [base]/[stdio]. *)

let sys_clk_hz = 60_000_000

exception Asm_error of string

let failf fmt = Printf.ksprintf (fun s -> raise (Asm_error s)) fmt

type core_setup =
  { mutable side_bits : int
  ; mutable in_shift_dir : int (* 0=left, 1=right *)
  ; mutable out_shift_dir : int (* 0=left, 1=right *)
  ; mutable autopush : int
  ; mutable autopull : int
  ; mutable jmp_pin_aux : int
  ; mutable hs_phy_en : int
  ; mutable status_sel : int
  ; mutable wait_edge : int
  ; mutable shift_thresh : int
  ; mutable buf_split : int
  ; mutable buf_dir : int
  ; mutable buf_borrow : int
  ; mutable imem_chain : int
  ; mutable clk_div : int
  ; mutable timeout : int
  ; mutable irq_wm : int
  ; mutable phy_cfg0 : int
  ; mutable phy_cfg1 : int
  ; mutable phy_cfg2 : int
  ; mutable phy_cfg3 : int
  }

let default_core_setup () =
  { side_bits = 0
  ; in_shift_dir = 0
  ; out_shift_dir = 0
  ; autopush = 0
  ; autopull = 0
  ; jmp_pin_aux = 0
  ; hs_phy_en = 0
  ; status_sel = 0
  ; wait_edge = 0
  ; shift_thresh = 0
  ; buf_split = 1
  ; buf_dir = 0
  ; buf_borrow = 0
  ; imem_chain = 0
  ; clk_div = 0
  ; timeout = 0
  ; irq_wm = 0
  ; phy_cfg0 = 0
  ; phy_cfg1 = 0
  ; phy_cfg2 = 0
  ; phy_cfg3 = 0
  }

type asm_result =
  { words : int array
  ; setup : core_setup
  ; labels : (string * int) list
  ; source_lines : (int * string) list
  }

(* ------------------------------------------------------------------------- *)
(* Helper: integer parsing & substitution                                    *)
(* ------------------------------------------------------------------------- *)

let parse_int s =
  let t = String.strip s in
  if String.is_empty t then failf "empty integer literal"
  else
    try Int.of_string t
    with _ ->
      if String.is_prefix t ~prefix:"0b" || String.is_prefix t ~prefix:"0B" then
        try Int.of_string ("0b" ^ String.drop_prefix t 2) with _ -> failf "invalid int: %s" s
      else failf "invalid integer literal: %s" s

let parse_bool = function
  | "1" | "true" | "True" | "TRUE" | "yes" | "on" -> 1
  | "0" | "false" | "False" | "FALSE" | "no" | "off" -> 0
  | s -> failf "invalid bool: %s" s

let strip_asm_comment line =
  match String.lsplit2 line ~on:';' with
  | Some (lhs, _) -> String.rstrip lhs
  | None -> String.rstrip line

let substitute_vars ~vars text =
  let lookup k =
    match List.Assoc.find vars ~equal:String.equal k with
    | Some v -> v
    | None -> failf "undefined parameter '$%s'" k
  in
  let buf = Buffer.create (String.length text) in
  let n = String.length text in
  let i = ref 0 in
  while !i < n do
    if Char.equal text.[!i] '$' then
      if !i + 1 < n && Char.equal text.[!i + 1] '{' then (
        match String.index_from text (!i + 2) '}' with
        | Some j ->
          let key = String.sub text ~pos:(!i + 2) ~len:(j - (!i + 2)) in
          Buffer.add_string buf (lookup key);
          i := j + 1
        | None -> failf "unterminated ${...} in %S" text)
      else (
        let start = !i + 1 in
        let j = ref start in
        while
          !j < n
          && (Char.is_alphanum text.[!j] || Char.equal text.[!j] '_')
        do
          Int.incr j
        done;
        if !j = start then (Buffer.add_char buf '$'; Int.incr i)
        else (
          let key = String.sub text ~pos:start ~len:(!j - start) in
          Buffer.add_string buf (lookup key);
          i := !j))
    else (Buffer.add_char buf text.[!i]; Int.incr i)
  done;
  Buffer.contents buf

let tokenize s =
  let s = String.tr ~target:',' ~replacement:' ' s in
  String.split_on_chars s ~on:[ ' '; '\t'; '\r' ]
  |> List.filter ~f:(fun t -> not (String.is_empty t))

(* ------------------------------------------------------------------------- *)
(* Canonical register & condition maps (matching Isa / src/core.v)           *)
(* ------------------------------------------------------------------------- *)

let lookup_assoc map name what =
  match List.Assoc.find map ~equal:String.Caseless.equal name with
  | Some v -> v
  | None -> failf "unknown %s: %S" what name

let in_src_map =
  [ "PINS", 0; "RX", 0; "X", 1; "Y", 2; "NULL", 3; "AUX", 4; "STATUS", 5; "ISR", 6; "OSR", 7 ]

let out_dst_map =
  [ "PINS", 0; "TX", 0; "X", 1; "Y", 2; "NULL", 3; "EXEC", 4; "OE", 5; "ISR", 6; "PC", 7 ]

let mov_src_map =
  [ "PINS", 0; "RX", 0; "X", 1; "Y", 2; "NULL", 3; "TS", 4; "STATUS", 5; "ISR", 6; "OSR", 7 ]

let set_dst_map =
  [ "PINS", 0; "TX", 0; "X", 1; "Y", 2; "OE", 3; "IRQ", 4; "TIMEOUT", 5; "ISR", 6; "OSR", 7 ]

let wait_src_map = [ "RX", 0; "PIN", 0; "GPIO", 0; "AUX", 1; "STATUS", 2; "TIMEOUT", 3 ]

let jmp_cond_of_str s =
  match String.uppercase s with
  | "ALWAYS" -> Isa.Jmp_cond.Always
  | "!X" -> Isa.Jmp_cond.Not_x
  | "X--" -> Isa.Jmp_cond.X_dec
  | "!Y" -> Isa.Jmp_cond.Not_y
  | "Y--" -> Isa.Jmp_cond.Y_dec
  | "X!=Y" -> Isa.Jmp_cond.X_ne_y
  | "PIN" -> Isa.Jmp_cond.Pin
  | "STATUS" -> Isa.Jmp_cond.Status
  | _ -> failf "unknown JMP condition: %S" s

let status_bit_map =
  [ "buf_flag", 0
  ; "phy_busy", 1
  ; "overrun", 2
  ; "timeout", 3
  ; "arb_lost", 4
  ; "crc_err", 5
  ; "abort", 6
  ; "ctl", 7
  ; "eof", 7
  ]

let pad_out_map =
  [ "uio0", 0; "uio1", 1; "uio2", 2; "uio3", 3; "uio4", 4; "uio5", 5; "uio6", 6; "uio7", 7
  ; "uo6", 8; "uo7", 9
  ]

let pad_in_map =
  [ "uio0", 0; "uio1", 1; "uio2", 2; "uio3", 3; "uio4", 4; "uio5", 5; "uio6", 6; "uio7", 7
  ; "ui6", 8; "ui7", 9
  ]

let drive_mode_map = [ "hiz", 0; "push_pull", 1; "open_drain", 2; "core_oe", 3 ]
let sig_offset_map = [ "tx_d", 0; "side0", 1; "side1", 2 ]

let pack_side_delay ~op ~side_bits ~side ~delay =
  let max_side = (1 lsl side_bits) - 1 in
  if side < 0 || side > max_side then failf "side %d out of range for side_bits=%d" side side_bits;
  let is_jmp = Isa.Opcode.equal op Isa.Opcode.Jmp in
  let delay_bits = if is_jmp then 2 - side_bits else 5 - side_bits in
  let max_delay = (1 lsl delay_bits) - 1 in
  if delay < 0 || delay > max_delay then
    failf "delay [%d] out of range (max %d) for side_bits=%d" delay max_delay side_bits;
  if is_jmp then (side lsl (2 - side_bits)) lor delay
  else (side lsl (5 - side_bits)) lor delay

let split_side_delay tokens ~resolve_int =
  let rec go acc side delay = function
    | [] -> List.rev acc, side, delay
    | tok :: v :: rest when String.Caseless.equal tok "side" ->
      go acc (resolve_int v) delay rest
    | tok :: rest
      when String.is_prefix tok ~prefix:"[" && String.is_suffix tok ~suffix:"]" ->
      let inner = String.sub tok ~pos:1 ~len:(String.length tok - 2) in
      go acc side (resolve_int inner) rest
    | tok :: rest -> go (tok :: acc) side delay rest
  in
  go [] 0 0 tokens

let setup_to_csrs (s : core_setup) : (int * int) list =
  let exec_cfg =
    (s.side_bits land 0x3)
    lor ((s.in_shift_dir land 1) lsl 2)
    lor ((s.out_shift_dir land 1) lsl 3)
    lor ((s.autopush land 1) lsl 4)
    lor ((s.autopull land 1) lsl 5)
    lor ((s.jmp_pin_aux land 1) lsl 6)
    lor ((s.hs_phy_en land 1) lsl 7)
  in
  let cond_cfg =
    (s.status_sel land 0x7)
    lor ((s.wait_edge land 1) lsl 3)
    lor ((s.shift_thresh land 0xF) lsl 4)
  in
  let mem_cfg =
    (s.buf_split land 1)
    lor ((s.buf_dir land 1) lsl 1)
    lor ((s.buf_borrow land 1) lsl 2)
    lor ((s.imem_chain land 1) lsl 3)
  in
  let base =
    [ Isa.Csr_core.exec_cfg, exec_cfg
    ; Isa.Csr_core.cond_cfg, cond_cfg
    ; Isa.Csr_core.mem_cfg, mem_cfg
    ; Isa.Csr_core.clk_div_l, s.clk_div land 0xFF
    ; Isa.Csr_core.clk_div_h, (s.clk_div lsr 8) land 0xFF
    ; Isa.Csr_core.timeout, s.timeout land 0xFF
    ; Isa.Csr_core.irq_wm, s.irq_wm land 0xFF
    ]
  in
  if s.hs_phy_en <> 0 then
    base
    @ [ Isa.Csr_core.phy_cfg0, s.phy_cfg0 land 0xFF
      ; Isa.Csr_core.phy_cfg1, s.phy_cfg1 land 0xFF
      ; Isa.Csr_core.phy_cfg2, s.phy_cfg2 land 0xFF
      ; Isa.Csr_core.phy_cfg3, s.phy_cfg3 land 0xFF
      ]
  else base

let apply_pragma (setup : core_setup) ~vars ~defines dir rest =
  let resolve_s s = substitute_vars ~vars:!vars s in
  let resolve_i s =
    let s = resolve_s s in
    match List.Assoc.find !defines ~equal:String.equal s with
    | Some v -> v
    | None -> parse_int s
  in
  match String.lowercase dir with
  | ".param" -> (
    match rest with
    | [ name ] ->
      if not (List.Assoc.mem !vars ~equal:String.equal name) then
        failf "missing required profile var for .param %s" name
    | name :: "=" :: val_toks when not (List.is_empty val_toks) ->
      if not (List.Assoc.mem !vars ~equal:String.equal name) then
        vars := (name, String.concat ~sep:" " val_toks) :: !vars
    | _ -> failf "invalid .param directive: %s" (String.concat ~sep:" " rest))
  | ".define" -> (
    match rest with
    | [ name; v ] -> defines := (name, resolve_i v) :: !defines
    | _ -> failf "invalid .define directive")
  | ".side_bits" -> (
    match rest with
    | [ n ] ->
      let v = resolve_i n in
      if v < 0 || v > 2 then failf ".side_bits must be 0, 1, or 2 (got %d)" v;
      setup.side_bits <- v
    | _ -> failf "invalid .side_bits directive")
  | ".clk_div" -> (
    match rest with
    | [ n ] -> setup.clk_div <- resolve_i n
    | _ -> failf "invalid .clk_div directive")
  | ".tick_hz" -> (
    match rest with
    | [ hz_s ] ->
      let hz = Float.of_string (resolve_s hz_s) in
      let div = Int.max 0 (Float.iround_nearest_exn (Float.of_int sys_clk_hz /. hz) - 1) in
      setup.clk_div <- div
    | _ -> failf "invalid .tick_hz directive")
  | ".timeout" -> (
    match rest with
    | [ n ] -> setup.timeout <- resolve_i n
    | _ -> failf "invalid .timeout directive")
  | ".irq_wm" -> (
    match rest with
    | [ n ] -> setup.irq_wm <- resolve_i n
    | _ -> failf "invalid .irq_wm directive")
  | ".buffer" -> (
    match rest with
    | mode :: _ -> (
      match String.lowercase (resolve_s mode) with
      | "split" -> setup.buf_split <- 1; setup.buf_dir <- 0
      | "tx_only" -> setup.buf_split <- 0; setup.buf_dir <- 0
      | "rx_only" -> setup.buf_split <- 0; setup.buf_dir <- 1
      | m -> failf "unknown .buffer mode: %S" m)
    | [] -> failf "invalid .buffer directive")
  | ".exec" ->
    List.iter rest ~f:(fun tok ->
      match String.lsplit2 tok ~on:'=' with
      | Some (k, v) -> (
        let v = resolve_s v in
        match String.lowercase k with
        | "in_shift" -> setup.in_shift_dir <- if String.Caseless.equal v "right" then 1 else 0
        | "out_shift" -> setup.out_shift_dir <- if String.Caseless.equal v "right" then 1 else 0
        | "autopush" -> setup.autopush <- parse_bool v
        | "autopull" -> setup.autopull <- parse_bool v
        | "jmp_pin" -> setup.jmp_pin_aux <- if String.Caseless.equal v "aux" then 1 else 0
        | "hs_phy" -> setup.hs_phy_en <- parse_bool v
        | "side_bits" -> setup.side_bits <- resolve_i v
        | _ -> failf "unknown .exec key: %S" k)
      | None -> failf "expected k=v in .exec, got %S" tok)
  | ".cond" ->
    List.iter rest ~f:(fun tok ->
      match String.lsplit2 tok ~on:'=' with
      | Some (k, v) -> (
        let v = resolve_s v in
        match String.lowercase k with
        | "status" -> setup.status_sel <- lookup_assoc status_bit_map v "status bit"
        | "wait_edge" -> setup.wait_edge <- parse_bool v
        | "shift_thresh" ->
          let n = resolve_i v in
          setup.shift_thresh <- if n >= 16 then 0 else n land 0xF
        | _ -> failf "unknown .cond key: %S" k)
      | None -> failf "expected k=v in .cond, got %S" tok)
  | ".phy" ->
    setup.hs_phy_en <- 1;
    let set_bit r bit b =
      let mask = 1 lsl bit in
      r := if b <> 0 then !r lor mask else !r land lnot mask
    in
    let set_field r shift width v =
      let mask = ((1 lsl width) - 1) lsl shift in
      r := (!r land lnot mask) lor ((v land ((1 lsl width) - 1)) lsl shift)
    in
    let c0 = ref setup.phy_cfg0 in
    let c3 = ref setup.phy_cfg3 in
    let idle_bits = ref None in
    let idle_cycles = ref false in
    List.iter rest ~f:(fun tok ->
      match String.lsplit2 tok ~on:'=' with
      | Some (k, v) -> (
        let v = resolve_s v in
        match String.lowercase k with
        | "cfg0" -> c0 := resolve_i v
        | "cfg1" -> setup.phy_cfg1 <- resolve_i v
        | "cfg2" -> setup.phy_cfg2 <- resolve_i v; idle_cycles := true
        | "cfg3" -> c3 := resolve_i v
        | "mode" ->
          let m =
            match String.lowercase v with
            | "nrz" -> Isa.Phy_mode.(to_int Nrz)
            | "manch" -> Isa.Phy_mode.(to_int Manch)
            | "nrzi_space" -> Isa.Phy_mode.(to_int Nrzi_space)
            | "nrz_stuff" -> Isa.Phy_mode.(to_int Nrz_stuff)
            | other -> failf "unknown .phy mode: %S" other
          in
          set_field c0 0 2 m
        | "stuff" ->
          let s =
            match String.lowercase v with
            | "auto" -> Isa.Stuff_cfg.(to_int Auto)
            | "off" -> Isa.Stuff_cfg.(to_int Off)
            | "ones" -> Isa.Stuff_cfg.(to_int Ones_x6)
            | "same" -> Isa.Stuff_cfg.(to_int Same_x5)
            | other -> failf "unknown .phy stuff: %S" other
          in
          set_field c0 6 2 s
        | "crc" -> (
          match String.lowercase v with
          | "off" -> set_bit c0 2 0
          | "crc16" ->
            set_bit c0 2 1;
            set_bit c0 3 0;
            set_field c3 4 2 Isa.Crc_poly_ext.(to_int Legacy_15_16)
          | "crc15" ->
            set_bit c0 2 1;
            set_bit c0 3 1;
            set_field c3 4 2 Isa.Crc_poly_ext.(to_int Legacy_15_16)
          | "crc32_ieee" ->
            set_bit c0 2 1;
            set_field c3 4 2 Isa.Crc_poly_ext.(to_int Crc32_ieee)
          | other -> failf "unknown .phy crc: %S" other)
        | "arb_loss" -> set_bit c0 4 (parse_bool v)
        | "lsb_first" -> set_bit c0 5 (parse_bool v)
        | "bit_div" -> setup.phy_cfg1 <- resolve_i v
        | "idle_timeout" -> setup.phy_cfg2 <- resolve_i v; idle_cycles := true
        | "idle_timeout_bits" -> idle_bits := Some (resolve_i v)
        | "inv_tx" -> set_bit c3 0 (parse_bool v)
        | "inv_rx" -> set_bit c3 1 (parse_bool v)
        | "diff_tx" -> set_bit c3 2 (parse_bool v)
        | "j_pol" -> set_bit c3 3 (parse_bool v)
        | "se0_eof" -> set_bit c3 6 (parse_bool v)
        | "dpll" -> ignore (parse_bool v)
        | _ -> failf "unknown .phy key: %S" k)
      | None -> failf "expected k=v in .phy, got %S" tok);
    (match !idle_bits, !idle_cycles with
     | Some _, true -> failf "cannot specify both idle_timeout and idle_timeout_bits in .phy"
     | Some b, false ->
       let div = if setup.phy_cfg1 = 0 then 1 else setup.phy_cfg1 in
       setup.phy_cfg2 <- b * div
     | None, _ -> ());
    setup.phy_cfg0 <- !c0;
    setup.phy_cfg3 <- !c3
  | other -> failf "unknown directive: %S" other

let assemble ?(vars = []) (source : string) : asm_result =
  let setup = default_core_setup () in
  let vars_ref = ref vars in
  let defines = ref [] in
  let labels = ref [] in
  let raw_instrs = ref [] in
  let pc = ref 0 in

  (* Pass 1: pragmas, labels, and PC assignment *)
  String.split_lines source
  |> List.iteri ~f:(fun idx line ->
    let lineno = idx + 1 in
    let clean = strip_asm_comment line |> String.strip in
    if not (String.is_empty clean) then (
      let rec peel_labels s =
        match String.lsplit2 s ~on:':' with
        | Some (lbl, rest)
          when (not (String.is_empty (String.strip lbl)))
               && (not (String.contains (String.strip lbl) ' '))
               && not (String.is_prefix (String.strip lbl) ~prefix:".") ->
          let name = String.strip lbl in
          labels := (name, !pc) :: !labels;
          peel_labels (String.strip rest)
        | _ -> s
      in
      let body = peel_labels clean in
      if not (String.is_empty body) then (
        let toks = tokenize body in
        match toks with
        | [] -> ()
        | dir :: rest when String.is_prefix dir ~prefix:"." ->
          if String.Caseless.equal dir ".org" then
            match rest with
            | [ a ] -> pc := parse_int (substitute_vars ~vars:!vars_ref a)
            | _ -> failf "line %d: invalid .org" lineno
          else (
            try apply_pragma setup ~vars:vars_ref ~defines dir rest
            with Asm_error msg -> failf "line %d: %s" lineno msg)
        | _ ->
          raw_instrs := (!pc, lineno, body) :: !raw_instrs;
          Int.incr pc)));

  let resolve_int s =
    let s = substitute_vars ~vars:!vars_ref s in
    match List.Assoc.find !labels ~equal:String.equal s with
    | Some v -> v
    | None -> (
      match List.Assoc.find !defines ~equal:String.equal s with
      | Some v -> v
      | None -> parse_int s)
  in

  (* Pass 2: encode every instruction using Karburator_isa.Isa.encode_word *)
  let instrs = List.rev !raw_instrs in
  let max_pc = List.fold instrs ~init:(-1) ~f:(fun acc (p, _, _) -> Int.max acc p) in
  let words = Array.create ~len:(max_pc + 1) 0 in
  let source_lines =
    List.map instrs ~f:(fun (p, lineno, body) ->
      try
        let toks, side, delay = split_side_delay (tokenize body) ~resolve_int in
        let op, sd, oper =
          match toks with
          | mnem :: args -> (
            match String.uppercase mnem with
            | "JMP" ->
              let cond, target =
                match args with
                | [ t ] -> Isa.Jmp_cond.Always, resolve_int t
                | [ c; t ] -> jmp_cond_of_str c, resolve_int t
                | _ -> failf "invalid JMP operands"
              in
              let sd_top = pack_side_delay ~op:Isa.Opcode.Jmp ~side_bits:setup.side_bits ~side ~delay in
              let sd = (sd_top lsl 3) lor Isa.Jmp_cond.to_int cond in
              Isa.Opcode.Jmp, sd, target land 0xFF
            | "WAIT" ->
              let pol, src, idx, edge =
                match args with
                | [ p; s ] -> resolve_int p, lookup_assoc wait_src_map s "WAIT src", 0, 0
                | [ p; s; i ] ->
                  resolve_int p, lookup_assoc wait_src_map s "WAIT src", resolve_int i, 0
                | [ p; s; i; e ] ->
                  ( resolve_int p
                  , lookup_assoc wait_src_map s "WAIT src"
                  , resolve_int i
                  , resolve_int e )
                | _ -> failf "invalid WAIT operands"
              in
              let sd = pack_side_delay ~op:Isa.Opcode.Wait ~side_bits:setup.side_bits ~side ~delay in
              let oper = ((pol land 1) lsl 7) lor ((src land 3) lsl 5) lor (idx land 0x1F) lor (edge land 1) in
              Isa.Opcode.Wait, sd, oper
            | "IN" ->
              let src, cnt =
                match args with
                | [ s; c ] -> lookup_assoc in_src_map s "IN src", resolve_int c
                | _ -> failf "invalid IN operands"
              in
              let cnt_enc = if cnt = 16 then 0 else cnt land 0x1F in
              let sd = pack_side_delay ~op:Isa.Opcode.In ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.In, sd, ((src land 7) lsl 5) lor cnt_enc
            | "OUT" ->
              let dst, cnt =
                match args with
                | [ d; c ] -> lookup_assoc out_dst_map d "OUT dst", resolve_int c
                | _ -> failf "invalid OUT operands"
              in
              let cnt_enc = if cnt = 16 then 0 else cnt land 0x1F in
              let sd = pack_side_delay ~op:Isa.Opcode.Out ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Out, sd, ((dst land 7) lsl 5) lor cnt_enc
            | "PUSH" | "PULL" as pp ->
              let is_pull = if String.Caseless.equal pp "PULL" then 1 else 0 in
              let if_f = ref 0 in
              let blk = ref 0 in
              let ctl = ref 0 in
              let sub = ref 0 in
              let rec parse_mods = function
                | [] -> ()
                | m :: rest -> (
                  match String.uppercase m with
                  | "IFFULL" | "IFEMPTY" | "IF" -> if_f := 1; parse_mods rest
                  | "BLOCK" | "BLK" -> blk := 1; parse_mods rest
                  | "NOBLOCK" | "NOBLK" -> blk := 0; parse_mods rest
                  | "CTL" -> (
                    ctl := 1;
                    match rest with
                    | v :: rest2 when String.length v > 0 && Char.is_digit v.[0] ->
                      sub := resolve_int v land 0xF;
                      parse_mods rest2
                    | _ -> parse_mods rest)
                  | "SUB" -> (
                    match rest with
                    | v :: rest2 -> sub := resolve_int v land 0xF; parse_mods rest2
                    | [] -> failf "SUB requires a value")
                  | other -> failf "unknown %s modifier: %S" pp other)
              in
              parse_mods args;
              let sd = pack_side_delay ~op:Isa.Opcode.Push_pull ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Push_pull, sd, (is_pull lsl 7) lor (!if_f lsl 6) lor (!blk lsl 5) lor (!ctl lsl 4) lor !sub
            | "MOV" ->
              let dst, mov_op, src_name =
                match args with
                | [ d; s ] ->
                  let d = lookup_assoc out_dst_map d "MOV dst" in
                  if String.is_prefix s ~prefix:"::" then d, 2, String.drop_prefix s 2
                  else if String.is_prefix s ~prefix:"~" || String.is_prefix s ~prefix:"!" then
                    d, 1, String.drop_prefix s 1
                  else d, 0, s
                | [ d; op_tok; s ] ->
                  let d = lookup_assoc out_dst_map d "MOV dst" in
                  let mo =
                    match String.uppercase op_tok with
                    | "~" | "!" | "INV" -> 1
                    | "::" | "BITREV" | "REV" -> 2
                    | "BSWAP" | "SWAP" -> 3
                    | other -> failf "unknown MOV op: %S" other
                  in
                  d, mo, s
                | _ -> failf "invalid MOV operands"
              in
              let src = lookup_assoc mov_src_map src_name "MOV src" in
              let sd = pack_side_delay ~op:Isa.Opcode.Mov ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Mov, sd, ((dst land 7) lsl 5) lor (mov_op lsl 3) lor (src land 7)
            | "SET" ->
              let dst, val_s =
                match args with
                | [ d; v ] -> lookup_assoc set_dst_map d "SET dst", resolve_int v
                | _ -> failf "invalid SET operands"
              in
              let sd = pack_side_delay ~op:Isa.Opcode.Set ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Set, sd, ((dst land 7) lsl 5) lor (val_s land 0x1F)
            | "IRQ" ->
              let val_s =
                match args with
                | [ v ] -> resolve_int v
                | _ -> failf "IRQ expects 0 or 1"
              in
              let sd = pack_side_delay ~op:Isa.Opcode.Set ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Set, sd, (4 lsl 5) lor (val_s land 0x1F)
            | "NOP" ->
              let sd = pack_side_delay ~op:Isa.Opcode.Phy_sys ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Phy_sys, sd, Isa.Phy_sub.(to_int Nop) lsl 5
            | "HALT" ->
              let sd = pack_side_delay ~op:Isa.Opcode.Phy_sys ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Phy_sys, sd, Isa.Phy_sub.(to_int Halt) lsl 5
            | "WAIT_PHY" ->
              let sd = pack_side_delay ~op:Isa.Opcode.Phy_sys ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Phy_sys, sd, Isa.Phy_sub.(to_int Wait_phy) lsl 5
            | "SYS" ->
              let arg = match args with [ a ] -> resolve_int a | _ -> 0 in
              let sd = pack_side_delay ~op:Isa.Opcode.Phy_sys ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Phy_sys, sd, (Isa.Phy_sub.(to_int Sys) lsl 5) lor (arg land 0x1F)
            | ("PHY_TX" | "PHY_RX" | "PHY_CRC" | "PHY_SPECIAL") as pm ->
              let sub =
                match pm with
                | "PHY_TX" -> Isa.Phy_sub.Phy_tx
                | "PHY_RX" -> Isa.Phy_sub.Phy_rx
                | "PHY_CRC" -> Isa.Phy_sub.Phy_crc
                | _ -> Isa.Phy_sub.Phy_special
              in
              let arg = match args with [ a ] -> resolve_int a | [] -> 0 | _ -> failf "invalid %s args" pm in
              let sd = pack_side_delay ~op:Isa.Opcode.Phy_sys ~side_bits:setup.side_bits ~side ~delay in
              Isa.Opcode.Phy_sys, sd, (Isa.Phy_sub.to_int sub lsl 5) lor (arg land 0x1F)
            | other -> failf "unknown mnemonic: %S" other)
          | [] -> failf "empty instruction"
        in
        words.(p) <- Isa.encode_word ~op ~sd ~oper;
        p, body
      with Asm_error msg -> failf "line %d: %s" lineno msg)
  in
  { words; setup; labels = List.rev !labels; source_lines }

(* ------------------------------------------------------------------------- *)
(* Tiny typed OCaml eDSL for Hardcaml testbenches                            *)
(* ------------------------------------------------------------------------- *)

module Dsl = struct
  type reg_dst = [ `Pins | `X | `Y | `Oe | `Irq | `Timeout | `Isr | `Osr ]

  let set ?(side = 0) ?(delay = 0) (dst : reg_dst) imm =
    let d =
      match dst with
      | `Pins -> 0 | `X -> 1 | `Y -> 2 | `Oe -> 3 | `Irq -> 4 | `Timeout -> 5 | `Isr -> 6 | `Osr -> 7
    in
    Isa.encode_word ~op:Isa.Opcode.Set ~sd:((side lsl 3) lor delay) ~oper:((d lsl 5) lor (imm land 0x1F))

  let jmp ?(side = 0) ?(delay = 0) cond addr =
    let sd = (((side lsl (2 - 0)) lor delay) lsl 3) lor Isa.Jmp_cond.to_int cond in
    Isa.encode_word ~op:Isa.Opcode.Jmp ~sd ~oper:(addr land 0xFF)

  let nop ?(delay = 0) () =
    Isa.encode_word ~op:Isa.Opcode.Phy_sys ~sd:delay ~oper:(Isa.Phy_sub.(to_int Nop) lsl 5)

  let halt () =
    Isa.encode_word ~op:Isa.Opcode.Phy_sys ~sd:0 ~oper:(Isa.Phy_sub.(to_int Halt) lsl 5)
end

(* ------------------------------------------------------------------------- *)
(* Minimal YAML profile loader + bundler (matches examples/profiles/*.yaml)  *)
(* ------------------------------------------------------------------------- *)

type pad_cfg =
  { pad_name : string
  ; pad_core : int
  ; pad_sig : string
  ; pad_drive : string
  ; pad_inv : bool
  }

type core_profile =
  { core_id : int
  ; core_name : string
  ; program_path : string
  ; pin_rx : string option
  ; pin_aux : string option
  ; vars : (string * string) list
  }

type profile =
  { profile_name : string
  ; irq_mask_names : string list
  ; ts_cfg : int option
  ; pads : pad_cfg list
  ; cores : core_profile list
  }

type core_bundle =
  { core_id : int
  ; core_name : string
  ; csrs : (int * int) list
  ; words : int array
  ; side_bits : int
  }

type bundle =
  { name : string
  ; global_csrs : (int * int) list
  ; cores : core_bundle list
  }

let strip_yaml_comment line =
  match String.lsplit2 line ~on:'#' with
  | Some (lhs, _) -> String.rstrip lhs
  | None -> String.rstrip line

let dirname path =
  match String.rsplit2 path ~on:'/' with
  | Some ("", _) -> "/"
  | Some (d, _) -> d
  | None -> "."

let join_path dir rel =
  if String.is_prefix rel ~prefix:"/" then rel else dir ^ "/" ^ rel

let load_profile (path : string) : profile =
  let lines =
    Stdio.In_channel.read_all path
    |> String.split_lines
    |> List.filter_map ~f:(fun raw ->
      let s = strip_yaml_comment raw in
      if String.is_empty (String.strip s) then None else Some s)
  in
  let indent s =
    let n = String.length s in
    let i = ref 0 in
    while !i < n && Char.equal s.[!i] ' ' do Int.incr i done;
    !i
  in
  let name = ref "" in
  let irq_mask = ref [] in
  let ts_kv : (string * string) list ref = ref [] in
  let pads = ref [] in
  let cores = ref [] in
  let section = ref "" in
  let cur_pad : (string * (string * string) list) option ref = ref None in
  let cur_core : (string * string) list ref = ref [] in
  let cur_pins : (string * string) list ref = ref [] in
  let cur_vars : (string * string) list ref = ref [] in
  let sub_section = ref "" in

  let parse_inline_map vs =
    let vs = String.strip vs in
    if String.is_prefix vs ~prefix:"{" && String.is_suffix vs ~suffix:"}" then
      String.sub vs ~pos:1 ~len:(String.length vs - 2)
      |> String.split ~on:','
      |> List.filter_map ~f:(fun item ->
        match String.lsplit2 (String.strip item) ~on:':' with
        | Some (k, val_) -> Some (String.strip k, String.strip val_)
        | None -> None)
    else []
  in
  let flush_pad () =
    match !cur_pad with
    | None -> ()
    | Some (pn, kv) ->
      let get k = List.Assoc.find kv ~equal:String.equal k in
      pads :=
        { pad_name = pn
        ; pad_core = get "core" |> Option.value_exn |> parse_int
        ; pad_sig = get "sig" |> Option.value ~default:"tx_d"
        ; pad_drive = get "drive" |> Option.value ~default:"push_pull"
        ; pad_inv = get "inv" |> Option.value_map ~default:false ~f:(fun v -> parse_bool v <> 0)
        }
        :: !pads;
      cur_pad := None
  in
  let flush_core () =
    if not (List.is_empty !cur_core) then (
      let get k = List.Assoc.find !cur_core ~equal:String.equal k in
      cores :=
        { core_id = get "id" |> Option.value_exn |> parse_int
        ; core_name = get "name" |> Option.value ~default:""
        ; program_path = get "program" |> Option.value_exn
        ; pin_rx = List.Assoc.find !cur_pins ~equal:String.equal "rx"
        ; pin_aux = List.Assoc.find !cur_pins ~equal:String.equal "aux"
        ; vars = List.rev !cur_vars
        }
        :: !cores;
      cur_core := [];
      cur_pins := [];
      cur_vars := [];
      sub_section := "")
  in

  List.iter lines ~f:(fun line ->
    let ind = indent line in
    let t = String.strip line in
    if ind = 0 then (
      flush_pad ();
      flush_core ();
      match String.lsplit2 t ~on:':' with
      | Some ("name", v) -> name := String.strip v; section := ""
      | Some ("irq_mask", v) ->
        let vs = String.strip v in
        if not (String.is_empty vs) then irq_mask := vs :: !irq_mask;
        section := "irq_mask"
      | Some ("timestamp", v) ->
        ts_kv := parse_inline_map v @ !ts_kv;
        section := "timestamp"
      | Some ("pads", _) -> section := "pads"
      | Some ("cores", _) -> section := "cores"
      | _ -> section := "")
    else
      match !section with
      | "irq_mask" ->
        if String.is_prefix t ~prefix:"-" then
          irq_mask := String.strip (String.drop_prefix t 1) :: !irq_mask
      | "timestamp" -> (
        match String.lsplit2 t ~on:':' with
        | Some (k, v) -> ts_kv := (String.strip k, String.strip v) :: !ts_kv
        | None -> ())
      | "pads" ->
        if ind = 2 then (
          flush_pad ();
          match String.lsplit2 t ~on:':' with
          | Some (pn, v) -> cur_pad := Some (String.strip pn, parse_inline_map v)
          | None -> ())
        else (
          match !cur_pad, String.lsplit2 t ~on:':' with
          | Some (pn, kv), Some (k, v) ->
            cur_pad := Some (pn, (String.strip k, String.strip v) :: kv)
          | _ -> ())
      | "cores" ->
        if String.is_prefix t ~prefix:"-" then (
          flush_core ();
          let after = String.strip (String.drop_prefix t 1) in
          match String.lsplit2 after ~on:':' with
          | Some (k, v) -> cur_core := [ String.strip k, String.strip v ]
          | None -> ())
        else if ind = 4 then (
          match String.lsplit2 t ~on:':' with
          | Some ("pins", v) ->
            sub_section := "pins";
            cur_pins := parse_inline_map v @ !cur_pins
          | Some ("vars", v) ->
            sub_section := "vars";
            cur_vars := parse_inline_map v @ !cur_vars
          | Some (k, v) ->
            sub_section := "";
            cur_core := (String.strip k, String.strip v) :: !cur_core
          | None -> ())
        else if ind >= 6 then (
          match String.lsplit2 t ~on:':' with
          | Some (k, v) ->
            let k, v = String.strip k, String.strip v in
            if String.equal !sub_section "pins" then cur_pins := (k, v) :: !cur_pins
            else if String.equal !sub_section "vars" then cur_vars := (k, v) :: !cur_vars
          | None -> ())
      | _ -> ());
  flush_pad ();
  flush_core ();
  let ts_cfg =
    if List.is_empty !ts_kv then None
    else
      let get k = List.Assoc.find !ts_kv ~equal:String.equal k in
      let en = get "enabled" |> Option.value_map ~default:0 ~f:parse_bool in
      let presc_code =
        match get "prescaler" |> Option.map ~f:parse_int with
        | None | Some 1 -> 0
        | Some 6 -> 1
        | Some 60 -> 2
        | Some 600 -> 3
        | Some p -> failf "invalid timestamp prescaler: %d (expected 1, 6, 60, or 600)" p
      in
      Some ((en land 1) lor ((presc_code land 0x3) lsl 1))
  in
  { profile_name = !name
  ; irq_mask_names = List.rev !irq_mask
  ; ts_cfg
  ; pads = List.rev !pads
  ; cores = List.rev !cores
  }

let build_bundle (profile_path : string) : bundle =
  let prof = load_profile profile_path in
  let dir = dirname profile_path in
  let irq_mask =
    if List.mem prof.irq_mask_names "all" ~equal:String.Caseless.equal then
      List.fold prof.cores ~init:0 ~f:(fun acc c -> acc lor (1 lsl c.core_id))
    else
      List.fold prof.cores ~init:0 ~f:(fun acc c ->
        if List.mem prof.irq_mask_names c.core_name ~equal:String.equal then
          acc lor (1 lsl c.core_id)
        else acc)
  in
  let pad_csrs =
    List.map prof.pads ~f:(fun p ->
      let idx = lookup_assoc pad_out_map p.pad_name "output pad" in
      let sig_idx = (p.pad_core * 3) + lookup_assoc sig_offset_map p.pad_sig "pad sig" + 1 in
      let drv = lookup_assoc drive_mode_map p.pad_drive "drive mode" in
      let inv = if p.pad_inv then 1 else 0 in
      let byte = (sig_idx land 0x1F) lor ((drv land 0x3) lsl 5) lor (inv lsl 7) in
      Isa.Csr_global.pad_cfg_base + idx, byte)
  in
  let global_csrs =
    (Isa.Csr_global.irq_mask, irq_mask)
    :: (match prof.ts_cfg with
        | Some v -> [ Isa.Csr_global.ts_cfg, v ]
        | None -> [])
    @ pad_csrs
  in
  let cores =
    List.map prof.cores ~f:(fun c ->
      let src_path = join_path dir c.program_path in
      let src = Stdio.In_channel.read_all src_path in
      let res = assemble ~vars:c.vars src in
      let rx_sel =
        Option.value_map c.pin_rx ~default:0 ~f:(fun p -> lookup_assoc pad_in_map p "input pad")
      in
      let aux_sel =
        Option.value_map c.pin_aux ~default:0 ~f:(fun p -> lookup_assoc pad_in_map p "input pad")
      in
      let pin_in_sel = (rx_sel land 0xF) lor ((aux_sel land 0xF) lsl 4) in
      let csrs = setup_to_csrs res.setup @ [ Isa.Csr_core.pin_in_sel, pin_in_sel ] in
      { core_id = c.core_id
      ; core_name = c.core_name
      ; csrs
      ; words = res.words
      ; side_bits = res.setup.side_bits
      })
  in
  { name = prof.profile_name; global_csrs; cores }

let bundle_to_json (b : bundle) : string =
  let pairs_json ps =
    ps
    |> List.map ~f:(fun (k, v) -> Printf.sprintf "\"0x%02x\": \"0x%02x\"" k v)
    |> String.concat ~sep:", "
  in
  let cores_json =
    b.cores
    |> List.map ~f:(fun c ->
      let ws =
        Array.to_list c.words
        |> List.map ~f:(Printf.sprintf "\"0x%04x\"")
        |> String.concat ~sep:", "
      in
      Printf.sprintf
        "    {\"id\": %d, \"name\": %S, \"side_bits\": %d, \"csrs\": {%s}, \"words\": [%s]}"
        c.core_id c.core_name c.side_bits (pairs_json c.csrs) ws)
    |> String.concat ~sep:",\n"
  in
  let start_mask =
    List.fold b.cores ~init:0 ~f:(fun acc c -> acc lor (1 lsl c.core_id))
  in
  Printf.sprintf
    "{\n  \"name\": %S,\n  \"start_mask\": %d,\n  \"global_csrs\": {%s},\n  \"cores\": [\n%s\n  ]\n}\n"
    b.name start_mask (pairs_json b.global_csrs) cores_json
