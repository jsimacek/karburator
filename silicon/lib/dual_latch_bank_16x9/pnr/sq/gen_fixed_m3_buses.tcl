# Regular fixed horizontal Metal3 bus pre-router for dual_latch_bank_16x9_sq (32 rows).
#
# Left 90.72 um (x = 1.92..92.64):
#   R00..R15 (y =  3.78.. 60.48 um) = u_bank_a words 0..15
#   R16..R31 (y = 64.26..120.96 um) = u_bank_b words 0..15
# Right 40.32 um (x = 92.64..132.96):
#   all gmux, fmux, hold, stage, inv_wa, blk_dec, stage_tiehi cells.
#
# For every word row (3.78 um tall = 9 M3 tracks at 0.42 um pitch):
#   - offset 3 (row_y + 1.68 um): row_tie_hi
#   - offset 4 (row_y + 2.10 um): word_clk[*]

proc _find_tech_via {tech bot_layer top_layer max_w} {
  foreach tv [$tech getVias] {
    set has_b 0; set has_t 0; set max_bw 0
    foreach b [$tv getBoxes] {
      set ln [[$b getTechLayer] getName]
      if {$ln eq $bot_layer} {
        set has_b 1
        set w [expr {[$b xMax] - [$b xMin]}]
        if {$w > $max_bw} { set max_bw $w }
      }
      if {$ln eq $top_layer} { set has_t 1 }
    }
    if {$has_b && $has_t && $max_bw <= $max_w} { return $tv }
  }
  return ""
}

proc _iterm_m1_box {iterm} {
  set mterm  [$iterm getMTerm]
  set inst   [$iterm getInst]
  set bbox   [$inst getBBox]
  set ix0    [$bbox xMin]; set iy0 [$bbox yMin]
  set ix1    [$bbox xMax]; set iy1 [$bbox yMax]
  set orient [$inst getOrient]
  foreach mpin [$mterm getMPins] {
    foreach geom [$mpin getGeometry] {
      if {[[$geom getTechLayer] getName] eq "Metal1"} {
        set bx0 [$geom xMin]; set by0 [$geom yMin]
        set bx1 [$geom xMax]; set by1 [$geom yMax]
        if {$orient eq "FS" || $orient eq "MX"} {
          return [list [expr {$ix0 + $bx0}] [expr {$iy1 - $by1}] [expr {$ix0 + $bx1}] [expr {$iy1 - $by0}]]
        } elseif {$orient eq "FN" || $orient eq "MY"} {
          return [list [expr {$ix1 - $bx1}] [expr {$iy0 + $by0}] [expr {$ix1 - $bx0}] [expr {$iy0 + $by1}]]
        } elseif {$orient eq "S" || $orient eq "R180"} {
          return [list [expr {$ix1 - $bx1}] [expr {$iy1 - $by1}] [expr {$ix1 - $bx0}] [expr {$iy1 - $by0}]]
        } else {
          return [list [expr {$ix0 + $bx0}] [expr {$iy0 + $by0}] [expr {$ix0 + $bx1}] [expr {$iy0 + $by1}]]
        }
      }
    }
  }
  return ""
}

proc _find_bus_net {block base idx} {
  set n [$block findNet "${base}\[${idx}\]"]
  if {$n ne "NULL"} { return $n }
  set lb "\\\["
  set rb "\\\]"
  return [$block findNet "${base}${lb}${idx}${rb}"]
}

proc _find_grp_word_net {block bank g lw suffix} {
  set n [$block findNet "${bank}.gen_grp\[${g}\].gen_word\[${lw}\].${suffix}"]
  if {$n ne "NULL"} { return $n }
  set lb "\\\["
  set rb "\\\]"
  return [$block findNet "${bank}.gen_grp${lb}${g}${rb}.gen_word${lb}${lw}${rb}.${suffix}"]
}

proc _snap_5nm {v} {
  return [expr {int(round($v / 5.0)) * 5}]
}

proc _collect_m3_row_bus {net row_y bus_yoff skip_xs} {
  set bus_y [_snap_5nm [expr {$row_y + $bus_yoff}]]
  set y_lo  $row_y
  set y_hi  [expr {$row_y + 3780}]

  set iterms [$net getITerms]
  set pins [list]
  foreach iterm $iterms {
    set box [_iterm_m1_box $iterm]
    if {$box eq ""} { return "" }
    lassign $box x0 y0 x1 y1
    set py [expr {($y0 + $y1) / 2}]
    if {$py < $y_lo || $py >= $y_hi} { return "" }
    set cx [_snap_5nm [expr {($x0 + $x1) / 2}]]
    set sy [_snap_5nm $py]

    set picked ""
    foreach cand [list $cx] {
      set ok 1
      foreach kx $skip_xs {
        if {[expr {abs($cand - $kx)}] < 480} { set ok 0; break }
      }
      if {$ok} { set picked $cand; break }
    }
    if {$picked eq ""} {
      puts "INFO: Skipping [$net getName] (pin [$iterm getName] at $cx within 480nm of PDN M2 stripe)"
      return ""
    }
    lappend pins [list $picked $sy]
  }
  if {[llength $pins] < 2} { return "" }

  set min_x [lindex [lindex $pins 0] 0]
  set max_x $min_x
  foreach p $pins {
    set sx [lindex $p 0]
    if {$sx < $min_x} { set min_x $sx }
    if {$sx > $max_x} { set max_x $sx }
  }
  return [list $min_x $max_x $bus_y $pins]
}

