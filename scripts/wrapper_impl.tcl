# wrapper_impl.tcl - OOC synth + implementation of one normalized wrapper
# (rope_rtl_axis_wrapper or rope_hls_axis_wrapper) at 2.500 ns on
# xczu7ev-ffvc1156-2-e, reporting post-synth and post-route by stage.
#
# Env: ROPE_TOP  (top module), ROPE_KIND (rtl|hls), ROPE_PFX (report prefix)
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0

set ROOT   [pwd]
set part   xczu7ev-ffvc1156-2-e
set period 2.500
set top    $::env(ROPE_TOP)
set kind   $::env(ROPE_KIND)
set pfx    $::env(ROPE_PFX)
set bdir   build/impl_$pfx
set out    reports
file mkdir $bdir
file mkdir $out

if {$kind eq "rtl"} {
    read_verilog -sv [glob $ROOT/rtl/*.sv]
    read_verilog     $ROOT/rtl/rope_engine_axis.v
    read_verilog -sv $ROOT/wrappers/rope_rtl_axis_wrapper.sv
} else {
    read_verilog -sv $ROOT/wrappers/rope_hls_axis_wrapper.sv
    read_verilog     [glob $ROOT/build/hls/hls/syn/verilog/*.v]
    read_ip          [glob $ROOT/build/hls/hls/impl/ip/hdl/ip/*/*.xci]
    # Synthesize the float IP inline with the wrapper (global mode), so the OOC
    # run includes the real IP logic rather than a locked per-IP checkpoint.
    set_property generate_synth_checkpoint false [get_files -all *.xci]
    generate_target synthesis [get_ips]
}

set xdc $bdir/ooc.xdc
set fh [open $xdc w]
puts $fh "create_clock -name aclk -period $period \[get_ports aclk\]"
puts $fh "set_false_path -from \[get_ports aresetn\]"
close $fh
read_xdc $xdc

# --- stage 2: post-synthesis ---
synth_design -top $top -part $part -mode out_of_context
report_timing_summary -file $out/${pfx}_postsynth_timing_summary.rpt
report_utilization    -file $out/${pfx}_postsynth_util.rpt
set wns_synth [get_property SLACK [get_timing_paths -max_paths 1 -delay_type max]]
puts "ROPE: $pfx post-synth WNS = $wns_synth ns"

# --- stage 3: post-route ---
opt_design
place_design
phys_opt_design
route_design
phys_opt_design
write_checkpoint -force $bdir/post_route.dcp

report_timing_summary -file $out/${pfx}_postroute_timing_summary.rpt
report_timing -max_paths 10 -nworst 10 -delay_type max -file $out/${pfx}_postroute_timing.rpt
report_utilization -file $out/${pfx}_utilization.rpt
report_utilization -hierarchical -file $out/${pfx}_hier_utilization.rpt
report_timing -max_paths 1 -delay_type max -input_pins -file $out/${pfx}_critical_path.txt

set wns  [get_property SLACK [get_timing_paths -max_paths 1 -delay_type max]]
set fmax [expr {1000.0 / ($period - $wns)}]

set fh [open $out/${pfx}_impl_manifest.txt w]
puts $fh "top: $top"
puts $fh "kind: $kind"
puts $fh "part: $part"
puts $fh "clock period: $period ns (400 MHz target)"
puts $fh "post-synth WNS: $wns_synth ns"
puts $fh "post-route WNS: $wns ns"
puts $fh "constraint-limited Fmax = 1000 / (period - WNS) = $fmax MHz (CONSTRAINT-LIMITED, not swept)"
puts $fh "checkpoint: $bdir/post_route.dcp"
close $fh
puts "ROPE: $pfx post-route WNS = $wns ns  constraint-limited Fmax = $fmax MHz"
