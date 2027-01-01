# SPDX-FileCopyrightText: © 2026 Jirka
# SPDX-License-Identifier: Apache-2.0
#
# SDC constraints for tt_um_karburator (macros/top_macro)
#   - clk       : 60 MHz system clock (16.67 ns)
#   - qspi_sclk : 40 MHz SDR max upper bound on ui_in[4] (25.00 ns)
#                 (async CDC FIFOs allow the RP2350 host to run any rate <= 40 MHz)

current_design $::env(DESIGN_NAME)

set clk_period 16.67
if { [info exists ::env(CLOCK_PERIOD)] } {
    set clk_period $::env(CLOCK_PERIOD)
}
set clk_io_delay [expr $clk_period * 0.2]

set qspi_period 25.00
set qspi_io_delay [expr $qspi_period * 0.2]

# ------------------------------------------------------------------------------
# Primary clocks
# ------------------------------------------------------------------------------
create_clock -name clk       -period $clk_period  [get_ports {clk}]
create_clock -name qspi_sclk -period $qspi_period [get_ports {ui_in[4]}]

set_clock_transition 0.15 [get_clocks {clk qspi_sclk}]
set_clock_uncertainty 0.25 [get_clocks {clk qspi_sclk}]

# clk and qspi_sclk cross only through Gray-pointer async CDC FIFOs & 2-FF syncs
set_clock_groups -asynchronous \
    -group [get_clocks {clk}] \
    -group [get_clocks {qspi_sclk}]

# ------------------------------------------------------------------------------
# I/O delays
# ------------------------------------------------------------------------------
# System clock domain ports
set_input_delay  $clk_io_delay -clock [get_clocks {clk}] -add_delay [get_ports {ena rst_n ui_in[6] ui_in[7] uio_in[*]}]
set_output_delay $clk_io_delay -clock [get_clocks {clk}] -add_delay [get_ports {uo_out[4] uo_out[6] uo_out[7] uio_out[*] uio_oe[*]}]

# QSPI clock domain ports (DIN[3:0], CS_N, DOUT[3:0], RDY)
set_input_delay  $qspi_io_delay -clock [get_clocks {qspi_sclk}] -add_delay [get_ports {ui_in[0] ui_in[1] ui_in[2] ui_in[3] ui_in[5]}]
set_output_delay $qspi_io_delay -clock [get_clocks {qspi_sclk}] -add_delay [get_ports {uo_out[0] uo_out[1] uo_out[2] uo_out[3] uo_out[5]}]

# ------------------------------------------------------------------------------
# Environment (matches LibreLane defaults for ihp-sg13cmos5l)
# ------------------------------------------------------------------------------
set_load -pin_load 0.006 [all_outputs]
set_max_fanout 16.0 [current_design]

# Limit capacitive load on core_pair output pins crossing into u_xbar.
# Keep above bare 1.0-1.5 mm wire cap (~0.30 pF) so repair_design doesn't
# force impossible mid-macro repeaters (0.20 pF caused GRT Metal3 overflow
# in v14/v15), while still splitting the 10-load 0.95 pF u_xbar fanout.
set core_pair_out_pins [get_pins -quiet -regexp {.*u_pair/(out_side[01]|out_oe|out_tx_d)\[[0-9]+\]}]
if { [llength $core_pair_out_pins] > 0 } {
    set_max_capacitance 0.45 $core_pair_out_pins
}

# Host readback & status daisy chains (W->E host_addr/host_op/host_core_sel
# through all 4 core_pairs, E->W host_rdata/sel_tx_full/sel_rx_feof back to u_qspi):
#   - host_rdata & sel_rx_feof: 2 clk cycles guaranteed by qspi_slave_async wait states
#   - sel_tx_full: qspi_sel_core is latched at byte_idx==0 and held constant >= 2 clk
#     cycles before qspi_buf_tx_push (byte_idx>=2) can sample err_status
set host_return_pins [get_pins -quiet -regexp {.*u_pair/(host_rdata_out\[[0-9]+\]|sel_tx_full_out|sel_rx_feof_out)}]
if { [llength $host_return_pins] > 0 } {
    set_multicycle_path 2 -setup -through $host_return_pins
    set_multicycle_path 1 -hold  -through $host_return_pins
}
