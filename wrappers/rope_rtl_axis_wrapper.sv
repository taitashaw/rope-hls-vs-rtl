// rope_rtl_axis_wrapper.sv - normalize the hand-RTL rope_engine to the shared
// AXI4-Stream contract used by the bake-off.
//
// rope_engine_axis consumes the position on s_axis_tuser but does not emit it on
// the master side. The shared contract requires m_axis_tuser. Because the engine
// is an in-order streaming pipeline (one output head per input head, order
// preserved), the wrapper captures each head's position at the first accepted
// input beat and replays it on every output beat of the matching head, popping
// at the accepted output TLAST. The sideband path is 16 bits and off the engine
// critical path.
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps

module rope_rtl_axis_wrapper #(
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

    wire m_valid_i, m_last_i;
    wire [TDATA_WIDTH-1:0] m_data_i;

    rope_engine_axis u_engine (
        .clk           (aclk),
        .rst_n         (aresetn),
        .s_axis_tvalid (s_axis_tvalid),
        .s_axis_tready (s_axis_tready),
        .s_axis_tdata  (s_axis_tdata),
        .s_axis_tuser  (s_axis_tuser),
        .s_axis_tlast  (s_axis_tlast),
        .m_axis_tvalid (m_valid_i),
        .m_axis_tready (m_axis_tready),
        .m_axis_tdata  (m_data_i),
        .m_axis_tlast  (m_last_i)
    );

    assign m_axis_tvalid = m_valid_i;
    assign m_axis_tdata  = m_data_i;
    assign m_axis_tlast  = m_last_i;

    // Position sideband FIFO (in-order head positions).
    localparam int DEPTH = 8;
    reg [TUSER_WIDTH-1:0] pos_mem [0:DEPTH-1];
    reg [2:0] wr_ptr, rd_ptr;
    reg       in_head_start;

    wire s_fire = s_axis_tvalid & s_axis_tready;
    wire m_fire = m_axis_tvalid & m_axis_tready;

    always @(posedge aclk or negedge aresetn) begin
        if (!aresetn) begin
            wr_ptr        <= 3'd0;
            rd_ptr        <= 3'd0;
            in_head_start <= 1'b1;
        end else begin
            if (s_fire) begin
                if (in_head_start) begin
                    pos_mem[wr_ptr] <= s_axis_tuser;
                    wr_ptr          <= wr_ptr + 3'd1;
                end
                in_head_start <= s_axis_tlast;   // next beat after TLAST starts a head
            end
            if (m_fire & m_axis_tlast) begin
                rd_ptr <= rd_ptr + 3'd1;
            end
        end
    end

    assign m_axis_tuser = pos_mem[rd_ptr];

endmodule
