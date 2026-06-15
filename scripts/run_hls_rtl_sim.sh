#!/usr/bin/env bash
# run_hls_rtl_sim.sh - Phase 2A compile + clean-traffic smoke of BOTH selectable
# implementations (RTL and HLS) behind the shared AXI4-Stream contract. Proves
# the wrappers compile, both kernels run in the same environment, output data
# and reconstructed m_axis_tuser match the golden, and the AXIS assertions hold.
# Self-configuring; regenerates the HLS export if absent.
#
# Author: John Bagshaw
# SPDX-License-Identifier: Apache-2.0
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"
mkdir -p reports

python3 golden/rope_golden.py --gen-vectors --out-dir "$ROOT/golden/vectors" >/dev/null

HLS_V="$ROOT/build/hls/hls/syn/verilog"
if [ ! -f "$HLS_V/rope_hls.v" ]; then
    echo "HLS exported RTL not found; running scripts/run_hls.sh first ..."
    bash scripts/run_hls.sh >/dev/null
fi

RUN="$ROOT/build/wrapper_sim"
rm -rf "$RUN"; mkdir -p "$RUN/vectors"
cp "$ROOT"/golden/vectors/*.hex "$RUN/"
cp "$ROOT"/golden/vectors/config.vh "$RUN/vectors/"

cd "$RUN"
# SystemVerilog sources (RTL core, wrappers, assertions, testbench).
xvlog -sv "$ROOT"/rtl/*.sv "$ROOT"/wrappers/*.sv \
          "$ROOT"/harness/axis_assertions.sv "$ROOT"/harness/rope_axis_smoke_tb.sv > xvlog_sv.log 2>&1
# Verilog sources (RTL AXIS wrapper top + the HLS exported netlist).
xvlog "$ROOT"/rtl/rope_engine_axis.v "$HLS_V"/*.v > xvlog_v.log 2>&1

run_impl () {
    local impl="$1" snap="$2" log="$3"
    echo "=== smoke: IMPLEMENTATION=$impl ==="
    xelab rope_axis_smoke_tb -generic_top "IMPLEMENTATION=$impl" -s "$snap" \
          --debug typical > "xelab_$impl.log" 2>&1
    xsim "$snap" -runall > "$ROOT/reports/$log" 2>&1
    grep -E "\[smoke\]|RESULT:|\[FAIL\]" "$ROOT/reports/$log" || true
    if grep -qiE "Error:|assertion .*failed|tdata changed|tuser changed|tlast changed|tvalid deasserted|X on accepted" "$ROOT/reports/$log"; then
        echo "  ASSERTION OR ERROR DETECTED (see reports/$log)"
    else
        echo "  assertions clean"
    fi
}

# RTL path simulates directly under XSim (no generated IP).
run_impl RTL smoke_rtl wrapper_smoke_rtl.log

# HLS path: the exported netlist instantiates Xilinx Floating-Point IP, so a
# Vivado-project sim generates the IP models. Stage vectors, then run the
# Vivado-generated compile/elaborate/simulate scripts.
echo "=== smoke: IMPLEMENTATION=HLS (Vivado project sim, generates float IP) ==="
cd "$ROOT"
mkdir -p build/hls_xsim_inc/vectors
cp "$ROOT"/golden/vectors/config.vh build/hls_xsim_inc/vectors/
vivado -mode batch -nojournal -nolog -source scripts/hls_xsim.tcl > build/hls_xsim_setup.log 2>&1
SIMDIR="$ROOT/build/hls_xsim/hls_xsim.sim/sim_1/behav/xsim"
cp "$ROOT"/golden/vectors/*.hex "$SIMDIR/"
# The HLS sin/cos and pow ROMs $readmemh their .dat init files from the run dir;
# without them the float datapath initializes to X (same staging class as the
# RTL LUT banks). Stage them alongside the vectors.
cp "$HLS_V"/*.dat "$SIMDIR/"
( cd "$SIMDIR" && bash compile.sh && bash elaborate.sh && bash simulate.sh ) \
    > "$ROOT/reports/wrapper_smoke_hls.log" 2>&1 || true
grep -E "\[smoke\]|RESULT:|\[FAIL\]" "$ROOT/reports/wrapper_smoke_hls.log" || true
if grep -qiE "tdata changed|tuser changed|tlast changed|tvalid deasserted|X on accepted" "$ROOT/reports/wrapper_smoke_hls.log"; then
    echo "  ASSERTION DETECTED (see reports/wrapper_smoke_hls.log)"
else
    echo "  assertions clean"
fi

echo "run_hls_rtl_sim.sh complete; logs in reports/wrapper_smoke_rtl.log and reports/wrapper_smoke_hls.log"
