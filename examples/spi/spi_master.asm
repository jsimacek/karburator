; ============================================================================
; SPI Master Mode 0 (CPOL=0, CPHA=0) — Single-Core Full-Duplex (SIDE_BITS=2)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - 2 ticks per SPI bit (OUT on SCLK=0, IN on SCLK=1).
;   - Set tick_hz = 2 * sclk_hz (default: 20 MHz tick -> 10 MHz SCLK,
;     clk_div = 2).
;
; Pin mapping (assigned in the profile YAML):
;   tx_d    -> MOSI (master out, slave in)
;   side[0] -> SCLK (idle low; CPOL=0)
;   side[1] -> CS_N (active low; idle high = side 0b10 = 2)
;   rx_in   -> MISO (master in, slave out)
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   tick_hz - PIO tick rate in Hz (2 * target SCLK frequency)
; ============================================================================

.param tick_hz = 20000000

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 2              ; side[1:0] = {CS_N, SCLK}
.tick_hz $tick_hz         ; 2 ticks per SPI clock period
.exec side_bits=2         ; match EXEC_CFG[1:0] to .side_bits 2
.buffer split             ; split 16x9b buffer into TX + RX for full-duplex

; --- Main loop --------------------------------------------------------------
idle:
    SET OE, 1 side 2      ; enable outputs; CS_N=1 (deasserted), SCLK=0

frame:
    PULL BLOCK side 2     ; wait for next TX byte while CS_N=1
    SET X, 7 side 0       ; assert CS_N=0; transfer 8 bits (X = 7..0)

bitloop:
    OUT PINS, 1 side 0    ; drive MOSI while SCLK=0 (setup edge)
    IN PINS, 1 side 1     ; sample MISO on SCLK=1 (rising edge)
    JMP X-- bitloop side 0 ; return SCLK=0 and loop

    PUSH BLOCK side 2     ; push received byte to RX buffer, deassert CS_N=1
    JMP frame side 2      ; wait for next byte
