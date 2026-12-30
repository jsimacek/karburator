# Internal PDN for dual_latch_bank_16x9_sq (124.80 x 128.52 um, 0.97:1 square, 32 rows).
# Reuses the exact proven VGND/VPWR vertical Metal2 stripe offset inside dlhrq_1 (+3.12 um):
#   VGND: u_lat[2] @ 26.88 + 3.12 = 30.00 um (left wing)
#   VPWR: u_lat[6] @ 99.36 + 3.12 = 102.48 um (right wing)
# Bottom ends are trimmed to y >= 2.50 um to stay clear of the #S signal pins (y = 0.00..1.50 um);
# top ends stay at y = 128.52 um for top-level M3 PDN bridge bars (pinless #N edge).
set_voltage_domain -name CORE -power $::env(VDD_PIN) -ground $::env(GND_PIN)

define_pdn_grid -name stdcell_grid -voltage_domains CORE -pins $::env(PDN_VERTICAL_LAYER)
add_pdn_stripe -grid stdcell_grid -layer $::env(PDN_RAIL_LAYER) -width $::env(PDN_RAIL_WIDTH) -offset $::env(PDN_RAIL_OFFSET) -followpins
add_pdn_stripe -grid stdcell_grid -nets $::env(GND_PIN) -layer $::env(PDN_VERTICAL_LAYER) -width $::env(PDN_VWIDTH) -pitch 200.0 -offset 30.00 -extend_to_boundary
add_pdn_stripe -grid stdcell_grid -nets $::env(VDD_PIN) -layer $::env(PDN_VERTICAL_LAYER) -width $::env(PDN_VWIDTH) -pitch 200.0 -offset 102.48 -extend_to_boundary
add_pdn_connect -grid stdcell_grid -layers "$::env(PDN_RAIL_LAYER) $::env(PDN_VERTICAL_LAYER)"

if {[info procs _orig_pdngen] eq ""} {
  rename pdngen _orig_pdngen
  proc pdngen {args} {
    _orig_pdngen {*}$args

    set db    [ord::get_db]
    set block [ord::get_db_block]
    set tech  [$db getTech]
    set m2    [$tech findLayer Metal2]

    # Trim bottom of vertical VGND/VPWR Metal2 stripes to y >= 2.50 um (1.00 um above #S pins at y<=1.50 um,
    # still 1.28 um below R00 bottom at y=3.78 um). Keep top at y=128.52 um for top-level M3 PDN bridge bars.
    set trimmed 0
    foreach nname [list $::env(VDD_PIN) $::env(GND_PIN)] {
      set net [$block findNet $nname]
      if {$net eq "NULL"} { continue }
      foreach swire [$net getSWires] {
        set to_trim [list]
        foreach box [$swire getWires] {
          if {[$box isVia]} { continue }
          if {[[$box getTechLayer] getName] eq "Metal2" && [$box yMin] < 2500} {
            lappend to_trim [list [$box xMin] [$box yMin] [$box xMax] [$box yMax] $box]
          }
        }
        foreach item $to_trim {
          lassign $item bx0 by0 bx1 by1 old_box
          odb::dbSBox_destroy $old_box
          odb::dbSBox_create $swire $m2 $bx0 2500 $bx1 $by1 "STRIPE"
          incr trimmed
        }
      }
    }
    puts "INFO: Trimmed $trimmed vertical PDN Metal2 stripe(s) to y >= 2.50 um."

    # Rebuild VPWR/VGND dbBPin boxes trimmed to y >= 2.50 um so they cannot short #S signal pins.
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
            if {[[$b getTechLayer] getName] eq "Metal2" && [$b yMin] < 2500} {
              set touched 1
            }
          }
          if {$touched} {
            foreach b [$bpin getBoxes] {
              if {[[$b getTechLayer] getName] eq "Metal2" && [$b yMax] > 2500} {
                set new_y0 [expr {[$b yMin] < 2500 ? 2500 : [$b yMin]}]
                lappend recreate_rects [list [$b xMin] $new_y0 [$b xMax] [$b yMax]]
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
    puts "INFO: Rebuilt $bpin_fixed VPWR/VGND dbBPin box(es) trimmed to y >= 2.50 um."
  }
}
