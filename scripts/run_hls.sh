#!/usr/bin/env bash
# run_hls.sh - turnkey Phase 1 HLS flow for rope_hls.
# C simulation, C synthesis + IP export, then C/RTL cosimulation, all against
# the same Q1.15 golden vectors the RTL path uses. Self-configuring: no
# settings64.sh required.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
export ROPE_VEC_DIR="$ROOT/golden/vectors"

# Regenerate the shared vectors (identical to the RTL bake-off path).
python3 golden/rope_golden.py --gen-vectors --out-dir "$ROPE_VEC_DIR"

# 1. C simulation (functional, fast).
vitis-run --mode hls --csim  --work_dir build/hls --config hls/rope_hls.cfg

# 2. C synthesis + export IP (produces II, latency, Fmax, resource report and
#    the synthesized Verilog cosim needs).
v++ -c --mode hls --config hls/rope_hls.cfg --work_dir build/hls

# 3. C/RTL cosimulation (cycle-accurate latency + II, against the same golden).
vitis-run --mode hls --cosim --work_dir build/hls --config hls/rope_hls.cfg

echo "run_hls.sh complete"
