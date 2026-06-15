# rtl_impl.tcl - out-of-context synth + implementation of the hand-RTL RoPE
# kernel (rope_engine_axis) on xczu7ev-ffvc1156-2-e, reporting real post-route
# timing. Driven by scripts/run_rtl_impl.sh.
#
# Env overrides:
#   ROPE_PERIOD_NS  clock period in ns (default 2.500 = 400 MHz)
#   ROPE_RETIMING   1 to enable synthesis retiming (default 0)
#   ROPE_OUTDIR     report output directory (default reports)
#   ROPE_BUILD      build/run directory (default build/rtl_impl)
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0

set ROOT     [pwd]
set part     xczu7ev-ffvc1156-2-e
set period   [expr {[info exists ::env(ROPE_PERIOD_NS)] ? $::env(ROPE_PERIOD_NS) : 2.500}]
set retiming [expr {[info exists ::env(ROPE_RETIMING)]  ? $::env(ROPE_RETIMING)  : 0}]
set outdir   [expr {[info exists ::env(ROPE_OUTDIR)]    ? $::env(ROPE_OUTDIR)    : "reports"}]
set bdir     [expr {[info exists ::env(ROPE_BUILD)]     ? $::env(ROPE_BUILD)     : "build/rtl_impl"}]
file mkdir $outdir
file mkdir $bdir

puts "ROPE: part=$part period=${period}ns retiming=$retiming"

# --- sources ---------------------------------------------------------------
read_verilog -sv [glob $ROOT/rtl/*.sv]
read_verilog     $ROOT/rtl/rope_engine_axis.v

# --- constraints (period overridden to $period) ----------------------------
set xdc $bdir/rope_ooc_run.xdc
set fh [open $xdc w]
puts $fh "create_clock -name clk -period $period \[get_ports clk\]"
puts $fh "set_false_path -from \[get_ports rst_n\]"
close $fh
read_xdc $xdc

# --- synthesis (OOC) -------------------------------------------------------
if {$retiming} {
    synth_design -top rope_engine_axis -part $part -mode out_of_context -retiming
} else {
    synth_design -top rope_engine_axis -part $part -mode out_of_context
}
write_checkpoint -force $bdir/post_synth.dcp
report_timing_summary -file $outdir/rtl_postsynth_timing_summary.rpt

# --- implementation --------------------------------------------------------
opt_design
place_design
phys_opt_design
route_design
phys_opt_design
write_checkpoint -force $bdir/post_route.dcp

# --- reports (post-route) --------------------------------------------------
report_timing_summary -file $outdir/rtl_postroute_timing_summary.rpt
report_timing -max_paths 20 -nworst 20 -delay_type max -file $outdir/rtl_postroute_timing.rpt
report_utilization            -file $outdir/rtl_utilization.rpt
report_utilization -hierarchical -file $outdir/rtl_hierarchy_utilization.rpt
report_clock_interaction      -file $outdir/rtl_clock_interaction.rpt
report_design_analysis -timing -file $outdir/rtl_design_analysis.rpt

# --- critical path digest --------------------------------------------------
set wns [get_property SLACK [get_timing_paths -max_paths 1 -delay_type max]]
set fh [open $outdir/rtl_critical_path.txt w]
puts $fh "Post-route worst setup path (period ${period} ns, part $part)"
puts $fh "WNS = $wns ns"
puts $fh ""
report_timing -max_paths 1 -delay_type max -input_pins -return_string >> $outdir/rtl_critical_path.txt
close $fh

# --- manifest --------------------------------------------------------------
set fh [open $outdir/rtl_impl_manifest.txt w]
puts $fh "RTL OOC implementation manifest"
puts $fh "top: rope_engine_axis"
puts $fh "part: $part"
puts $fh "clock period: $period ns"
puts $fh "retiming: $retiming"
puts $fh "checkpoint: $bdir/post_route.dcp"
puts $fh "post-route WNS: $wns ns"
close $fh

puts "ROPE: post-route WNS = $wns ns at ${period} ns"
