; ============================================================================
; 10BASE-T Ethernet (10 Mbps) Packet Receiver — HS_PHY Mode 01 (Manchester)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - 10 Mbps = 6 clk cycles per full bit (bit_div=6 for Manchester RX recovery).
;   - HS_PHY runs directly off the undivided clk (clk_div = 0).
;
; Pin mapping (assigned in the profile YAML):
;   rx_in -> RX (from comparator / external loopback from TX_P)
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   bit_div      - clk cycles per full Manchester bit (6 = 10 Mbps @ 60 MHz)
;   idle_timeout_bits - bit-times of idle before TP_IDL/EOF (3 bit-times -> 18 clk @ bit_div=6)
; ============================================================================

.param bit_div = 6
.param idle_timeout_bits = 3

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 0              ; no inline side-set bits (RX-only core)
.clk_div 0                ; undivided 60 MHz tick for low-latency IRQ wakeup
.exec hs_phy=true         ; enable per-core HS_PHY hardware deframer
.buffer rx_only           ; allocate full 16x9b buffer for core->host RX data

; 10BASE-T PHY mode:
;   mode=manch -> Manchester decoding + TP_IDL end-of-frame detection
;   lsb_first  -> Ethernet receives least-significant bit first
.phy mode=manch lsb_first=true bit_div=$bit_div idle_timeout_bits=$idle_timeout_bits

; --- Main loop --------------------------------------------------------------
loop:
    PHY_RX                ; wait for first edge, decode Manchester until TP_IDL
    WAIT_PHY              ; stall until EOF + STATUS trailer pushed to RX buffer
    IRQ 1                 ; raise IRQ so host drains RX frame via BUF_RD
    JMP loop              ; re-arm immediately for the next incoming packet
