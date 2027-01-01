## How it works

**Karburator** is a multi-protocol programmable I/O and PHY emulator ASIC targeting **Tiny Tapeout IHP `ihp-sg13cmos5l`** (`8×4` tiles, `60 MHz` system clock).

### High-level architecture
- **8 programmable 16-bit PIO cores** organized as 4 `core_pair` instances, each with an attached, bypassable **HS_PHY**.
- **1 KB on-chip hard SRAM** (`8× RM_IHPSG13_1P_64x16_c2`, one per core) for instruction memory (IMEM), with optional 2-way pair chaining (`64` or `128` instructions).
- **Flexible TX/RX circular buffers** shared per pair (each entry is 9 bits: `{ctrl, byte}`): split (`16/16`), TX-only (`32/0`), RX-only (`0/32`), or borrowed up to `64` bytes within a pair.
- **4-bit full-duplex async QSPI slave host interface** (`qspi_slave_async.v` + Gray-pointer `qspi_cdc_fifo.v`, decoupled from `clk`, SDC-constrained to **`40 MHz` SDR** / `20 MB/s` each way; practical RP2350 PIO target `30 MHz` SDR = `15 MB/s` each way) with `IRQ` (`uo[4]`) and `RDY` (`uo[5]`).
- **12-pin crossbar** mapping each core's `tx_d`, `side[1:0]`, and `oe` onto `uio[7:0]` and `uo[7:6]`, with free input fan-out from `uio[7:0]` and `ui[7:6]` to every core's `rx_in`/`aux_in`.
- **Shared 16-bit timestamp counter (`TS`)** readable by any core via `MOV r, TS` with prescalers `1`, `6`, `60`, or `600` (`16.7 ns`, `100 ns`, `1 µs`, or `10 µs` at `60 MHz`).

### HS_PHY modes & configuration
Each core attaches an `hs_phy` block enabled by `EXEC_CFG[7] = 1` and configured through `PHY_CFG0..3` (`0x14–0x17`):

| `PHY_CFG0[1:0]` | Mode | Key Features | Typical `BIT_DIV` (`PHY_CFG1`) |
| :---: | :--- | :--- | :--- |
| `00` | Bypass / Raw | Pure PIO bit-banging | — |
| `01` | 10BASE-T Ethernet | Manchester TX/RX, `TP_IDL` edge-timeout EOF, `NLP` (`PHY_SPECIAL 0`) | `3` (20 MHz half-bit) |
| `10` | USB | NRZI + bit-stuffing, `SE0` EOP, on-chip CRC-16 (`0xA001`) | `5` (12 Mbps FS) |
| `11` | CAN | NRZ + bit-stuffing, on-chip CRC-15 (`0x4599`), `ARB_LOSS_EN` abort | `60` (1 Mbps) |

- **`PHY_CFG0`:** `[1:0] MODE`, `[2] CRC_EN`, `[3] CRC_TYPE` (`0`=CRC-16, `1`=CRC-15), `[4] ARB_LOSS_EN`, `[5] LSB_FIRST`, `[7:6] STUFF_CFG` (`00`=auto, `01`=off, `10`=ones×6, `11`=same×5)
- **`PHY_CFG1`:** `BIT_DIV` (in `60 MHz` cycles)
- **`PHY_CFG2`:** `RX_IDLE_TO` (edge-timeout in `60 MHz` cycles; defaults to `12` if `0`)
- **`PHY_CFG3`:** `[0] INV_TX`, `[1] INV_RX`, `[2] DIFF_TX_EN`, `[3] J_POL`, `[5:4] CRC_POLY_EXT` (`01`=CRC-32 IEEE, `10`=CRC-32C, `11`=CRC-32/MPEG-2), `[6] SE0_EOF_EN` (uses `aux_in` for true `D+=0, D-=0` USB `SE0` EOF)

### QSPI command protocol & packet framing
`CS_N` low delimits each burst (`2` `SCLK` cycles per byte, high nibble first). The 2-byte command header (`Byte 0`: `[7:5] OPCODE | [4:2] CORE_ID | [1:0] SUB`, `Byte 1`: `PARAM/ADDR`) simultaneously returns a 16-bit live status snapshot (`{IRQ_PENDING[7:0], ERR_STATUS[7:0]}`) on `DOUT[3:0]`.

> **Read turnaround (`qspi_slave_async`):** Commands that read back from the `60 MHz` domain (`BUF_RD`, `BUF_XFER`, `CSR_RD`) require **2 dummy turnaround bytes** (`Byte 2–3`, ignored on `DOUT`) after `Byte 1` while `Byte 1` completes the async `u_rx_cdc` → `60 MHz` → `u_tx_cdc` → 2-FF Gray sync round-trip. Data begins on **`Byte 4`** and streams back-to-back with zero extra dummy bytes.

