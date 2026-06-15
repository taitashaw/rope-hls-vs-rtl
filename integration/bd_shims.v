// bd_shims.v - thin Verilog wrappers so the SystemVerilog source, sink, and RTL
// wrapper can be used as module references in the IP Integrator block design.
// Vivado rejects SystemVerilog as the top file of a module reference
// (filemgmt 56-195); these .v shims are valid tops and their SV submodules
// synthesize normally underneath.
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps

module rope_axis_src_bd (
    input  wire         aclk,
    input  wire         aresetn,
    output wire         m_axis_tvalid,
    input  wire         m_axis_tready,
    output wire [127:0] m_axis_tdata,
    output wire [15:0]  m_axis_tkeep,
    output wire [15:0]  m_axis_tstrb,
    output wire [15:0]  m_axis_tuser,
    output wire         m_axis_tlast
);
    rope_axis_src #(.TDATA_WIDTH(128), .TUSER_WIDTH(16), .BEATS_PER_HEAD(16)) u (
        .aclk(aclk), .aresetn(aresetn),
        .m_axis_tvalid(m_axis_tvalid), .m_axis_tready(m_axis_tready),
        .m_axis_tdata(m_axis_tdata), .m_axis_tkeep(m_axis_tkeep),
        .m_axis_tstrb(m_axis_tstrb), .m_axis_tuser(m_axis_tuser),
        .m_axis_tlast(m_axis_tlast)
    );
endmodule

module rope_axis_sink_bd (
    input  wire         aclk,
    input  wire         aresetn,
    input  wire         s_axis_tvalid,
    output wire         s_axis_tready,
    input  wire [127:0] s_axis_tdata,
    input  wire [15:0]  s_axis_tuser,
    input  wire         s_axis_tlast,
    output wire [31:0]  beat_count,
    output wire [31:0]  head_count
);
    rope_axis_sink #(.TDATA_WIDTH(128), .TUSER_WIDTH(16)) u (
        .aclk(aclk), .aresetn(aresetn),
        .s_axis_tvalid(s_axis_tvalid), .s_axis_tready(s_axis_tready),
        .s_axis_tdata(s_axis_tdata), .s_axis_tuser(s_axis_tuser),
        .s_axis_tlast(s_axis_tlast),
        .beat_count(beat_count), .head_count(head_count)
    );
endmodule

module rope_rtl_axis_wrapper_bd (
    input  wire         aclk,
    input  wire         aresetn,
    input  wire         s_axis_tvalid,
    output wire         s_axis_tready,
    input  wire [127:0] s_axis_tdata,
    input  wire [15:0]  s_axis_tuser,
    input  wire         s_axis_tlast,
    output wire         m_axis_tvalid,
    input  wire         m_axis_tready,
    output wire [127:0] m_axis_tdata,
    output wire [15:0]  m_axis_tuser,
    output wire         m_axis_tlast
);
    rope_rtl_axis_wrapper #(.TDATA_WIDTH(128), .TUSER_WIDTH(16)) u (
        .aclk(aclk), .aresetn(aresetn),
        .s_axis_tvalid(s_axis_tvalid), .s_axis_tready(s_axis_tready),
        .s_axis_tdata(s_axis_tdata), .s_axis_tuser(s_axis_tuser), .s_axis_tlast(s_axis_tlast),
        .m_axis_tvalid(m_axis_tvalid), .m_axis_tready(m_axis_tready),
        .m_axis_tdata(m_axis_tdata), .m_axis_tuser(m_axis_tuser), .m_axis_tlast(m_axis_tlast)
    );
endmodule
