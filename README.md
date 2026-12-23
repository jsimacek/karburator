![](../../workflows/gds/badge.svg) ![](../../workflows/docs/badge.svg) ![](../../workflows/test/badge.svg) ![](../../workflows/fpga/badge.svg)

# Karburator: Multi-Protocol Emulator ASIC

**Karburator** is a programmable, multi-protocol I/O and high-speed PHY emulator ASIC targeting **Tiny Tapeout IHP `ihp-sg13cmos5l`** (`8×4` tiles, `60 MHz` system clock, **no `TopMetal1`/`TopVia1`**).

Instead of dedicating fixed silicon to a single peripheral, Karburator pairs **8 uniform 16-bit PIO cores** with attached **HS_PHY** hardware assist (Manchester, NRZI/NRZ bit-stuffing, CRC-15/16, arbitration-loss detection), **1 KB of hard SRAM** (`8× RM_IHPSG13_1P_64x16_c2`), flexible shared circular buffers, a **12-pin crossbar**, and a **4-bit full-duplex QSPI** host interface (`7.5 MB/s` each way @ `15 MHz`).

- **[Tiny Tapeout Datasheet (ISA, QSPI, CSRs, HS_PHY, External PHYs)](docs/info.md)**
- **[Architecture & Design Document](docs/DESIGN.md)**
- **[Synthesis & Hardening Notes](docs/SYNTHESIS_NOTES.md)**

---

## Key Specifications

| Feature | Detail |
| :--- | :--- |
| **Process / Footprint** | IHP `ihp-sg13cmos5l`, `8×4` tiles (`1724.16 × 710.64 µm`), `Metal4` PDN (no `TopMetal1`/`TopVia1`) |
| **System Clock** | `60 MHz` (exact `÷3` for 10BASE-T half-bit, `÷5` for FS-USB, `÷60` for CAN/1-Wire, `÷521` for 115200 UART) |
| **Compute** | `8` uniform 16-bit PIO cores (4 `core_pair`s), 2-stage fetch/execute pipeline, 8-bit PC |
| **Instruction Memory** | `8× RM_IHPSG13_1P_64x16_c2` hard SRAM (`64` words/core, optional `128`-word pair chaining) |
| **Data Buffers** | `16 × 16×9b` FF circular buffers (split `16/16`, `32/0`, `0/32`, or pair-borrowed `64 B`) with in-band EOF/STATUS tag |
| **HS_PHY Assist** | 10BASE-T Manchester, USB NRZI + stuffing + CRC-16, CAN NRZ + stuffing + CRC-15 + `ARB_LOSS_EN` |
| **Host Interface** | 4-bit full-duplex QSPI (`ui[5:0]`, `uo[5:0]`), 60 MHz oversampling CDC, `IRQ`/`RDY` |
| **Protocol I/O** | `12` pins (`uio[7:0]`, `ui[7:6]`, `uo[7:6]`), single-owner output crossbar + free input fan-out |
| **Timestamping** | Shared 16-bit `TS` counter (`MOV r, TS`), prescalers `1 / 6 / 60 / 600` (`16.7 ns – 10 µs`) |

---

## Included Protocol Programs & Profiles

Microcode (`examples/programs/*.asm`) is **rate-independent and reusable**. Board pinout, `CLK_DIV` / `tick_hz`, buffer modes, and `HS_PHY` settings live in human-readable YAML profiles (`examples/profiles/*.yaml`).

| Profile | Cores | Pins | Description |
| :--- | :---: | :---: | :--- |
| [`eth10b_4x.yaml`](examples/profiles/eth10b_4x.yaml) | `8/8` | `12/12` | **4× concurrent full-duplex 10BASE-T** (`40 Mbps` each way, 67% of QSPI budget) |
| [`lab_bench.yaml`](examples/profiles/lab_bench.yaml) | `8/8` | `12/12` | **One-Chip Lab Bench:** `2×` 10BASE-T + FS-USB + CAN + I2C + UART-RX concurrently |
| [`ts_capture.yaml`](examples/profiles/ts_capture.yaml) | `6/8` | `9/12` | **Timestamped cross-protocol capture:** 10BASE-T + UART + SPI + shared 16-bit `TS` (`16.7 ns`) |
| [`uart_115200.yaml`](examples/profiles/uart_115200.yaml) | `2/8` | `2/12` | Standalone UART 8N1 TX + RX (`115200` baud, pure PIO) |
| [`spi_10m.yaml`](examples/profiles/spi_10m.yaml) | `1/8` | `4/12` | Single-core SPI Master Mode 0 (`10 MHz` SCLK, `SIDE_BITS=2`) |
| [`i2c_100k.yaml`](examples/profiles/i2c_100k.yaml) | `1/8` | `2/12` | I2C Standard-Mode (`100 kHz`) open-drain master + ACK sample |

Reusable programs: `eth10b_tx.asm`, `eth10b_rx.asm`, `usb_fs.asm`, `can_tx.asm`, `uart_tx.asm`, `uart_rx.asm`, `spi_master.asm`, `i2c_master.asm`, `ts_capture.asm`.

---

## Quickstart

### Assemble & inspect a program
```bash
python3 tools/asm.py examples/programs/spi_master.asm -f lst
python3 tools/asm.py --disasm 0x6001 0x4801 --side-bits 2
```

### Bundle a YAML profile into QSPI-ready CSR + IMEM JSON
```bash
python3 -m tools.profile --summary examples/profiles/eth10b_4x.yaml
python3 -m tools.profile examples/profiles/lab_bench.yaml -o /tmp/lab_bench.json
```
*(No external dependencies required; `python3 -m tools.profile` uses PyYAML when installed and falls back to its built-in YAML subset parser.)*

### Run cocotb simulations
```bash
cd test
make -B                                     # smoke test (test/test.py)
make -B COCOTB_TEST_MODULES=test_spi,test_uart,test_i2c,test_eth10b_4x,test_ts_capture,test_lab_bench
```

---

## Repository Layout

```text
src/                  Synthesizable Verilog RTL & LibreLane config (config.json, pdn_cfg_flat.tcl)
tools/                asm.py (16-bit PIO assembler/disassembler) & profile.py (YAML bundler)
examples/programs/    Reusable, rate-independent .asm microcode
examples/profiles/    Standalone & concurrent multi-core YAML profiles
test/                 cocotb tests (test.py, qspi_helpers.py, test_*.py) & Verilog testbenches
docs/                 Datasheet (info.md), DESIGN.md, SYNTHESIS_NOTES.md
```
