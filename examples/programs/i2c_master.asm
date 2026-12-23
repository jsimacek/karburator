; I2C Open-Drain Byte Transmitter + ACK Sample (pure PIO, SIDE_BITS=1)
; Pin mapping:
;   tx_d    = SDA (crossbar DRIVE_MODE=10 open-drain; rx_in reads physical SDA)
;   side[0] = SCL (crossbar DRIVE_MODE=10 open-drain)
; Runtime rate is set via CLK_DIV in the profile JSON (4 ticks per SCL bit).

.side_bits 1

idle:
    SET PINS, 1 side 1     ; release SDA=1, SCL=1 (idle bus)

tx_byte:
    PULL BLOCK side 1      ; wait for byte to transmit
    SET PINS, 0 side 1     ; START condition: SDA falls while SCL=1
    SET X, 7 side 0        ; pull SCL low

bitloop:
    OUT PINS, 1 side 0 [1] ; drive SDA while SCL=0
    NOP side 1 [1]         ; SCL high (receiver samples SDA)
    JMP X-- bitloop side 0

ack:
    SET PINS, 1 side 0 [1] ; release SDA for slave ACK/NACK
    IN PINS, 1 side 1 [1]  ; sample ACK bit on SCL=1
    PUSH BLOCK side 0      ; push ACK status to host RX buffer

stop:
    SET PINS, 0 side 0 [1] ; SDA low before STOP
    SET PINS, 1 side 1 [1] ; STOP condition: SDA rises while SCL=1
    JMP tx_byte side 1
