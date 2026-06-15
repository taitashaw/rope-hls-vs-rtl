# build_integrated_design.tcl - reproducible integrated design: project, sources,
# HLS IP catalog, block design, validation, real BD image, synthesis, and
# implementation where feasible. Integrated reports are written separately from
# the OOC kernel reports.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0

set ROOT [pwd]
set part xczu7ev-ffvc1156-2-e
set prj  build/integration_prj

file delete -force $prj
create_project rope_integration $prj -part $part -force

# HLS packaged IP into the catalog.
set_property ip_repo_paths $ROOT/build/hls/hls/impl/ip [current_project]
update_ip_catalog
set hls_vlnv [lindex [lsort [get_ipdefs -all *rope_hls*]] end]
puts "ROPE: HLS IP VLNV = $hls_vlnv"

# RTL + harness sources for the module references.
add_files -norecurse [list \
    {*}[glob $ROOT/rtl/*.sv] \
    $ROOT/rtl/rope_engine_axis.v \
    $ROOT/wrappers/rope_rtl_axis_wrapper.sv \
    $ROOT/harness/rope_axis_src.sv \
    $ROOT/harness/rope_axis_sink.sv \
    $ROOT/integration/bd_shims.v ]
update_compile_order -fileset sources_1

source $ROOT/integration/create_bd.tcl
rope_create_bd $hls_vlnv

set bd [get_files rope_integration.bd]
make_wrapper -files $bd -top
add_files -norecurse [glob $prj/*.gen/sources_1/bd/rope_integration/hdl/rope_integration_wrapper.v]
set_property top rope_integration_wrapper [current_fileset]
update_compile_order -fileset sources_1

add_files -fileset constrs_1 -norecurse $ROOT/integration/constraints.xdc

# BD-level DRC. The real BD image is rendered separately by
# integration/render_bd_image.tcl (write_bd_layout needs the GUI engine).
open_bd_design $bd
report_drc -file $ROOT/reports/integration_drc_bd.rpt

# Synthesis (integrated; HLS IP synthesizes OOC as a sub-run).
launch_runs synth_1 -jobs 8
wait_on_run synth_1
open_run synth_1
report_utilization     -file $ROOT/reports/integration_utilization_synth.rpt
report_timing_summary  -file $ROOT/reports/integration_timing_synth.rpt

# Implementation where feasible.
if {[catch {
    launch_runs impl_1 -jobs 8
    wait_on_run impl_1
    open_run impl_1
    report_utilization    -file $ROOT/reports/integration_utilization.rpt
    report_timing_summary -file $ROOT/reports/integration_timing.rpt
    report_drc            -file $ROOT/reports/integration_drc.rpt
    set wns [get_property STATS.WNS [get_runs impl_1]]
    puts "ROPE: integrated post-route WNS = $wns ns"
} err]} {
    puts "ROPE: implementation did not complete cleanly: $err"
}
puts "ROPE: integration build done"
