FROM ghcr.io/librelane/librelane:3.1.0rc1

# librelane:3.1.0rc1 already ships yosys, sby, klayout (CLI + Python),
# iverilog, verilator, and PyYAML. Add the yowasp-yosys alias for TT precheck.
RUN mkdir -p /usr/local/bin && ln -sf "$(command -v yosys)" /usr/local/bin/yowasp-yosys

ENV HOME=/tmp \
    PDK=ihp-sg13cmos5l

# Runtime user is always set to the invoking host user via --user "$(id -u):$(id -g)".
WORKDIR /workspace
