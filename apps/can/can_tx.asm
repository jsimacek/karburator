; ============================================================================
; CAN 1 Mbps Frame Transmitter — HS_PHY Mode 11 (CRC-15 + Arb-Loss)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - 1 Mbps = 60 clk cycles per bit (bit_div=60).
;   - HS_PHY runs directly off the undivided clk (clk_div = 0).
;
; Pin mapping (assigned in the profile YAML):
;   tx_d  -> CAN_TX (open-drain or external transceiver TXD)
;   rx_in -> CAN_RX (physical bus readback for hardware arbitration check)
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   bit_div      - clk cycles per CAN bit (60 = 1 Mbps @ 60 MHz, 120 = 500 kbps)
;   idle_timeout_bits - bit-times of idle before EOF/IFS (7 recessive bits)
;   arb_loss     - true to abort TX and latch STATUS.ARB_LOST on collision
; ============================================================================

.param bit_div = 60
.param idle_timeout_bits = 7
.param arb_loss = true

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 0              ; no inline side-set bits
.clk_div 0                ; undivided 60 MHz tick for fast arbitration response
.exec hs_phy=true         ; enable per-core HS_PHY hardware framer
.cond status=arb_lost     ; `JMP STATUS` branches when STATUS.ARB_LOST is set
.buffer split             ; split buffer: TX frames in, ARB_LOST status events out

; CAN PHY mode:
;   mode=nrz   -> NRZ + 5-same bit-stuffing + optional bus arbitration check
;   crc=crc15  -> append CAN CRC-15 automatically on TX EOF
.phy mode=nrz stuff=same crc=crc15 arb_loss=$arb_loss bit_div=$bit_div idle_timeout_bits=$idle_timeout_bits

; --- Main loop --------------------------------------------------------------
loop:
    PHY_TX                ; if TX buffer non-empty: send NRZ + stuff + CRC-15 + arb-loss
    WAIT_PHY              ; stall until frame completes or aborts on arb loss
    JMP STATUS arb_lost   ; branch if hardware detected arbitration loss
    JMP loop              ; otherwise wait for next TX frame

arb_lost:
    PUSH NOBLOCK CTL 0    ; push {1, STATUS} event so host sees ARB_LOST bit
    IRQ 1                 ; notify host via uo_out[4] / IRQ_PENDING
    JMP loop              ; return to loop for retry or next frame
