#!/usr/bin/env python3
# generate_carousel_figures.py - LinkedIn-legible (large-font, high-contrast,
# square, one-idea) versions of the bake-off figures for the carousel. Same
# committed sources as scripts/generate_figures.py; post-route numbers only,
# the C-synthesis estimate confined to the labeled F5 figure. Fixes the
# timing-pass-fail label collisions and the truncated caption.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
import csv, os, re, statistics, subprocess, sys
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "img", "carousel")
os.makedirs(OUT, exist_ok=True)
RTL_C = "#1f6fb2"; HLS_C = "#c8364b"; EST_C = "#8a8a8a"
plt.rcParams.update({"font.size": 19, "axes.titlesize": 22, "axes.labelsize": 19,
                     "xtick.labelsize": 18, "ytick.labelsize": 16, "figure.dpi": 135})

def util_value(path, name):
    pat = re.compile(r"^\|\s*" + re.escape(name) + r"\s*\|\s*([0-9.]+)\s*\|")
    for line in open(path):
        m = pat.match(line)
        if m: return int(float(m.group(1)))
    raise RuntimeError(name + " not in " + path)

def worst_setup(path):
    for line in open(path):
        m = re.search(r"Setup\s*:\s*\d+\s*Failing Endpoints,\s*Worst Slack\s*(-?[0-9.]+)ns", line)
        if m: return float(m.group(1))
    raise RuntimeError("WNS not in " + path)

def csynth_total(path):
    for line in open(path):
        if line.strip().startswith("|Total"):
            n = [int(x) for x in re.findall(r"\d+", line)]
            return {"bram": n[0], "dsp": n[1], "ff": n[2], "lut": n[3]}
    raise RuntimeError("Total not in " + path)

def load(impl, mode):
    rows = []
    for r in csv.DictReader(open(os.path.join(ROOT, "results", f"{impl}_{mode}.csv"))):
        rows.append({k: int(v) for k, v in r.items()})
    if impl == "hls":
        rows = [r for r in rows if r["token_idx"] != 0]
    return rows

def src(fig, text):
    fig.text(0.5, 0.012, text, ha="center", fontsize=12, color="#555", wrap=True)

def two_bar(fname, title, ylabel, rtl_v, hls_v, source, ratio=None, fmt="{:.0f}"):
    fig, ax = plt.subplots(figsize=(8, 8))
    b = ax.bar(["hand RTL", "naive HLS"], [rtl_v, hls_v], color=[RTL_C, HLS_C], width=0.6)
    top = max(rtl_v, hls_v)
    for r, v in zip(b, [rtl_v, hls_v]):
        ax.annotate(fmt.format(v), (r.get_x()+r.get_width()/2, v),
                    ha="center", va="bottom", fontsize=22, fontweight="bold")
    ax.set_ylabel(ylabel); ax.set_title(title, pad=16)
    ax.set_ylim(0, top*1.30 if top > 0 else 1)
    if ratio:
        ax.text(0.5, 0.86, ratio, transform=ax.transAxes, ha="center",
                fontsize=30, fontweight="bold", color="#222")
    ax.grid(True, axis="y", alpha=0.3)
    fig.subplots_adjust(bottom=0.12, top=0.90)
    src(fig, source)
    fig.savefig(os.path.join(OUT, fname)); plt.close(fig)

