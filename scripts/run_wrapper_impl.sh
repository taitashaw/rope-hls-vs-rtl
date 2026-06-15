#!/usr/bin/env bash
# run_wrapper_impl.sh - Phase 3 OOC implementation of both normalized wrappers
# at 2.500 ns on xczu7ev-ffvc1156-2-e under identical settings. Reports by stage
# (post-synth, post-route). HLS export must exist (scripts/run_hls.sh).
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
mkdir -p reports build

[ -f "$ROOT/build/hls/hls/syn/verilog/rope_hls.v" ] || bash scripts/run_hls.sh >/dev/null

echo "=== RTL wrapper OOC impl ==="
ROPE_TOP=rope_rtl_axis_wrapper ROPE_KIND=rtl ROPE_PFX=rtl_wrap \
    vivado -mode batch -nojournal -nolog -source scripts/wrapper_impl.tcl 2>&1 | grep -E "^ROPE:" || true

echo "=== HLS wrapper OOC impl ==="
ROPE_TOP=rope_hls_axis_wrapper ROPE_KIND=hls ROPE_PFX=hls_wrap \
    vivado -mode batch -nojournal -nolog -source scripts/wrapper_impl.tcl 2>&1 | grep -E "^ROPE:" || true

echo "run_wrapper_impl.sh complete; reports under reports/"
