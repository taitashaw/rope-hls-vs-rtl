// rope_hls.cpp - naive, idiomatic HLS RoPE rotary engine.
//
// This is deliberately the obvious way an engineer would first write RoPE in
// HLS: compute the per-pair rotation angle live and call float trig
// (hls::cosf / hls::sinf) for every pair of every beat. No precomputed sin/cos
// LUT (that is the documented v1.1 follow-up). The point of the bake-off is to
// measure what the default HLS path actually costs, so the pragma is written
// as II=1 and the tool reports whether it closes.
//
// Shared AXI4-Stream contract (docs/CONTRACT.md), identical to rtl/rope_engine_axis.v:
//   TDATA 128b = 8 x Q1.15 = 4 (even, odd) rotation pairs per beat
//   TUSER 16b  = position index m
//   TLAST 1b   = end of head
//
// Convention matched bit-for-bit against golden/rope_golden.py:
//   head_dim = 128, n_pairs = 64, pairs_per_cycle = 4, beats_per_head = 16
//   theta_i  = 10000^(-2 i / head_dim),  i in [0, n_pairs)
//   beat b carries head elements [8b .. 8b+7]; lane j = element (8b + j)
//   PE g (0..3): pair i = 4b + g, even = lane 2g, odd = lane 2g+1
//   x_even' = x_even*cos(m*theta_i) - x_odd*sin(m*theta_i)
//   x_odd'  = x_even*sin(m*theta_i) + x_odd*cos(m*theta_i)
//   Q1.15 result truncates toward minus infinity and saturates to int16.
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0

#include "ap_axi_sdata.h"
#include "hls_stream.h"
#include "ap_fixed.h"
#include "ap_int.h"
#include "hls_math.h"

#define HEAD_DIM         128
#define N_PAIRS          (HEAD_DIM / 2)            // 64
#define PAIRS_PER_CYCLE  4
#define BEATS_PER_HEAD   (N_PAIRS / PAIRS_PER_CYCLE) // 16
#define ROPE_BASE        10000.0f

// 128b data, 16b user, no id/dest fields.
typedef ap_axiu<128, 16, 0, 0> beat_t;

// Live float trig is rounded to Q1.15 the same way the golden's float_to_q15
// does (round to nearest, ties to even), so the cos/sin operands entering the
// rotation are bit-identical in format to the golden and the RTL LUT. This is
// a numeric-format match, not a precomputed sin/cos table: cosf/sinf are still
// evaluated live per pair below.
typedef ap_fixed<16, 1, AP_RND_CONV, AP_SAT> trig_q15_t;

// Saturate a wide signed result to Q1.15 int16 range, matching golden sat16.
static ap_int<16> sat16(ap_int<32> v) {
    if (v > 32767)       return (ap_int<16>)32767;
    else if (v < -32768) return (ap_int<16>)(-32768);
    else                 return (ap_int<16>)v;
}

void rope_hls(hls::stream<beat_t> &in, hls::stream<beat_t> &out) {
#pragma HLS INTERFACE axis port=in
#pragma HLS INTERFACE axis port=out
#pragma HLS INTERFACE ap_ctrl_none port=return

    static int beat_in_head = 0;   // 0..BEATS_PER_HEAD-1, free-running across beats

beats:
    while (!in.empty()) {
#pragma HLS PIPELINE II=1
        beat_t b = in.read();
        beat_t o;
        o.user = b.user;
        o.last = b.last;
        o.keep = b.keep;
        o.strb = b.strb;

        const int pos = (int)b.user;   // RoPE position m, same for all beats of a head

    pairs:
        for (int g = 0; g < PAIRS_PER_CYCLE; g++) {
#pragma HLS UNROLL
            const int i = beat_in_head * PAIRS_PER_CYCLE + g;   // global pair index

            // Live trig - the naive path under measurement.
            const float theta = hls::powf(ROPE_BASE, -2.0f * (float)i / (float)HEAD_DIM);
            const float angle = (float)pos * theta;
            const float c = hls::cosf(angle);
            const float s = hls::sinf(angle);

            // Quantize the live trig to Q1.15 (same format as the golden / RTL LUT).
            trig_q15_t cq = c;
            trig_q15_t sq = s;
            const ap_int<16> cos_q = (ap_int<16>)cq.range(15, 0);
            const ap_int<16> sin_q = (ap_int<16>)sq.range(15, 0);

            // Q1.15 lanes as signed int16.
            const ap_int<16> xe = (ap_int<16>)b.data.range(16 * (2 * g) + 15,     16 * (2 * g));
            const ap_int<16> xo = (ap_int<16>)b.data.range(16 * (2 * g + 1) + 15, 16 * (2 * g + 1));

            // Exact golden datapath: integer products, combined, >>>15 (floor), saturate.
            const ap_int<32> p0 = (ap_int<32>)xe * cos_q;
            const ap_int<32> p1 = (ap_int<32>)xo * sin_q;
            const ap_int<32> p2 = (ap_int<32>)xe * sin_q;
            const ap_int<32> p3 = (ap_int<32>)xo * cos_q;
            const ap_int<16> ye = sat16((p0 - p1) >> 15);
            const ap_int<16> yo = sat16((p2 + p3) >> 15);

            o.data.range(16 * (2 * g) + 15,     16 * (2 * g))     = ye.range(15, 0);
            o.data.range(16 * (2 * g + 1) + 15, 16 * (2 * g + 1)) = yo.range(15, 0);
        }

        out.write(o);

        if (b.last) beat_in_head = 0;
        else        beat_in_head = (beat_in_head + 1) % BEATS_PER_HEAD;
    }
}
