; Full-Speed USB 12 Mbps Packet TX/RX with On-Chip CRC-16 (HS_PHY Mode 10)
; Pin mapping:
;   tx_d    = D+ (3-state diff drive)
;   side[0] = D-
;   rx_in   = D+ readback
; PHY_CFG0..3, EXEC_CFG, and MEM_CFG are set in the profile JSON.

.side_bits 0

loop:
    PHY_TX               ; returns immediately if TX empty; else NRZI + stuff + CRC-16 + SE0/J EOP
    WAIT_PHY
    JMP loop
