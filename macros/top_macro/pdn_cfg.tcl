# Minimal declarative PDN config for full-chip macro-tiled tt_um_karburator.
# Top-corridor Metal4 PG buses and macro pin tabs are declared in config.json PG_STRAPS.
set_voltage_domain -name CORE -power $::env(VDD_PIN) -ground $::env(GND_PIN)

add_global_connection -net $::env(VDD_PIN) -inst_pattern ".*u_pair.*" -pin_pattern "^VPWR$" -power
add_global_connection -net $::env(GND_PIN) -inst_pattern ".*u_pair.*" -pin_pattern "^VGND$" -ground

define_pdn_grid -name stdcell_grid -voltage_domains CORE
# Do NOT pass -pins here: TT precheck requires every exported VGND/VPWR LEF port
# to be >= 2.1 um wide and span bottom-to-top (<= 10 um from both edges). The
# compliant full-height 2.2 um west-strip PG ports are exposed in config.json PG_STRAPS.
add_pdn_stripe -grid stdcell_grid -layer $::env(PDN_RAIL_LAYER) -width $::env(PDN_RAIL_WIDTH) -offset $::env(PDN_RAIL_OFFSET) -followpins
add_pdn_stripe -grid stdcell_grid -layer $::env(PDN_VERTICAL_LAYER) -width $::env(PDN_VWIDTH) -pitch $::env(PDN_VPITCH) -offset $::env(PDN_VOFFSET) -spacing $::env(PDN_VSPACING)
add_pdn_connect -grid stdcell_grid -layers "$::env(PDN_RAIL_LAYER) $::env(PDN_VERTICAL_LAYER)"
