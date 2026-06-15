#!/usr/bin/env bash
# run_latency_bakeoff.sh - Phase 2B cycle-accurate latency measurement for both
# kernels across clean, backpressure (LFSR ~0.6) and burst output traffic.
# RTL via XSim directly; HLS via a Vivado project sim that generates the float IP.
# Emits per-transaction CSVs to results/.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
mkdir -p results reports

python3 golden/rope_golden.py --gen-vectors --out-dir "$ROOT/golden/vectors" >/dev/null
HLS_V="$ROOT/build/hls/hls/syn/verilog"
[ -f "$HLS_V/rope_hls.v" ] || bash scripts/run_hls.sh >/dev/null

MODES="clean bp burst"

# ---------------- RTL: direct XSim ----------------
echo "=== RTL latency (xsim) ==="
RUN="$ROOT/build/latency_rtl"
rm -rf "$RUN"; mkdir -p "$RUN/vectors"
cp "$ROOT"/golden/vectors/*.hex "$RUN/"
cp "$ROOT"/golden/vectors/config.vh "$RUN/vectors/"
( cd "$RUN"
  xvlog -sv "$ROOT"/rtl/*.sv "$ROOT"/wrappers/*.sv \
            "$ROOT"/harness/axis_assertions.sv "$ROOT"/harness/rope_latency_tb.sv > xvlog_sv.log 2>&1
  xvlog "$ROOT"/rtl/rope_engine_axis.v > xvlog_v.log 2>&1
  xelab rope_latency_tb -generic_top "IMPLEMENTATION=RTL" -s lat_rtl --debug typical > xelab.log 2>&1
  for m in $MODES; do
    xsim lat_rtl -testplusarg "MODE=$m" -testplusarg "CSV=$ROOT/results/rtl_$m.csv" -R > "xsim_$m.log" 2>&1
    echo "  RTL $m -> results/rtl_$m.csv ($(($(wc -l < "$ROOT/results/rtl_$m.csv")-1)) rows)"
  done )

# ---------------- HLS: Vivado project sim ----------------
echo "=== HLS latency (Vivado project sim, float IP) ==="
mkdir -p build/hls_latency_inc/vectors
cp "$ROOT"/golden/vectors/config.vh build/hls_latency_inc/vectors/
vivado -mode batch -nojournal -nolog -source scripts/hls_latency_xsim.tcl > build/hls_latency_setup.log 2>&1
SIMDIR="$ROOT/build/hls_latency_xsim/hls_latency_xsim.sim/sim_1/behav/xsim"
cp "$ROOT"/golden/vectors/*.hex "$SIMDIR/"
cp "$HLS_V"/*.dat "$SIMDIR/"
( cd "$SIMDIR"
  bash compile.sh   > compile_run.log 2>&1
  bash elaborate.sh > elaborate_run.log 2>&1
  for m in $MODES; do
    xsim rope_latency_tb_behav -testplusarg "MODE=$m" -testplusarg "CSV=$ROOT/results/hls_$m.csv" -R > "xsim_$m.log" 2>&1
    echo "  HLS $m -> results/hls_$m.csv ($(($(wc -l < "$ROOT/results/hls_$m.csv")-1)) rows)"
  done )

echo "run_latency_bakeoff.sh complete; CSVs in results/"
