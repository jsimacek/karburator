# Custom PDN configuration for flat Karburator top level (Metal1 rails + Metal4 V-stripes, no TopMetal1/TopVia1).

set_voltage_domain -name CORE -power $::env(VDD_PIN) -ground $::env(GND_PIN)

add_global_connection -net $::env(VDD_PIN) -inst_pattern ".*u_sram.*" -pin_pattern "^VDD!$" -power
add_global_connection -net $::env(VDD_PIN) -inst_pattern ".*u_sram.*" -pin_pattern "^VDDARRAY!$" -power
add_global_connection -net $::env(GND_PIN) -inst_pattern ".*u_sram.*" -pin_pattern "^VSS!$" -ground
add_global_connection -net $::env(VDD_PIN) -inst_pattern ".*u_bank01.*|.*u_bank23.*" -pin_pattern "^VPWR$" -power
add_global_connection -net $::env(GND_PIN) -inst_pattern ".*u_bank01.*|.*u_bank23.*" -pin_pattern "^VGND$" -ground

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

    # Bridge dual_latch_bank_16x9 Metal2 VPWR/VGND stripes to top-level Metal4 PDN stripes
    # via two horizontal Metal3 bars inside the empty bottom margin (0..3.0 um has 0 M3 signals).
    # Use a narrow 1x1 Metal2-Metal3 tech via (<= 480 nm wide) so it never bridges across the
    # 0.48 um gap between adjacent VGND/VPWR Metal2 stripes (the PDN block via2_3 array is 2.10 um wide).
    set via23 ""
    foreach tv [$tech getVias] {
      set has_m2 0
      set has_m3 0
      set has_v2 0
      set max_m2_w 0
      foreach b [$tv getBoxes] {
        set ln [[$b getTechLayer] getName]
        if {$ln eq "Metal2"} {
          set has_m2 1
          set w [expr {[$b xMax] - [$b xMin]}]
          if {$w > $max_m2_w} { set max_m2_w $w }
        }
        if {$ln eq "Metal3"} { set has_m3 1 }
        if {$ln eq "Via2"}   { set has_v2 1 }
      }
      if {$has_m2 && $has_m3 && $has_v2 && $max_m2_w <= 480} { set via23 $tv; break }
    }
    if {$via23 eq ""} {
      puts "WARNING: No narrow Metal2-Metal3 tech via (<=480nm) found for dual_latch_bank_16x9 bridge"
    } else {
      puts "INFO: Using narrow tech via [$via23 getName] for dual_latch_bank_16x9 Metal2-Metal3 bridge"
    }
    foreach dl_np [list [list $::env(GND_PIN) "VGND" 720] [list $::env(VDD_PIN) "VPWR" 1920]] {
      lassign $dl_np dl_net dl_pin dl_yoff
      set net [$block findNet $dl_net]
      if {$net eq "NULL"} { continue }
      set swire [lindex [$net getSWires] 0]
      if {$swire eq ""} { continue }
      array unset dl_sxs
      foreach box [$swire getWires] {
        if {[$box isVia]} { continue }
        if {[[$box getTechLayer] getName] eq "Metal4"} {
          set sx0 [$box xMin]
          set sx1 [$box xMax]
          if {[expr {($sx1 - $sx0) < 10000}] && [expr {([$box yMax] - [$box yMin]) > 10000}]} {
            set dl_sxs("$sx0,$sx1") [expr {($sx0 + $sx1) / 2}]
          }
        }
      }
      foreach inst [$block getInsts] {
        set master [$inst getMaster]
        if {[$master getName] ne "dual_latch_bank_16x9"} { continue }
        set bbox [$inst getBBox]
        set ix0 [$bbox xMin]
        set iy0 [$bbox yMin]
        set ix1 [$bbox xMax]
        set bar_y [expr {$iy0 + $dl_yoff}]
        set min_x $ix1
        set max_x $ix0
        set mterm [$master findMTerm $dl_pin]
        if {$mterm eq "NULL"} { continue }
        foreach mpin [$mterm getMPins] {
          foreach pbox [$mpin getGeometry] {
            if {[[$pbox getTechLayer] getName] ne "Metal2"} { continue }
            set pcx [expr {$ix0 + ([$pbox xMin] + [$pbox xMax]) / 2}]
            if {$pcx < $min_x} { set min_x $pcx }
            if {$pcx > $max_x} { set max_x $pcx }
            if {$via23 ne ""} { odb::dbSBox_create $swire $via23 $pcx $bar_y "STRIPE" }
          }
        }
        set hit_xs [list]
        foreach k [array names dl_sxs] {
          set scx $dl_sxs($k)
          if {$scx >= $ix0 && $scx <= $ix1} {
            lappend hit_xs $scx
            if {$scx < $min_x} { set min_x $scx }
            if {$scx > $max_x} { set max_x $scx }
            if {$via34 ne ""} { odb::dbSBox_create $swire $via34 $scx $bar_y "STRIPE" }
          }
        }
        if {$max_x > $min_x} {
          odb::dbSBox_create $swire $m3 [expr {$min_x - 240}] [expr {$bar_y - 240}] [expr {$max_x + 240}] [expr {$bar_y + 240}] "STRIPE"
        }
      }
    }

    # Per-macro, per-edge placement halos (global FP_MACRO_*_HALO is 0.0).
    # Unoriented (orient N) metadata in um: {left right bottom top}.
    #   RM_IHPSG13_1P_64x16_c2: S=main pins, W=side pins, E=nearly pinless, N=channel (VDDARRAY! bus)
    #   dual_latch_bank_16x9:   N=55 signal pins (incl. clk on s34+), W/E/S=0 pins
    array set macro_halos_um {
      RM_IHPSG13_1P_64x16_c2 {8.0 2.0 10.0  0.0}
      dual_latch_bank_16x9   {0.0 0.0  0.0 10.0}
    }

    proc _macro_halo_dbu {halos_var mname orient} {
      upvar 1 $halos_var halos
      if {![info exists halos($mname)]} { return "" }
      lassign $halos($mname) l r b t
      switch -- $orient {
        FS - MX   { lassign [list $l $r $t $b] l r b t }
        FN - MY   { lassign [list $r $l $b $t] l r b t }
        S  - R180 { lassign [list $r $l $t $b] l r b t }
      }
      return [list [expr {int(round($l * 1000))}] \
                   [expr {int(round($r * 1000))}] \
                   [expr {int(round($b * 1000))}] \
                   [expr {int(round($t * 1000))}]]
    }

    proc _add_blk {block die x0 y0 x1 y1} {
      set x0 [expr {$x0 < [$die xMin] ? [$die xMin] : $x0}]
      set y0 [expr {$y0 < [$die yMin] ? [$die yMin] : $y0}]
      set x1 [expr {$x1 > [$die xMax] ? [$die xMax] : $x1}]
      set y1 [expr {$y1 > [$die yMax] ? [$die yMax] : $y1}]
      if {$x1 > $x0 && $y1 > $y0} {
        odb::dbBlockage_create $block $x0 $y0 $x1 $y1
        return 1
      }
      return 0
    }

    set die [$block getDieArea]
    set blk_count 0
    foreach inst [$block getInsts] {
      set mname  [[$inst getMaster] getName]
      set orient [$inst getOrient]
      set halo   [_macro_halo_dbu macro_halos_um $mname $orient]
      if {$halo eq ""} { continue }

      lassign $halo hl hr hb ht
      set bbox [$inst getBBox]
      set ix0 [$bbox xMin]; set iy0 [$bbox yMin]
      set ix1 [$bbox xMax]; set iy1 [$bbox yMax]

      if {$hl > 0} { incr blk_count [_add_blk $block $die [expr {$ix0 - $hl}] $iy0 $ix0 $iy1] }
      if {$hr > 0} { incr blk_count [_add_blk $block $die $ix1 $iy0 [expr {$ix1 + $hr}] $iy1] }
      if {$hb > 0} { incr blk_count [_add_blk $block $die $ix0 [expr {$iy0 - $hb}] $ix1 $iy0] }
      if {$ht > 0} { incr blk_count [_add_blk $block $die $ix0 $iy1 $ix1 [expr {$iy1 + $ht}]] }
    }
    puts "INFO: Created $blk_count explicit per-edge macro placement blockage strips."

    # Keep full-height Metal4 VPWR/VGND dbBPin stripes so every LEF PORT rect is within 10 um
    # of both top and bottom die edges (required by Tiny Tapeout Pin check).
  }
}
