; ============================================================================
; Full-Speed USB (12 Mbps) Packet Receiver — HS_PHY Mode 10 (USB)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - 12 Mbps = 5 clk cycles per bit (5-tick DPLL sampling in HS_PHY RX).
;   - HS_PHY runs directly off the undivided clk (clk_div = 0) and uses
;     phy.bit_div = 5 for its internal bit-time recovery.
;
; Pin mapping (assigned in the profile YAML):
;   rx_in  -> USB D+ (from differential receiver or loopback from TX D+)
;   aux_in -> USB D- (required when se0_eof=true to detect true D+=0/D-=0 SE0)
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   bit_div      - clk cycles per USB bit (5 = 12 Mbps FS @ 60 MHz, 40 = LS)
;   idle_timeout_bits - bit-times of idle before fallback EOF (8 -> 40 clk @ bit_div=5)
;   se0_eof      - true to terminate RX on real SE0 (D+=0 & D-=0 on rx/aux)
; ============================================================================

.param bit_div = 5
.param idle_timeout_bits = 8
.param se0_eof = false

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 0              ; no inline side-set bits (RX-only core)
.clk_div 0                ; undivided 60 MHz tick for low-latency IRQ wakeup
.exec hs_phy=true         ; enable per-core HS_PHY hardware deframer
.buffer rx_only           ; allocate full 16x9b buffer for core->host RX data

; USB PHY mode:
;   mode=usb      -> NRZI decode + bit-unstuffing + edge-timeout / SE0 EOP
;   crc=crc16     -> verify USB CRC-16 (SW compares raw CRC0..3 against 0xB001)
;   lsb_first     -> USB receives least-significant bit first
.phy mode=nrzi_space stuff=ones crc=crc16 lsb_first=true bit_div=$bit_div idle_timeout_bits=$idle_timeout_bits se0_eof=$se0_eof dpll=true

; --- Main loop --------------------------------------------------------------
loop:
    PHY_RX                ; wait for first edge, decode NRZI + unstuff + CRC-16 until EOF
    WAIT_PHY              ; stall until payload + EOF/STATUS trailer are pushed to RX buffer
    IRQ 1                 ; notify host via uo_out[4] / IRQ_PENDING to drain via BUF_RD
    JMP loop              ; re-arm immediately for the next incoming USB packet
