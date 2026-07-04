## ============================================================================
## snn_top.xdc  —  Zybo Z7 Phase 1 constraints
## ============================================================================

## ── System clock (125 MHz, pin K17) ─────────────────────────────────────────
set_property PACKAGE_PIN K17 [get_ports orig_clk]
set_property IOSTANDARD LVCMOS33 [get_ports orig_clk]

## ── Reset button (BTN0, pin K18) ────────────────────────────────────────────
set_property PACKAGE_PIN K18 [get_ports btn_rst]
set_property IOSTANDARD LVCMOS33 [get_ports btn_rst]

## ── LEDs (LD0–LD3) ──────────────────────────────────────────────────────────
set_property PACKAGE_PIN M14 [get_ports {led[0]}]
set_property PACKAGE_PIN M15 [get_ports {led[1]}]
set_property PACKAGE_PIN G14 [get_ports {led[2]}]
set_property PACKAGE_PIN D18 [get_ports {led[3]}]

set_property IOSTANDARD LVCMOS33 [get_ports {led[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {led[3]}]
## ── JXADC differential analog inputs ──────────────────────
──────────────────
## Sensor cell 0 &2 → VAUX[14]

## Sensor cell 1&3→ VAUX[7]


set_property PACKAGE_PIN K16 [get_ports vauxp15]
set_property PACKAGE_PIN J16 [get_ports vauxn15]
set_property PACKAGE_PIN L14 [get_ports vauxp7]
set_property PACKAGE_PIN L15 [get_ports vauxn7]
set_property PACKAGE_PIN N15 [get_ports vauxp14]
set_property PACKAGE_PIN N16 [get_ports vauxn14]
set_property PACKAGE_PIN K14 [get_ports vauxp6]
set_property PACKAGE_PIN J14 [get_ports vauxn6]

## Waive XADC analog pin bank voltage DRC - XADC bypasses IO buffers,
## VCCO bank voltage does not apply to analog inputs. This is expected.

## ── False path on reset (async button, synchronised in RTL) ─────────────────
set_false_path -from [get_ports btn_rst]

set_property IOSTANDARD LVCMOS33 [get_ports vauxn6]
set_property IOSTANDARD LVCMOS33 [get_ports vauxn7]
set_property IOSTANDARD LVCMOS33 [get_ports vauxn14]
set_property IOSTANDARD LVCMOS33 [get_ports vauxn15]
set_property IOSTANDARD LVCMOS33 [get_ports vauxp6]
set_property IOSTANDARD LVCMOS33 [get_ports vauxp7]
set_property IOSTANDARD LVCMOS33 [get_ports vauxp14]
set_property IOSTANDARD LVCMOS33 [get_ports vauxp15]

## PMOD JB - Top Row (Spikes)
set_property -dict {PACKAGE_PIN V8 IOSTANDARD LVCMOS33} [get_ports {led_pmod[0]}]
set_property -dict {PACKAGE_PIN W8 IOSTANDARD LVCMOS33} [get_ports {led_pmod[1]}]
set_property -dict {PACKAGE_PIN U7 IOSTANDARD LVCMOS33} [get_ports {led_pmod[2]}]
set_property -dict {PACKAGE_PIN V7 IOSTANDARD LVCMOS33} [get_ports {led_pmod[3]}]

## PMOD JB - Bottom Row (Threshold Bits)
#set_property -dict {PACKAGE_PIN Y7 IOSTANDARD LVCMOS33} [get_ports {Vthreshold[0]}]
#set_property -dict {PACKAGE_PIN Y6 IOSTANDARD LVCMOS33} [get_ports {Vthreshold[1]}]
#set_property -dict {PACKAGE_PIN V6 IOSTANDARD LVCMOS33} [get_ports {Vthreshold[2]}]
#set_property -dict {PACKAGE_PIN W6 IOSTANDARD LVCMOS33} [get_ports {Vthreshold[3]}]

## ── PMOD JC - Top Row (Matrix Column Drivers) ───────────────────────────────
## JC Pin 1 (V15) -> Column 1
set_property -dict {PACKAGE_PIN V15 IOSTANDARD LVCMOS33} [get_ports col1]
## JC Pin 2 (W15) -> Column 2
set_property -dict {PACKAGE_PIN W15 IOSTANDARD LVCMOS33} [get_ports col2]


set_property MARK_DEBUG true [get_nets {spike_out[0]}]
set_property MARK_DEBUG true [get_nets {spike_out[1]}]
set_property MARK_DEBUG true [get_nets {spike_out[2]}]
set_property MARK_DEBUG true [get_nets {spike_out[3]}]






create_debug_core u_ila_0 ila
set_property ALL_PROBE_SAME_MU true [get_debug_cores u_ila_0]
set_property ALL_PROBE_SAME_MU_CNT 2 [get_debug_cores u_ila_0]
set_property C_ADV_TRIGGER false [get_debug_cores u_ila_0]
set_property C_DATA_DEPTH 1024 [get_debug_cores u_ila_0]
set_property C_EN_STRG_QUAL true [get_debug_cores u_ila_0]
set_property C_INPUT_PIPE_STAGES 0 [get_debug_cores u_ila_0]
set_property C_TRIGIN_EN false [get_debug_cores u_ila_0]
set_property C_TRIGOUT_EN false [get_debug_cores u_ila_0]
set_property port_width 1 [get_debug_ports u_ila_0/clk]
connect_debug_port u_ila_0/clk [get_nets [list clock_scaler/inst/clk_out1]]
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe0]
set_property port_width 13 [get_debug_ports u_ila_0/probe0]
connect_debug_port u_ila_0/probe0 [get_nets [list {Vmem2[0]} {Vmem2[1]} {Vmem2[2]} {Vmem2[3]} {Vmem2[4]} {Vmem2[5]} {Vmem2[6]} {Vmem2[7]} {Vmem2[8]} {Vmem2[9]} {Vmem2[10]} {Vmem2[11]} {Vmem2[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe1]
set_property port_width 13 [get_debug_ports u_ila_0/probe1]
connect_debug_port u_ila_0/probe1 [get_nets [list {Vth1[0]} {Vth1[1]} {Vth1[2]} {Vth1[3]} {Vth1[4]} {Vth1[5]} {Vth1[6]} {Vth1[7]} {Vth1[8]} {Vth1[9]} {Vth1[10]} {Vth1[11]} {Vth1[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe2]
set_property port_width 13 [get_debug_ports u_ila_0/probe2]
connect_debug_port u_ila_0/probe2 [get_nets [list {Vmem0[0]} {Vmem0[1]} {Vmem0[2]} {Vmem0[3]} {Vmem0[4]} {Vmem0[5]} {Vmem0[6]} {Vmem0[7]} {Vmem0[8]} {Vmem0[9]} {Vmem0[10]} {Vmem0[11]} {Vmem0[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe3]
set_property port_width 13 [get_debug_ports u_ila_0/probe3]
connect_debug_port u_ila_0/probe3 [get_nets [list {Vmem1[0]} {Vmem1[1]} {Vmem1[2]} {Vmem1[3]} {Vmem1[4]} {Vmem1[5]} {Vmem1[6]} {Vmem1[7]} {Vmem1[8]} {Vmem1[9]} {Vmem1[10]} {Vmem1[11]} {Vmem1[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe4]
set_property port_width 13 [get_debug_ports u_ila_0/probe4]
connect_debug_port u_ila_0/probe4 [get_nets [list {Vmem3[0]} {Vmem3[1]} {Vmem3[2]} {Vmem3[3]} {Vmem3[4]} {Vmem3[5]} {Vmem3[6]} {Vmem3[7]} {Vmem3[8]} {Vmem3[9]} {Vmem3[10]} {Vmem3[11]} {Vmem3[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe5]
set_property port_width 13 [get_debug_ports u_ila_0/probe5]
connect_debug_port u_ila_0/probe5 [get_nets [list {Vth0[0]} {Vth0[1]} {Vth0[2]} {Vth0[3]} {Vth0[4]} {Vth0[5]} {Vth0[6]} {Vth0[7]} {Vth0[8]} {Vth0[9]} {Vth0[10]} {Vth0[11]} {Vth0[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe6]
set_property port_width 13 [get_debug_ports u_ila_0/probe6]
connect_debug_port u_ila_0/probe6 [get_nets [list {Vth2[0]} {Vth2[1]} {Vth2[2]} {Vth2[3]} {Vth2[4]} {Vth2[5]} {Vth2[6]} {Vth2[7]} {Vth2[8]} {Vth2[9]} {Vth2[10]} {Vth2[11]} {Vth2[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe7]
set_property port_width 13 [get_debug_ports u_ila_0/probe7]
connect_debug_port u_ila_0/probe7 [get_nets [list {Vth3[0]} {Vth3[1]} {Vth3[2]} {Vth3[3]} {Vth3[4]} {Vth3[5]} {Vth3[6]} {Vth3[7]} {Vth3[8]} {Vth3[9]} {Vth3[10]} {Vth3[11]} {Vth3[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe8]
set_property port_width 13 [get_debug_ports u_ila_0/probe8]
connect_debug_port u_ila_0/probe8 [get_nets [list {syn_in3[0]} {syn_in3[1]} {syn_in3[2]} {syn_in3[3]} {syn_in3[4]} {syn_in3[5]} {syn_in3[6]} {syn_in3[7]} {syn_in3[8]} {syn_in3[9]} {syn_in3[10]} {syn_in3[11]} {syn_in3[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe9]
set_property port_width 4 [get_debug_ports u_ila_0/probe9]
connect_debug_port u_ila_0/probe9 [get_nets [list {led_r[0]} {led_r[1]} {led_r[2]} {led_r[3]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe10]
set_property port_width 16 [get_debug_ports u_ila_0/probe10]
connect_debug_port u_ila_0/probe10 [get_nets [list {spike_count_probe[0]} {spike_count_probe[1]} {spike_count_probe[2]} {spike_count_probe[3]} {spike_count_probe[4]} {spike_count_probe[5]} {spike_count_probe[6]} {spike_count_probe[7]} {spike_count_probe[8]} {spike_count_probe[9]} {spike_count_probe[10]} {spike_count_probe[11]} {spike_count_probe[12]} {spike_count_probe[13]} {spike_count_probe[14]} {spike_count_probe[15]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe11]
set_property port_width 1 [get_debug_ports u_ila_0/probe11]
connect_debug_port u_ila_0/probe11 [get_nets [list {spike_out_orig[3]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe12]
set_property port_width 13 [get_debug_ports u_ila_0/probe12]
connect_debug_port u_ila_0/probe12 [get_nets [list {syn_in0[0]} {syn_in0[1]} {syn_in0[2]} {syn_in0[3]} {syn_in0[4]} {syn_in0[5]} {syn_in0[6]} {syn_in0[7]} {syn_in0[8]} {syn_in0[9]} {syn_in0[10]} {syn_in0[11]} {syn_in0[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe13]
set_property port_width 13 [get_debug_ports u_ila_0/probe13]
connect_debug_port u_ila_0/probe13 [get_nets [list {syn_in1[0]} {syn_in1[1]} {syn_in1[2]} {syn_in1[3]} {syn_in1[4]} {syn_in1[5]} {syn_in1[6]} {syn_in1[7]} {syn_in1[8]} {syn_in1[9]} {syn_in1[10]} {syn_in1[11]} {syn_in1[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe14]
set_property port_width 4 [get_debug_ports u_ila_0/probe14]
connect_debug_port u_ila_0/probe14 [get_nets [list {spike_out[0]} {spike_out[1]} {spike_out[2]} {spike_out[3]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe15]
set_property port_width 13 [get_debug_ports u_ila_0/probe15]
connect_debug_port u_ila_0/probe15 [get_nets [list {syn_in2[0]} {syn_in2[1]} {syn_in2[2]} {syn_in2[3]} {syn_in2[4]} {syn_in2[5]} {syn_in2[6]} {syn_in2[7]} {syn_in2[8]} {syn_in2[9]} {syn_in2[10]} {syn_in2[11]} {syn_in2[12]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe16]
set_property port_width 12 [get_debug_ports u_ila_0/probe16]
connect_debug_port u_ila_0/probe16 [get_nets [list {u_xadc/adc_vaux14[0]} {u_xadc/adc_vaux14[1]} {u_xadc/adc_vaux14[2]} {u_xadc/adc_vaux14[3]} {u_xadc/adc_vaux14[4]} {u_xadc/adc_vaux14[5]} {u_xadc/adc_vaux14[6]} {u_xadc/adc_vaux14[7]} {u_xadc/adc_vaux14[8]} {u_xadc/adc_vaux14[9]} {u_xadc/adc_vaux14[10]} {u_xadc/adc_vaux14[11]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe17]
set_property port_width 5 [get_debug_ports u_ila_0/probe17]
connect_debug_port u_ila_0/probe17 [get_nets [list {u_xadc/channel_out[0]} {u_xadc/channel_out[1]} {u_xadc/channel_out[2]} {u_xadc/channel_out[3]} {u_xadc/channel_out[4]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe18]
set_property port_width 16 [get_debug_ports u_ila_0/probe18]
connect_debug_port u_ila_0/probe18 [get_nets [list {u_xadc/do_out[0]} {u_xadc/do_out[1]} {u_xadc/do_out[2]} {u_xadc/do_out[3]} {u_xadc/do_out[4]} {u_xadc/do_out[5]} {u_xadc/do_out[6]} {u_xadc/do_out[7]} {u_xadc/do_out[8]} {u_xadc/do_out[9]} {u_xadc/do_out[10]} {u_xadc/do_out[11]} {u_xadc/do_out[12]} {u_xadc/do_out[13]} {u_xadc/do_out[14]} {u_xadc/do_out[15]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe19]
set_property port_width 12 [get_debug_ports u_ila_0/probe19]
connect_debug_port u_ila_0/probe19 [get_nets [list {u_xadc/adc_vaux7[0]} {u_xadc/adc_vaux7[1]} {u_xadc/adc_vaux7[2]} {u_xadc/adc_vaux7[3]} {u_xadc/adc_vaux7[4]} {u_xadc/adc_vaux7[5]} {u_xadc/adc_vaux7[6]} {u_xadc/adc_vaux7[7]} {u_xadc/adc_vaux7[8]} {u_xadc/adc_vaux7[9]} {u_xadc/adc_vaux7[10]} {u_xadc/adc_vaux7[11]}]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe20]
set_property port_width 1 [get_debug_ports u_ila_0/probe20]
connect_debug_port u_ila_0/probe20 [get_nets [list u_xadc/drdy_out]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe21]
set_property port_width 1 [get_debug_ports u_ila_0/probe21]
connect_debug_port u_ila_0/probe21 [get_nets [list u_xadc/eoc_out]]
create_debug_port u_ila_0 probe
set_property PROBE_TYPE DATA_AND_TRIGGER [get_debug_ports u_ila_0/probe22]
set_property port_width 1 [get_debug_ports u_ila_0/probe22]
connect_debug_port u_ila_0/probe22 [get_nets [list slow_tick]]
set_property C_CLK_INPUT_FREQ_HZ 300000000 [get_debug_cores dbg_hub]
set_property C_ENABLE_CLK_DIVIDER false [get_debug_cores dbg_hub]
set_property C_USER_SCAN_CHAIN 1 [get_debug_cores dbg_hub]
connect_debug_port dbg_hub/clk [get_nets clk]
