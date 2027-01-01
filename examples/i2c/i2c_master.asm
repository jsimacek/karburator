; ============================================================================
; I2C Open-Drain Master Byte TX + ACK Sample — Pure PIO (SIDE_BITS=1)
; ============================================================================
; Hardware timing (at 60 MHz system clk):
;   - 4 ticks per SCL bit (2 ticks low, 2 ticks high).
;   - Set tick_hz = 4 * scl_hz (default: 400 kHz tick -> 100 kHz Standard Mode,
;     clk_div = 149; use 1600000 for 400 kHz Fast Mode).
;
; Pin mapping (assigned in the profile YAML):
;   tx_d    -> SDA (crossbar open-drain; rx_in reads back physical SDA pad)
;   side[0] -> SCL (crossbar open-drain)
;
; Overridable parameters (set via `vars:` in the profile YAML):
;   tick_hz - PIO tick rate in Hz (4 * target SCL frequency)
; ============================================================================

.param tick_hz = 400000

; --- Core setup pragmas (self-contained defaults; profile may override) -----
.side_bits 1              ; side[0] = SCL
.tick_hz $tick_hz         ; 4 ticks per I2C SCL period
.exec side_bits=1         ; match EXEC_CFG[1:0] to .side_bits 1
.buffer split             ; split buffer: host TX bytes in, ACK sample bytes out

; --- Main loop --------------------------------------------------------------
idle:
    SET PINS, 1 side 1     ; release SDA=1 and SCL=1 (open-drain bus idle)

tx_byte:
    PULL BLOCK side 1      ; wait for next byte from host TX buffer
    SET PINS, 0 side 1     ; START condition: SDA falls while SCL=1
    SET X, 7 side 0        ; pull SCL low; 8 data bits (X = 7..0)

bitloop:
    OUT PINS, 1 side 0 [1] ; drive SDA while SCL=0 (2 ticks)
    NOP side 1 [1]         ; release SCL=1 so target samples SDA (2 ticks)
    JMP X-- bitloop side 0 ; pull SCL low and advance to next bit

ack:
    SET PINS, 1 side 0 [1] ; release SDA so target can pull ACK low
    IN PINS, 1 side 1 [1]  ; sample ACK/NACK bit while SCL=1
    PUSH BLOCK side 0      ; push ACK status byte to host RX buffer

stop:
    SET PINS, 0 side 0 [1] ; hold SDA low before STOP
    SET PINS, 1 side 1 [1] ; STOP condition: SDA rises while SCL=1
    JMP tx_byte side 1     ; return to idle and wait for next byte
