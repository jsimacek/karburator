; CAN 1 Mbps Frame TX with On-Chip CRC-15 & Hardware Arb-Loss (HS_PHY Mode 11)
; Pin mapping:
;   tx_d    = CAN_TX (open-drain or transceiver TXD)
;   rx_in   = CAN_RX (physical bus readback for arbitration check)
; COND_CFG.STATUS_SEL=4 (ARB_LOST) and PHY_CFG0..3 are set in the profile JSON.

.side_bits 0

loop:
    PHY_TX               ; returns immediately if TX buffer empty; else NRZ + stuff + CRC-15 + arb-loss
    WAIT_PHY
    JMP STATUS arb_lost  ; COND_CFG.STATUS_SEL=4 checks STATUS.ARB_LOST
    JMP loop

arb_lost:
    PUSH NOBLOCK CTL 0   ; push {1, STATUS} event so host sees ARB_LOST bit
    IRQ 1
    JMP loop
