# create_bd.tcl - build the rope_integration block design: both kernels on the
# shared AXI4-Stream contract, each with a traffic source and sink, sharing one
# clock and one active-low reset. The hand-RTL kernel is a module reference
# (rope_rtl_axis_wrapper); the HLS kernel is its packaged IP. Sourced by
# integration/build_integrated_design.tcl.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0

proc rope_create_bd {hls_vlnv} {
    create_bd_design rope_integration

    # External clock and active-low reset.
    create_bd_port -dir I -type clk -freq_hz 400000000 clk
    create_bd_port -dir I -type rst resetn
    set_property CONFIG.POLARITY {ACTIVE_LOW} [get_bd_ports resetn]

    # RTL chain: source -> hand-RTL wrapper -> sink.
    create_bd_cell -type module -reference rope_axis_src_bd        src_rtl
    create_bd_cell -type module -reference rope_rtl_axis_wrapper_bd rtl_kernel
    create_bd_cell -type module -reference rope_axis_sink_bd       sink_rtl

    # HLS chain: source -> HLS IP -> sink.
    create_bd_cell -type module -reference rope_axis_src_bd  src_hls
    create_bd_cell -type ip -vlnv $hls_vlnv               hls_kernel
    create_bd_cell -type module -reference rope_axis_sink_bd sink_hls

    # Clock and reset to every cell.
    foreach c {src_rtl rtl_kernel sink_rtl src_hls sink_hls} {
        connect_bd_net [get_bd_ports clk]    [get_bd_pins $c/aclk]
        connect_bd_net [get_bd_ports resetn] [get_bd_pins $c/aresetn]
    }
    connect_bd_net [get_bd_ports clk]    [get_bd_pins hls_kernel/ap_clk]
    connect_bd_net [get_bd_ports resetn] [get_bd_pins hls_kernel/ap_rst_n]

    # AXIS interface nets (no TDATA width adapters: all 128-bit, contract-identical).
    connect_bd_intf_net [get_bd_intf_pins src_rtl/m_axis]    [get_bd_intf_pins rtl_kernel/s_axis]
    connect_bd_intf_net [get_bd_intf_pins rtl_kernel/m_axis] [get_bd_intf_pins sink_rtl/s_axis]
    connect_bd_intf_net [get_bd_intf_pins src_hls/m_axis]    [get_bd_intf_pins hls_kernel/in_r]
    connect_bd_intf_net [get_bd_intf_pins hls_kernel/out_r]  [get_bd_intf_pins sink_hls/s_axis]

    # Expose sink counters so the chains are not optimized away.
    foreach s {sink_rtl sink_hls} {
        foreach p {beat_count head_count} {
            create_bd_port -dir O -from 31 -to 0 ${s}_${p}
            connect_bd_net [get_bd_ports ${s}_${p}] [get_bd_pins $s/$p]
        }
    }

    validate_bd_design
    save_bd_design
}
