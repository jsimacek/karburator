# Karburator: Multi-Protocol Emulator ASIC Design Document

> **Status:** Living Architecture & Exploration Document (Pre-RTL / Pre-Tapeout)  
> **Target Process:** Tiny Tapeout IHP 130nm (`ihp-sg13cmos5l` / `ihp-sg13g2`), `8x4` tile grid (`32` tiles, `1724.16 µm × 710.64 µm`)  
> **Host Controller:** RP2350 (Tiny Tapeout demo board)  
> **Target Shuttle:** March 2027 (Submission deadline: Jan 18, 2027)

---

## 1. Design Goal

Build a programmable, competition-grade multi-protocol emulator ASIC capable of concurrently emulating low-, medium-, and high-speed protocols—including **UART, SPI, I2C, JTAG, SWD, PS/2, 1-Wire, CAN (up to 1 Mbps), Low/Full-Speed USB (1.5 / 12 Mbps), and 10BASE-T Ethernet (10 Mbps)**—while leaving post-tapeout programmability for custom or fault-injection protocols.

---

## 2. Converged Architectural Directions

### 2.1 Host Interface & Pin Budget (Option B: Hybrid 4-Bit Full-Duplex QSPI)
* **Host Bus (12 pins dedicated):**
  * `ui_in[3:0]` = `QSPI_DIN[3:0]` (Host $\rightarrow$ ASIC)
  * `ui_in[4]` = `QSPI_SCLK` (~15 MHz target)
  * `ui_in[5]` = `QSPI_CS_N`
  * `uo_out[3:0]` = `QSPI_DOUT[3:0]` (ASIC $\rightarrow$ Host)
  * `uo_out[4]` = `IRQ` (active when any RX FIFO / status needs service)
  * `uo_out[5]` = `RDY` (flow-control / wait-state indicator)
  * **Bandwidth:** **7.5 MB/s full-duplex** (7.5 MB/s TX + 7.5 MB/s RX simultaneously @ 15 MHz).
* **Protocol I/O Pins (12 pins remaining):**
  * `uio[7:0]`: **8 bidirectional** pins (ideal for USB `D+/D-`, I2C `SDA/SCL`, SWD `SWDIO/SWCLK`, PS/2, 1-Wire, CAN).
  * `ui_in[7:6]`: **2 fixed inputs** (ideal for UART `RX`, SPI `MISO`, JTAG `TDO`, 10BASE-T `RX`).
  * `uo_out[7:6]`: **2 fixed outputs** (ideal for UART `TX`, SPI `SCLK/MOSI`, 10BASE-T `TX_P/TX_N`).

### 2.2 System Clocking
* Fixed **`60 MHz`** system clock supplied by RP2350 on `clk`:
  * Exact `6×` cycles/bit for 10BASE-T (10 Mbps) / `3×` per 20 MHz Manchester half-bit.
  * Exact `5×` cycles/bit for FS-USB (12 Mbps: `0.00%` TX error; `5`-tick DPLL RX sampling), allowing `10BASE-T` and `FS-USB` to run concurrently with a single STA corner and guaranteed `4×` QSPI oversampling (`15 MHz` `SCLK`).

### 2.3 Hardware CRC Offloading Policy
* **Ethernet CRC-32:** **Dropped from ASIC.** RP2350 computes TX FCS and verifies RX FCS post-`EOF` in software/DMA (saves ~0.5–1.5 tiles across 4 ports and simplifies PHY-assist FSMs).
* **Shared CRC-15/16 Block:** **Kept in HS PHY-Assist** (~16 FFs + ~50 gates per HS core) for strict sub-microsecond wire-turnaround compliance:
  * **FS-USB:** 540 ns `ACK`/`NAK` turnaround requires on-chip RX CRC-16 validation (and TX CRC-16 generation for `DATA0/DATA1`).
  * **CAN (1 Mbps):** 1 µs active `ACK` slot requires on-chip RX CRC-15 validation.

### 2.4 Instruction Memory (IMEM) Technology
* **Current Preference:** **Plain `8× RM_IHPSG13_1P_64x16_c2`** hard SRAM macros (1 per core, **`3.18` tiles raw** total), with **optional 2-way pair-only bank-chaining** (`Core 2k` ↔ `Core 2k+1`, **`64` or `128` instr**) so a core can borrow its paired neighbor's 64-instr bank via a single 16-bit 2:1 mux (`PC[6]` selects local vs. partner SRAM; flat **8-bit PC** preserved in the ISA for software-compatible upgrade to `8× 1P_256x16`). Matches the exact pair boundary of circular buffer borrowing. SW contract: a donor core whose IMEM/buffer is lent out must remain stopped (starting it is undefined).
  * **Verified PDK size (`1P_64x16_c2`):** `236.8 µm × 64.36 µm` = **15,240 µm² (~0.40 tiles raw)** per macro.
  * **Verified slow-corner timing:** `A_CLK -> A_DOUT` $\approx$ **5.0–5.3 ns** (`1.08V, 125°C`), leaving >11 ns at 60 MHz.
  * **Architectural implication:** 1-cycle synchronous read (`A_DLY = 1'b1`) requires a **2-stage Fetch/Execute pipeline** (or deterministic 1-cycle bubble on taken branches). Zero multi-core contention and zero cache-miss jitter.
