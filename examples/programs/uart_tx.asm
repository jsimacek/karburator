; ============================================================================
; UART 8N1 Transmitter — Pure PIO (HS_PHY bypassed)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - Each bit takes 2 ticks (OUT + JMP, or SET [1]).
;   - Set tick_hz = 2 * baud_rate (default: 230400 Hz for 115200 baud,
;     which selects clk_div = 259 -> 0.16% baud error).
;
; Pin mapping (assigned in the profile YAML):
;   tx_d -> UART TX (crossbar push-pull; idles high / mark)
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   tick_hz - PIO tick rate in Hz (2 * desired baud rate)
; ============================================================================

.param tick_hz = 230400

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 0              ; no side-set pins needed (single TX line)
.tick_hz $tick_hz         ; 2 ticks per UART bit
.exec out_shift=right     ; shift LSB-first (standard UART bit order)
.buffer tx_only           ; allocate full 16x9b buffer for host->core TX bytes

; --- Main loop --------------------------------------------------------------
init:
    SET OE, 1             ; drive TX pin as output
    SET PINS, 1           ; idle line high (UART mark state)

loop:
    PULL BLOCK            ; wait for next byte from host TX buffer
    SET PINS, 0 [1]       ; start bit (0) for 2 ticks = 1 bit-time
    SET X, 7              ; 8 data bits (loop runs X = 7..0)

bitloop:
    OUT PINS, 1           ; 1 tick: drive next LSB onto TX pin
    JMP X-- bitloop       ; 1 tick: loop -> 2 ticks = 1 bit-time

    SET PINS, 1 [1]       ; stop bit (1) for 2 ticks = 1 bit-time
    JMP loop              ; wait for next TX byte
