// rope_selectable_top.sv - elaboration-time selection between the hand-RTL and
// the HLS kernel behind one identical AXI4-Stream interface. Selection is by
// parameter (IMPLEMENTATION = "RTL" or "HLS"), not a runtime data-path mux, so
// the chosen implementation's timing and resources are not contaminated by the
// unselected one.
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps

module rope_selectable_top #(
    parameter         IMPLEMENTATION = "RTL",   // "RTL" or "HLS"
    parameter int     TDATA_WIDTH    = 128,
    parameter int     TUSER_WIDTH    = 16
) (
    input  wire                    aclk,
    input  wire                    aresetn,

    input  wire                    s_axis_tvalid,
    output wire                    s_axis_tready,
    input  wire [TDATA_WIDTH-1:0]  s_axis_tdata,
    input  wire [TUSER_WIDTH-1:0]  s_axis_tuser,
    input  wire                    s_axis_tlast,

    output wire                    m_axis_tvalid,
    input  wire                    m_axis_tready,
    output wire [TDATA_WIDTH-1:0]  m_axis_tdata,
    output wire [TUSER_WIDTH-1:0]  m_axis_tuser,
    output wire                    m_axis_tlast
);

    generate
        if (IMPLEMENTATION == "HLS") begin : g_impl
            rope_hls_axis_wrapper #(
                .TDATA_WIDTH(TDATA_WIDTH), .TUSER_WIDTH(TUSER_WIDTH)
            ) u_impl (
                .aclk(aclk), .aresetn(aresetn),
                .s_axis_tvalid(s_axis_tvalid), .s_axis_tready(s_axis_tready),
                .s_axis_tdata(s_axis_tdata), .s_axis_tuser(s_axis_tuser), .s_axis_tlast(s_axis_tlast),
                .m_axis_tvalid(m_axis_tvalid), .m_axis_tready(m_axis_tready),
                .m_axis_tdata(m_axis_tdata), .m_axis_tuser(m_axis_tuser), .m_axis_tlast(m_axis_tlast)
            );
        end else begin : g_impl
            rope_rtl_axis_wrapper #(
                .TDATA_WIDTH(TDATA_WIDTH), .TUSER_WIDTH(TUSER_WIDTH)
            ) u_impl (
                .aclk(aclk), .aresetn(aresetn),
                .s_axis_tvalid(s_axis_tvalid), .s_axis_tready(s_axis_tready),
                .s_axis_tdata(s_axis_tdata), .s_axis_tuser(s_axis_tuser), .s_axis_tlast(s_axis_tlast),
                .m_axis_tvalid(m_axis_tvalid), .m_axis_tready(m_axis_tready),
                .m_axis_tdata(m_axis_tdata), .m_axis_tuser(m_axis_tuser), .m_axis_tlast(m_axis_tlast)
            );
        end
    endgenerate

endmodule
