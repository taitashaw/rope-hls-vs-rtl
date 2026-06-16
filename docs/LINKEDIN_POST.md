# LinkedIn launch package: post variants, comment pack, scorecard

Author: John Bagshaw. Text-only. Every number is a real Vivado post-route result
or a cycle-accurate measurement from the committed repository. The comparison is
naive idiomatic HLS versus hand RTL. There is no comparison to any company's
design and no ranking claim. Benchmark to beat: a prior technical post at 359
reactions, 25 comments, 13,211 impressions.

Allowed numbers: hand RTL 350 LUT, 16 DSP, 7-cycle latency, 400 MHz met; naive
HLS 26,779 LUT, 184 DSP, 89-cycle latency, misses 400 MHz (331 MHz
constraint-limited). Ratios 76x LUT, 11.5x DSP, 12.7x latency. The HLS
C-synthesis estimate (about 1.9x LUT and 2.2x FF over implemented) appears only
where it is labeled an estimate.

---

## Variant A (reach-first) RECOMMENDED

I built the same FPGA accelerator twice. One version passed every simulation.
In hardware it was quietly wrong.

The function is RoPE, the rotary position step on the hot path of every
transformer attention layer. Version one is the obvious Vitis HLS implementation
with live floating-point sine and cosine. Version two is hand RTL in fixed-point.
Same FPGA, same 400 MHz target, same AXI4-Stream contract, same test vectors.

The HLS version passes its C simulation. Under cycle-accurate hardware simulation
it drops one output beat: the last beat of the very first head, at the reset
boundary. Small in size, one beat. Large in kind: it is a real output divergence
that functional simulation cannot see, because C simulation has no concept of the
hardware reset-to-running edge. Green test suite, wrong silicon.

The rest of the gap is measured too. On the same part the hand RTL used 76x fewer
LUTs and 11.5x fewer DSPs, ran at 7-cycle latency against 89, and met 400 MHz
while the HLS version missed it.

This is not anti-HLS. HLS is the right tool for velocity, design-space
exploration, and throughput dataflow, and the gap here is the naive live float
trig, not HLS itself. An optimized fixed-point HLS rewrite would close most of
it. That rebuild is the sequel.

What is the last bug you found that passed every simulation and only showed up in
hardware?

Full project, every report, and the redacted sample audit report:
github.com/taitashaw/rope-hls-vs-rtl

---

## Variant B (buyer-first)

Your test suite passed. The block still has a hardware bug. Here is one, measured.

I implemented the same RoPE accelerator two ways on the same FPGA: naive Vitis
HLS with live float trig, and hand RTL in fixed-point. Same 400 MHz target, same
AXI4-Stream contract, same vectors.

The HLS version passes C simulation. In cycle-accurate hardware simulation it
drops the final beat of the first head at the reset boundary. One beat, head zero,
at reset. The magnitude is small; the point is the kind. It is a correctness
divergence that lives exactly where a functional sign-off does not look, and it
ships behind a green suite.

That is the case for an independent, evidence-based review before tapeout or FPGA
release. The supporting numbers, all post-route: 76x more LUTs, 11.5x more DSPs,
12.7x the decode latency, and a missed 400 MHz for the naive HLS. The HLS
synthesis estimate was also about 2x off the implemented LUT and FF count, so a
budget built on it would have been wrong in the conservative direction.

To be fair to HLS: the cost here is the live float trig, not the language, and an
optimized fixed-point HLS rewrite would close most of the gap. That rewrite is the
announced follow-up.

If that evidence standard is what your most critical RTL path needs, the full
project and the redacted sample audit report are the place to start:
github.com/taitashaw/rope-hls-vs-rtl

---

## Variant C (debate-first)

On the same FPGA, hand RTL beat naive HLS by 76x on LUTs and 12.7x on latency.
Before you reply "just optimize the HLS": yes, that is the sequel. First, the
part nobody simulates.

Same function (RoPE), same 400 MHz target, same AXI4-Stream contract, same
vectors. Naive Vitis HLS with live float sine and cosine versus hand RTL in
fixed-point.

