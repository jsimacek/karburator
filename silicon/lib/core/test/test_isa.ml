open Base
open Stdio
open Karburator_isa

let () =
  (* Exhaustive encode <-> decode round-trip across all opcodes, sd, oper *)
  let count = ref 0 in
  List.iter Isa.Opcode.all ~f:(fun op ->
    for sd = 0 to 31 do
      for oper = 0 to 255 do
        let w = Isa.encode_word ~op ~sd ~oper in
        let op', sd', oper' = Isa.decode_word w in
        assert (Isa.Opcode.equal op op');
        assert (sd = sd');
        assert (oper = oper');
        Int.incr count
      done
    done);
  assert (!count = 65536);
  assert (Isa.Qspi_op.read_dummy_bytes = 2);
  printf "PASS: test_isa (%d/65536 exhaustive round-trips)\n" !count
