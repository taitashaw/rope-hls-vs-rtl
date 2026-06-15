# Integration showcase

A reproducible Vivado block design (rope_integration) that places both RoPE
kernels on the identical AXI4-Stream contract in one environment: the hand-RTL
kernel (rope_rtl_axis_wrapper, a module reference) and the Vitis HLS kernel (its
packaged IP), each with an AXIS traffic source and sink, all on one clock and one
active-low reset. This is the explicit HLS-and-RTL-in-Vivado deliverable.

Author: John Bagshaw.

## Files

- create_bd.tcl: builds the block design (both chains, clock and reset, AXIS nets).
- build_integrated_design.tcl: project, HLS IP catalog, sources, BD, validate, DRC,
  synthesis, implementation, integrated reports.
- render_bd_image.tcl: exports the real BD layout to PDF (uses start_gui under Xvfb).
- bd_shims.v: thin Verilog wrappers so the SystemVerilog source, sink, and RTL
  wrapper are valid module-reference tops (Vivado rejects SystemVerilog tops,
  filemgmt 56-195).
- constraints.xdc: single 2.500 ns clock on clk, reset false-path.

## Reproduce

```bash
bash scripts/run_hls.sh          # produces the HLS export and packaged IP
bash scripts/run_integration.sh  # builds the BD, synth, impl, reports, BD image
```

Outputs: docs/img/integrated_block_design.png (from the real design), and
reports/integration_* (DRC, post-synthesis and post-route timing and utilization).
See reports/phase4_integration_summary.md for the by-stage results, the integration
checks (single clock domain, active-low reset, AXIS metadata preserved, no width
adapters, no asynchronous crossings), the honest critical-path attribution (the
top-level worst path is the test source's LCG multiplier, not a kernel), and the
no-bitstream rationale (out-of-context, no board-level top).

## Notes

- The HLS kernel is implemented out of context as a sub-design, so its internal
  timing is the Phase 3 OOC result; the integrated run proves it builds, connects,
  and routes alongside the hand-RTL kernel on the shared contract.
- No bitstream is generated: this is an OOC integration without a board-level top
  or pin constraints. Integration completed without hardware execution.
