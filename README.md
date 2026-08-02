# RoPE on FPGA: naive HLS versus hand-pipelined RTL, measured

Two Rotary Position Embedding (RoPE) accelerator blocks implement the same
function and consume the same AXI4-Stream traffic. One is the obvious Vitis HLS
implementation using live floating-point sine and cosine. The other is hand
RTL architected around fixed-point arithmetic, lookup memory, and pipeline
boundaries. Both are pushed toward 400 MHz on the same FPGA
(xczu7ev-ffvc1156-2-e). The tools, not opinion, decide the outcome.

Author: John Bagshaw. License: Apache 2.0.

Every number in this README traces to a committed report or CSV and is checked
by `scripts/verify_evidence.py`. Resource and timing numbers are real Vivado
post-route results. The HLS C-synthesis estimate appears in exactly one place,
the estimate-versus-implemented figure, clearly labeled.

## Why this matters

Attention is the bottleneck in transformer inference, and RoPE sits on the hot
path of every attention layer. On an accelerator, the question is not whether a
RoPE block is functionally correct, it is whether it meets timing, fits the
resource budget, and holds its latency under real back-pressure. Those are
exactly the properties a functional C simulation does not measure. This project
measures them for both an HLS and an RTL implementation, fairly.

## The fairness contract

Both kernels expose an identical AXI4-Stream interface so they are drop-in
interchangeable behind the same source and sink (`docs/CONTRACT.md`):

- TDATA 128 bits = 8 signed Q1.15 values = 4 (even, odd) rotation pairs per beat
- TUSER 16 bits = token position
- TLAST = end of head, TVALID/TREADY standard, back-pressure honored

Both are driven by the same Q1.15 golden vectors (`golden/rope_golden.py`), the
same traffic, the same clock target (2.500 ns), the same part, and the same
out-of-context Vivado flow. A selectable top (`wrappers/rope_selectable_top.sv`)
instantiates either kernel behind the contract so the testbench never knows
which is inside.

## Measured results (Vivado post-route, 2.500 ns target)