| Opcode | Command | Description |
| :---: | :--- | :--- |
| `000` | `POLL` | Returns 16-bit `IRQ`/`ERR` snapshot only. |
| `001` | `BUF_WR` | Streams payload bytes into `CORE_ID` TX buffer; `SUB[1]=1` appends `{1, Byte 1}` (default `0x80` = `EOF`) on `CS_N` rise. |
| `010` | `BUF_RD` | `Byte 1` = `MAX_LEN` (`0` = full frame/buffer). After 2 dummy turnaround bytes, returns 1-byte header `{EOF, LEN[6:0]}`, `LEN` payload bytes, plus `STATUS` trailer if `EOF=1`. |
| `011` | `BUF_XFER` | Simultaneous full-duplex `BUF_WR` (`TX_LEN = Byte 1`) and `BUF_RD` on `CORE_ID` (2 dummy turnaround bytes before RX response). |
| `100` | `IMEM_WR` | Auto-incrementing 16-bit LE instructions from word address `Byte 1` (`0..63`) into `CORE_ID` SRAM (ignored while running). |
| `101` | `CSR_WR` | Auto-incrementing byte writes from `ADDR = Byte 1` (`SUB[0]=0` global, `SUB[0]=1` per-core `CORE_ID`). |
| `110` | `CSR_RD` | Auto-incrementing byte reads from `ADDR = Byte 1` (`SUB[0]=0` global, `SUB[0]=1` per-core `CORE_ID`); first data byte arrives on `Byte 4` after 2 dummy turnaround bytes. |
| `111` | `CTRL` | Atomic mask op on `Byte 1`: `SUB=00` START (`PC=0` prefetch), `01` STOP, `10` FLUSH, `11` IRQ/ERR CLR. |

### 16-bit PIO ISA & toolchain
- **Encoding:** `[15:13] OP | [12:8] SIDE/DELAY | [7:0] OPERANDS` (for `JMP`, `[12:11] SIDE/DLY | [10:8] COND | [7:0] ADDR`). Fixed `SIDE_BITS ∈ {0, 1, 2}` from `EXEC_CFG[1:0]`.
- **8 Opcode classes:** `000 JMP`, `001 WAIT`, `010 IN`, `011 OUT`, `100 PUSH/PULL`, `101 MOV` (incl. `~`, `::` bitrev, `BSWAP`, and `TS` source), `110 SET` (incl. `IRQ`, `TIMEOUT`), `111 PHY/SYS` (`PHY_TX`, `PHY_RX`, `PHY_CRC`, `PHY_SPECIAL`, `SYS`, `WAIT_PHY`, `NOP`, `HALT`).
- **Assembler (`tools/asm.py`):** Assembles self-contained `.asm` programs under `examples/programs/` — supports labels, `.define`, `.org`, `.side_bits`, `side V`, `[D]`, `--disasm`, **core setup pragmas** (`.clk_div`, `.tick_hz`, `.timeout`, `.irq_wm`, `.buffer`, `.exec`, `.cond`, `.phy`), and **parameterization** (`.param NAME [= DEFAULT]` with `$name` / `${name}` substitution via `string.Template`).
- **Profile bundler (`python3 -m tools.profile`):** Combines concise YAML profiles under `examples/profiles/` (pin wiring, `irq_mask`, `timestamp`, and optional `vars:` / explicit overrides) with self-documenting `.asm` programs into QSPI-ready CSR + IMEM bundles. Precedence: `.asm` pragma default ← profile `vars:` ← explicit profile field.

### CSR register map (byte offsets)

**Global (`SUB[0] = 0`):**

| Offset | Name | Access | Description |
| :---: | :--- | :---: | :--- |
| `0x00` | `CHIP_ID` | RO | `0x46` (`'F'`) |
| `0x01` | `CHIP_REV` | RO | `0x01` |
| `0x02` | `CORE_RUN` | RW | Per-core run enable mask |
| `0x03` | `IRQ_STATUS` | RO/W1C | Pending IRQs (`irq_status \| core_buf_irq`) |
| `0x04` | `IRQ_MASK` | RW | Enables driving `uo[4]` (`irq`) |
| `0x05` | `ERR_STATUS` | RO/W1C | Sticky error flags (`IMEM_WR` while running, TX push when full) |
| `0x06` | `PAD_SYNC_EN_L` | RW | Per-pad 2-FF input sync enable for `uio[7:0]` (default `0xFF`) |
| `0x07` | `PAD_SYNC_EN_H` | RW | Per-pad 2-FF input sync enable for `ui_in[7:6]` (`[1:0]`, default `0x03`) |
| `0x08` | `TS_CFG` | RW | `[0] EN`, `[2:1] PRESCALER` (`0`:÷1, `1`:÷6, `2`:÷60, `3`:÷600), `[3] TS_CLR` (W1C, host-only) |
| `0x0A–0x0B` | `TS_L` / `TS_H` | RO | 16-bit global timestamp (`TS_H` latched on `TS_L` read) |
| `0x10–0x19` | `PAD_CFG[0..9]` | RW | Output crossbar (`uio[0..7]`, `uo[6..7]`): `[7] INV`, `[6:5] DRIVE_MODE`, `[4:0] PIN_SEL` |

