(lang dune 3.16)
(name karburator_hc)
(generate_opam_files true)

(package
 (name karburator_hc)
 (synopsis "Hardcaml v2 exploration for Karburator (isolated from src/)")
 (depends
  (ocaml (>= 5.1))
  dune
  base
  stdio
  hardcaml
  ppx_hardcaml
  ppx_jane
  hardcaml_waveterm))
