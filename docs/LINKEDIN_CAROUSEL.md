# LinkedIn carousel: 8 slides

Author: John Bagshaw. Text-only. One idea per slide. Every number is a real
Vivado post-route result or a cycle-accurate measurement from the committed
repository. The comparison is naive idiomatic HLS versus hand RTL; no company
comparison and no ranking claim. Assets are the LinkedIn-legible figures in
docs/img/carousel/ (large fonts, high contrast, mobile-readable). The jitter
chart is intentionally omitted.

Design defaults for all slides: dark text on light background, one headline, one
chart, generous margins, source line in small type at the foot of any slide with
a chart.

---

## Slide 1: Hook

Headline: Functional simulation passed. The silicon was wrong.

Body: I built the same FPGA accelerator twice and pushed both to 400 MHz. The
naive HLS version passed C simulation, missed timing, and dropped an output beat
that simulation never showed.

Chart: docs/img/carousel/carousel_timing.png
Source artifact: reports/rtl_wrap_postroute_timing_summary.rpt,
reports/hls_wrap_postroute_timing.rpt
Design guidance: lead slide; let the green-versus-red bars carry the contrast.
Alt text: Bar chart of post-route setup worst slack at 400 MHz; hand RTL positive
0.405 ns met, naive HLS negative 0.521 ns failed.

## Slide 2: Why this function, why this clock

Headline: RoPE sits on the hot path of every attention layer.

Body: Rotary Position Embedding rotates query and key pairs by position. It runs
on every token of every attention layer, so on an accelerator it has to meet the
clock, fit the budget, and hold its latency. 400 MHz on this part is the target
that decides whether it ships.

Chart: none (text slide).
Source artifact: README.md, docs/CONTRACT.md
Design guidance: plain-language slide; no jargon, no chart.
Alt text: Text slide explaining that RoPE runs on every attention token and must
meet timing, resource, and latency targets.

## Slide 3: The fair test

Headline: Same function. Same FPGA. Same contract. Same vectors.

Body: Both kernels expose the identical AXI4-Stream interface and run from the
same Q1.15 golden vectors, the same 400 MHz target, and the same out-of-context
flow. Here they are side by side in one Vivado block design: the Vitis HLS IP on
top, the hand RTL kernel on the bottom.

Chart: docs/img/carousel/carousel_block_design.png
Source artifact: the real rope_integration block design (integration/create_bd.tcl)
Design guidance: integration caveat for the speaker notes only: this block design
is the integration showcase; the per-kernel timing and resource numbers are the
out-of-context results in the other slides.
Alt text: Vivado block design with two parallel chains sharing one clock and
reset; a Vitis HLS IP kernel and a hand RTL kernel, each with an AXIS source and
sink.

## Slide 4: The naive HLS decode path is deep

Headline: 89 cycles versus 7. About 12.7x the decode latency.

Body: The naive HLS computes sine and cosine live in floating point for every
pair of every beat. That is a 89-cycle pipeline. The hand RTL fixed-point path is
7 cycles. On a latency-critical hot path that is depth you pay on every token.

Chart: docs/img/carousel/carousel_latency.png
Source artifact: results/rtl_clean.csv, results/hls_clean.csv
Design guidance: emphasize the 12.7x.
Alt text: Bar chart of clean-mode compute latency; hand RTL 7 cycles, naive HLS 89
cycles, about 12.7 times deeper.

## Slide 5: Same FPGA, very different footprint

Headline: 76x the LUTs, 11.5x the DSPs.

Body: On the same part at the same clock target, the naive HLS kernel used 26,779
LUTs and 184 DSP blocks; the hand RTL used 350 LUTs and 16 DSPs. On a
resource-tight accelerator that is area, power, and how many instances fit.

Chart: docs/img/carousel/carousel_lut.png
Source artifact: reports/rtl_wrap_utilization.rpt, reports/hls_wrap_utilization.rpt
Design guidance: headline the 76x; the 11.5x DSP figure is supported and can sit
in the body.
Alt text: Bar chart of post-route LUT usage; hand RTL 350, naive HLS 26,779, about
76 times more.

## Slide 6: The estimate did not predict the silicon

Headline: The HLS resource estimate was about 2x off the implemented number.

Body: HLS C-synthesis is a pre-optimization estimate. For this kernel it
overcounted LUTs by about 1.9x and flip-flops by about 2.2x against the Vivado
post-route result, while the DSP estimate was exact. The number you can budget
against only appears post-route.

Chart: docs/img/carousel/carousel_estimate.png
Source artifact: reports/hls_csynth.rpt, reports/hls_wrap_utilization.rpt
Design guidance: the only slide where the C-synthesis estimate appears; it is
labeled as the estimate.
Alt text: Grouped bar chart comparing HLS C-synthesis estimate to Vivado
post-route for LUT, FF, and DSP; estimate is about double the implemented LUT and
FF, DSP matches.

## Slide 7: The finding that needs no chart

Headline: The bug your test suite cannot see.

Body: The naive HLS passes C simulation. In cycle-accurate hardware simulation it
drops the last beat of the first head at the reset boundary. One beat, head zero,
at reset. Small in size, significant in kind: a real output divergence that
functional verification does not cover, because C simulation has no concept of the
hardware reset edge. This is why an independent, hardware-accurate review finds
what a green test suite hides.

Chart: none (text slide).
Source artifact: reports/wrapper_smoke_hls.log, docs/FINDINGS.md (F4)
Design guidance: the conversion slide; keep it stark and text-only.
Alt text: Text slide describing that the naive HLS passes C simulation but drops
one output beat at the hardware reset boundary, a divergence functional
verification cannot see.

## Slide 8: The fair framing and the next build

Headline: This is naive HLS, not a verdict on HLS.

Body: HLS is the right tool for velocity, design-space exploration, and throughput
dataflow. The gap here is the live float trig, not the language, and an optimized
fixed-point HLS rewrite would close most of it. That rebuild is the sequel.
Architecture and intent decide the result, not source language.

Question: where would you not trust HLS on a latency-critical hot path, and where
would you reach for it first?

Call to action: the full project, every report, and the redacted sample audit
report are on GitHub at github.com/taitashaw/rope-hls-vs-rtl.

Chart: none (text slide).
Source artifact: README.md, docs/AUDIT_BUYER_BRIEF.md
Design guidance: confidence-framed close; no urgency, no hard sell.
Alt text: Closing slide stating the comparison is about architecture not language,
that an optimized HLS rewrite is the sequel, and pointing to the GitHub repository
and redacted sample audit report.