* **Upgrade Path:** **`8× RM_IHPSG13_1P_256x16_c2_bm_bist`** (`236.8 µm × 118.78 µm` = **~0.73 tiles raw** each, **`5.88` tiles raw** total) if there is a concrete reason and budget (`+2.70` tiles raw for 4× capacity, zero bank-chaining needed).
* **Ruled Out:** Shared `2P` macros (`4× 2P_256x16` = `6.01` tiles raw > `8× 1P_256x16` with half the capacity) and 16-macro schemes (`16× 1P_64x16` = `6.37` tiles raw; `8×64 + 8×256` = `9.06` tiles raw).

### 2.5 Configurable PHY Pin-Encoding & RX Squelch
Rather than hardwiring a single external 10BASE-T/PHY circuit, output encoding and RX idle/squelch detection will be **runtime-configurable** per core/port:
* **2-Pin Output Driver Mode:**
  * **Standard / Open-Drain:** independent `OUT` + `OE` per pin (UART, SPI, I2C, JTAG, SWD, 1-Wire, CAN).
  * **3-State Differential (`TX_P`, `TX_N`):** `00` = `0 V` idle, `10` = `+`, `01` = `−` (drives passive 10BASE-T magnetics directly, and maps to USB `D+`/`D-` `J`/`K`/`SE0`).
  * **Data + Enable (`TX`, `TX_EN`):** `TX` carries data and `TX_EN` gates active vs. idle for external transceivers/drivers.
* **RX Squelch / Idle Detection:**
  * **Default 1-Pin `RX` Mode (3 pins/port: `TX_P, TX_N, RX`):** an external offset-biased comparator (~200–300 mV offset) holds `RX` steady at idle (`0`) without chatter while preserving 100 ns NLPs; the ASIC detects `TP_IDL` / End-of-Frame via a **programmable edge-timeout** (`> 150–200 ns` with no transition).
  * **Configurable:** programmable timeout duration (also reusable for UART break, USB `SE0`, 1-Wire reset), wake-edge/idle polarity, and optional external squelch-pin gating.

### 2.6 Core Concurrency Model: Split `TX` / `RX` Cores
* **Chosen Direction:** **Split `TX` and `RX` onto separate cores** (1 core = 1 direction for full-duplex protocols like 10BASE-T).
  * Preserves a simple single-PC RP2040-PIO-like FSM with zero multithreading or polling hazards.
  * Keeps per-core PHY-assist half-duplex (reusable datapath across TX/RX; USB FS and CAN are half-duplex anyway).
  * Keeps PIO microcode directly in the loop for custom protocols and fault injection.
  * Unused direction buffers are reclaimed via configurable circular buffer allocation (see Section 2.8).

### 2.7 Core Count & Attached Parameterized `HS_PHY`
* **Current Preference:** **8 cores** with **`HS_PHY` physically attached to each core** (plus a runtime bypass bit for raw PIO/bit-banging).
  * **Why attached instead of pooled:** The `Core ↔ HS_PHY` boundary is a wide, timing-sensitive internal bus (~30–40 signals: data, `valid`/`ready`, `EOF`, CRC, timeout, mode regs), whereas each compact half-duplex `HS_PHY` is only ~`0.4–0.5` tiles. A `Core ↔ HS_PHY` crossbar (`8↔4` or `8↔6`) would spend ~`0.5–1.0+` tiles and add heavy routing congestion—eating most or all of any PHY area savings—while `HS_PHY ↔ Pins` is already routed through the narrow 12-pin crossbar.
  * **Target & Trim Order (via compile-time flags):** Design one parameterized core (`HAS_HS_PHY`, with optional `HAS_TX_ENC` / `HAS_RX_DEC` / `HAS_CRC15_16` sub-flags).
    1. **Default target:** `8 uniform HS-PHY` cores (~`21–24.5` tiles, ~`65–77%` of die). Zero allocation asymmetry; matches `4×` full-duplex 10BASE-T (8 cores, 12/12 pins).
    2. **First fallback (if P&R gets tight):** `6 HS + 2 Std` or `4 HS + 4 Std` via `HAS_HS_PHY = 0` on 2 or 4 instances—keeps every HS core **bidirectional** for USB/CAN and saves ~`0.8–2.0` tiles with zero redesign.
    3. **Last-resort micro-trim:** `4 TX-only + 4 RX-only` only if `4×` full-duplex 10BASE-T is needed and short by ~`0.5–1` tile (sacrifices half-duplex USB/CAN flexibility).

