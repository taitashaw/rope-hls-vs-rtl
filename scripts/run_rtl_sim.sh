#!/usr/bin/env bash
# run_rtl_sim.sh - XSim functional + backpressure verification of the hand-RTL
# RoPE kernel against the shared Q1.15 golden vectors. Confirms bit-exactness
# and AXI4-Stream backpressure behavior. Self-configuring.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

# Regenerate the shared vectors so this script is standalone.
python3 golden/rope_golden.py --gen-vectors --out-dir "$ROOT/golden/vectors" >/dev/null

# Stage vectors so the testbenches' AND the DUT's relative paths resolve:
#   include "vectors/config.vh"        -> <run>/vectors/config.vh
#   $readmemh("stim.hex") (testbench)  -> <run>/stim.hex
#   $readmemh("cos_lut_bank0.hex") ... (rope_engine.sv sin/cos LUT banks) -> <run>/*.hex
# All .hex must be present, including the LUT banks the DUT loads at elaboration.
RUN="$ROOT/build/rtl_sim"
rm -rf "$RUN"; mkdir -p "$RUN/vectors"
cp "$ROOT"/golden/vectors/*.hex "$RUN/"
cp "$ROOT"/golden/vectors/config.vh "$RUN/vectors/"
mkdir -p "$ROOT/reports"

cd "$RUN"
xvlog -sv "$ROOT"/rtl/*.sv "$ROOT"/rtl/rope_engine_axis.v \
          "$ROOT"/harness/rope_engine_tb.sv "$ROOT"/harness/rope_engine_bp_tb.sv > xvlog.log 2>&1

echo "=== functional (clean) testbench ==="
xelab rope_engine_tb -s tb_func    > xelab_func.log 2>&1
xsim  tb_func   -runall > "$ROOT/reports/rtl_func_sim.log" 2>&1
grep -E "RESULT:|\[FAIL\]" "$ROOT/reports/rtl_func_sim.log" || true

echo "=== backpressure testbench (LFSR P=0.6) ==="
xelab rope_engine_bp_tb -s tb_bp   > xelab_bp.log 2>&1
xsim  tb_bp     -runall > "$ROOT/reports/rtl_backpressure_sim.log" 2>&1
grep -E "RESULT:|\[FAIL\]" "$ROOT/reports/rtl_backpressure_sim.log" || true

echo "run_rtl_sim.sh complete; logs in reports/rtl_func_sim.log and reports/rtl_backpressure_sim.log"
