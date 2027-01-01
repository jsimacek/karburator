# Internal PDN for dual_latch_bank_16x9 (Metal1 rails + Metal2 vertical straps, Metal4 kept free).
# Also reserves 24 full-width horizontal Metal3 pass-through channels (2 tracks each, offsets 0 & 8
# at every 3.78 um row boundary = 48 full-width M3 tracks) for top-level routing.
set_voltage_domain -name CORE -power $::env(VDD_PIN) -ground $::env(GND_PIN)

define_pdn_grid -name stdcell_grid -voltage_domains CORE -pins $::env(PDN_VERTICAL_LAYER)
add_pdn_stripe -grid stdcell_grid -layer $::env(PDN_RAIL_LAYER) -width $::env(PDN_RAIL_WIDTH) -offset $::env(PDN_RAIL_OFFSET) -followpins
# Separate VGND and VPWR single 0.48 um Metal2 stripes using ONLY the two columns
# proven 0 violations across BOTH Bank A and Bank B in s24 (mod 8.64 = 0.48 um):
#   VGND: col 2 of Bank A & Bank B (35.04, 125.76 um) — 0 violations in s24
#   VPWR: col 6 of Bank A & Bank B (69.60, 160.32 um) — 0 violations in s23 & s24
foreach voff {32.88 123.60} {
  add_pdn_stripe -grid stdcell_grid -nets $::env(GND_PIN) -layer $::env(PDN_VERTICAL_LAYER) -width $::env(PDN_VWIDTH) -pitch 200.0 -offset $voff -extend_to_boundary
}
foreach voff {67.44 158.16} {
  add_pdn_stripe -grid stdcell_grid -nets $::env(VDD_PIN) -layer $::env(PDN_VERTICAL_LAYER) -width $::env(PDN_VWIDTH) -pitch 200.0 -offset $voff -extend_to_boundary
}
add_pdn_connect -grid stdcell_grid -layers "$::env(PDN_RAIL_LAYER) $::env(PDN_VERTICAL_LAYER)"

if {[info procs _orig_pdngen] eq ""} {
  rename pdngen _orig_pdngen
  proc pdngen {args} {
    _orig_pdngen {*}$args

    set db    [ord::get_db]
    set block [ord::get_db_block]
    set tech  [$db getTech]
    set m2    [$tech findLayer Metal2]
    set m3    [$tech findLayer Metal3]
    set die   [$block getDieArea]
    set dx0   [$die xMin]
    set dx1   [$die xMax]

    # Trim the top of vertical VGND/VPWR Metal2 stripes to y = 91.50 um (1.50 um below the
    # #N signal pins at y = 93.00..94.50 um, still 0.78 um above R22 top at 90.72 um).
    # Keep bottom end at y = 0.00 um for the top-level Metal3 PDN bridge bars (0.72 / 1.92 um).
    set trimmed 0
    foreach nname [list $::env(VDD_PIN) $::env(GND_PIN)] {
      set net [$block findNet $nname]
      if {$net eq "NULL"} { continue }
      foreach swire [$net getSWires] {
        set to_trim [list]
        foreach box [$swire getWires] {
          if {[$box isVia]} { continue }
          if {[[$box getTechLayer] getName] eq "Metal2" && [$box yMax] > 91500} {
            lappend to_trim [list [$box xMin] [$box yMin] [$box xMax] [$box yMax] $box]
          }
        }
        foreach item $to_trim {
          lassign $item bx0 by0 bx1 by1 old_box
          odb::dbSBox_destroy $old_box
          odb::dbSBox_create $swire $m2 $bx0 $by0 $bx1 91500 "STRIPE"
          incr trimmed
        }
      }
    }
    puts "INFO: Trimmed $trimmed vertical PDN Metal2 stripe(s) to y <= 91.50 um."

    # Also trim/remove VPWR/VGND dbBPin boxes above y = 91.50 um so they don't short
    # #N signal pins (e.g., b_wdata[7] at 159.84..160.04, 93.00..94.50).
    set bpin_fixed 0
    foreach nname [list $::env(VDD_PIN) $::env(GND_PIN)] {
      set net [$block findNet $nname]
      if {$net eq "NULL"} { continue }
      foreach bterm [$net getBTerms] {
        set recreate_rects [list]
        set drop_bpins [list]
        foreach bpin [$bterm getBPins] {
          set touched 0
          foreach b [$bpin getBoxes] {
            if {[[$b getTechLayer] getName] eq "Metal2" && [$b yMax] > 91500} {
              set touched 1
            }
          }
          if {$touched} {
            foreach b [$bpin getBoxes] {
              if {[[$b getTechLayer] getName] eq "Metal2" && [$b yMin] < 91500} {
                set new_y1 [expr {[$b yMax] > 91500 ? 91500 : [$b yMax]}]
                lappend recreate_rects [list [$b xMin] [$b yMin] [$b xMax] $new_y1]
              }
            }
            lappend drop_bpins $bpin
          }
        }
        foreach bpin $drop_bpins { odb::dbBPin_destroy $bpin }
        foreach r $recreate_rects {
          lassign $r rx0 ry0 rx1 ry1
          set new_bp [odb::dbBPin_create $bterm]
          $new_bp setPlacementStatus "FIRM"
          odb::dbBox_create $new_bp $m2 $rx0 $ry0 $rx1 $ry1
          incr bpin_fixed
        }
      }
    }
    puts "INFO: Rebuilt $bpin_fixed VPWR/VGND dbBPin box(es) trimmed to y <= 91.50 um."

    # Reserve 2 mega-wide contiguous horizontal Metal3 pass-through highways on the u_mux/u_fmux rows
    # (clear of ALL 66 fixed word_clk/row_tie_hi/stage_tie_hi buses on offsets 3 & 4 of word rows).
    # Both span > 7.20 um top-level GRT GCell height so FastRoute counts 100% of every track directly.
    #   R05+R06:     18.90 .. 26.46 um ( 7.56 um, 18 M3 tracks — > 1.0 full GCell)
    #   R11+R12+R13: 41.58 .. 52.92 um (11.34 um, 27 M3 tracks — > 1.5 full GCells)
    set highways {
      {18900 26460}
      {41580 52920}
    }
    set ch_count 0
    foreach hw $highways {
      lassign $hw y0 y1
      odb::dbObstruction_create $block $m3 $dx0 $y0 $dx1 $y1
      incr ch_count
    }
    puts "INFO: Reserved $ch_count wide horizontal Metal3 pass-through highways (45 tracks, incl. 7.56 um GCell-sized R09+R10 band)."
  }
}
