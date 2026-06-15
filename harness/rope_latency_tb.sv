// rope_latency_tb.sv - Phase 2B cycle-accurate latency harness for the selectable
// top. Drives the shared vectors with continuous input valid and varies only the
// OUTPUT ready per traffic mode (clean / bp / burst). Timestamps every beat and
// emits one CSV row per output beat. Heads are framed by the kernel's own TLAST
// so the HLS first-head one-beat loss (F4) does not corrupt later heads; head 0
// is tagged so the analysis can exclude it for HLS.
//
// Three latency definitions kept distinct:
//   compute (acceptance)   = output_valid_cycle  - input_accept_cycle
//   retirement             = output_accept_cycle - input_accept_cycle
//   backpressure_cycles    = output_accept_cycle - output_valid_cycle
// True internal-compute latency is read from CLEAN mode (backpressure_cycles 0,
// no upstream stall). Output-stall delay is in backpressure_cycles / retirement,
// never labeled as compute jitter.
//
// Plusargs: +MODE=clean|bp|burst   +CSV=<path>
// Generic:  IMPLEMENTATION=RTL|HLS
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps
`include "vectors/config.vh"

module rope_latency_tb;

    parameter IMPLEMENTATION = "RTL";

    localparam int DW    = 128;
    localparam int UW    = 16;
    localparam int LANES = `CFG_PAIRS_PER_CYCLE * 2;     // 8
    localparam int BEATS = `CFG_HEAD_DIM / LANES;        // 16
    localparam int NT    = `CFG_N_TESTS;                 // 16

    logic aclk = 0, aresetn = 0;
    always #5 aclk = ~aclk;
    longint unsigned cyc = 0;
    always @(posedge aclk) cyc <= cyc + 1;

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

    axis_assertions #(.DW(DW), .UW(UW), .LABEL("m_axis")) u_ma (
        .clk(aclk), .rstn(aresetn), .tvalid(m_tvalid), .tready(m_tready),
        .tdata(m_tdata), .tuser(m_tuser), .tlast(m_tlast));

    reg [15:0] stim_mem [0:NT*`CFG_HEAD_DIM-1];
    reg [15:0] exp_mem  [0:NT*`CFG_HEAD_DIM-1];
    reg [15:0] pos_mem  [0:NT-1];
    longint unsigned in_accept_cyc [0:NT-1][0:BEATS-1];

    string mode = "clean";
    string csv_path = "results/latency.csv";
    integer csv;

    // ----- output ready per mode -----
    reg [15:0] lfsr = 16'hBEEF;
    integer    burst_cnt = 0;
    always @(posedge aclk or negedge aresetn) begin
        if (!aresetn) lfsr <= 16'hBEEF;
        else          lfsr <= {lfsr[14:0], lfsr[15]^lfsr[13]^lfsr[12]^lfsr[10]};
    end
    always @(*) begin
        if      (mode == "clean") m_tready = 1'b1;
        else if (mode == "bp")    m_tready = (lfsr[7:0] < 8'd153);   // ~0.6 ready
        else                      m_tready = (burst_cnt >= 12);      // stall 12, accept 4
    end
    always @(posedge aclk or negedge aresetn) begin
        if (!aresetn) burst_cnt <= 0;
        else          burst_cnt <= (burst_cnt >= 15) ? 0 : burst_cnt + 1;
    end

    // ----- input driver: continuous valid, framed into 16-beat heads -----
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
                    while (!s_tready) @(posedge aclk);
                    in_accept_cyc[t][b] = cyc;     // beat accepted this cycle
                end
            end
            s_tvalid = 0; s_tlast = 0;
        end
    endtask

    // ----- output collector: per-beat timestamps + CSV, TLAST-framed -----
    task automatic collect_all;
        integer t, b, lane, idx, lsb, got, exp, beat_match;
        longint unsigned in_c, fv_c;
        integer awaiting_valid, maxerr;
        begin
            t = 0; b = 0; awaiting_valid = 1; fv_c = 0;
            while (t < NT) begin
                @(posedge aclk);
                // first cycle this output beat presents valid
                if (m_tvalid && awaiting_valid) begin
                    fv_c = cyc;
                    awaiting_valid = 0;
                end
                // beat accepted
                if (m_tvalid && m_tready) begin
                    in_c = in_accept_cyc[t][b];
                    beat_match = 1; maxerr = 0;
                    for (lane = 0; lane < LANES; lane = lane + 1) begin
                        idx = t*`CFG_HEAD_DIM + b*LANES + lane;
                        got = $signed(m_tdata[lane*16 +: 16]);
                        exp = $signed(exp_mem[idx]);
                        lsb = (got > exp) ? (got - exp) : (exp - got);
                        if (^m_tdata[lane*16 +: 16] === 1'bx) begin beat_match = 0; lsb = 99999; end
                        if (lsb != 0) beat_match = 0;
                        if (lsb > maxerr) maxerr = lsb;
                    end
                    // token_idx,beat,position,in_accept,out_valid,out_accept,compute,retire,bit_exact,max_abs_err_lsb,tlast,bp_cycles
                    $fwrite(csv, "%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d,%0d\n",
                            t, b, pos_mem[t], in_c, fv_c, cyc,
                            (fv_c - in_c), (cyc - in_c), beat_match, maxerr,
                            m_tlast, (cyc - fv_c));
                    awaiting_valid = 1;
                    if (m_tlast) begin t = t + 1; b = 0; end
                    else         b = (b + 1 < BEATS) ? (b + 1) : (BEATS - 1);
                end
            end
        end
    endtask

    initial begin
        #2000000;
        $display("[FAIL] latency watchdog timeout in mode %s", mode);
        if (csv) $fclose(csv);
        $finish;
    end

    initial begin
        if (!$value$plusargs("MODE=%s", mode))  mode = "clean";
        if (!$value$plusargs("CSV=%s", csv_path)) csv_path = "results/latency.csv";
        $readmemh("stim.hex",      stim_mem);
        $readmemh("expected.hex",  exp_mem);
        $readmemh("positions.hex", pos_mem);
        csv = $fopen(csv_path, "w");
        $fwrite(csv, "token_idx,beat,position,input_accept_cycle,output_valid_cycle,output_accept_cycle,compute_latency_cycles,retirement_latency_cycles,bit_exact,max_abs_err_lsb,tlast,backpressure_cycles\n");
        $display("[latency] IMPLEMENTATION=%s MODE=%s CSV=%s", IMPLEMENTATION, mode, csv_path);

        m_tready = 1;
        aresetn = 0;
        repeat (8) @(posedge aclk);
        aresetn = 1;
        repeat (2) @(posedge aclk);

        fork
            drive_all;
            collect_all;
        join

        $fclose(csv);
        $display("[latency] done IMPLEMENTATION=%s MODE=%s", IMPLEMENTATION, mode);
        $finish;
    end

endmodule
