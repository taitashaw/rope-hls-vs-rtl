# Phase 4: HLS-and-RTL integration showcase

Author: John Bagshaw. A single Vivado block design, rope_integration, puts both
kernels on the identical AXI4-Stream contract in one environment: the hand-RTL
kernel (rope_rtl_axis_wrapper, a module reference) and the Vitis HLS kernel (its
packaged IP), each fed by an AXIS traffic source and drained by an AXIS sink,
all on one clock and one active-low reset. The real block-design layout is
docs/img/integrated_block_design.png, exported from the built design. All numbers
here trace to committed reports and are kept separate from the Phase 3 OOC kernel
numbers.

## Block design

- Cells: src_hls and src_rtl (rope_axis_src), hls_kernel (xilinx.com:hls:rope_hls:1.0),
  rtl_kernel (rope_rtl_axis_wrapper), sink_hls and sink_rtl (rope_axis_sink).
- HLS chain: src_hls.m_axis to hls_kernel.in_r, hls_kernel.out_r to sink_hls.s_axis.
- RTL chain: src_rtl.m_axis to rtl_kernel.s_axis, rtl_kernel.m_axis to sink_rtl.s_axis.
- One clock (clk, 2.500 ns) and one active-low reset (resetn) to every cell.
- Validated: validate_bd_design passed; BD-level DRC in reports/integration_drc_bd.rpt.

## Integration checks (verified)

- Clock domains: a single clock drives all cells (clk to aclk on RTL cells and to
  ap_clk on the HLS IP). There is one clock and no second domain.
- No unintended asynchronous crossings: single clock group in the timing report;
  constraints.xdc creates exactly one clock and false-paths the reset.
- Reset polarity: active-low throughout. resetn (active-low) maps to aresetn on the
  RTL cells and to ap_rst_n on the HLS IP, both active-low.
- AXIS metadata: TDATA 128, TUSER 16 (position), TLAST preserved on both chains;
  numerical/sideband equivalence was already verified in Phases 2A and 2B.
- No TDATA width adapters: every interface is 128-bit; the BD contains no width
  converters, so the benchmark datapath is unaltered.

## Stage reports (integrated, separate from OOC)

| metric | value | source |
|---|---|---|
| Post-synthesis utilization (flattened, both chains + HLS IP) | 28928 LUT, 20905 FF, 204 DSP, 2 BRAM18K, 0 URAM | reports/integration_utilization_synth.rpt |
| Post-route WNS (top level) | -0.372 ns (27 failing endpoints) | reports/integration_timing.rpt |
| Post-route hold WHS | +0.001 ns | reports/integration_timing.rpt |
| Post-route top-level utilization | 138 LUT, 322 FF; HLS IP is an out-of-context black box at the top | reports/integration_utilization.rpt |
| DRC | 0 errors; 2 critical warnings (NSTD-1, UCIO-1) | reports/integration_drc.rpt |

The DSP count rises to 204 = 184 (HLS) + 16 (RTL) + 4 (the two traffic sources'
LCG multipliers). The integrated post-route utilization report shows the HLS IP
as an out-of-context black box (138 LUT is the glue), so the flattened
post-synthesis number above is the representative integrated total.

## Critical path and honest attribution

The integrated worst path (WNS -0.372 ns) is NOT in either kernel: it is the test
traffic source's unpipelined 32x32 LCG multiplier
(rope_integration_i/src_rtl/.../lcg_reg, 11 logic levels through a DSP), which DRC
flags as DPOP-4 (MREG output pipelining). This is a harness artifact of the
deliberately simple source, not a kernel result. The HLS IP is implemented out of
context, so its internal timing is the Phase 3 OOC result (post-route WNS -0.521,
fails 400 MHz). The hand-RTL kernel's authoritative timing is the Phase 3 OOC
result (post-route WNS +0.405, meets 400 MHz). The integrated run demonstrates
that both kernels build, connect on the shared contract, and route in one Vivado
environment; the per-kernel timing comparison remains the Phase 3 OOC numbers.

## Wrapper and interconnect overhead

Over the Phase 3 kernel OOC sums, the integrated design adds the two AXIS sources,
two AXIS sinks, and BD plumbing: roughly 1900 LUT and 4 DSP at the flattened
post-synthesis level (28928 total versus about 27000 for the two kernels alone).
There is no AXIS interconnect IP, register slice, or width adapter in the path.

## Bitstream

No bitstream was generated. This is an out-of-context integrated design with no
board-level top and no pin constraints; DRC NSTD-1 and UCIO-1 (unspecified I/O
standard and unconstrained logical port on all 130 ports) confirm a valid
bitstream cannot be produced. Integration completed in synthesis and
implementation without hardware execution, as scoped.
