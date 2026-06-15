# hls_latency_xsim.tcl - Vivado-project XSim setup for the HLS latency harness.
# Generates the Xilinx Floating-Point IP models and produces compile/elaborate/
# simulate scripts (scripts-only) so the orchestration shell can stage vectors
# and ROM .dat files and run each traffic mode via plusargs.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0

set ROOT  [pwd]
set proj  build/hls_latency_xsim
set hlsv  $ROOT/build/hls/hls/syn/verilog
set ipdir $ROOT/build/hls/hls/impl/ip/hdl/ip

file delete -force $proj
create_project hls_latency_xsim $proj -part xczu7ev-ffvc1156-2-e -force

read_ip [glob $ipdir/*/*.xci]
generate_target simulation [get_ips]

add_files [glob $hlsv/*.v]
add_files [glob $ROOT/rtl/*.sv]
add_files $ROOT/rtl/rope_engine_axis.v
add_files [glob $ROOT/wrappers/*.sv]
add_files $ROOT/harness/axis_assertions.sv
add_files -fileset sim_1 $ROOT/harness/rope_latency_tb.sv

set_property top rope_latency_tb [get_filesets sim_1]
set_property -name {xsim.elaborate.xelab.more_options} \
             -value {-generic_top "IMPLEMENTATION=HLS"} -objects [get_filesets sim_1]
set_property include_dirs [list $ROOT/build/hls_latency_inc] [get_filesets sim_1]
set_property -name {xsim.simulate.runtime} -value {0ns} -objects [get_filesets sim_1]

launch_simulation -scripts_only
puts "ROPE_HLS_LAT_SCRIPTS_READY"
