// rope_axis_smoke_tb.sv - Phase 2A clean-traffic smoke test for the selectable
// top. Drives the shared Q1.15 vectors through whichever implementation is
// selected (IMPLEMENTATION generic), checks every output beat and the
// reconstructed m_axis_tuser against the golden, and binds axis_assertions on
// both faces. This is a short equivalence/compile check; full latency and
// jitter measurement is Phase 2B.
//
// PASS criterion (implementation-agnostic): all output beats received, output
// position correct, and worst per-lane error within 2 LSB (hand RTL is bit
// exact = 0 LSB; the naive HLS deviates by up to 2 LSB by design, finding F1).
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps
`include "vectors/config.vh"

module rope_axis_smoke_tb;

    parameter IMPLEMENTATION = "RTL";

    localparam int DW    = 128;
    localparam int UW    = 16;
    localparam int LANES = `CFG_PAIRS_PER_CYCLE * 2;          // 8
    localparam int BEATS = `CFG_HEAD_DIM / LANES;            // 16
    localparam int NT    = `CFG_N_TESTS;                     // 16
    localparam int NBEATS = NT * BEATS;                      // 256

    logic aclk = 0, aresetn = 0;
    always #5 aclk = ~aclk;                                  // 100 MHz (functional)

    logic                s_tvalid, s_tready, s_tlast;
    logic [DW-1:0]       s_tdata;
    logic [UW-1:0]       s_tuser;
    logic                m_tvalid, m_tready, m_tlast;
    logic [DW-1:0]       m_tdata;
    logic [UW-1:0]       m_tuser;

    rope_selectable_top #(.IMPLEMENTATION(IMPLEMENTATION)) dut (
        .aclk(aclk), .aresetn(aresetn),
        .s_axis_tvalid(s_tvalid), .s_axis_tready(s_tready),
        .s_axis_tdata(s_tdata), .s_axis_tuser(s_tuser), .s_axis_tlast(s_tlast),
        .m_axis_tvalid(m_tvalid), .m_axis_tready(m_tready),
        .m_axis_tdata(m_tdata), .m_axis_tuser(m_tuser), .m_axis_tlast(m_tlast)
    );

    axis_assertions #(.DW(DW), .UW(UW), .LABEL("s_axis")) u_sa (
        .clk(aclk), .rstn(aresetn), .tvalid(s_tvalid), .tready(s_tready),
        .tdata(s_tdata), .tuser(s_tuser), .tlast(s_tlast));
    axis_assertions #(.DW(DW), .UW(UW), .LABEL("m_axis")) u_ma (
        .clk(aclk), .rstn(aresetn), .tvalid(m_tvalid), .tready(m_tready),
        .tdata(m_tdata), .tuser(m_tuser), .tlast(m_tlast));

    reg [15:0] stim_mem [0:NT*`CFG_HEAD_DIM-1];
    reg [15:0] exp_mem  [0:NT*`CFG_HEAD_DIM-1];
    reg [15:0] pos_mem  [0:NT-1];

    integer bit_exact = 0, mism = 0, max_lsb = 0, beats_out = 0;
    integer x_count = 0, frame_fail = 0;

    // ----- driver: continuous valid, all heads back to back -----
    task automatic drive_all;
        integer t, b, lane, idx;
        begin
            s_tvalid = 0; s_tlast = 0; s_tdata = 0; s_tuser = 0;
            @(posedge aclk);
            for (t = 0; t < NT; t = t + 1) begin
                for (b = 0; b < BEATS; b = b + 1) begin
                    for (lane = 0; lane < LANES; lane = lane + 1) begin
                        idx = t*`CFG_HEAD_DIM + b*LANES + lane;
                        s_tdata[lane*16 +: 16] = stim_mem[idx];
                    end
                    s_tuser  = pos_mem[t];
                    s_tlast  = (b == BEATS-1);
                    s_tvalid = 1;
                    @(posedge aclk);
                    while (!s_tready) @(posedge aclk);   // hold beat until accepted
                end
            end
            s_tvalid = 0; s_tlast = 0;
        end
    endtask

    // ----- collector: clean ready, check every output beat -----
    // Consume the stream framed by the kernel's own TLAST: head index advances on
    // each accepted TLAST, beat index resets per head. This is robust to any fixed
    // leading latency and does not assume a rigid beat-0 alignment.
    task automatic collect_all;
        integer t, b, lane, idx, lsb, got, exp, head_beats;
        begin
            t = 0; b = 0; head_beats = 0;
            while (t < NT) begin
                @(posedge aclk);
                if (m_tvalid && m_tready) begin
                    if (beats_out < 34)
                        $display("[dbg] n=%0d head=%0d beat=%0d tuser=%0d tlast=%0d d0=%0d exp_here=%0d",
                                 beats_out, t, b, m_tuser, m_tlast, $signed(m_tdata[15:0]),
                                 $signed(exp_mem[t*`CFG_HEAD_DIM + b*LANES]));
                    for (lane = 0; lane < LANES; lane = lane + 1) begin
                        idx = t*`CFG_HEAD_DIM + b*LANES + lane;
                        if (^m_tdata[lane*16 +: 16] === 1'bx) begin
                            x_count = x_count + 1;
                            mism    = mism + 1;
                        end else begin
                            got = $signed(m_tdata[lane*16 +: 16]);
                            exp = $signed(exp_mem[idx]);
                            lsb = (got > exp) ? (got - exp) : (exp - got);
                            if (lsb > max_lsb) max_lsb = lsb;
                            if (got == exp) bit_exact = bit_exact + 1; else mism = mism + 1;
                        end
                    end
                    if (m_tuser !== pos_mem[t]) begin
                        frame_fail = frame_fail + 1;
                        if (frame_fail <= 4)
                            $display("[FAIL] head %0d beat %0d: m_tuser=%0d expected position=%0d",
                                     t, b, m_tuser, pos_mem[t]);
                    end
                    head_beats = head_beats + 1;
                    beats_out  = beats_out + 1;
                    if (m_tlast) begin
                        if (head_beats != BEATS) begin
                            frame_fail = frame_fail + 1;
                            if (frame_fail <= 6)
                                $display("[FAIL] head %0d emitted %0d beats (expected %0d)",
                                         t, head_beats, BEATS);
                        end
                        t = t + 1; b = 0; head_beats = 0;
                    end else begin
                        b = (b + 1 < BEATS) ? (b + 1) : (BEATS - 1);
                    end
                end
            end
        end
    endtask

    // ----- watchdog -----
    initial begin
        #500000;
        $display("[FAIL] watchdog timeout: beats_out=%0d of %0d", beats_out, NBEATS);
        $display("RESULT: FAIL");
        $finish;
    end

    initial begin
        $readmemh("stim.hex",      stim_mem);
        $readmemh("expected.hex",  exp_mem);
        $readmemh("positions.hex", pos_mem);
        $display("[smoke] IMPLEMENTATION=%s NBEATS=%0d", IMPLEMENTATION, NBEATS);

        m_tready = 1;            // ready from the very start so no first beat is missed
        aresetn = 0;
        repeat (8) @(posedge aclk);
        aresetn = 1;
        repeat (2) @(posedge aclk);

        fork
            drive_all;
            collect_all;
        join

        $display("[smoke] IMPLEMENTATION=%s beats_out=%0d bit_exact=%0d mism=%0d max_lsb=%0d x_count=%0d frame_fail=%0d",
                 IMPLEMENTATION, beats_out, bit_exact, mism, max_lsb, x_count, frame_fail);
        if (beats_out == NBEATS && x_count == 0 && frame_fail == 0 && mism == 0 && max_lsb == 0)
            $display("RESULT: PASS (%0d beats, bit-exact, position+TLAST aligned)", beats_out);
        else if (beats_out == NBEATS && x_count == 0 && frame_fail == 0 && max_lsb <= 2)
            $display("RESULT: PASS-WITHIN-TOLERANCE (%0d beats, worst %0d LSB, position+TLAST aligned)",
                     beats_out, max_lsb);
        else
            $display("RESULT: FAIL (beats_out=%0d x_count=%0d frame_fail=%0d mism=%0d max_lsb=%0d)",
                     beats_out, x_count, frame_fail, mism, max_lsb);
        $finish;
    end

endmodule
