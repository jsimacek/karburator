# Custom PDN configuration for flat Karburator top level (Metal1 rails + Metal4 V-stripes, no TopMetal1/TopVia1).

set_voltage_domain -name CORE -power $::env(VDD_PIN) -ground $::env(GND_PIN)

add_global_connection -net $::env(VDD_PIN) -inst_pattern ".*u_sram.*" -pin_pattern "^VDD!$" -power
add_global_connection -net $::env(VDD_PIN) -inst_pattern ".*u_sram.*" -pin_pattern "^VDDARRAY!$" -power
add_global_connection -net $::env(GND_PIN) -inst_pattern ".*u_sram.*" -pin_pattern "^VSS!$" -ground

define_pdn_grid -name stdcell_grid -voltage_domains CORE -pins $::env(PDN_VERTICAL_LAYER)
add_pdn_stripe -grid stdcell_grid -layer $::env(PDN_RAIL_LAYER) -width $::env(PDN_RAIL_WIDTH) -offset $::env(PDN_RAIL_OFFSET) -followpins
add_pdn_stripe -grid stdcell_grid -layer $::env(PDN_VERTICAL_LAYER) -width $::env(PDN_VWIDTH) -pitch $::env(PDN_VPITCH) -offset $::env(PDN_VOFFSET) -spacing $::env(PDN_VSPACING)
add_pdn_connect -grid stdcell_grid -layers "$::env(PDN_RAIL_LAYER) $::env(PDN_VERTICAL_LAYER)"

