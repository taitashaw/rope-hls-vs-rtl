# hls_xsim.tcl - Vivado-project XSim of the HLS-exported RoPE kernel behind the
# shared contract. The HLS netlist instantiates Xilinx Floating-Point IP (fmul,
# sitofp, fpext) whose simulation models Vivado must generate from the .xci, so a
# project-based sim is used (scripts-only, so vectors can be staged before run).
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0

set ROOT  [pwd]
set proj  build/hls_xsim
set hlsv  $ROOT/build/hls/hls/syn/verilog
set ipdir $ROOT/build/hls/hls/impl/ip/hdl/ip

file delete -force $proj
create_project hls_xsim $proj -part xczu7ev-ffvc1156-2-e -force

# HLS Floating-Point IP: read and generate simulation models.
read_ip [glob $ipdir/*/*.xci]
generate_target simulation [get_ips]

# HLS exported netlist + wrappers + assertions + testbench (+ RTL sources so the
# unselected RTL wrapper still resolves at compile).
add_files [glob $hlsv/*.v]
add_files [glob $ROOT/rtl/*.sv]
add_files $ROOT/rtl/rope_engine_axis.v
add_files [glob $ROOT/wrappers/*.sv]
add_files $ROOT/harness/axis_assertions.sv
add_files -fileset sim_1 $ROOT/harness/rope_axis_smoke_tb.sv

set_property top rope_axis_smoke_tb [get_filesets sim_1]
# Select the HLS implementation and point the include search at the vectors dir.
set_property -name {xsim.elaborate.xelab.more_options} \
             -value {-generic_top "IMPLEMENTATION=HLS"} -objects [get_filesets sim_1]
set_property include_dirs [list $ROOT/build/hls_xsim_inc] [get_filesets sim_1]
# Run long enough to cover the testbench watchdog (TB calls $finish when done).
set_property -name {xsim.simulate.runtime} -value {600us} -objects [get_filesets sim_1]

# Generate the compile/elaborate/simulate scripts without running, so the shell
# wrapper can stage the .hex vectors into the run directory first.
launch_simulation -scripts_only

set simdir [get_property DIRECTORY [current_fileset -simset]]
puts "ROPE_SIM_SCRIPT_DIR=$proj/hls_xsim.sim/sim_1/behav/xsim"