**Per-Core (`SUB[0] = 1`):**

| Offset | Name | Access | Description |
| :---: | :--- | :---: | :--- |
| `0x00` | `EXEC_CFG` | RW | `[1:0] SIDE_BITS`, `[2] IN_SHIFT_DIR`, `[3] OUT_SHIFT_DIR`, `[4] AUTOPUSH`, `[5] AUTOPULL`, `[6] JMP_PIN_SEL`, `[7] HS_PHY_EN` |
| `0x01` | `COND_CFG` | RW | `[2:0] STATUS_SEL`, `[3] WAIT_EDGE_EN`, `[7:4] SHIFT_THRESH` |
| `0x02` | `PIN_IN_SEL` | RW | `[7:4] AUX_SEL`, `[3:0] RX_SEL` (`0..7`=`uio[0..7]`, `8`=`ui[6]`, `9`=`ui[7]`) |
| `0x03` | `MEM_CFG` | RW | `[0] BUF_SPLIT`, `[1] BUF_DIR`, `[2] BUF_BORROW`, `[3] IMEM_CHAIN` |
| `0x04–0x05` | `CLK_DIV_L` / `H` | RW | 16-bit clock divider (`N - 1`) |
| `0x06` | `TIMEOUT` | RW | Edge-timeout threshold |
| `0x07` | `PC_DBG` | RO | Current 8-bit PC |
| `0x08` | `IRQ_WM` | RW | Buffer IRQ watermark |
| `0x09` | `STATUS` | RO | `[7] CTL/EOF`, `[6] ABORT`, `[5] CRC_ERR`, `[4] ARB_LOST`, `[3] TIMEOUT`, `[2] OVERRUN`, `[1] PHY_BUSY`, `[0] BUF_FLAG` (`TX_FULL`/`RX_EMPTY`; `RX_EMPTY\|TX_FULL` in `split` mode) |
| `0x0A–0x0B` | `TX_FREE` / `RX_USED` | RO | Live buffer free/used byte counts |
| `0x0C–0x13` | `X`, `Y`, `ISR`, `OSR` | RW/RO | 16-bit core scratch/shift registers (LE pairs) |
| `0x14–0x17` | `PHY_CFG0..3` | RW | `HS_PHY` configuration |

## How to test

1. **RTL cocotb smoke test** (`test/test.py`, PDK-free behavioral SRAM model):
   ```bash
   cd test
   make -B
   ```
   Verifies `CHIP_ID`/`CHIP_REV`, `PHY_CFG` readback, `MEM_CFG` buffer split modes (`16/16`, `32/0`, `0/32`), and `X`/`Y`/`ISR`/`OSR` CSR access.

2. **Profile-driven end-to-end tests** (`test/test_{spi,uart,i2c,eth10b_4x,usb_fs,ts_capture,lab_bench}.py`, sharing `test/qspi_helpers.py`):
   ```bash
   cd test
   make -B COCOTB_TEST_MODULES=test_spi,test_uart,test_i2c,test_eth10b_4x,test_usb_fs,test_ts_capture,test_lab_bench
   ```
   Loads YAML profiles, assembles their `.asm` programs, configures Karburator over QSPI (with 2 dummy turnaround bytes on reads), exercises pin loopback/open-drain/fan-out/collision/`SE0` EOP behavior, and verifies received bytes, timestamps, and status flags.

3. **Targeted Verilog unit testbenches** (run directly with `iverilog`/`vvp`):
   - `test/hs_phy_tb.v`: `HS_PHY` modes (10BASE-T, USB, CAN, CRC-15/16/32 IEEE/32C/MPEG-2, stuffing, `SE0` EOF) — `17/17` pass.
   - `test/qspi_cdc_fifo_tb.v`: Gray-pointer async FIFO across 4 clock ratios — `4/4` pass.
   - `test/qspi_slave_async_tb.v`: async QSPI command suite (2-dummy-byte read turnaround) — `7/7` pass.
   - `test/karburator_tb.v`: full-system Core 0 → `uio[0]` → Core 1 loopback and framing/IRQ/status.

## External hardware

