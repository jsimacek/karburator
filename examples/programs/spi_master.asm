; SPI Master Mode 0 (1 core, full-duplex, SIDE_BITS=2)
; Pin mapping:
;   tx_d    = MOSI
;   side[0] = SCLK (CPOL=0, CPHA=0)
;   side[1] = CS_N (active low)
;   rx_in   = MISO
; Runtime rate is set via CLK_DIV in the profile JSON.

.side_bits 2

idle:
    SET OE, 1 side 2     ; CS_N=1, SCLK=0

frame:
    PULL BLOCK side 2    ; wait for TX byte while CS_N=1
    SET X, 7 side 0      ; assert CS_N=0, 8 bits to transfer

bitloop:
    OUT PINS, 1 side 0   ; drive MOSI while SCLK=0 (setup edge)
    IN PINS, 1 side 1    ; sample MISO on SCLK=1 (rising edge)
    JMP X-- bitloop side 0

    PUSH BLOCK side 2    ; push RX byte, deassert CS_N=1
    JMP frame side 2
