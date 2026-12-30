; ============================================================================
; UART 8N1 Receiver — Pure PIO (HS_PHY bypassed)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - Runs at 2x the baud rate (default: 230400 Hz for 115200 baud,
;     clk_div = 259 -> 260 clk cycles per tick, 0.16% baud error).
;   - Detects falling start bit, delays 3 ticks (1.5 bit-times) to land in
;     the center of bit 0, then samples 1 bit every 2 ticks.
;
; Pin mapping (assigned in the profile YAML):
;   rx_in -> UART RX input
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   tick_hz - PIO tick rate in Hz (2 * desired baud rate)
; ============================================================================

.param tick_hz = 230400

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 0              ; no side-set pins needed (RX-only core)
.tick_hz $tick_hz         ; 2 ticks per UART bit
.exec in_shift=right      ; shift LSB-first into ISR (standard UART order)
.buffer rx_only           ; allocate full 16x9b buffer for core->host RX bytes

; --- Main loop --------------------------------------------------------------
loop:
    WAIT 0 RX             ; block until falling edge of start bit
    SET X, 7 [2]          ; delay 3 ticks (1.5 bit-times) into bit 0 center

bitloop:
    IN PINS, 1            ; 1 tick: sample 1 data bit (LSB-first into ISR)
    JMP X-- bitloop       ; 1 tick: loop -> 2 ticks = 1 bit-time

    PUSH BLOCK            ; push received byte into host RX buffer
    WAIT 1 RX             ; wait for stop bit (high) before arming next frame
    JMP loop              ; repeat for next UART byte