A host controller with a **4-bit QSPI** master connected to:
- `ui[3:0]`: `qspi_io_in[3:0]`
- `ui[4]`: `qspi_sclk`
- `ui[5]`: `qspi_cs_n`
- `uo[3:0]`: `qspi_io_out[3:0]`
- `uo[4]`: `irq`
- `uo[5]`: `rdy`

Protocol signals connect to `uio[7:0]` (`proto_io[7:0]`), `ui[7:6]` (`proto_in[1:0]`), and `uo[7:6]` (`proto_out[1:0]`).

### External physical-layer extensions (by protocol)

Tiny Tapeout exposes standard **3.3 V CMOS digital I/O** with no on-chip analog comparators, pull-ups, or line drivers. The table below lists the external components needed to connect each protocol to a real physical bus (versus digital-only bench loopback):

| Protocol | Karburator Pin Mode | External Hardware Needed (Real Bus) | Digital Loopback / Notes |
| :--- | :--- | :--- | :--- |
| **UART** | `push_pull` TX, digital RX | None for 3.3 V TTL; optional `RS-232`/`RS-485` transceiver for legacy levels | Direct wire |
| **SPI** | `push_pull` (`SIDE_BITS=2`: `MOSI`/`SCLK`/`CS_N`), digital `MISO` | None (3.3 V CMOS); optional level shifter for 1.8 V / 5 V targets | Direct wire |
| **I2C** | `open_drain` (`SDA`, `SCL`) | **External pull-ups** (`2.2–4.7 kΩ` to `3.3 V`) | Pull-ups required even for loopback |
| **1-Wire / PS/2** | `open_drain` | **External pull-up** (`4.7 kΩ` to `3.3 V`); 5 V level shifter for legacy PS/2 | Pull-up required |
| **JTAG / SWD** | `push_pull` / `open_drain` (`SWDIO`) | None for 3.3 V targets; optional `22–33 Ω` series damping / 1.8 V shifter | Direct wire |
| **CAN (≤ 1 Mbps)** | `open_drain` or `push_pull` `TX`, bus readback `RX` | **3.3 V CAN transceiver** (e.g. `SN65HVD230`) + **`120 Ω` termination** at bus ends | Wired-AND pull-up works for logic-only test |
| **USB LS/FS (1.5 / 12 Mbps)** | `core_oe` 3-state `D+`/`D-` (`J`/`K`/`SE0`) | **`22–33 Ω` series resistors** on `D+`/`D-`, **`1.5 kΩ` pull-up** (`D+` FS / `D-` LS) to `3.3 V`, optional ESD clamp (`USBLC6-2SC6`) | Optional external diff comparator improves host RX margin |
| **10BASE-T Ethernet (10 Mbps)** | `core_oe` 3-state `TX_P`/`TX_N`, 1-pin `RX` | **TX:** `10–22 Ω` series resistors + **1:1 Ethernet magnetics / pulse transformer** (`100 Ω` link termination). **RX:** **offset-biased differential comparator** (~`200–300 mV` squelch) driving single-ended `RX` so idle holds `0` while passing 100 ns NLPs. | Direct `TX_P → RX` wire works for digital loopback |

### Digital front-end workarounds (SW / PIO)

For features not hardwired in the current digital front end, host software (RP2350) or PIO microcode can emulate them as follows:

- **10BASE-T preamble/SFD alignment (host SW):** `ST_RX_WAIT` locks onto the first active edge, so an incoming frame can lock 180° out of phase (bitwise-inverted) or bit-shifted. Post-`EOF`, the host scans the captured buffer for the `0x55...0xD5` preamble+SFD across both normal and bitwise-inverted alignments (and shifts bits if needed). For loopback tests, starting frames with LSB=`0` locks cleanly on the 1st half-bit.
- **Glitch / debounce filtering (PIO):** For slower or open-drain protocols (`I2C`, `1-Wire`, `PS/2`, `UART`), microcode can sample `rx_in` multiple times across consecutive ticks (`IN`/`JMP PIN`) and require agreement before accepting a transition.
- **Long timeouts / break / bus-reset detection (PIO):** Chain a `JMP X--` loop counter around the 8-bit hardware `TIMEOUT` timer (max `4.25 µs` at `60 MHz`) to detect arbitrarily long idle/break intervals (`UART` break, `1-Wire` reset, `USB` bus reset).
- **`SE0` detection (`D+ == 0 && D- == 0`, PIO):** Map `D+` to `rx_in` and `D-` to `aux_in` via `PIN_IN_SEL` and poll both pins between packets when `HS_PHY` is idle.

*(Hardware-only items not emulable in SW/PIO: a **2-FF `rx_in` synchronizer** for metastability protection and a mid-frame **edge-resync DPLL** inside `hs_phy.v` `ST_RX_BIT` for ±100 ppm clock drift over long 10–12 Mbps frames.)*
