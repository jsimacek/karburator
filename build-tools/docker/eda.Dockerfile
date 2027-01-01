FROM ghcr.io/librelane/librelane:3.1.0rc1

# Single EDA image for LibreLane, verification (iverilog/verilator/cocotb/sby),
# and official Tiny Tapeout precheck (klayout/yosys/gdstk).
RUN pip3 install --no-cache-dir --break-system-packages \
      cocotb==2.1.0 pytest gdstk pyyaml \
 && ln -sf "$(command -v yosys)" /usr/local/bin/yowasp-yosys

ENV HOME=/tmp \
    PDK=ihp-sg13cmos5l

# Runtime user is always set to the invoking host user via --user "$(id -u):$(id -g)".
WORKDIR /workspace
