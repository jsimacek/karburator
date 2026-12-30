; ============================================================================
; 10BASE-T Ethernet (10 Mbps) Packet Transmitter — HS_PHY Mode 01 (Manchester)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - 10 Mbps Manchester = 20 MHz half-bit transitions = 3 clk cycles/half-bit.
;   - HS_PHY runs directly off the undivided clk (clk_div = 0) with bit_div=3.
;
; Pin mapping (assigned in the profile YAML):
;   tx_d    -> TX_P (3-state diff drive when diff_tx=true)
;   side[0] -> TX_N (complementary to TX_P, driven by HS_PHY while busy)
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   bit_div      - clk cycles per Manchester half-bit (3 = 10 Mbps @ 60 MHz)
;   idle_timeout - clk cycles of idle before TP_IDL/EOF (18 = 3 bit times)
;   diff_tx      - true to drive complementary TX_P/TX_N differential pair
; ============================================================================

.param bit_div = 3
.param idle_timeout = 18
.param diff_tx = true

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 0              ; no inline side-set bits (HS_PHY drives TX_P/TX_N)
.clk_div 0                ; undivided 60 MHz tick for fast loop polling
.exec hs_phy=true         ; enable per-core HS_PHY hardware framer
.buffer tx_only           ; allocate full 16x9b buffer for host->core TX data

; 10BASE-T PHY mode:
;   mode=10base_t -> Manchester encoding + TP_IDL end-of-frame pulse
;   lsb_first     -> Ethernet transmits least-significant bit first
.phy mode=10base_t lsb_first=true bit_div=$bit_div idle_timeout=$idle_timeout diff_tx=$diff_tx

; --- Main loop --------------------------------------------------------------
loop:
    PHY_TX                ; if TX buffer non-empty: send Manchester frame until EOF
    WAIT_PHY              ; stall until TP_IDL finishes
    IRQ 1                 ; notify host that frame transmission finished
    JMP loop              ; immediately check for the next queued TX frame
