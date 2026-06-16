# When functional verification is not enough: an evidence standard for critical RTL

Author: John Bagshaw

Same function. Same FPGA. Same 400 MHz requirement. Two architectures of one
RoPE accelerator. The implementation reports exposed what functional simulation
could not, and every statement below is anchored to a measured number in a
committed Vivado or Vitis report. No device sizes or dollar figures are invented
here: the brief gives the measured multipliers and the consequence, and you apply
them to your own part and budget.

## The trap teams fall into

A block passes C simulation, so it is treated as ready. But functional
correctness in C says nothing about whether the design meets timing, fits the
resource budget, holds latency under back-pressure, or even behaves correctly at
the hardware reset boundary. Those properties decide whether a part ships, and
they are invisible to the verification most teams stop at. The gap between
"simulation passed" and "implementation ready" is where respins, missed customer
demonstrations, and late rewrites come from.

## The finding that makes the case for an independent audit

The naive HLS RoPE kernel passes its C simulation. Under hardware-accurate RTL
simulation it drops one output beat: specifically, the final beat of the first
head, at the reset-to-running boundary (finding F4, evidence
reports/wrapper_smoke_hls.log). The magnitude is small and bounded: one beat, on
head 0 only, at reset; every later head is complete and correct. The kind is
significant: this is a real output-stream divergence that functional C simulation
cannot see, because C simulation has no notion of the reset-to-hardware boundary
or per-beat handshake timing. A team that verified this kernel in C and shipped
it would carry a first-transaction correctness bug into the field with a green
test suite behind it.

This is the whole argument for an independent, evidence-based review. It is not
that HLS loses data; it does not. It is that a class of defect exists which lives
exactly in the space a functional sign-off does not cover, and only a
hardware-accurate, integration-level review surfaces it. That is the standard
this kind of audit holds the design to.

## The supporting evidence: measured magnitude gaps

These do not, by themselves, prove a design is wrong; they quantify the cost of
an architecture choice that a functional sign-off would have passed silently.

- Resource cost. On the same part at the same clock target, the naive HLS kernel
  used about 76x the LUTs and about 11.5x the DSP blocks of the hand RTL
  (post-route, reports/hls_wrap_utilization.rpt versus
  reports/rtl_wrap_utilization.rpt). On a resource-tight accelerator that is the
  difference in silicon area, dynamic power, and how many instances fit on the
  device. Apply the multipliers to your own resource budget.

- Latency cost. The naive HLS decode path is about 12.7x deeper: 89 cycles of
  compute latency versus 7 (clean mode, results/hls_clean.csv versus
  results/rtl_clean.csv). For a latency-critical hot path that is pipeline depth
  you pay on every token.

- Clock-target risk. The hand RTL meets 400 MHz post-route with positive margin;
  the naive HLS misses it (post-route worst slack -0.521 ns, a constraint-limited
  331 MHz, reports/hls_wrap_postroute_timing.rpt). A kernel that misses its clock
  target forces a throughput reduction or a late redesign, discovered at
  implementation rather than at architecture time.

- Budgeting risk. The HLS C-synthesis estimate overcounted implemented LUTs by
  about 1.9x and flip-flops by about 2.2x; the DSP estimate was exact (finding
  F5, reports/hls_csynth.rpt versus reports/hls_wrap_utilization.rpt). Resource
  and power budgets built on synthesis estimates can be off by roughly a factor
  of two in the conservative direction. The number you can plan against only
  appears post-route.

## What this kind of audit examines

- Cycle-level critical-path analysis and timing-risk architecture, with the real
  post-route worst path identified, not a synthesis estimate.
- Resource and power budgeting against implemented numbers, with estimate-versus-
  implemented divergence called out.
- Latency defined precisely (acceptance, retirement, compute) and measured under
  clean, back-pressure, and burst traffic, so jitter is attributed to its real
  cause rather than mislabeled.
- The HLS-to-RTL integration boundary, reset and clock-domain handling, AXIS
  metadata preservation, and the behaviors that only appear under integration.
- Every claim traced to a committed artifact, with estimates and implemented
  results kept strictly separate.

## Where HLS is the right tool

This is not an argument against HLS. HLS earns its place on velocity, design-space
exploration, C-level verification, retargeting across parts and clocks, and
throughput-oriented dataflow where latency is not the headline and resources are
ample. In this very project the HLS kernel went from C to a routed netlist in
minutes. The measured gap here is scoped to one narrow case: a latency-critical,
resource-tight, bit-exact hot path at an aggressive clock. It does not generalize,
and the naive kernel's cost is the live floating-point trig, not HLS itself. A
fixed-point, lookup-based HLS rewrite would remove the float cores and close most
of the gap. The decision an audit informs is architecture and intent, not which
source language to use.

## When to engage

Bring in an independent evidence-based review before tapeout, before an
architecture freeze, before a customer performance demonstration, before
committing to a large RTL rewrite, when an HLS block meets C simulation but misses
an implementation target, when the team disagrees about the real bottleneck, or
when timing closure keeps moving the critical path. These are the moments where
the cost of being wrong is high and a functional sign-off does not measure the
thing that matters.

## The standard, and a way to evaluate it

The deliverable of this kind of engagement is the evidence chain demonstrated in
this repository: real post-route numbers, latency measured under back-pressure, a
correctness divergence that functional verification missed, and every figure
traced to a committed report. Review the redacted sample report and the findings,
and decide whether that evidence standard is strong enough for your most critical
RTL path. If it is, that is the basis for a conversation.
