FROM ocaml/opam:debian-12-ocaml-5.2

USER opam
WORKDIR /workspace

RUN opam update && opam install -y \
    dune \
    base \
    stdio \
    hardcaml \
    ppx_hardcaml \
    ppx_jane \
    hardcaml_waveterm \
  && opam clean -a -c -s --logs \
  && chmod -R a+rX /home/opam/.opam

ENV HOME=/tmp \
    OPAMROOT=/home/opam/.opam \
    DUNE_BUILD_DIR=/cache/dune

# Runtime user is always set to the invoking host user via --user "$(id -u):$(id -g)".
ENTRYPOINT ["opam", "exec", "--"]