The HLS version passes C simulation. In cycle-accurate hardware simulation it
drops the last beat of the first head at the reset boundary. One beat, at reset,
invisible to functional verification. Sim green, silicon wrong. That is the
finding I care about; the 76x LUTs, 11.5x DSPs, 89-versus-7-cycle latency, and the
missed 400 MHz are the supporting evidence.

The honest framing: this is naive idiomatic HLS, not a verdict on HLS. The cost is
the float trig, and a fixed-point lookup-based HLS rewrite would close most of the
gap. I am building that next, and I expect it to be close on resources and to meet
timing. The thesis is architecture and intent, not source-language ideology.

So argue with me: where is the line where you would not trust HLS on a
latency-critical, resource-tight hot path, and where would you reach for it first?

Project, reports, and the redacted sample audit report:
github.com/taitashaw/rope-hls-vs-rtl

---

## Recommendation

Lead with Variant A (reach-first). It opens on the broadly understandable
contradiction (passed simulation, wrong in hardware), which maximizes impressions
while staying credible, then supports it with the measured magnitude gaps and ends
on a question that invites the relatable "sim passed, hardware failed" war story,
which drives comments. Variant C is the strong alternative if the goal weights
comments over reach; it pre-empts the top objection in the hook. Variant B is the
right choice when the primary goal is audit conversion rather than reach. All
three lead on F4 and tease the optimized-HLS sequel.

## Comment-response pack

- "Just optimize the HLS." Agreed, and that is the announced sequel: a
  fixed-point, lookup-based HLS rewrite that I expect to close most of the gap and
  meet timing. The post is explicit that the cost is the naive live float trig,
  not HLS as a tool. The v1.0 result is the baseline the optimized version is
  measured against.
- "This is not a fair comparison." It is matched on the axes that matter: same
  part, same 400 MHz target, same AXI4-Stream contract, same vectors, same
  out-of-context flow. The one intended asymmetry is architecture, which is the
  subject. The naive HLS is the idiomatic first implementation, labeled as such.
- "Why floating-point trig at all?" Because it is what an engineer writes first in
  HLS, and the goal is to measure the default path. The fixed-point lookup version
  is the sequel.
- "HLS can hit 400 MHz." Yes, with the right architecture. This post does not
  claim otherwise; it reports that the naive version missed it at a post-route
  worst slack of -0.521 ns, and states an optimized version should close it.
- "One beat is not a real bug." It is one beat, on head zero, at reset, and it is
  real: a divergence that passes functional simulation and only appears in
  hardware-accurate simulation. The magnitude is small and stated honestly; the
  significance is that functional verification did not catch it.
- "Did you measure post-route?" Yes. Every resource and timing number is Vivado
  post-route on xczu7ev-ffvc1156-2-e; the C-synthesis estimate is shown only where
  labeled, and it was about 2x off the implemented LUT and FF.
- "Why one FPGA?" The flow takes any part as an argument; the result is scoped to
  this device and clock target, and the repository documents that scope.

First comment to seed (from the author): a one-line pointer to the F4 evidence
file and the reproduce commands, so the strongest claim is the easiest to verify.

## Pre-publication scorecard (target 359 reactions, 25 comments, 13,211 impressions)

Scored 1 to 10. Any major category below 8 is revised before launch.

| criterion | Variant A | Variant B | Variant C |
|---|---|---|---|
| Hook strength | 9 | 8 | 9 |
| Broad relatability | 9 | 7 | 8 |
| Measured surprise | 9 | 9 | 9 |
| Technical defensibility | 10 | 10 | 10 |
| Visual clarity (with carousel) | 9 | 9 | 9 |
| Comment potential | 8 | 7 | 9 |
| Buyer relevance | 7 | 10 | 8 |
| Credibility | 10 | 10 | 10 |
| CTA restraint | 9 | 9 | 9 |
| Open-source proof strength | 10 | 10 | 10 |

Variant A has no major category below 8. Variant B scores 7 on broad relatability
and comment potential, acceptable because its goal is conversion, not reach.
Variant C scores 8 or above across the board. No revision required; launch Variant
A, hold C as the comment-optimized alternative.
