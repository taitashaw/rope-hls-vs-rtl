#!/usr/bin/env python3
# verify_evidence.py - evidence gate for the bake-off. Checks that every report,
# CSV, and figure exists; that the headline numbers match the parsed sources;
# that no placeholder tokens remain in the docs; and that no figure or doc uses a
# C-synthesis estimate where a post-route number exists, except the labeled F5
# context. Emits reports/evidence_verification.txt and exits non-zero on any FAIL.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
import os, re, sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
def P(*p): return os.path.join(ROOT, *p)
results = []
def check(ok, msg):
    results.append((bool(ok), msg))
    return bool(ok)

# ---- 1. required artifacts exist ------------------------------------------
required = [
    "results/rtl_clean.csv", "results/rtl_bp.csv", "results/rtl_burst.csv",
    "results/hls_clean.csv", "results/hls_bp.csv", "results/hls_burst.csv",
    "reports/hls_csynth.rpt", "reports/rtl_wrap_utilization.rpt",
    "reports/hls_wrap_utilization.rpt", "reports/rtl_wrap_postroute_timing_summary.rpt",
    "reports/hls_wrap_postroute_timing.rpt", "reports/phase3_impl_summary.md",
    "reports/phase4_integration_summary.md", "reports/latency_summary.md",
    "docs/img/integrated_block_design.png",
    "docs/img/fig_compute_latency.png", "docs/img/fig_retirement_backpressure.png",
    "docs/img/fig_jitter.png", "docs/img/fig_throughput.png", "docs/img/fig_dsp.png",
    "docs/img/fig_lut.png", "docs/img/fig_ff.png", "docs/img/fig_timing_pass_fail.png",
    "docs/img/fig_estimate_vs_implemented.png",
    "README.md", "docs/FINDINGS.md", "docs/REPRODUCIBILITY.md",
]
for r in required:
    check(os.path.exists(P(r)), f"exists: {r}")

# ---- 2. headline numbers match parsed sources -----------------------------
def util_value(path, name):
    pat = re.compile(r"^\|\s*" + re.escape(name) + r"\s*\|\s*([0-9.]+)\s*\|")
    for line in open(path):
        m = pat.match(line)
        if m: return int(float(m.group(1)))
    return None
def worst_setup(path):
    for line in open(path):
        m = re.search(r"Setup\s*:\s*\d+\s*Failing Endpoints,\s*Worst Slack\s*(-?[0-9.]+)ns", line)
        if m: return float(m.group(1))
    return None

expect = {
    ("rtl_wrap_utilization.rpt", "CLB LUTs"): 350,
    ("rtl_wrap_utilization.rpt", "DSPs"): 16,
    ("hls_wrap_utilization.rpt", "CLB LUTs"): 26779,
    ("hls_wrap_utilization.rpt", "DSPs"): 184,
}
for (rpt, name), val in expect.items():
    got = util_value(P("reports", rpt), name)
    check(got == val, f"headline {rpt}:{name} = {got} (expect {val})")
check(worst_setup(P("reports", "rtl_wrap_postroute_timing_summary.rpt")) == 0.405,
      "headline RTL post-route WNS = +0.405")
check(worst_setup(P("reports", "hls_wrap_postroute_timing.rpt")) == -0.521,
      "headline HLS post-route WNS = -0.521")

# ---- 3. no placeholder tokens in docs -------------------------------------
PLACEHOLDERS = ["TODO", "FIXME", "XXX", "TBD", "PLACEHOLDER", "<value>", "<number>", "???", "FIXME"]
for doc in ["README.md", "docs/FINDINGS.md", "docs/REPRODUCIBILITY.md",
            "reports/phase3_impl_summary.md", "reports/phase4_integration_summary.md"]:
    txt = open(P(doc)).read()
    hits = [t for t in PLACEHOLDERS if t in txt]
    check(not hits, f"no placeholder tokens in {doc}" + (f" (found {hits})" if hits else ""))

# ---- 4. no csynth-estimate number where a post-route number exists --------
# The estimate values (51839 LUT, 43478 FF, 3.711 ns, 269 MHz) may appear only on
# lines whose context labels them as an estimate (F2/F3/F5/csynth/HLS-EST/estimate).
EST_TOKENS = ["51,839", "51839", "43,478", "43478", "3.711", "269 MHz", "269MHz"]
EST_CONTEXT = re.compile(r"estimate|HLS-EST|csynth|C-synth|C-synthesis|\bF2\b|\bF3\b|\bF5\b", re.I)
for doc in ["README.md", "docs/FINDINGS.md"]:
    for i, line in enumerate(open(P(doc)), 1):
        if any(tok in line for tok in EST_TOKENS) and not EST_CONTEXT.search(line):
            check(False, f"{doc}:{i} uses an estimate number outside estimate context: {line.strip()[:70]}")
check(True, "estimate numbers confined to estimate context in README and FINDINGS")

# ---- emit + verdict --------------------------------------------------------
n_fail = sum(1 for ok, _ in results if not ok)
lines = ["Evidence verification - RoPE HLS-vs-RTL bake-off", "Author: John Bagshaw", ""]
for ok, msg in results:
    lines.append(("PASS " if ok else "FAIL ") + msg)
lines += ["", f"RESULT: {'PASS' if n_fail == 0 else 'FAIL'} ({len(results)-n_fail}/{len(results)} checks passed)"]
txt = "\n".join(lines) + "\n"
with open(P("reports", "evidence_verification.txt"), "w") as f:
    f.write(txt)
print(txt)
sys.exit(1 if n_fail else 0)