### 2.8 Data Buffers: Uniform Configurable Circular Buffers
* **Current Preference:** **`16 × 16×9b` FF banks** (**2 banks/core**: `Bank A` + `Bank B`; 8 data + 1 control/`EOF`/err tag, ~`0.41` tiles/bank, ~`6.9–7.1` tiles incl. local muxing/pointers) operating as **flat bank-addressed circular buffers** with **optional neighbor borrowing** (mirroring IMEM bank-chaining), rather than a variable-size pool, cascaded FIFOs, or a global crossbar.
  * **Per-core dual mode (~`10–12` extra FFs/core vs. single `32 B` buffer):**
    * **Combined mode (`1 × 32 B`, single `dir`):** For split full-duplex protocols (e.g., `4×` 10BASE-T TX + RX). `Bank A + B` form one flat 5-bit circular buffer (`rd/wr_ptr[4:0]`).
    * **Split mode (`2 × 16 B`, `A = TX`, `B = RX`):** For half-duplex single-core protocols (**FS-USB, CAN, I2C, SWD, 1-Wire, PS/2**). One core handles both directions with **zero cross-core latency** for `540 ns` USB `ACK` or `1 µs` CAN `ACK`—staying strictly **1R1W** per bank with no port conflicts.
  * **Pair-only neighbor borrowing (power-of-2 depths):** Each pair (`Core 2k` ↔ `Core 2k+1`) shares **`4` banks (`64 B` max)** with strictly local muxing and pure bit-wrap pointers (**`16 B` / `32 B` / `64 B`** — no wrap comparators; e.g., **`32 B TX + 32 B RX`** for bursty half-duplex **FS-USB** or **`64 B`** single-direction). Keeps layout uniform for hierarchical reuse. *(Full-pool crossbar cost of `~0.8–1.4` tiles is avoided.)*
  * **Circular buffer advantages:** Zero ripple latency on empty reads, exact byte count (`IRQ` watermarks / drain lengths), and 1-cycle atomic flush.
  * **Compact fallback (if P&R/area is tight):** `8 × 16×9b` (`1` bank/core, ring-borrow, ~`3.5–3.7` tiles, saves `~3.4` tiles; `32 B`/active core during `2×` 10BASE-T, `16 B`/core during `4×`).

### 2.9 QSPI Wire Protocol, Framing & Register Map
* **Framing & CDC:** `CS_N` low delimits variable-length bursts (`2` `SCLK` cycles = `1` byte, high nibble first). **2-byte command header** (`Byte 0`: `[7:5] OPCODE`, `[4:2] CORE_ID`, `[1:0] SUB/FLAGS`; `Byte 1`: `ADDR/OFFSET/PARAM`). While receiving the header, `DOUT[3:0]` simultaneously shifts out a **16-bit live status snapshot** (`IRQ_PENDING[7:0]`, `ERR_FLAG[7:0]`). `uo_out[4]` (`IRQ`) notifies the host while idle so polling is unnecessary. Because `clk = 60 MHz` is `4×` faster than `SCLK` (~15 MHz), `SCLK`, `CS_N`, and `DIN[3:0]` are oversampled directly in the `60 MHz` domain via a **2-FF synchronizer + edge detector** (no separate `SCLK` clock tree or async FIFO); `uo_out[5]` (`RDY`) stays high when ready and pulls low on `BUF_WR` buffer-full / stall backpressure so the host can gate byte pacing.
* **Opcode Set (3-bit):**
  * `000` `POLL`: returns 16-bit snapshot only.
  * `001` `BUF_WR`: dense 8-bit TX stream to `CORE_ID`; `SUB[1] = 1` appends `{1, CTRL}` (`Byte 1`, default `0x80` = `EOF`) on `CS_N` rise.
  * `010` `BUF_RD`: `Byte 1` = `MAX_LEN` (`0` = full available frame/buffer, `1..127` = host cap); returns 1-byte header + dense RX payload (+ `STATUS` trailer if `EOF=1`).
  * `011` `BUF_XFER`: simultaneous full-duplex `BUF_WR` (`DIN`) + `BUF_RD` (`DOUT`) on `CORE_ID`. `Byte 1` carries `TX_LEN` (`0..127` natural count) so `DIN` stops accepting bytes cleanly when `N_TX < N_RX` (`SUB[1] = 1` appends default `{1, EOF}` after `TX_LEN` bytes); `DOUT` emits `0x00` idle pad after `LEN` (+ `STATUS`) if `N_TX > N_RX`.
  * `100` `IMEM_WR`: 16-bit LE instructions auto-incrementing from word `ADDR = Byte 1` (`0..63`), always targeting `CORE_ID`'s own SRAM bank independently of chaining (for 128-instr chained programs, the host loads `0..63` to `2k` and `64..127` to `2k+1`; ignored while `CORE_RUN[CORE_ID] = 1`).
  * `101` `CSR_WR` / `110` `CSR_RD`: auto-incrementing bytes from `ADDR = Byte 1` (`SUB[0] = 0` global, `SUB[0] = 1` per-core `CORE_ID`).
  * `111` `CTRL`: atomic operation on `CORE_MASK = Byte 1` (`SUB = 00` START w/ `PC=0` prefetch, `01` STOP, `10` FLUSH, `11` IRQ/ERR CLR).
