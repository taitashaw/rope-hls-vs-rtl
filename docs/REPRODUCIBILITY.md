# Reproducibility

Every result in this repository is produced by a committed script and traces to
a committed report or CSV. This document records the environment and the
entry-point commands. Author: John Bagshaw.

## Environment

| Component | Version | Location |
|---|---|---|
| Vivado | 2025.2 | /tools/Xilinx/2025.2/Vivado/bin |
| Vitis (v++, vitis-run) | 2025.2 | /tools/Xilinx/2025.2/Vitis/bin |
| XSim (Vivado Simulator) | 2025.2 | /tools/Xilinx/2025.2/Vivado/bin |
| Python | 3.12.3 | system |

Target part: `xczu7ev-ffvc1156-2-e` (confirmed available, `get_parts` returns 1 match).
Clock target: `2.500 ns` (400 MHz), used consistently across HLS, XDC, synthesis,
implementation, integration, reports, and figures.

There is no standalone `vitis_hls` binary in 2025.2; HLS runs through `v++` and
`vitis-run` with an HLS config file. There is no `settings64.sh` in the install
tree; PATH is sufficient. Every executable script begins with:

```bash
#!/usr/bin/env bash
set -euo pipefail

export PATH=/tools/Xilinx/2025.2/Vivado/bin:/tools/Xilinx/2025.2/Vitis/bin:$PATH
```

## Confirmed HLS invocation (2025.2 unified flow)

Captured verbatim in `reports/hls_help.txt`. Confirmed flags:

```bash
vitis-run --mode hls --csim  --work_dir build/hls --config <resolved.cfg>
v++ -c     --mode hls        --work_dir build/hls --config <resolved.cfg>
vitis-run --mode hls --cosim --work_dir build/hls --config <resolved.cfg>
```

Classic C/RTL cosimulation is unavailable for the v1.0 naive kernel because it
uses `ap_ctrl_none` with non-blocking stream access (HLS 200-1621 /
COSIM 212-382). Cycle-accurate latency is measured on the exported RTL through
the XSim harness in Phase 2B, which is the tool-recommended path for this
control style.

## Entry points (filled in as phases complete)

| Step | Script | Produces |
|---|---|---|
| Generate shared vectors | `golden/rope_golden.py --gen-vectors` | `golden/vectors/*.hex`, `config.vh` |
| HLS csim + synth + export | `scripts/run_hls.sh` | `reports/hls_*.rpt`, exported RTL/IP |
| RTL simulation | `scripts/run_rtl_sim.sh` (Phase 2B) | `results/rtl_*.csv` |
| HLS-RTL latency bake-off | `scripts/run_latency_bakeoff.sh` (Phase 2B) | `results/*.csv` |
| RTL kernel OOC | `scripts/run_rtl_impl.sh`, `scripts/run_wrapper_impl.sh` | `reports/rtl_*postroute*.rpt`, `reports/rtl_wrap_*.rpt` |
| HLS kernel OOC | `vitis-run --mode hls --impl` (see phase3_impl_summary.md) | `reports/hls_wrap_*.rpt` |
| Integration | `scripts/run_integration.sh` (Phase 4) | `reports/integration_*.rpt`, BD image |
| Figures | `scripts/generate_figures.py` (Phase 5) | `docs/img/*.png` |
| Evidence check | `scripts/verify_evidence.py` (Phase 5) | `reports/evidence_verification.txt` |

## Evidence rule

No published number is hand-entered. Each headline metric records its name,
value, source report or CSV, extraction method, tool stage, target part, and
clock constraint. HLS estimates and Vivado implemented results are always
labeled by stage and never merged.
