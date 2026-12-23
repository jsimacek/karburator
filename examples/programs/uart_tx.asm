; UART 8N1 TX (pure PIO, HS_PHY bypassed)
; Target: 115200 baud @ 60 MHz -> CLK_DIV = 520 (N-1 = 519? Use 521-1 = 520 -> 0.16% err)
; Config: EXEC_CFG = 0x08 (OUT_SHIFT_DIR=1 LSB-first, SIDE_BITS=0)
;         PAD_CFG  = push-pull on core tx_d (idle high)

.side_bits 0

init:
    SET OE, 1
    SET PINS, 1          ; idle line high (mark)

loop:
    PULL BLOCK           ; wait for byte from host TX buffer
    SET PINS, 0 [1]      ; start bit (0), 2 ticks = 1 bit-time
    SET X, 7             ; 8 data bits (7..0)

bitloop:
    OUT PINS, 1          ; 1 tick
    JMP X-- bitloop      ; 1 tick -> 2 ticks = 1 bit-time

    SET PINS, 1 [1]      ; stop bit (1), 2 ticks = 1 bit-time
    JMP loop
