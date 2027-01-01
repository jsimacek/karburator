; ============================================================================
; 10BASE-T Ethernet RX with On-Chip CRC-32/IEEE Check (PIO + PHY_CRC v2)
; ============================================================================
; RX counterpart to eth10b_tx_crc.asm (compare against eth10b_rx.asm, which
; uses the hardware PHY_RX framer).
;
; Supports arbitrary frame lengths (64..1518B+) using the per-core RX idle
; timer (`STATUS.TIMEOUT` fires when no edges arrive for `timeout` cycles):
;   1. Waits for the start-of-frame edge, clears sticky status, enables the
;      idle timer, and initializes `crc_reg` (0xFFFF_FFFF).
;   2. Shifts in bytes (payload + 4-byte FCS) LSB-first, folding each live
;      `rx_in` bit into CRC-32 with `PHY_CRC RX`, pushing each byte to the
;      RX FIFO until `STATUS.TIMEOUT` signals TP_IDL / end-of-frame.
;   3. Snapshots the 32-bit CRC residue via `PHY_CRC RD_LO` / `RD_HI` and
;      pushes all 4 bytes (LE) followed by a CTL/EOF marker so the host can
;      verify the standard IEEE 802.3 residue (`0xDEBB20E3`).
;
; Overridable parameters (set via `vars:` in profile YAML):
;   bit_div - HS_PHY bit divider (default: 6)
; ============================================================================

.param bit_div = 6

.side_bits 0
.clk_div 0
.exec hs_phy=true in_shift_dir=right out_shift_dir=right
.cond status_sel=timeout
.buffer rx_only
.phy mode=nrz stuff=off crc=crc32_ieee lsb_first=true bit_div=$bit_div idle_timeout=3

start:
    SYS 2                 ; clear sticky status flags (incl. TIMEOUT)
    WAIT 1 RX             ; wait for first active edge after SFD
    SET TIMEOUT, 1        ; arm RX idle timeout detector (TP_IDL -> EOF)
    PHY_CRC INIT          ; crc_reg <= 0xFFFF_FFFF

rx_byte:
    SET Y, 7
rx_bit:
    JMP STATUS rx_done    ; line went idle (TP_IDL) -> finish frame
    PHY_CRC RX            ; fold live rx_in bit into crc_reg
    IN PINS, 1            ; shift same bit into ISR
    JMP Y-- rx_bit
    PUSH BLOCK            ; push completed byte (ISR[15:8]) to RX FIFO
    JMP rx_byte

    ; --- Append raw 32-bit CRC residue (LE) for host check (0xDEBB20E3) -----
rx_done:
    SET TIMEOUT, 0        ; disarm idle timer before pushing trailer
    PHY_CRC RD_LO         ; ISR <= crc_reg[15:0]
    MOV OSR, ISR
    OUT ISR, 8            ; ISR[15:8] <= crc_reg[7:0]
    PUSH BLOCK
    OUT ISR, 8            ; ISR[15:8] <= crc_reg[15:8]
    PUSH BLOCK

    PHY_CRC RD_HI         ; ISR <= crc_reg[31:16]
    MOV OSR, ISR
    OUT ISR, 8            ; ISR[15:8] <= crc_reg[23:16]
    PUSH BLOCK
    OUT ISR, 8            ; ISR[15:8] <= crc_reg[31:24]
    PUSH BLOCK

    PUSH BLOCK CTL 0      ; EOF/STATUS trailer
    IRQ 1
    JMP start
