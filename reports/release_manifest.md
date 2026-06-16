# Release manifest: RoPE HLS-vs-RTL bake-off

Author: John Bagshaw. Final release-candidate audit. This manifest records the
artifact inventory, the headline numbers with their committed sources, the known
limitations, and a publish-readiness statement. No push has been performed.

## Environment

- Vivado 2025.2, Vitis 2025.2 (v++, vitis-run), XSim 2025.2, Python 3.12.3
- Target part: xczu7ev-ffvc1156-2-e
- Clock target: 2.500 ns (400 MHz)
- Tool versions recorded in reports/tool_versions.txt; HLS help in reports/hls_help.txt

## Repository state

- HEAD commit: 93cd5dd, branch master
- Tracked files: 137 (reports 45, results 6, figures 16, scripts 16)
- Working tree: clean
- Commit identity: every commit is John Bagshaw <32228434+taitashaw@users.noreply.github.com>
- Remote: none configured (not pushed, as required)

## Evidence gate

`python3 scripts/verify_evidence.py` returns PASS (39/39): every required report,
CSV, and figure exists; the headline numbers match the parsed sources; no
placeholder tokens remain; and no C-synthesis estimate appears where a post-route
number exists, except the labeled F5 context. Output in
reports/evidence_verification.txt.

## Cross-document audit (README, FINDINGS, AUDIT_BUYER_BRIEF, LINKEDIN_POST, LINKEDIN_CAROUSEL)

- No "John Shaw"; author is John Bagshaw throughout.
- No emojis; no prose double-hyphen (markdown rules and tables excepted); no
  apology openers; no soft-closes.
- No company comparison, no "beats the top N", no "record" claim.
- The C-synthesis estimate numbers (51839 LUT, 43478 FF, 3.711 ns, 269 MHz) appear
  only in docs/FINDINGS.md findings F2, F3, and F5, each labeled HLS-EST or
  C-synthesis. README, the buyer brief, and both LinkedIn documents contain none.
- All file-path references resolve; all nine README image embeds resolve.

## Headline numbers and sources (post-route, real)

| metric | hand RTL | naive HLS | source |
|---|---|---|---|
| Post-route setup WNS at 2.500 ns | +0.405 ns (MET) | -0.521 ns (FAIL) | reports/rtl_wrap_postroute_timing_summary.rpt, reports/hls_wrap_postroute_timing.rpt |
| 400 MHz | PASS | FAIL | same |
| Constraint-limited Fmax (period minus WNS, not swept) | 477 MHz | 331 MHz | reports/rtl_wrap_impl_manifest.txt, reports/phase3_impl_summary.md |
| CLB LUTs | 350 | 26779 | reports/rtl_wrap_utilization.rpt, reports/hls_wrap_utilization.rpt |
| CLB Registers (FF) | 304 | 20110 | same |
| DSP48E2 | 16 | 184 | same |
| Block RAM 18K | 0 | 2 | same |
| Compute latency (clean) | 7 cycles | 89 cycles | results/rtl_clean.csv, results/hls_clean.csv |
| Bit-exact vs Q1.15 golden | 100 percent | 81.25 percent (2 LSB worst) | results/*.csv, reports/hls_numerical_accuracy.csv |
| Ratios | n/a | LUT 76x, DSP 11.5x, latency 12.7x | derived from the above |

Estimate-only figure (labeled F5): HLS C-synthesis estimate 51839 LUT, 43478 FF,
184 DSP versus implemented 26779 LUT, 20110 FF, 184 DSP
(reports/hls_csynth.rpt versus reports/hls_wrap_utilization.rpt).

## Test and verification results

- HLS C-simulation: functionally correct, max_abs_err 6.104e-05 (reports/hls_numerical_accuracy.csv).
- RTL functional and back-pressure XSim: 16/16 bit-exact each (reports/rtl_func_sim.log, reports/rtl_backpressure_sim.log).
- Interchangeable smoke: RTL bit-exact, HLS heads 1 to 15 within the F1 tolerance (reports/wrapper_smoke_*.log).
- Cycle-accurate latency, three traffic modes (results/*.csv, reports/latency_summary.md).
- RTL OOC post-route at 400 MHz met (reports/rtl_wrap_*); HLS OOC post-route fails (reports/hls_wrap_*).
- Integrated block design validated, synthesized, implemented; real BD image (reports/integration_*, docs/img/integrated_block_design.png).

## Reproducibility

The committed-data chain regenerates deterministically and was re-run during this
audit: scripts/analyze_latency.py, scripts/generate_figures.py,
scripts/generate_carousel_figures.py, and scripts/verify_evidence.py all run clean
from the committed CSVs and reports, leaving the matplotlib figures byte-identical.
The full Vivado and Vitis toolchain flows (scripts/run_hls.sh, run_rtl_impl.sh,
run_rtl_sim.sh, run_hls_rtl_sim.sh, run_latency_bakeoff.sh, run_wrapper_impl.sh,
run_integration.sh) were executed and validated when each phase ran and are
documented in docs/REPRODUCIBILITY.md; they are not re-run end to end here because
each is a multi-minute to multi-hour tool invocation. One minor non-determinism:
the cropped carousel block-design PNG is produced by ImageMagick trim, whose output
metadata is not byte-stable; the content is unchanged.

## Known limitations

- F4 (open): the naive HLS drops the final output beat of head 0 at the
  reset-to-running boundary. One beat, head 0, at reset; heads 1 to 15 are correct
  within the F1 tolerance. It is invisible to C-simulation and closing it needs a
  v1.1 kernel change (counted loop or explicit flush). It does not affect the
  steady-state latency or resource numbers, and head 0 is excluded and documented
  in every HLS measurement.
- Naive-HLS scope: the comparison is naive idiomatic HLS (live float trig) versus
  hand RTL. The measured gap is scoped to a latency-critical, resource-tight,
  bit-exact hot path at an aggressive clock. It does not generalize, and an
  optimized fixed-point, lookup-based HLS rewrite (the announced sequel) would
  close most of it.
- OOC-flow caveat: all kernel timing and resource numbers are out-of-context. The
  Phase 4 integrated design routes both kernels, but its top-level worst slack
  (-0.372 ns) is the test traffic source's unpipelined LCG multiplier, a harness
  artifact, not a kernel result; the authoritative per-kernel timing is the Phase 3
  OOC numbers. No bitstream: the integrated design has no board-level top or pin
  constraints (integration completed without hardware execution).

## Publish-readiness statement

The repository is publish-ready on the evidence standard it sets for itself: every
published number traces to a committed report or CSV, the evidence gate passes
39/39, estimates are never presented as post-route results, the HLS-fairness
framing is consistent across all documents, and the known limitations are stated
plainly rather than hidden. One step remains before publication, and it is the
operator's: the repository is not pushed to a remote. The documents reference
github.com/taitashaw/rope-hls-vs-rtl as the destination; that push is a manual
action. With that push, the README, findings, audit brief, and LinkedIn package
are ready to post as written.
