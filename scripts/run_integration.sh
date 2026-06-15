#!/usr/bin/env bash
# run_integration.sh - Phase 4 integrated HLS-and-RTL showcase: builds the block
# design with both kernels on the shared AXIS contract, validates, generates the
# real BD image, synthesizes and implements where feasible, and writes integrated
# reports separate from the OOC kernel reports.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
mkdir -p reports docs/img

[ -d "$ROOT/build/hls/hls/impl/ip" ] || { echo "HLS packaged IP missing; run scripts/run_hls.sh first"; exit 1; }

# 1. Build, validate, synth, impl, reports (batch).
vivado -mode batch -nojournal -nolog -source integration/build_integrated_design.tcl

# 2. Render the real BD layout. write_bd_layout needs the GUI engine, so run
#    under a virtual X server (xvfb) with start_gui inside the script.
xvfb-run -a vivado -mode batch -nojournal -nolog -source integration/render_bd_image.tcl
PDF="$ROOT/docs/img/integrated_block_design.pdf"
PNG="$ROOT/docs/img/integrated_block_design.png"
if [ -f "$PDF" ]; then
    pdftocairo -png -singlefile -r 150 "$PDF" "${PNG%.png}"
    echo "BD image: $PNG"
else
    echo "WARNING: BD layout PDF not produced"
fi
echo "run_integration.sh complete"
