; 10BASE-T Ethernet TX (HS_PHY Mode 01, Manchester @ 10 Mbps)
; Pin mapping:
;   tx_d    = TX_P (3-state diff drive via crossbar DRIVE_MODE=11)
;   side[0] = TX_N (driven by HS_PHY while busy)
; PHY_CFG0..3, EXEC_CFG, and MEM_CFG are set in the profile JSON.

.side_bits 0

loop:
    PHY_TX               ; returns immediately if TX buffer empty; else Manchester TX until EOF
    WAIT_PHY             ; stall until TP_IDL completes
    IRQ 1                ; notify host that frame transmission finished
    JMP loop
