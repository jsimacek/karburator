; 10BASE-T Ethernet RX (HS_PHY Mode 01, Manchester @ 10 Mbps)
; Pin mapping:
;   rx_in   = RX (from comparator / loopback TX_P)
; PHY_CFG0..3, EXEC_CFG, and MEM_CFG are set in the profile JSON.

.side_bits 0

loop:
    PHY_RX               ; wait for first edge, decode Manchester until TP_IDL
    WAIT_PHY             ; stall until EOF + STATUS trailer pushed to RX buffer
    IRQ 1                ; raise IRQ so host drains RX frame via BUF_RD
    JMP loop
