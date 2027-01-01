# Stock LibreLane PDN config for tt_um_karburator (zero custom Python steps).
# Compatible with TinyTapeout/tt-gds-action@ttihp27a.
#
# Defines the stdcell Metal1/Metal4 grid without -pins (so PDN does not export
# 1.2 um stripe ports that fail TT pin_check.py), then wraps `pdngen` to run
# the post-PDN odb additions immediately before OpenROAD's check_power_grid:
#   1. Bottom-edge Metal3 VGND/VPWR abutment bus + Via3_s arrays to Metal4
#   2. 4 TT-compliant 2.2 um full-height west-strip Metal4 PG ports (BPins)
#   3. 3 placement blockages (top corridor + east strip)

set_voltage_domain -name CORE -power $::env(VDD_PIN) -ground $::env(GND_PIN)

add_global_connection -net $::env(VDD_PIN) -inst_pattern ".*u_pair.*" -pin_pattern "^VPWR$" -power
add_global_connection -net $::env(GND_PIN) -inst_pattern ".*u_pair.*" -pin_pattern "^VGND$" -ground

define_pdn_grid -name stdcell_grid -voltage_domains CORE
add_pdn_stripe -grid stdcell_grid -layer $::env(PDN_RAIL_LAYER) -width $::env(PDN_RAIL_WIDTH) -offset $::env(PDN_RAIL_OFFSET) -followpins
add_pdn_stripe -grid stdcell_grid -layer $::env(PDN_VERTICAL_LAYER) -width $::env(PDN_VWIDTH) -pitch $::env(PDN_VPITCH) -offset $::env(PDN_VOFFSET) -spacing $::env(PDN_VSPACING)
add_pdn_connect -grid stdcell_grid -layers "$::env(PDN_RAIL_LAYER) $::env(PDN_VERTICAL_LAYER)"

proc _karb_get_swire {block net_name} {
    set net [$block findNet $net_name]
    if {$net eq "NULL"} { error "Karburator PDN: net $net_name not found" }
    set swires [$net getSWires]
    if {[llength $swires] > 0} {
        return [lindex $swires 0]
    }
    return [odb::dbSWire_create $net "ROUTED"]
}

proc _karb_add_strap_with_vias {block tech net_name layer_name x0_um y0_um x1_um y1_um conn_layer_name via_name} {
    set um 1000
    set x0 [expr {round($x0_um * $um)}]
    set y0 [expr {round($y0_um * $um)}]
    set x1 [expr {round($x1_um * $um)}]
    set y1 [expr {round($y1_um * $um)}]
    set layer [$tech findLayer $layer_name]
    set conn_layer [$tech findLayer $conn_layer_name]
    set via [$tech findVia $via_name]
    set swire [_karb_get_swire $block $net_name]

    odb::dbSBox_create $swire $layer $x0 $y0 $x1 $y1 "STRIPE"

    # Snapshot intersections before adding vias
    set hits {}
    foreach w [$swire getWires] {
        if {[$w isVia] || [$w getTechLayer] ne $conn_layer} { continue }
        set ix0 [expr {max($x0, [$w xMin])}]
        set iy0 [expr {max($y0, [$w yMin])}]
        set ix1 [expr {min($x1, [$w xMax])}]
        set iy1 [expr {min($y1, [$w yMax])}]
        if {$ix1 > $ix0 && $iy1 > $iy0} {
            lappend hits [list $ix0 $iy0 $ix1 $iy1]
        }
    }
    set vias_added 0
    foreach h $hits {
        lassign $h ix0 iy0 ix1 iy1
        set cx [expr {($ix0 + $ix1) / 2}]
        set cy [expr {($iy0 + $iy1) / 2}]
        if {($ix1 - $ix0) >= 1000 && ($iy1 - $iy0) >= 1000} {
            foreach sx {-250 250} {
                foreach sy {-350 350} {
                    odb::dbSBox_create $swire $via [expr {$cx + $sx}] [expr {$cy + $sy}] "STRIPE"
                    incr vias_added
                }
            }
        } else {
            odb::dbSBox_create $swire $via $cx $cy "STRIPE"
            incr vias_added
        }
    }
    puts "INFO: Karburator PDN: $net_name $layer_name ($x0_um,$y0_um)-($x1_um,$y1_um) um, $vias_added $via_name at [llength $hits] intersection(s)."
}

