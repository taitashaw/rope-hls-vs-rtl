#!/usr/bin/env bash
# run_rtl_impl.sh - out-of-context synth + implementation of the hand-RTL RoPE
# kernel at the 400 MHz floor, reporting real post-route timing. Self-configuring.
#
#   ROPE_PERIOD_NS  clock period in ns (default 2.500)
#   ROPE_RETIMING   1 to enable synthesis retiming (default 0)
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
mkdir -p reports build/rtl_impl

vivado -mode batch -nojournal -nolog -source scripts/rtl_impl.tcl
echo "run_rtl_impl.sh complete; post-route reports under reports/"
