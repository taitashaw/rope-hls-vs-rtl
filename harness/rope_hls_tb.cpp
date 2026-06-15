// rope_hls_tb.cpp - C testbench for rope_hls.
//
// Reuses the EXACT vectors emitted by golden/rope_golden.py --gen-vectors, the
// same stim.hex / positions.hex / expected.hex the RTL testbench consumes, so
// the HLS kernel is checked apples-to-apples against the identical Q1.15
// golden the RTL is checked against. Reports the measured max_abs_err and
// fails (non-zero exit) if it exceeds the published tolerance.
//
// Vector directory comes from $ROPE_VEC_DIR (set by scripts/run_hls.sh);
// falls back to golden/vectors for manual runs.
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0

#include "ap_axi_sdata.h"
#include "hls_stream.h"
#include <cstdio>
#include <cstdlib>
#include <cstdint>
#include <cmath>
#include <string>

typedef ap_axiu<128, 16, 0, 0> beat_t;

#define N_TESTS        16
#define HEAD_DIM       128
#define PAIRS_PER_CYC  4
#define LANES          (PAIRS_PER_CYC * 2)        // 8 Q1.15 lanes per beat
#define BEATS_PER_HEAD (HEAD_DIM / LANES)         // 16
#define TOL_ABS_ERR    5.58e-05                   // golden self-check bound (~1.83 LSB)

void rope_hls(hls::stream<beat_t> &in, hls::stream<beat_t> &out);

static std::string vec_dir() {
    const char *e = getenv("ROPE_VEC_DIR");
    return e ? std::string(e) : std::string("golden/vectors");
}

// Read a .hex file of one int16-per-line (lower 16 bits used). Returns count.
static int read_hex16(const std::string &path, int16_t *buf, int max_n) {
    FILE *f = fopen(path.c_str(), "r");
    if (!f) { printf("[FAIL] cannot open %s\n", path.c_str()); return -1; }
    int n = 0;
    char line[64];
    while (n < max_n && fgets(line, sizeof(line), f)) {
        if (line[0] == '\n' || line[0] == '\0') continue;
        unsigned long v = strtoul(line, nullptr, 16);
        buf[n++] = (int16_t)(uint16_t)(v & 0xFFFF);
    }
    fclose(f);
    return n;
}

int main() {
    const std::string vd = vec_dir();
    static int16_t stim[N_TESTS * HEAD_DIM];
    static int16_t expt[N_TESTS * HEAD_DIM];
    static int16_t pos[N_TESTS];

    int ns = read_hex16(vd + "/stim.hex",     stim, N_TESTS * HEAD_DIM);
    int ne = read_hex16(vd + "/expected.hex", expt, N_TESTS * HEAD_DIM);
    int np = read_hex16(vd + "/positions.hex", pos, N_TESTS);
    if (ns != N_TESTS * HEAD_DIM || ne != N_TESTS * HEAD_DIM || np != N_TESTS) {
        printf("[FAIL] vector size mismatch: stim=%d expected=%d pos=%d\n", ns, ne, np);
        return 2;
    }

    hls::stream<beat_t> in("in"), out("out");

    // Drive: one head = 16 beats, position in TUSER, TLAST on the last beat.
    for (int t = 0; t < N_TESTS; t++) {
        for (int b = 0; b < BEATS_PER_HEAD; b++) {
            beat_t beat;
            beat.data = 0;
            for (int lane = 0; lane < LANES; lane++) {
                uint16_t e = (uint16_t)stim[t * HEAD_DIM + b * LANES + lane];
                beat.data.range(16 * lane + 15, 16 * lane) = e;
            }
            beat.user = (ap_uint<16>)(uint16_t)pos[t];
            beat.last = (b == BEATS_PER_HEAD - 1) ? 1 : 0;
            beat.keep = -1;
            beat.strb = -1;
            in.write(beat);
        }
    }

    rope_hls(in, out);

    // Check every output beat against the golden expected stream.
    double max_abs_err = 0.0;
    int mismatches = 0, bit_exact = 0, total = 0;
    for (int t = 0; t < N_TESTS; t++) {
        for (int b = 0; b < BEATS_PER_HEAD; b++) {
            if (out.empty()) { printf("[FAIL] output underrun at t=%d b=%d\n", t, b); return 3; }
            beat_t o = out.read();
            for (int lane = 0; lane < LANES; lane++) {
                int16_t got = (int16_t)(uint16_t)o.data.range(16 * lane + 15, 16 * lane);
                int16_t exp = expt[t * HEAD_DIM + b * LANES + lane];
                double err = std::fabs((double)got / 32768.0 - (double)exp / 32768.0);
                if (err > max_abs_err) max_abs_err = err;
                if (got == exp) bit_exact++; else mismatches++;
                total++;
            }
        }
    }

    printf("[rope_hls_tb] elements=%d bit_exact=%d mismatches=%d max_abs_err=%.3e tol=%.3e\n",
           total, bit_exact, mismatches, max_abs_err, TOL_ABS_ERR);
    if (max_abs_err <= TOL_ABS_ERR) {
        printf("[PASS] HLS output within tolerance of the Q1.15 golden\n");
        return 0;
    }
    printf("[FAIL] HLS output exceeds tolerance\n");
    return 1;
}
