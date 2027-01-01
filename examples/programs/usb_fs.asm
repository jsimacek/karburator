; ============================================================================
; Full-Speed USB (12 Mbps) Packet Transmitter — HS_PHY Mode 10 (USB)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - 12 Mbps = 5 clk cycles per bit (0.00% bit-rate error).
;   - HS_PHY runs directly off the undivided clk (clk_div = 0) and uses
;     phy.bit_div = 5 for its internal bit-time counter.
;
; Pin mapping (assigned in the profile YAML):
;   tx_d    -> USB D+ (3-state differential drive when diff_tx=true)
;   side[0] -> USB D- (complementary to D+, driven SE0 during EOP)
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   bit_div      - clk cycles per USB bit (5 = 12 Mbps FS @ 60 MHz, 40 = LS)
;   idle_timeout - clk cycles of bus idle before RX ends a frame (38 ≈ 7.6 bit)
;   diff_tx      - true to drive complementary D+/D- pair (3-state diff drive)
; ============================================================================

.param bit_div = 5
.param idle_timeout = 8
.param diff_tx = true

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 0              ; no inline side-set bits (HS_PHY drives D+/D-)
.clk_div 0                ; undivided 60 MHz tick for fast loop polling
.exec hs_phy=true         ; enable per-core HS_PHY hardware framer
.buffer tx_only           ; allocate full 16x9b buffer for host->core TX data

; USB PHY mode:
;   mode=usb      -> NRZI line coding + 6-ones bit-stuffing + SE0/J EOP
;   crc=crc16     -> append USB CRC-16 automatically on TX EOF
;   lsb_first     -> USB transmits least-significant bit first
.phy mode=nrzi_space stuff=ones crc=crc16 lsb_first=true bit_div=$bit_div idle_timeout=$idle_timeout diff_tx=$diff_tx

; --- Main loop --------------------------------------------------------------
loop:
    PHY_TX                ; if TX buffer non-empty: send NRZI + stuff + CRC-16 + SE0/J EOP
    WAIT_PHY              ; stall until the active TX frame completes (no-op if idle)
    JMP loop              ; immediately check for the next queued TX frame
