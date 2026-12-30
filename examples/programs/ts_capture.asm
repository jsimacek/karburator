; ============================================================================
; Timestamped Edge Capture — Pure PIO + Shared 16-bit Global TS Counter
; ============================================================================
; Captures rising edges on rx_in, latches the shared 16-bit global timestamp
; counter (configured in the profile via `timestamp:`), and pushes a 3-byte
; record into the RX buffer:
;   [ TS[7:0], TS[15:8], STATUS (CTL=1) ]
;
; With `timestamp: { enabled: true, prescaler: 1 }` @ 60 MHz, resolution is
; 16.67 ns per tick (rollover every ~1.09 ms).
;
; Pin mapping (assigned in the profile YAML):
;   rx_in -> signal to timestamp (can share any pad via free input fan-out)
; ============================================================================

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 0              ; no side-set pins needed (capture-only core)
.clk_div 0                ; undivided 60 MHz tick for minimum capture latency
.buffer rx_only           ; allocate full 16x9b buffer for captured records

; --- Main loop --------------------------------------------------------------
loop:
    WAIT 1 RX             ; wait for rising edge on assigned rx_in pad
    MOV ISR, TS           ; latch 16-bit global timestamp into ISR
    PUSH BLOCK            ; push TS[7:0]
    MOV ISR, BSWAP ISR    ; swap high byte into ISR[7:0]
    PUSH BLOCK            ; push TS[15:8]
    PUSH BLOCK CTL 0      ; push {1, STATUS} frame delimiter for host parser
    WAIT 0 RX             ; wait for signal to return low before re-arming
    JMP loop              ; repeat for next rising edge