* **9-Bit Tag Transport (Dense 8-bit Burst Framing, Option B1):** Preserves full **7.5 MB/s** payload density and byte-aligned RP2350 DMA (vs. 12-bit/3-nibble entries dropping throughput to `5.0 MB/s`):
  * **9-Bit In-Band Control/Status (`bit[8]`):** `bit[8] = 0` is a dense payload byte; `bit[8] = 1` marks an in-band **`STATUS`/control byte** (avoids lookahead on streaming RX where `EOF`/`CRC_ERR` is only known *after* the last byte is pushed, prevents sticky-`ERR` smearing across back-to-back frames, and supports rich TX markers like `EOF`/`ABORT`/`BREAK`/`SE0`/`NLP`).
  * **TX (`BUF_WR`):** `SUB[1] = 1` appends an in-band `{1, CTRL}` byte after the final payload byte before `CS_N` rises (e.g. `EOF`/`EOP`).
  * **RX (`BUF_RD`):** Prepends a **1-byte burst header** (`[7] EOF`, **`[6:0] LEN` = natural byte count `0..127`**, easily covering `0..64` incl. status-only frames with `EOF=1, LEN=0` and empty reads with `EOF=0, LEN=0`), streams `LEN` dense 8-bit payload bytes, and appends the **1-byte `STATUS` trailer** when `EOF = 1` (zero buffer lookahead; zero CSR pre-poll).
  * **Unified 8-Bit `STATUS` Vector** (shared identically by RX `{1, STATUS}` trailer, `STATUS` CSR `0x09`, `IN STATUS`, `WAIT STATUS`, and `JMP STATUS_COND`): `[7] CTL (EOF)`, `[6] ABORT`, `[5] CRC_ERR`, `[4] ARB_LOST`, `[3] TIMEOUT`, `[2] OVERRUN`, `[1] PHY_BUSY`, `[0] BUF_FLAG` (`TX_FULL`/`RX_EMPTY`).
* **Register Map (Byte Offsets, Even-Aligned 16-Bit Pairs):**
  * **Global (`SUB[0] = 0`):**
    * `0x00–0x03` **Chip & Run:** `0x00` `CHIP_ID` (RO), `0x01` `CHIP_REV` (RO), `0x02` `GLOBAL_CFG` (RW), `0x03` `CORE_RUN` (RW)
    * `0x04–0x07` **IRQ & Error:** `0x04` `IRQ_STATUS` (RO/W1C), `0x05` `IRQ_MASK` (RW), `0x06` `ERR_STATUS` (RO/W1C), `0x07` *(reserved)*
    * `0x08–0x0B` **Timestamp:** `0x08` `TS_CFG` (RW: `[0]` enable, `[2:1]` prescaler, `[3]` W1C host-only `TS_CLR`), `0x09` *(reserved)*, `0x0A–0x0B` `TS_L`/`TS_H` (RO, latched on `TS_L` read)
    * `0x10–0x19` **Crossbar:** `PAD_CFG[0..9]` (RW: `uio[0..7]`, `uo_out[6..7]`)
  * **Per-Core (`SUB[0] = 1`):**
    * `0x00–0x07` **Execution & Timing:** `0x00` `EXEC_CFG` (`[1:0] SIDE_BITS`, `[2] IN_SHIFT_DIR`, `[3] OUT_SHIFT_DIR`, `[4] AUTOPUSH`, `[5] AUTOPULL`, `[6] JMP_PIN_SEL`, `[7] HS_PHY_EN`), `0x01` `COND_CFG` (`[2:0] STATUS_SEL`, `[3] WAIT_EDGE_EN`, `[7:4] SHIFT_THRESH`), `0x02` `PIN_IN_SEL` (`[7:4] AUX_SEL`, `[3:0] RX_SEL`), `0x03` `MEM_CFG` (`[0] BUF_SPLIT`, `[1] BUF_DIR`, `[2] BUF_BORROW`, `[3] IMEM_CHAIN`), `0x04–0x05` `CLK_DIV_L`/`H` (`N-1`), `0x06` `TIMEOUT`, `0x07` `PC_DBG` (RO)
    * `0x08–0x0F` **Buffers & Status:** `0x08` `IRQ_WM`, `0x09` `STATUS` (RO), `0x0A` `TX_FREE` (RO), `0x0B` `RX_USED` (RO), `0x0C–0x0F` `X`/`Y` (16-bit LE RW)
    * `0x10–0x1F` **Shift Regs & `HS_PHY`:** `0x10–0x13` `ISR`/`OSR` (16-bit LE RO), `0x14–0x17` `PHY_CFG0..3`, `0x18–0x1F` *(spare)*

