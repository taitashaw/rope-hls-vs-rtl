// rope_axis_src.sv - synthesizable AXI4-Stream master for the integration
// showcase. Emits a continuous stream framed into 16-beat heads on the shared
// contract (TDATA 128, TUSER 16 = head index, TLAST on the 16th beat). Data is a
// deterministic LCG pattern: the showcase proves the plumbing and framing, not
// numerical equivalence (that was verified in Phases 2A and 2B).
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps

module rope_axis_src #(
    parameter int TDATA_WIDTH    = 128,
    parameter int TUSER_WIDTH    = 16,
    parameter int BEATS_PER_HEAD = 16
) (
    input  wire                    aclk,
    input  wire                    aresetn,
    output wire                    m_axis_tvalid,
    input  wire                    m_axis_tready,
    output wire [TDATA_WIDTH-1:0]  m_axis_tdata,
    output wire [TDATA_WIDTH/8-1:0] m_axis_tkeep,
    output wire [TDATA_WIDTH/8-1:0] m_axis_tstrb,
    output wire [TUSER_WIDTH-1:0]  m_axis_tuser,
    output wire                    m_axis_tlast
);
    reg [3:0]              beat;
    reg [TUSER_WIDTH-1:0]  head;
    reg [31:0]             lcg;

    always @(posedge aclk or negedge aresetn) begin
        if (!aresetn) begin
            beat <= 4'd0; head <= '0; lcg <= 32'h1;
        end else if (m_axis_tvalid && m_axis_tready) begin
            lcg <= lcg * 32'd1664525 + 32'd1013904223;
            if (beat == BEATS_PER_HEAD-1) begin beat <= 4'd0; head <= head + 1'b1; end
            else                                beat <= beat + 1'b1;
        end
    end

    assign m_axis_tvalid = aresetn;                 // continuous once out of reset
    assign m_axis_tdata  = {(TDATA_WIDTH/32){lcg}}; // stable while not accepted
    assign m_axis_tkeep  = {(TDATA_WIDTH/8){1'b1}};
    assign m_axis_tstrb  = {(TDATA_WIDTH/8){1'b1}};
    assign m_axis_tuser  = head;
    assign m_axis_tlast  = (beat == BEATS_PER_HEAD-1);
endmodule