# Bridge Metal4 stripes to SRAM VDD!/VDDARRAY!/VSS! pins
if {[info procs _orig_pdngen] eq ""} {
  rename pdngen _orig_pdngen
  proc pdngen {args} {
    _orig_pdngen {*}$args

    set db [ord::get_db]
    set block [ord::get_db_block]
    set tech [$db getTech]
    set m3 [$tech findLayer Metal3]
    set m4 [$tech findLayer Metal4]

    set via34 ""
    foreach v [$block getVias] {
      set has_m3 0
      set has_m4 0
      foreach b [$v getBoxes] {
        set ln [[$b getTechLayer] getName]
        if {$ln eq "Metal3"} { set has_m3 1 }
        if {$ln eq "Metal4"} { set has_m4 1 }
      }
      if {$has_m3 && $has_m4} { set via34 $v; break }
    }

    set net_pins [list \
      [list $::env(VDD_PIN) [list "VDD!" "VDDARRAY!"]] \
      [list $::env(GND_PIN) [list "VSS!"]] \
    ]

    foreach np $net_pins {
      lassign $np net_name pin_names
      set net [$block findNet $net_name]
      if {$net eq "NULL"} { continue }
      set swire [lindex [$net getSWires] 0]
      if {$swire eq ""} { continue }

      array unset stripe_xs
      foreach box [$swire getWires] {
        if {[$box isVia]} { continue }
        if {[[$box getTechLayer] getName] eq "Metal4"} {
          set sx0 [$box xMin]
          set sx1 [$box xMax]
          if {[expr {($sx1 - $sx0) < 10000}] && [expr {([$box yMax] - [$box yMin]) > 10000}]} {
            set stripe_xs("$sx0,$sx1") [list $sx0 $sx1]
          }
        }
      }

      foreach inst [$block getInsts] {
        set master [$inst getMaster]
        if {[$master getName] ne "RM_IHPSG13_1P_64x16_c2"} { continue }
        set bbox [$inst getBBox]
        set ix0 [$bbox xMin]
        set iy0 [$bbox yMin]
        set ix1 [$bbox xMax]
        set iy1 [$bbox yMax]
        set orient [$inst getOrient]

        foreach pname $pin_names {
          set mterm [$master findMTerm $pname]
          if {$mterm eq "NULL"} { continue }
          foreach mpin [$mterm getMPins] {
            foreach pbox [$mpin getGeometry] {
              if {[[$pbox getTechLayer] getName] ne "Metal4"} { continue }
              set bx_min [$pbox xMin]
              set by_min [$pbox yMin]
              set bx_max [$pbox xMax]
              set by_max [$pbox yMax]
              if {$orient eq "MX" || $orient eq "FS"} {
                set px0 [expr {$ix0 + $bx_min}]
                set px1 [expr {$ix0 + $bx_max}]
                set py0 [expr {$iy1 - $by_max}]
                set py1 [expr {$iy1 - $by_min}]
              } elseif {$orient eq "R180" || $orient eq "S"} {
                set px0 [expr {$ix1 - $bx_max}]
                set px1 [expr {$ix1 - $bx_min}]
                set py0 [expr {$iy1 - $by_max}]
                set py1 [expr {$iy1 - $by_min}]
              } elseif {$orient eq "MY" || $orient eq "FN"} {
                set px0 [expr {$ix1 - $bx_max}]
                set px1 [expr {$ix1 - $bx_min}]
                set py0 [expr {$iy0 + $by_min}]
                set py1 [expr {$iy0 + $by_max}]
              } else {
                set px0 [expr {$ix0 + $bx_min}]
                set px1 [expr {$ix0 + $bx_max}]
                set py0 [expr {$iy0 + $by_min}]
                set py1 [expr {$iy0 + $by_max}]
              }

              foreach key [array names stripe_xs] {
                lassign $stripe_xs($key) sx0 sx1
                set bx0 [expr {$sx0 > $px0 ? $sx0 : $px0}]
                set bx1 [expr {$sx1 < $px1 ? $sx1 : $px1}]
                if {[expr {$bx1 - $bx0}] >= 440} {
                  if {$py0 == $iy0 && $iy0 > 10000} {
                    odb::dbSBox_create $swire $m4 $bx0 [expr {$iy0 - 1500}] $bx1 [expr {$iy0 + 500}] "STRIPE"
                  }
                  if {$py1 == $iy1} {
                    odb::dbSBox_create $swire $m4 $bx0 [expr {$iy1 - 500}] $bx1 [expr {$iy1 + 5000}] "STRIPE"
                  }
                  if {$pname eq "VDDARRAY!"} {
                    odb::dbSBox_create $swire $m4 $bx0 $py0 $bx1 $py1 "STRIPE"
                  }
                }
              }

              # Bridge every SRAM VDDARRAY! Metal4 finger into the open channel (124.84..136.08)
              # and tie them all together on Metal3 + Via3 (no TopMetal1/TopVia1, no M4 VGND short).
              if {$pname eq "VDDARRAY!" && $via34 ne ""} {
                set fcx [expr {($px0 + $px1) / 2}]
                if {$py1 == $iy1} {
                  # Macro 0 (N): top edge at iy1 (124.84), channel above (Metal3 bus 130.74..131.74, avoids VGND M3 @ 132.20)
                  set ch_y0 [expr {$iy1 + 5900}]
                  set ch_y1 [expr {$iy1 + 6900}]
                  set ch_cy [expr {($ch_y0 + $ch_y1) / 2}]
                  odb::dbSBox_create $swire $m4 [expr {$fcx - 1050}] [expr {$iy1 - 500}] [expr {$fcx + 1050}] $ch_y1 "STRIPE"
                  odb::dbSBox_create $swire $via34 $fcx $ch_cy "STRIPE"
                  set vddarr_band($ix0,$ix1) [list $ix0 $ix1 $ch_y0 $ch_y1 $ch_cy]
                } elseif {$py0 == $iy0} {
                  # Macro 1 (FS): bottom edge at iy0 (136.08), channel below (Metal3 bus 130.74..131.74, avoids VGND M3 @ 132.20)
                  set ch_y0 [expr {$iy0 - 5340}]
                  set ch_y1 [expr {$iy0 - 4340}]
                  set ch_cy [expr {($ch_y0 + $ch_y1) / 2}]
                  odb::dbSBox_create $swire $m4 [expr {$fcx - 1050}] $ch_y0 [expr {$fcx + 1050}] [expr {$iy0 + 500}] "STRIPE"
                  odb::dbSBox_create $swire $via34 $fcx $ch_cy "STRIPE"
                  set vddarr_band($ix0,$ix1) [list $ix0 $ix1 $ch_y0 $ch_y1 $ch_cy]
                }
              }
            }
          }
        }
      }

      # Draw one Metal3 horizontal bus per SRAM macro in the channel, spanning to the nearest
      # uninterrupted VPWR Metal4 stripes immediately left and right of the macro.
      if {$net_name eq $::env(VDD_PIN) && $via34 ne "" && [info exists vddarr_band]} {
        foreach bkey [array names vddarr_band] {
          lassign $vddarr_band($bkey) ix0 ix1 ch_y0 ch_y1 ch_cy
          set left_x  ""
          set right_x ""
          foreach key [array names stripe_xs] {
            lassign $stripe_xs($key) sx0 sx1
            set scx [expr {($sx0 + $sx1) / 2}]
            if {$sx1 < $ix0 && ($left_x eq "" || $scx > $left_x)} { set left_x $scx }
            if {$sx0 > $ix1 && ($right_x eq "" || $scx < $right_x)} { set right_x $scx }
          }
          if {$left_x ne "" && $right_x ne ""} {
            odb::dbSBox_create $swire $m3 [expr {$left_x - 1050}] $ch_y0 [expr {$right_x + 1050}] $ch_y1 "STRIPE"
            odb::dbSBox_create $swire $via34 $left_x  $ch_cy "STRIPE"
            odb::dbSBox_create $swire $via34 $right_x $ch_cy "STRIPE"
          }
        }
        array unset vddarr_band
      }
    }

    # Shrink VPWR/VGND DEF PIN (dbBPin) boxes to 2 um edge tabs on Metal4 while keeping
    # the full-height Metal4 SPECIALNETS stripes intact. Prevents fastroute from derating
    # ~33% of Metal4 routing tracks around full-height pin shapes, while satisfying TT precheck
    # (VPWR/VGND ports on Metal4 within 10 um of top/bottom edges).
    set die_box [$block getDieArea]
    set die_y0 [$die_box yMin]
    set die_y1 [$die_box yMax]
    foreach pname [list $::env(VDD_PIN) $::env(GND_PIN)] {
      set bterm [$block findBTerm $pname]
      if {$bterm eq "NULL"} { continue }
      set keep_rects {}
      foreach bpin [$bterm getBPins] {
        foreach box [$bpin getBoxes] {
          if {[[$box getTechLayer] getName] ne "Metal4"} { continue }
          set x0 [$box xMin]
          set y0 [$box yMin]
          set x1 [$box xMax]
          set y1 [$box yMax]
          if {$y0 <= [expr {$die_y0 + 10000}]} {
            lappend keep_rects [list $x0 $y0 $x1 [expr {$y0 + 2000}]]
          }
          if {$y1 >= [expr {$die_y1 - 10000}]} {
            lappend keep_rects [list $x0 [expr {$y1 - 2000}] $x1 $y1]
          }
        }
      }
      if {[llength $keep_rects] > 0} {
        foreach bpin [$bterm getBPins] {
          odb::dbBPin_destroy $bpin
        }
        set new_bpin [odb::dbBPin_create $bterm]
        $new_bpin setPlacementStatus "FIRM"
        foreach r $keep_rects {
          lassign $r rx0 ry0 rx1 ry1
          odb::dbBox_create $new_bpin $m4 $rx0 $ry0 $rx1 $ry1
        }
      }
    }
  }
}
