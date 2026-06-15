// rope_hls_axis_wrapper.sv - normalize the Vitis-HLS-exported rope_hls kernel to
// the shared AXI4-Stream contract.
//
// The HLS export uses ap_clk / ap_rst_n (ap_ctrl_none, free-running) and the
// generated AXIS port names in_r_* / out_r_*, including TKEEP and TSTRB. The
// contract uses full 128-bit beats, so TKEEP and TSTRB are driven all-ones on
// the input and left unconnected on the output. ap_rst_n and aresetn are both
// active-low, so reset maps directly.
//
// The exported RTL (build/hls/hls/syn/verilog/*.v, regenerable by
// scripts/run_hls.sh) must be on the compile path alongside this wrapper.
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps

module rope_hls_axis_wrapper #(
    parameter int TDATA_WIDTH = 128,
    parameter int TUSER_WIDTH = 16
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

    localparam int KW = TDATA_WIDTH / 8;   // 16 TKEEP/TSTRB bits for 128b

    rope_hls u_hls (
        .ap_clk       (aclk),
        .ap_rst_n     (aresetn),

        .in_r_TVALID  (s_axis_tvalid),
        .in_r_TREADY  (s_axis_tready),
        .in_r_TDATA   (s_axis_tdata),
        .in_r_TUSER   (s_axis_tuser),
        .in_r_TLAST   (s_axis_tlast),
        .in_r_TKEEP   ({KW{1'b1}}),
        .in_r_TSTRB   ({KW{1'b1}}),

        .out_r_TVALID (m_axis_tvalid),
        .out_r_TREADY (m_axis_tready),
        .out_r_TDATA  (m_axis_tdata),
        .out_r_TUSER  (m_axis_tuser),
        .out_r_TLAST  (m_axis_tlast),
        .out_r_TKEEP  (),
        .out_r_TSTRB  ()
    );

endmodule