### 2.10 Collision Detection & Instruction-Readable Timestamp
* **Open-Drain Collision / Arbitration Detection (HW):** On `uio[7:0]`, a core's `rx_in` always taps the physical pad even while driving `oe`. In `HS_PHY` mode, an optional `arb_loss_en` check compares transmitted recessive bits (`oe = 0`) against sampled `rx_in` — aborting TX and setting sticky `ARB_LOST` / `ERR` with zero software latency (for CAN `1 µs` arbitration; I2C/1-Wire handle this naturally via PIO branching).
* **Global Timestamp Counter (ISA-Readable):** A single shared free-running **`16-bit` counter (`TS`)** with a **2-bit prescaler** (`÷1` = `16.7 ns`, `÷6` = `100 ns`, `÷60` = `1 µs`, `÷600` = `10 µs` at `60 MHz`, rollover `1.09 ms`–`655 ms`) is readable directly by any core via `MOV r, TS` (~`0.1–0.2` tiles for the shared counter + read mux). Microcode chooses what to timestamp (SFD, edge, ACK, fault, EOF) and pushes `TS` bytes into the RX circular buffer when needed (giving FIFO ordering with zero tearing and zero area/buffer overhead when timestamping is unused).

### 2.11 16-Bit Unified ISA & `HS_PHY` Boundary
* **Programmer's Model:** Flat `8-bit` PC (`0–255`), 2-stage Fetch/Execute pipeline (`A_DLY = 1'b1`, deterministic 1-cycle bubble on taken `JMP`), **`16-bit` `X` / `Y`** scratch/loop registers (hold full `TS` values directly), `16-bit` `ISR` / `OSR` shift registers, `TS` (RO global counter), and unified `8-bit` `STATUS`.
* **Instruction Format & Shared `[12:8]` `[side-set / delay]` Field:** `[15:13] OP (3b) | [12:8] SIDE/DELAY (5b) | [7:0] OPERANDS (8b)`. Fixed `SIDE_BITS ∈ {0, 1, 2}` configured per core in `EXEC_CFG` (**no `SIDE_OPT` enable bit**, preserving delay bits and keeping `JMP` compatible with 2 side-set pins): `0` side bits → `5b` delay (`0..31`); `1` side bit → `1b` `side[0]` + `4b` delay (`0..15`); `2` side bits → `2b` `side[1:0]` + `3b` delay (`0..7`).
  * **Exception for `JMP` (`8-bit` PC):** `[15:13] = 000 | [12:11] SIDE/DLY (2b) | [10:8] COND (3b) | [7:0] ADDR (8b)` (`0..255`). Supports `0/1/2` side-set bits with `0..2b` delay.
* **Canonical 3-Bit Register Codes (`000–111`):**
  * `000` `PINS` (`rx_in` on `IN`/`MOV` read; `tx_d` on `MOV` write / `OUT` 1b; `{oe, side[1:0], tx_d}` on `OUT`/`SET` 4b)
  * `001` `X`, `010` `Y`
  * `011` `NULL` (`IN`/`OUT`/`MOV`) / `OE` (`SET`)
  * `100` `AUX` (`IN` `aux_in`) / `EXEC` (`OUT`/`MOV` write) / `TS` (`MOV` read) / `IRQ` (`SET` `IRQ_STATUS[id]=imm[0]`)
  * `101` `STATUS` (`IN`/`MOV` read) / `OE` (`OUT`/`MOV` write) / `TIMEOUT` (`SET` `timer_en=imm[0]`)
  * `110` `ISR`, `111` `OSR` (`PC` on `OUT`)
* **8 Opcode Classes (`[15:13]`):**
  * `000` `JMP`: `[10:8] COND` (`always, !X, X--, !Y, Y--, X!=Y, PIN [via JMP_PIN_SEL], STATUS_COND [via STATUS_SEL]`), `[7:0] ADDR`.
  * `001` `WAIT`: `[7] POL`, `[6:5] SRC` (`RX_IN, AUX_IN, STATUS, TIMEOUT`), `[4:0] IDX` (`IDX[0]=1` edge mode when `WAIT_EDGE_EN=1`; `IDX[2:0]` bit index for `STATUS`).
  * `010` `IN`: `[7:5] SRC` (canonical), `[4:0] CNT` (`1..16`, `0` = 16).
  * `011` `OUT`: `[7:5] DST` (canonical), `[4:0] CNT` (`1..16`, `0` = 16).
  * `100` `PUSH/PULL`: `[7] DIR` (`0=PUSH, 1=PULL`), `[6] IF_F/E`, `[5] BLK`, `[4] CTL` (`CTL=1` pushes `{1, STATUS}` or `{1, SUB, 4'b0}`; `PULL` updates `STATUS.CTL` from `entry[8]`), `[3:0] SUB`.
  * `101` `MOV`: `[7:5] DST` (canonical), `[4:3] OP` (`none, ~, bitrev, bswap`), `[2:0] SRC` (canonical).
  * `110` `SET`: `[7:5] DST` (canonical), `[4:0] IMM5`.
  * `111` `PHY/SYS`: `[7:5] SUB` (`PHY_TX, PHY_RX, PHY_CRC, PHY_SPECIAL, SYS [oper[1]=CLR_STATUS], WAIT_PHY, NOP, HALT`), `[4:0] ARG5`.
* **`HS_PHY` Boundary (`111`):** Microcode owns orchestration (when to transmit, reading `TS`, pushing timestamps/events, reacting to `ARB_LOST`/`CRC_ERR`/`TIMEOUT`, `ACK`/`NAK` branching); `HS_PHY` executes `PHY_TX` (enc + optional CRC-15/16 + `arb_loss_en`), `PHY_RX` (dec + edge-timeout/`EOP` + CRC check), `PHY_CRC`, and `PHY_SPECIAL` (preamble/SFD, NLP, USB `SE0`/`J`/`K`). With `HS_PHY` bypassed, cores run pure PIO bit-banging.

### 2.12 12-Pin Crossbar & Drive Modes (Draft Direction)
* **Pin Inventory:** `uio[7:0]` (8 bidir, supporting open-drain / 3-state / collision readback), `uo_out[7:6]` (2 output-only), `ui_in[7:6]` (2 input-only) → **10 output-capable** and **10 input-capable** pads.
* **Mapping Topology:** **Single owner per output pad** (at most 1 core signal drives a given physical pad; no internal multi-core wired-AND by default) with **free input fan-out** (multiple cores may tap any input-capable pad simultaneously). Each core exposes **3 outputs** (`tx_d`, `side[0]`, `side[1]`) plus `core_oe` routed directly to `pad_oe` in 3-state mode — covering SPI w/ `CS_N`, JTAG (`TDI`/`TCK`/`TMS`), and `10BASE-T` (`TX_P`/`TX_N`/`TX_EN`) on a single core.
* **1-Byte-Per-Pad Output Mux:** Each of the 10 output-capable pads has a `25:1` mux (`Disabled/Hi-Z` + `8 × 3` core outputs) packed into a single byte config: `[7] INV` (kept — 1 XOR gate/pad for polarity/diff-swap), `[6:5] DRIVE_MODE` (`00` Hi-Z, `01` Push-pull, `10` Open-drain `out=0, oe=~sig`, `11` Core `oe`), `[4:0] PIN_SEL`. Reset/disabled default: **`uio_oe = 0`**.
* **Readback Invariant:** `rx_in` always taps the physical pad (`uio_in[i]` / `ui_in[i]`) regardless of `oe`, ensuring collision/arbitration checks (`CAN`, `I2C`, `1-Wire`, `USB`) always observe external bus state. Input side uses **`2` inputs per core** (`rx_in` + `aux_in`/squelch), each a `10:1` mux over `{uio_in[7:0], ui_in[7:6]}` packed into 1 byte/core (`[7:4] AUX_SEL`, `[3:0] RX_SEL`).
* *(Note: Multi-core open-drain wired-AND on a single `uio` pad is deferred; jumperless 2-node on-chip emulation can wire two pads externally if needed.)*

### 2.13 Per-Core Clock Dividers / Baud Generation (Draft Direction)
* **Plain `16-bit` Integer `CLK_DIV` (`1..65536`, stored as `N-1`):** 2 CSR bytes/core (`CLK_DIV_L`/`H`), zero jitter, no fractional accumulator. Covers `60 MHz` down to `915 Hz` (with microcode delay / `JMP X--` handling slower rates such as `300` baud or `16 ms` NLP pulses).
* **Protocol Fit:** At `60 MHz`, `10BASE-T` half-bit (`÷3`), `FS-USB` (`÷5`), `LS-USB` (`÷40`), `CAN` (`÷60`), `I2C` (`÷600/150/60`), and `1-Wire` `1 µs` (`÷60`) divide cleanly. `UART` uses `1×` bit-time (`WAIT` + mid-bit delay) with only `0.16%` error at `115200` (`÷521`) and `921600` (`÷65`). `HS_PHY` runs straight off `clk` with edge-sync.

### 2.14 2-Stage SRAM Pipeline & QSPI Boot Sequence (Draft Direction)
* **Full-Rate `60 MHz` Fetch:** SRAM reads (`A_DLY = 1'b1`, 1-cycle synchronous) run on the system `clk` rather than the divided `clk_en` tick. Sequential instructions and not-taken `JMP` execute with **0 bubbles**; stalls (`WAIT`, `delay`, `PHY_BUSY`, buffer-full/empty) hold `PC` and `IR` with **0 bubbles** on resume.
* **Taken `JMP` Bubble Mitigation:** A taken `JMP` has a deterministic 1-cycle `clk` bubble (squashes the speculatively fetched `PC + 1`). Because fetch runs at `60 MHz`, this bubble is **completely hidden** whenever `CLK_DIV ≥ 2` or `[delay] ≥ 1` — only visible in `CLK_DIV = 1`, `[delay] = 0` raw bit-bang loops (no loop cache needed).
* **QSPI Boot / `IMEM_WR` (1P SRAM):** On `rst_n` / `ena` low, `CORE_RUN = 8'h00`, `uio_oe = 0`, `PC = 0`. While `CORE_RUN[i] = 0`, `IMEM_WR` muxes SRAM addr/data/we to QSPI (writes while running are ignored and optionally flag `ERR`). After CSR setup, setting `CORE_RUN[mask]` via `CTRL` performs a **1-cycle prefetch of `PC = 0`** so all cores launched together start on the exact same cycle.

---

## 3. Open Exploration: Concurrent `10BASE-T` Scaling (`2×` to `4×` Full-Duplex)

Because **10BASE-T TX and RX are asynchronous** (a packet can arrive at any cycle while TX is active), splitting TX and RX onto separate PIO cores is the cleanest architecture. Running **2× 10BASE-T TX + 2× 10BASE-T RX** simultaneously requires **4 HS-PHY cores** and **6 protocol pins** in the default 3-pin configuration (`TX_P, TX_N, RX` per port, leaving **6 pins** free for other protocols; 4-pin or 2-pin external-PHY variants remain configurable).

* **Host Bandwidth Check (15 MHz 4-bit QSPI = `7.5 MB/s` / `60 Mbps` each way):**
  * `2× 10BASE-T TX + 2× RX` = `20 Mbps` each way = **33%** of QSPI.
  * `4× 10BASE-T TX + 4× RX` = `40 Mbps` each way = **67%** of QSPI (comfortable headroom).
  * `5× 10BASE-T TX` = `50 Mbps` = **83%** of QSPI (tight).
  * `8× 10BASE-T TX` = `80 Mbps` = **133%** of QSPI — **over budget** at 15 MHz (would require `~24–30 MHz` `QSPI_SCLK` + faster `clk` or async `SCLK` FIFO).
* **Output-Pin Ceiling (`10` output-capable pins: `uio[7:0]` + `uo_out[7:6]`; `ui_in[7:6]` are fixed inputs):**
  * **3-pin full-duplex (`TX_P, TX_N, RX`):** max **`4×` full-duplex ports** (`8` TX + `4` RX = **12/12 pins**, **8/8 cores**).
  * **2-pin diff TX (`TX_P, TX_N`):** max **`5×` TX ports** (`10/10` output pins).
  * **1-pin TX (external diff driver):** up to **`8×` TX ports** (`8/10` output pins, but QSPI-bandwidth-limited at 15 MHz).

### Core-Count Options Under Evaluation

| Option | Core Split | Remaining Cores During 2× 10BASE-T | Remaining Pins (of 12) | Est. Tile Usage | Notes |
| :--- | :--- | :---: | :---: | :---: | :--- |
| **A: 4 Cores** | `4 HS-PHY` | 0 | 6 (4 if 4-pin/port) | ~12–15 tiles (~40–47%) | 100% of cores used by 2× Ethernet. |
| **B: 6 Cores** | `4 HS-PHY + 2 Std` | **2 Std** (e.g., UART + I2C, or SPI + 1-Wire) | 6 (4 if 4-pin/port) | ~15–18 tiles (~47–55%) | Best routing headroom (~45% free die). |
| **C: 8 Cores (4+4)** | `4 HS-PHY + 4 Std` | **4 Std** (e.g., UART TX/RX + I2C + SWD) | 6 (4 if 4-pin/port) | ~19–22.5 tiles (~59–70%) | Clean 3-bit IDs (`0–7`), fallback via `HAS_HS_PHY`. |
| **D: 8 Cores (6+2)** | `6 HS-PHY + 2 Std` | **2 HS-PHY + 2 Std** (e.g., USB + CAN + I2C) | 6 (4 if 4-pin/port) | ~20–23.5 tiles (~62–73%) | First fallback from uniform via `HAS_HS_PHY`. |
| **E: 8 Uniform *(Target)*** | `8 HS-PHY` | **4 HS-PHY** (up to `4×` full-duplex 10BASE-T) | 6 (4 if 4-pin/port) | ~21–24.5 tiles (~65–77%) | Cleanest RTL/SW; verify routing around 8 SRAMs early. |

---

## 4. Gaps, TODOs & Open Questions

### Architecture & ISA
- [x] **QSPI Protocol & CSR Finalization:** Locked command framing, `BUF_RD` (`MAX_LEN`) / `BUF_XFER` (`TX_LEN` in `Byte 1`), `IMEM_WR`/`CTRL` sub-opcodes, aligned global (`0x00–0x19`) & per-core (`0x00–0x17`) CSR byte offsets/bitfields, `IRQ` pin + 16-bit snapshot model, and `60 MHz` oversampling CDC + `RDY`.
- [x] **9-Bit Tag & `BUF_RD` Header Framing:** Locked in-band `{1, STATUS}` control/status byte (`bit[8] = 1`) and 1-byte `BUF_RD` header (`[7] EOF`, `[6:0] LEN` natural count `0..127`, + 1-byte `STATUS` trailer when `EOF = 1`).
- [ ] **Circular Buffer P&R Check:** Confirm RP2350 QSPI `IRQ`/DMA latency margins and confirm `16 × 16×9b` fits cleanly in P&R (fallback: `8 × 16×9b` ring-borrow).
- [ ] **Core `HS_PHY` Validation:** Confirm whether **`8 uniform HS-PHY`** fits cleanly in LibreLane P&R alongside `8× 1P_64x16` SRAMs; keep `HAS_HS_PHY` fallback to `6+2` or `4+4` (and last-resort `4 TX-only + 4 RX-only` sub-flags).
- [x] **IMEM Bank-Chaining:** Locked **2-way pair-only chaining (`64` / `128` instr)** matching circular buffer pairs, with flat **8-bit PC** kept in the ISA.
- [x] **2-Stage SRAM Pipeline & Boot:** Locked full-rate `60 MHz` fetch (bubble hidden when `CLK_DIV ≥ 2` or `[delay] ≥ 1`), deterministic 1-cycle taken-`JMP` bubble, and `CTRL` 1-cycle prefetch launch after `IMEM_WR`.
- [x] **Unified ISA Finalization:** Locked 16-bit encoding (`[15:13] OP`, `[12:8]` fixed `0/1/2` side-set + delay with no `SIDE_OPT`, `JMP` `[10:8] COND` + `[7:0] ADDR`), all 8 opcode class layouts (`CTL` in `PUSH/PULL`), and `PHY/SYS` sub-commands.
- [x] **12-Pin Crossbar Details:** Locked **`2` inputs/core** (`rx_in` + `aux_in`, 1 byte/core) and kept per-pad **`INV` bit `[7]`**; P&R budget (`~0.8–1.2` tiles) to be confirmed during LibreLane smoke test.
- [x] **Timestamp Counter Details:** Locked shared **`16-bit` `TS`** counter with 2-bit prescaler (`÷1 / ÷6 / ÷60 / ÷600` at `60 MHz`), read via `MOV r, TS` and pushed through the circular buffer when needed (zero per-core `MBOX` overhead when unused).

### Physical Implementation (Tiny Tapeout / IHP `sg13cmos5l`)
- [x] **LibreLane SRAM Macro Integration:** Configured [src/config.json](../src/config.json) (`MACROS.RM_IHPSG13_1P_64x16_c2` with `pdk_dir::` GDS/LEF/Liberty corners, 4×2 floorplan aligned to `11.24 µm` `Metal4` PDN grid, `PDN_MACRO_CONNECTIONS` for `VDD!`/`VDDARRAY!`/`VSS!`, `CLOCK_PERIOD: 16.67`) and [info.yaml](../info.yaml) (`8x4`, `60 MHz`, `tt_um_karburator`).
- [x] **Early GDS / DRC / LVS Smoke Test:** 8-bank `RM_IHPSG13_1P_64x16_c2` smoke-test wrapper ([src/project.v](../src/project.v), [src/pdn_cfg.tcl](../src/pdn_cfg.tcl)) passed local LibreLane `80/80` (`60 MHz` 0 setup/hold violations, `0` KLayout DRC errors, `0` Netgen LVS errors, `0` antenna/IR-drop errors; `10.62%` total utilization leaving `1,086,249 µm²` for stdcells) and `iverilog` ([test/smoke_sram_tb.v](../test/smoke_sram_tb.v)). Push to GitHub Actions ([.github/workflows/gds.yaml](../.github/workflows/gds.yaml)) later to confirm `precheck` and `gl_test`.
- [ ] **Clocking & CDC:** Verify QSPI `SCLK` (~15 MHz, asynchronous or phase-shifted from RP2350) synchronization into the 60 MHz `clk` domain.

### Verification & Host Software
- [ ] **Testbench Suite (`test/`):** Port/build cocotb + Icarus Verilog tests covering QSPI host protocol, all protocol PHY-assist modes, and concurrent `2× 10BASE-T TX/RX` stress tests.
- [ ] **Assembler & RP2350 Driver:** Update assembler (`asm.py`) for the 2-stage pipeline / new ISA and draft RP2350 PIO QSPI driver + Ethernet FCS / USB token helpers.