proc _karb_add_bpin_strap {block tech net_name layer_name x0_um y0_um x1_um y1_um} {
    set um 1000
    set x0 [expr {round($x0_um * $um)}]
    set y0 [expr {round($y0_um * $um)}]
    set x1 [expr {round($x1_um * $um)}]
    set y1 [expr {round($y1_um * $um)}]
    set layer [$tech findLayer $layer_name]
    set swire [_karb_get_swire $block $net_name]

    odb::dbSBox_create $swire $layer $x0 $y0 $x1 $y1 "STRIPE"

    set bterm [$block findBTerm $net_name]
    if {$bterm eq "NULL"} {
        set net [$block findNet $net_name]
        if {$net eq "NULL"} { error "Karburator PDN: net $net_name not found for BTerm" }
        set bterm [odb::dbBTerm_create $net $net_name]
        $bterm setSigType [$net getSigType]
        $bterm setIoType "INOUT"
        $bterm setSpecial
        puts "INFO: Karburator PDN: created missing $net_name BTerm ([$net getSigType], INOUT, SPECIAL)."
    }
    set bpin [odb::dbBPin_create $bterm]
    odb::dbBox_create $bpin $layer $x0 $y0 $x1 $y1
    $bpin setPlacementStatus "FIRM"
    puts "INFO: Karburator PDN: exposed $net_name $layer_name BPin ($x0_um,$y0_um)-($x1_um,$y1_um) um."
}

proc _karb_add_blockage {block x0_um y0_um x1_um y1_um reason} {
    set um 1000
    set x0 [expr {round($x0_um * $um)}]
    set y0 [expr {round($y0_um * $um)}]
    set x1 [expr {round($x1_um * $um)}]
    set y1 [expr {round($y1_um * $um)}]
    odb::dbBlockage_create $block $x0 $y0 $x1 $y1
    puts "INFO: Karburator PDN: placement blockage ($x0_um,$y0_um)-($x1_um,$y1_um) um ($reason)."
}

proc _karb_post_pdn {} {
    set db [ord::get_db]
    set tech [$db getTech]
    set block [[$db getChip] getBlock]

    # 1. Bottom-edge Metal3 abutment bus tying core_pair macros into stdcell_grid M4 stripes
    _karb_add_strap_with_vias $block $tech "VGND" "Metal3" 0.00  7.96 1724.16  9.16 "Metal4" "Via3_s"
    _karb_add_strap_with_vias $block $tech "VPWR" "Metal3" 0.00  9.56 1724.16 10.76 "Metal4" "Via3_s"

    # 2. TT-compliant 2.2 um full-height west-strip Metal4 PG ports
    _karb_add_bpin_strap $block $tech "VGND" "Metal4" 30.72 3.56 32.92 707.08
    _karb_add_bpin_strap $block $tech "VPWR" "Metal4" 34.72 3.56 36.92 707.08
    _karb_add_bpin_strap $block $tech "VGND" "Metal4" 75.68 3.56 77.88 707.08
    _karb_add_bpin_strap $block $tech "VPWR" "Metal4" 79.68 3.56 81.88 707.08

    # 3. Placement blockages (keep logic out of top corridor and east strip)
    _karb_add_blockage $block   84.48 687.96 1724.16 710.64 "Top corridor above core_pair macros"
    _karb_add_blockage $block 1712.64   0.00 1724.16 264.60 "East strip lower blockage"
    _karb_add_blockage $block 1712.64 506.52 1724.16 710.64 "East strip upper blockage"
}

if {[info commands _karb_orig_pdngen] eq ""} {
    rename pdngen _karb_orig_pdngen
    proc pdngen {args} {
        _karb_orig_pdngen {*}$args
        _karb_post_pdn
    }
}
