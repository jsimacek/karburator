; Timestamped Edge Capture (uses global 16-bit TS counter via MOV r, TS)
; Demonstrates cross-protocol event correlation down to 16.7 ns (TS_CFG prescaler=1, code 0).

.side_bits 0

loop:
    WAIT 1 RX            ; wait for rising edge / event on assigned rx_in pad
    MOV ISR, TS          ; latch 16-bit global timestamp into ISR
    PUSH BLOCK           ; push TS[7:0]
    MOV ISR, BSWAP ISR   ; swap high byte into ISR[7:0]
    PUSH BLOCK           ; push TS[15:8]
    PUSH BLOCK CTL 0     ; push {1, STATUS} frame marker
    WAIT 0 RX            ; wait for return to low
    JMP loop
