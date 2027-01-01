; ============================================================================
; 10BASE-T Ethernet TX with On-Chip CRC-32/IEEE FCS (PIO + PHY_CRC v2)
; ============================================================================
; Side-by-side alternate to eth10b_tx.asm (which uses PHY_TX and leaves FCS
; to host SW because preamble+SFD must be excluded from CRC-32).
;
; Supports arbitrary frame lengths (64..1518B+) using the TX FIFO EOF marker
; (bit[8] = 1 -> STATUS.CTL):
;   1. Sends 7-byte preamble (0x55) + 1-byte SFD (0xD5) WITHOUT folding CRC.
;   2. Issues `PHY_CRC INIT` to seed crc_reg = 0xFFFF_FFFF.
;   3. Loops `PULL BLOCK` until `STATUS.CTL` (EOF marker `9'h100`) is seen,
;      shifting each payload byte LSB-first and folding every bit into CRC-32
;      with `PHY_CRC OSR` right before `OUT PINS, 1`.
;   4. Appends the inverted 32-bit Ethernet FCS using `PHY_CRC RD_LO`/`RD_HI`
;      and `MOV OSR, ~ISR` (1-cycle xorout = 0xFFFF_FFFF).
;   5. Emits TP_IDL via `PHY_SPECIAL NLP` and raises IRQ 1.
;
; Overridable parameters (set via `vars:` in profile YAML):
;   bit_div - HS_PHY bit divider (default: 3)
; ============================================================================

.param bit_div = 3

.side_bits 0
.clk_div 0
.exec hs_phy=true out_shift_dir=right
.cond status_sel=ctl
.buffer tx_only
.phy mode=nrz stuff=off crc=crc32_ieee lsb_first=true bit_div=$bit_div idle_timeout=3

start:
    SET OE, 1

    ; --- 1. Preamble (7 bytes of 0x55) + SFD (0xD5), excluded from CRC ------
    SET X, 7              ; 8 header bytes (count down 7..0)
hdr_byte:
    PULL BLOCK            ; fetch preamble/SFD byte into OSR[7:0]
    SET Y, 7
hdr_bit:
    OUT PINS, 1
    JMP Y-- hdr_bit
    JMP X-- hdr_byte

    ; --- 2. Start CRC-32/IEEE over variable-length payload ------------------
    PHY_CRC INIT          ; crc_reg <= 0xFFFF_FFFF
pay_byte:
    PULL BLOCK            ; fetch next byte or EOF control word (bit[8]=1)
    JMP STATUS fcs_start  ; STATUS.CTL == 1 -> end of payload, append FCS
    SET Y, 7
pay_bit:
    PHY_CRC OSR           ; fold OSR[0] (out_shift_dir=right) into crc_reg
    OUT PINS, 1           ; shift that exact bit onto the wire
    JMP Y-- pay_bit
    JMP pay_byte

    ; --- 3. Append inverted 32-bit Ethernet FCS (xorout = 0xFFFF_FFFF) ------
fcs_start:
    PHY_CRC RD_LO         ; ISR <= crc_reg[15:0]
    MOV OSR, ~ISR         ; invert for IEEE 802.3 xorout
    SET Y, 15
fcs_lo_bit:
    OUT PINS, 1
    JMP Y-- fcs_lo_bit

    PHY_CRC RD_HI         ; ISR <= crc_reg[31:16]
    MOV OSR, ~ISR
    SET Y, 15
fcs_hi_bit:
    OUT PINS, 1
    JMP Y-- fcs_hi_bit

    ; --- 4. TP_IDL pulse + host notification --------------------------------
    PHY_SPECIAL NLP
    WAIT_PHY
    SET OE, 0
    IRQ 1
    JMP start
