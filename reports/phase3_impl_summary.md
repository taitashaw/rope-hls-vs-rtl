# Phase 3: Vivado OOC implementation, by stage

Author: John Bagshaw. Out-of-context on xczu7ev-ffvc1156-2-e at a 2.500 ns
(400 MHz) target. Stages are reported separately and never merged: HLS
C-synthesis estimate, Vivado post-synthesis, Vivado post-route. Every number
traces to a committed report. The constraint-limited Fmax is 1000 / (period
minus WNS); it is constraint-limited, not the result of a frequency sweep.

The RTL side is the normalized wrapper rope_rtl_axis_wrapper (the hand engine
plus the position-replay FIFO), synthesized and routed by scripts/wrapper_impl.tcl.
The HLS side is the rope_hls kernel implemented OOC by the HLS tool's own Vivado
flow (vitis-run --mode hls --impl); the HLS wrapper rope_hls_axis_wrapper adds no
logic (port rename plus TKEEP/TSTRB tie-offs), so its overhead is approximately
zero and the kernel implementation is the wrapper implementation.

## Stage 1: HLS C-synthesis estimate (HLS-EST, not physical)

| metric | value | source |
|---|---|---|
| Estimated clock | 3.711 ns (uncertainty 0.68) | reports/hls_csynth.rpt |
| II | 1 | reports/hls_csynth.rpt |
| Iteration latency | 90 cycles | reports/hls_csynth.rpt |
| LUT / FF / DSP / BRAM18K | 51839 / 43478 / 184 / 4 | reports/hls_csynth.rpt |

The RTL kernel is hand-written and has no HLS estimate stage.

## Stage 2: Vivado post-synthesis (setup WNS)

| kernel | post-synth WNS | source |
|---|---|---|
| RTL wrapper | +1.016 ns | reports/rtl_wrap_postsynth_timing_summary.rpt |
| HLS kernel | -0.721 ns (538 failing endpoints) | reports/hls_wrap_postsynth_timing.rpt |

## Stage 3: Vivado post-route (the real comparison)

| metric | RTL wrapper | HLS kernel | source |
|---|---|---|---|
| Clock target | 2.500 ns (400 MHz) | 2.500 ns (400 MHz) | timing summaries |
| Setup WNS | +0.405 ns (0 failing) | -0.521 ns (446 failing) | *_postroute timing |
| Hold WHS | +0.037 ns | +0.019 ns | *_postroute timing |
| Timing met | yes, all constraints met | no, not met | *_postroute timing |
| Pass at 400 MHz | PASS | FAIL | derived from WNS |
| Constraint-limited Fmax (period minus WNS, NOT swept) | 477 MHz | 331 MHz | manifests |
| CLB LUTs (total) | 350 | 26779 | *_utilization.rpt |
| LUT as logic | 196 | 25144 | *_utilization.rpt |
| LUT as memory | 154 | 1635 | *_utilization.rpt |
| CLB Registers (FF) | 304 | 20110 | *_utilization.rpt |
| DSPs | 16 | 184 | *_utilization.rpt |
| Block RAM Tile (18K eq.) | 0 | 2 | *_utilization.rpt |
| URAM | 0 | 0 | *_utilization.rpt |
| Critical-path logic levels | 1 | 11 | *_critical_path / paths |
| Critical-path description | input-FIFO read pointer into a rotation-PE DSP A input | float multiply (fmul) DSP cascade output, 3.014 ns data path, 68 percent logic | *_critical_path / *_postroute timing |

Evidence: reports/rtl_wrap_postroute_timing_summary.rpt, rtl_wrap_postroute_timing.rpt,
rtl_wrap_utilization.rpt, rtl_wrap_critical_path.txt, rtl_wrap_impl_manifest.txt;
reports/hls_wrap_postroute_timing.rpt, hls_wrap_utilization.rpt,
hls_wrap_critical_path.rpt, hls_wrap_postsynth_timing.rpt.

## Wrapper overhead (reported separately)

The RTL wrapper adds the position-replay FIFO over the Phase R bare engine
(reports/rtl_utilization.rpt: 303 LUT / 169 FF / 16 DSP / 0 BRAM, WNS +0.369):
LUT 303 to 350 (+47), FF 169 to 304 (+135), DSP unchanged at 16, BRAM unchanged
at 0; post-route WNS +0.369 to +0.405 (both meet 400 MHz). The HLS wrapper adds
no logic, so its overhead is approximately zero.

## Result

At 400 MHz post-route, the hand-RTL wrapper meets timing (WNS +0.405) using 350
LUT, 304 FF, 16 DSP, 0 BRAM. The naive HLS kernel fails timing (WNS -0.521,
constraint-limited 331 MHz) using 26779 LUT, 20110 FF, 184 DSP, 2 BRAM, its
critical path a float-multiply DSP cascade with 11 logic levels. These are real
post-route numbers, not estimates, and are never merged with the Stage 1 HLS
estimate above.