proc _emit_net_buses {tech net bus_list via12 via23} {
  set m1 [$tech findLayer Metal1]
  set m3 [$tech findLayer Metal3]
  set m2 [$tech findLayer Metal2]

  set wire [$net getWire]
  if {$wire eq "NULL"} {
    set wire [odb::dbWire_create $net]
  }
  set enc [odb::dbWireEncoder]
  $enc begin $wire

  set total_pins 0
  foreach bus $bus_list {
    lassign $bus min_x max_x bus_y pins
    $enc newPath $m3 "ROUTED"
    $enc addPoint $min_x $bus_y
    $enc addPoint $max_x $bus_y

    foreach p $pins {
      lassign $p sx sy
      $enc newPath $m1 "ROUTED"
      $enc addPoint $sx $sy
      if {$via12 ne ""} { $enc addTechVia $via12 }
      if {$sy != $bus_y} {
        $enc addPoint $sx $bus_y
      }
      if {$via23 ne ""} { $enc addTechVia $via23 }

      set py0 [expr {($sy < $bus_y ? $sy : $bus_y) - 145}]
      set py1 [expr {($sy > $bus_y ? $sy : $bus_y) + 145}]
      if {[expr {$py1 - $py0}] < 520} {
        set mid [_snap_5nm [expr {($py0 + $py1) / 2}]]
        set py0 [expr {$mid - 260}]
        set py1 [expr {$mid + 260}]
      }
      set py0 [_snap_5nm $py0]
      set py1 [_snap_5nm $py1]
      $enc newPath $m2 "ROUTED"
      $enc addPoint $sx $bus_y
      $enc addRect -145 [expr {$py0 - $bus_y}] 145 [expr {$py1 - $bus_y}]
    }
    incr total_pins [llength $pins]
  }
  $enc end
  return $total_pins
}

proc generate_dual_latch_fixed_m3_buses {} {
  set db    [ord::get_db]
  set block [ord::get_db_block]
  set tech  [$db getTech]

  set via12 [_find_tech_via $tech "Metal1" "Metal2" 350]
  set via23 [_find_tech_via $tech "Metal2" "Metal3" 350]
  if {$via12 eq "" || $via23 eq ""} {
    puts "WARNING: Could not find narrow Via12/Via23 tech vias; skipping fixed M3 bus generation."
    return
  }

  # Collect VPWR/VGND vertical Metal2 stripe centers so taps never land on PDN stripes.
  set pdn_xs [list]
  foreach nname [list "VPWR" "VGND"] {
    set pnet [$block findNet $nname]
    if {$pnet eq "NULL"} { continue }
    foreach sw [$pnet getSWires] {
      foreach b [$sw getWires] {
        if {[$b isVia]} { continue }
        if {[[$b getTechLayer] getName] eq "Metal2" && ([$b yMax] - [$b yMin]) > 50000} {
          lappend pdn_xs [expr {([$b xMin] + [$b xMax]) / 2}]
        }
      }
    }
  }

  array unset net_buses
  array unset net_objs

  proc _queue_bus {nb_var no_var net row_y bus_yoff skip_xs} {
    upvar 1 $nb_var net_buses
    upvar 1 $no_var net_objs
    if {$net eq "NULL"} { return }
    set bus [_collect_m3_row_bus $net $row_y $bus_yoff $skip_xs]
    if {$bus eq ""} { return }
    set nname [$net getName]
    set net_objs($nname) $net
    lappend net_buses($nname) $bus
  }

  foreach bank_spec {{u_bank_a 0} {u_bank_b 16}} {
    lassign $bank_spec bank r_base
    for {set w 0} {$w < 16} {incr w} {
      set r [expr {$r_base + $w}]
      set ry [expr {int(round(($r + 1) * 3780))}]
      set g  [expr {$w / 4}]
      set lw [expr {$w % 4}]
      _queue_bus net_buses net_objs [_find_grp_word_net $block $bank $g $lw "row_tie_hi"] $ry 1680 $pdn_xs
      _queue_bus net_buses net_objs [_find_bus_net $block "${bank}.word_clk" $w] $ry 2100 $pdn_xs
    }
  }

  set routed_nets 0
  set routed_buses 0
  set routed_pins 0
  foreach nname [array names net_buses] {
    set cnt [_emit_net_buses $tech $net_objs($nname) $net_buses($nname) $via12 $via23]
    incr routed_nets
    incr routed_buses [llength $net_buses($nname)]
    incr routed_pins $cnt
  }

  puts "INFO: Pre-routed $routed_buses regular fixed Metal3 row buses across $routed_nets nets ($routed_pins pins) using [$via12 getName] / [$via23 getName]."
}

generate_dual_latch_fixed_m3_buses
