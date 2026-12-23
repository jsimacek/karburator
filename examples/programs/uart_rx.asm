; UART 8N1 RX (pure PIO, HS_PHY bypassed)
; Target: 115200 baud @ 60 MHz -> run at 2x bit rate (CLK_DIV = 259 -> 260 cycles/tick)
; Config: EXEC_CFG = 0x04 (IN_SHIFT_DIR=1 LSB-first, SIDE_BITS=0)
;         WAIT for falling start bit, delay 1 extra tick to sample mid-bit, then 2 ticks/bit.

.side_bits 0

loop:
    WAIT 0 RX            ; wait for start bit (low)
    SET X, 7 [2]         ; delay 3 ticks (1.5 bit-times) into bit 0 center

bitloop:
    IN PINS, 1           ; 1 tick: sample 1 bit (LSB-first into ISR[15])
    JMP X-- bitloop      ; 1 tick -> 2 ticks = 1 bit-time

    PUSH BLOCK           ; push received byte to RX buffer
    WAIT 1 RX            ; wait for stop bit (high) before next frame
    JMP loop
