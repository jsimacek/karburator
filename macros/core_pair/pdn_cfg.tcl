# Declarative PDN config for core_pair.
# All post-PDN ODB processing (SRAM bridges/trims/M3 buses, dual_latch M3 bridges,
# pin-segment halos) lives in Python: macros/core_pair/post_pdn.py (Karburator.PostPdnOdbPy).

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
