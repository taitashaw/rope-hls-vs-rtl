# Shared AXI4-Stream contract (the bake-off fairness boundary)

Both compute kernels (RTL and HLS) must expose exactly this interface so they
are drop-in interchangeable behind the same source and sink. The RTL side
already implements it verbatim; the HLS side must match it.

| Signal | Width | Meaning |
|---|---|---|
| TDATA | 128 b | 8 x Q1.15 = 4 (even, odd) rotation pairs per beat |
| TUSER | 16 b | position index m |
| TLAST | 1 b | end of head |
| TVALID / TREADY | 1 b each | standard handshake, backpressure honored |

## RTL side, already on this contract

`rtl/rope_engine_axis.v` (copied from github.com/taitashaw/rope-rotary-engine):

- `TDATA_WIDTH = 128` and `TUSER_WIDTH = 16` are fixed parameters
  (`rope_engine_axis.v:28-29`).
- Port map: `s_axis_tdata[127:0]` to `rope_engine.s_data`, `s_axis_tuser[15:0]`
  to `s_position`, `s_axis_tlast` to `s_last`, valid/ready straight through
  (`rope_engine_axis.v:35-44, 57-65`).
- 4 pairs per cycle: `PAIRS_PER_CYCLE = 4`, `HEAD_DIM = 128`
  (`rope_engine_axis.v:24,26`).

## Numerics reference

`golden/rope_golden.py` is the Q1.15 bit-accurate golden model (interleaved
pairs, theta_i = 10000^(-2i/head_dim)). It self-checks against a float
reference and emits test vectors via `--gen-vectors`. The HLS kernel must match
this model to the same tolerance the RTL does. No committed hex vector files
exist in the RTL source repo; vectors are regenerated from this model.

## HLS side, to be built (Phase 1)

`hls/rope_hls.cpp` must present `hls::stream<ap_axiu<128,16,0,0>>` in and out,
ap_fixed<16,1> lane I/O, and produce bit-identical output beats to the golden
within the published tolerance. It is the naive-but-correct comparand; the tool
reports whether II=1 closes.