| metric | hand RTL | naive HLS | ratio | source |
|---|---|---|---|---|
| Post-route setup WNS | +0.405 ns (MET) | -0.521 ns (FAIL) | n/a | reports/rtl_wrap_postroute_timing_summary.rpt, reports/hls_wrap_postroute_timing.rpt |
| 400 MHz | PASS | FAIL | n/a | same |
| Constraint-limited Fmax (period minus WNS, not swept) | 477 MHz | 331 MHz | n/a | reports/*_impl_manifest.txt, phase3_impl_summary.md |
| CLB LUTs | 350 | 26779 | ~76x | reports/{rtl,hls}_wrap_utilization.rpt |
| CLB Registers (FF) | 304 | 20110 | ~66x | reports/{rtl,hls}_wrap_utilization.rpt |
| DSP48E2 | 16 | 184 | ~11.5x | reports/{rtl,hls}_wrap_utilization.rpt |
| Block RAM 18K | 0 | 2 | n/a | reports/{rtl,hls}_wrap_utilization.rpt |
| Compute latency (clean) | 7 cycles | 89 cycles | ~12.7x | results/rtl_clean.csv, results/hls_clean.csv |
| Bit-exact vs Q1.15 golden | 100 percent | 81.25 percent (2 LSB worst) | n/a | results/*.csv, reports/hls_numerical_accuracy.csv |

![compute latency](docs/img/fig_compute_latency.png)
Source: results/rtl_clean.csv, results/hls_clean.csv (Phase 2B); HLS excludes head 0 (F4).

![LUT](docs/img/fig_lut.png) ![DSP](docs/img/fig_dsp.png)
Source: reports/rtl_wrap_utilization.rpt, reports/hls_wrap_utilization.rpt (Phase 3 post-route).

![timing](docs/img/fig_timing_pass_fail.png)
Source: reports/rtl_wrap_postroute_timing_summary.rpt, reports/hls_wrap_postroute_timing.rpt (Phase 3 per-kernel OOC).

The hand RTL meets 400 MHz with margin in 16 DSP and 350 LUT. The naive HLS
misses 400 MHz, its critical path a float-multiply DSP cascade of 11 logic
levels, and it spends 184 DSP and 26779 LUT. Its compute latency is 89 cycles
against the RTL's 7.

## The naive HLS design (`hls/rope_hls.cpp`)

The obvious first HLS implementation: for every pair of every beat, compute the
rotation angle live and call `hls::cosf` and `hls::sinf`, pragma `PIPELINE II=1`,
and let the tool report what it costs. It is deliberately not a precomputed
sin/cos table; the point is to measure the default path. It achieves II=1, but
the float trig cores are large and slow, and it does not close 2.5 ns.

## The hand-RTL design (`rtl/`)

A fixed-point engine: a Q1.15 sin/cos lookup bank, four parallel rotation PEs
(multiply, subtract/add, round, saturate), skid FIFOs across the streaming
boundary, and registered pipeline stages. Timing closure work moved the critical
path off logic depth and onto a single routing-dominated net at one logic level.

## Verification methodology

- Bit-exact fixed-point golden (`golden/rope_golden.py`) plus a float reference.
- XSim functional and back-pressure testbenches; AXIS protocol assertions
  (`harness/axis_assertions.sv`): payload and sideband stable while stalled,
  valid held, no unknown values on an accepted beat.
- The hand RTL is bit-exact to the golden (16/16 clean, 16/16 back-pressure).
- The naive HLS is functionally correct but not bit-exact (see numerical accuracy).

## Numerical accuracy

The hand RTL is bit-exact to the Q1.15 golden. The naive HLS matches it on 95.46
percent of elements with a worst deviation of 2 LSB (max_abs_err 6.104e-05),
because live float `cosf`/`sinf` round to a neighboring Q1.15 code versus the
golden's double-precision lookup at about 4.5 percent of angles. The math is
correct; it is simply not bit-identical to the lookup reference (finding F1).

## Latency definitions and back-pressure

Three definitions are kept distinct and never conflated:

- compute (acceptance) latency = output_valid_cycle minus input_accept_cycle
- retirement latency = output_accept_cycle minus input_accept_cycle
- backpressure_cycles = output_accept_cycle minus output_valid_cycle

Compute latency is read from clean mode, where back-pressure cycles are zero; in
clean mode both kernels have zero compute jitter (fixed pipelines). Under
back-pressure and burst traffic the spread is in retirement and back-pressure
cycles, which is output stall, not compute jitter.

![retirement under backpressure](docs/img/fig_retirement_backpressure.png)
Source: results/rtl_bp.csv, results/hls_bp.csv (Phase 2B).

![jitter](docs/img/fig_jitter.png) ![throughput](docs/img/fig_throughput.png)
Source: results/{rtl,hls}_{clean,bp,burst}.csv (Phase 2B).

## HLS estimate versus implemented

HLS C-synthesis is a pre-optimization estimate. For the naive kernel it
overcounts LUT by about 1.9x and FF by about 2.2x versus the Vivado post-route
result, while the DSP estimate is exact (finding F5). This is why this project
never quotes an HLS estimate as a physical result.

![estimate vs implemented](docs/img/fig_estimate_vs_implemented.png)
Source: reports/hls_csynth.rpt (C-synthesis estimate) versus reports/hls_wrap_utilization.rpt (post-route).

## Vivado HLS-and-RTL integration

A single Vivado block design (`integration/`) puts the Vitis HLS IP and the hand
RTL kernel side by side on the shared contract, each with a source and sink on
one clock and one reset, validated and routed.

![block design](docs/img/integrated_block_design.png)
Source: the real rope_integration block design (integration/create_bd.tcl).

Integration caveat: the integrated post-route worst slack (-0.372 ns) is the
test traffic source's unpipelined LCG multiplier, a harness artifact flagged by
DRC, not a kernel result. The authoritative per-kernel timing is the Phase 3 OOC
numbers above. See reports/phase4_integration_summary.md.

## Where HLS is the right choice

This result is about one narrow hot path. HLS is the correct tool in many
situations, and several of them appear in this very project:

- Velocity: the HLS kernel went from C to a routed netlist in minutes; the hand
  RTL took deliberate architecture and timing-closure work.
- Design-space exploration: trying datatypes, unroll factors, and II is far
  faster in HLS than rewriting RTL.
- C-level verification: the golden model and the kernel share a C testbench, so
  functional bring-up is immediate.
- Retargeting: the same C retargets to another part or clock with a config change.
- Throughput dataflow: for streaming, dataflow-style pipelines where latency is
  not the headline and resources are ample, HLS routinely produces excellent results.

## Scope and what this does not claim

The measured gap applies to a latency-critical, resource-tight, bit-exact hot
path at an aggressive clock. It does not generalize to all HLS, and it is not a
claim that HLS cannot meet 400 MHz. The naive kernel's cost is the live float
trig, not HLS itself. A fixed-point, lookup-based HLS rewrite (the documented
v1.1 path) would remove the float cores and close most of the gap. The thesis is
architecture and intent, not source-language ideology: a well-architected HLS
design and a well-architected RTL design can both be excellent, and a naive
version of either can miss.

## Reproduce

Requires Vitis and Vivado 2025.2 on PATH and Python 3 with matplotlib. See
`docs/REPRODUCIBILITY.md` for environment detail.

```bash
bash scripts/run_hls.sh             # naive HLS: csim, csynth, export, accuracy CSV
bash scripts/run_rtl_impl.sh        # hand RTL OOC post-route timing
bash scripts/run_rtl_sim.sh         # RTL functional + back-pressure (bit-exact)
bash scripts/run_hls_rtl_sim.sh     # both kernels behind the selectable top
bash scripts/run_latency_bakeoff.sh # cycle-accurate latency CSVs (3 modes)
bash scripts/run_wrapper_impl.sh    # RTL wrapper OOC post-route
bash scripts/run_integration.sh     # integrated block design, reports, BD image
python3 scripts/analyze_latency.py
python3 scripts/generate_figures.py
python3 scripts/verify_evidence.py  # evidence gate
```

## Audit relevance

This is the kind of independent, evidence-based review a team needs before
tapeout, FPGA release, a customer performance demonstration, or an architecture
freeze: cycle-level timing analysis, real post-route numbers separated from
estimates, latency defined precisely and measured under back-pressure, and every
claim traced to a committed artifact. The findings (`docs/FINDINGS.md`) use a
semiconductor-audit structure.

## Repository layout

```
golden/      Q1.15 golden model and vectors
hls/         naive HLS kernel, config template, testbench
rtl/         hand-RTL engine, AXIS wrapper, constraints
wrappers/    normalized AXIS wrappers and the selectable top
harness/     testbenches, assertions, AXIS source/sink
integration/ block design and integrated build
scripts/     turnkey flows, analysis, figures, evidence gate
reports/     committed Vivado/Vitis reports and summaries
results/     per-transaction latency CSVs
docs/        CONTRACT, FINDINGS, REPRODUCIBILITY, figures
```

---

## Author

**John Bagshaw** -- Founder, [ShawSilicon](https://shawsilicon.ai) | Senior FPGA Design Engineer, 8+ years in production FPGA/RTL design

CXL protocol integration, DDR4 memory controllers, multi-clock domain architectures, AXI4/Avalon-MM interfaces, and production verification on Intel Agilex 7 and AMD Zynq UltraScale+ platforms.

ShawSilicon runs fixed-scope RTL audits and verifies chip engineers on a four-stage technical screen. [shawsilicon.ai](https://shawsilicon.ai)

[![GitHub](https://img.shields.io/badge/GitHub-taitashaw-181717?style=flat-square&logo=github)](https://github.com/taitashaw)
[![LinkedIn](https://img.shields.io/badge/LinkedIn-jotshaw-0A66C2?style=flat-square&logo=linkedin)](https://www.linkedin.com/in/jotshaw/)
[![Website](https://img.shields.io/badge/Website-shawsilicon.ai-FF6B35?style=flat-square&logo=safari)](https://shawsilicon.ai)
