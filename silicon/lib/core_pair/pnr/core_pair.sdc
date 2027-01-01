# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0
#
# SDC constraints for core_pair (macros/core_pair)
#   - clk: 60 MHz system clock (16.67 ns)
#   - Constrains the 8 crossbar output ports (out_side0/1, out_oe, out_tx_d)
#     with realistic top-level wire+fanout load (0.35 pF) so core_pair's own
#     resizer inserts strong output drivers (buf_8/buf_16) and characterizes
#     them cleanly in the generated .lib without relying on top_macro workarounds.

current_design $::env(DESIGN_NAME)

set clk_period 16.67
if { [info exists ::env(CLOCK_PERIOD)] } {
    set clk_period $::env(CLOCK_PERIOD)
}
set io_delay [expr $clk_period * 0.2]

create_clock -name clk -period $clk_period [get_ports {clk}]
set_clock_transition 0.15 [get_clocks {clk}]
set_clock_uncertainty 0.25 [get_clocks {clk}]

set_input_delay  $io_delay -clock [get_clocks {clk}] -add_delay [all_inputs -no_clocks]
set_output_delay $io_delay -clock [get_clocks {clk}] -add_delay [all_outputs]

set_load -pin_load 0.006 [all_outputs]
set xbar_out_ports [get_ports -quiet {out_side0[*] out_side1[*] out_oe[*] out_tx_d[*]}]
if { [llength $xbar_out_ports] > 0 } {
    set_load -pin_load 0.35 $xbar_out_ports
    set_max_capacitance 0.50 $xbar_out_ports
}
