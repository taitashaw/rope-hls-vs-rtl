#!/usr/bin/env bash
# run_hls.sh - turnkey Phase 1 naive-HLS flow for rope_hls.
# Regenerates the shared Q1.15 vectors, resolves the cfg template to absolute
# paths, runs C simulation (functional + numerical-accuracy CSV), then C
# synthesis with IP export, and captures the evidence reports. Self-configuring:
# no settings64.sh required. Cosim is intentionally not run: the v1.0 kernel uses
# ap_ctrl_none with non-blocking stream access, unsupported by cosim
# (HLS 200-1621 / COSIM 212-382); cycle-accurate latency is measured in Phase 2B.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
export ROPE_VEC_DIR="$ROOT/golden/vectors"
export ROPE_ACCURACY_CSV="$ROOT/reports/hls_numerical_accuracy.csv"
mkdir -p build reports results

# 1. Shared vectors (identical set used by the RTL path).
python3 golden/rope_golden.py --gen-vectors --out-dir "$ROPE_VEC_DIR"

# 2. Resolve the cfg template to absolute paths (vitis-run resolves relative
#    source paths against work_dir, not the repo root).
CFG="$ROOT/build/rope_hls.resolved.cfg"
sed "s|@ROOT@|$ROOT|g" hls/rope_hls.cfg.template > "$CFG"

# 3. C simulation: functional correctness + per-element accuracy CSV.
vitis-run --mode hls --csim --work_dir build/hls --config "$CFG"

# 4. C synthesis + export IP: schedule, interface, resource, timing estimates,
#    and the exported RTL the later phases consume.
v++ -c --mode hls --config "$CFG" --work_dir build/hls

# 5. Capture evidence into reports/.
SR="$ROOT/build/hls/hls/syn/report"
VR="$ROOT/build/hls/hls/syn/verilog"
cp "$SR/rope_hls_csynth.rpt" reports/hls_csynth.rpt

# Schedule report: prefer a dedicated file, else the per-module verbose report.
if   [ -f "$SR/rope_hls_csynth.verbose.rpt" ]; then cp "$SR/rope_hls_csynth.verbose.rpt" reports/hls_schedule.rpt
elif [ -f "$ROOT/build/hls/hls/.autopilot/db/rope_hls.verbose.sched.rpt" ]; then
     cp "$ROOT/build/hls/hls/.autopilot/db/rope_hls.verbose.sched.rpt" reports/hls_schedule.rpt
else echo "schedule report not emitted by this flow; see reports/hls_csynth.rpt Performance section" > reports/hls_schedule.rpt
fi

# Interface report: the csynth Interface/Summary section plus the exported top ports.
{
  echo "### HLS interface summary (from rope_hls_csynth.rpt)"
  awk '/== Interface/{p=1} p{print} /^=====/{if(p&&++n>1)exit}' "$SR/rope_hls_csynth.rpt" 2>/dev/null || true
  echo
  echo "### Exported top-level module ports (rope_hls.v)"
  awk '/^module rope_hls /{p=1} p{print} p&&/\);/{exit}' "$VR/rope_hls.v" 2>/dev/null || true
} > reports/hls_interface.rpt

# Export manifest: exported RTL files, IP archive, top module.
{
  echo "HLS export manifest - $(date -u +%Y-%m-%dT%H:%M:%SZ)"
  echo "Top module: rope_hls"
  echo "Exported Verilog dir: build/hls/hls/syn/verilog"
  echo "Exported top file:    build/hls/hls/syn/verilog/rope_hls.v"
  echo
  echo "Exported Verilog files:"
  find build/hls/hls/syn/verilog -name '*.v' -printf '  %p\n' 2>/dev/null | sort
  echo
  echo "Packaged IP archive(s):"
  find build/hls -name '*.zip' -printf '  %p (%s bytes)\n' 2>/dev/null | sort
} > reports/hls_export_manifest.txt

echo "run_hls.sh complete; reports under reports/"
