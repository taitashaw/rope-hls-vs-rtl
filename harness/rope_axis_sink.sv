// rope_axis_sink.sv - synthesizable AXI4-Stream slave for the integration
// showcase. Always ready; counts accepted beats and TLAST-delimited heads. The
// counters are top-level outputs so synthesis cannot optimize the chain away.
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps

module rope_axis_sink #(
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
    output reg  [31:0]             beat_count,
    output reg  [31:0]             head_count
);
    assign s_axis_tready = 1'b1;

    always @(posedge aclk or negedge aresetn) begin
        if (!aresetn) begin
            beat_count <= 32'd0; head_count <= 32'd0;
        end else if (s_axis_tvalid && s_axis_tready) begin
            beat_count <= beat_count + 1'b1;
            if (s_axis_tlast) head_count <= head_count + 1'b1;
        end
    end
endmodule