def main():
    rtl_u = os.path.join(ROOT, "reports", "rtl_wrap_utilization.rpt")
    hls_u = os.path.join(ROOT, "reports", "hls_wrap_utilization.rpt")
    rtl_lut, hls_lut = util_value(rtl_u, "CLB LUTs"), util_value(hls_u, "CLB LUTs")
    rtl_ff, hls_ff = util_value(rtl_u, "CLB Registers"), util_value(hls_u, "CLB Registers")
    rtl_dsp, hls_dsp = util_value(rtl_u, "DSPs"), util_value(hls_u, "DSPs")
    rtl_wns = worst_setup(os.path.join(ROOT, "reports", "rtl_wrap_postroute_timing_summary.rpt"))
    hls_wns = worst_setup(os.path.join(ROOT, "reports", "hls_wrap_postroute_timing.rpt"))
    est = csynth_total(os.path.join(ROOT, "reports", "hls_csynth.rpt"))
    rtl_comp = statistics.median(r["compute_latency_cycles"] for r in load("rtl", "clean"))
    hls_comp = statistics.median(r["compute_latency_cycles"] for r in load("hls", "clean"))

    P3 = "Source: reports/{rtl,hls}_wrap_utilization.rpt (Vivado post-route)"

    two_bar("carousel_latency.png", "Decode latency (post-route)", "compute latency (cycles)",
            rtl_comp, hls_comp, "Source: results/{rtl,hls}_clean.csv (cycle-accurate sim)",
            ratio=f"{hls_comp/rtl_comp:.1f}x")
    two_bar("carousel_lut.png", "LUT usage (post-route)", "CLB LUTs",
            rtl_lut, hls_lut, P3, ratio=f"{round(hls_lut/rtl_lut)}x")
    two_bar("carousel_dsp.png", "DSP usage (post-route)", "DSP48E2",
            rtl_dsp, hls_dsp, P3, ratio=f"{hls_dsp/rtl_dsp:.1f}x")

    # timing pass/fail (collisions fixed: title pad, symmetric headroom, offset labels)
    fig, ax = plt.subplots(figsize=(8, 8))
    b = ax.bar(["hand RTL", "naive HLS"], [rtl_wns, hls_wns], color=[RTL_C, HLS_C], width=0.6)
    ax.axhline(0, color="black", lw=1.5)
    ax.set_ylim(-0.75, 0.75)
    ax.annotate(f"{rtl_wns:+.3f} ns  MET", (0, rtl_wns), ha="center", va="bottom",
                fontsize=20, fontweight="bold", color=RTL_C, xytext=(0, 8),
                textcoords="offset points")
    ax.annotate(f"{hls_wns:+.3f} ns  FAIL", (1, hls_wns), ha="center", va="top",
                fontsize=20, fontweight="bold", color=HLS_C, xytext=(0, -8),
                textcoords="offset points")
    ax.set_ylabel("post-route setup WNS at 2.500 ns (ns)")
    ax.set_title("Timing at 400 MHz (post-route, per kernel)", pad=20)
    ax.grid(True, axis="y", alpha=0.3)
    fig.subplots_adjust(bottom=0.13, top=0.88)
    src(fig, "Source: reports/rtl_wrap_postroute_timing_summary.rpt, reports/hls_wrap_postroute_timing.rpt (Phase 3 OOC, per kernel)")
    fig.savefig(os.path.join(OUT, "carousel_timing.png")); plt.close(fig)

    # estimate vs implemented (F5)
    fig, ax = plt.subplots(figsize=(8, 8))
    metrics = ["LUT", "FF", "DSP"]; x = range(len(metrics)); w = 0.38
    ev = [est["lut"], est["ff"], est["dsp"]]; iv = [hls_lut, hls_ff, hls_dsp]
    ax.bar([i-w/2 for i in x], ev, w, label="HLS C-synth estimate", color=EST_C)
    ax.bar([i+w/2 for i in x], iv, w, label="Vivado post-route", color=HLS_C)
    for i, (e, im) in enumerate(zip(ev, iv)):
        ax.annotate(str(e), (i-w/2, e), ha="center", va="bottom", fontsize=13)
        ax.annotate(str(im), (i+w/2, im), ha="center", va="bottom", fontsize=13)
    ax.set_xticks(list(x)); ax.set_xticklabels(metrics)
    ax.set_ylabel("count"); ax.set_title("HLS estimate vs implemented (F5)", pad=16)
    ax.legend(fontsize=15, loc="upper right")
    ax.grid(True, axis="y", alpha=0.3)
    fig.subplots_adjust(bottom=0.12, top=0.90)
    src(fig, "Source: reports/hls_csynth.rpt (estimate) vs reports/hls_wrap_utilization.rpt (post-route)")
    fig.savefig(os.path.join(OUT, "carousel_estimate.png")); plt.close(fig)

    # cropped block diagram (trim whitespace)
    bd_in = os.path.join(ROOT, "docs", "img", "integrated_block_design.png")
    bd_out = os.path.join(OUT, "carousel_block_design.png")
    subprocess.run(["convert", bd_in, "-trim", "+repage", "-bordercolor", "white",
                    "-border", "30", bd_out], check=True)
    print("Carousel figures written to docs/img/carousel/ (cropped BD, timing fixed, no jitter)")
    print(f"  RTL {rtl_lut} LUT/{rtl_dsp} DSP/{rtl_comp:.0f}cyc/{rtl_wns:+.3f}; HLS {hls_lut}/{hls_dsp}/{hls_comp:.0f}/{hls_wns:+.3f}")

if __name__ == "__main__":
    sys.exit(main())
