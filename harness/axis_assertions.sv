// axis_assertions.sv - reusable AXI4-Stream protocol checker. Instantiate on any
// interface (input or output face) to enforce the contract: payload and sideband
// stable while stalled, valid held while stalled, and no unknown values on an
// accepted beat after reset.
//
// Author: John Bagshaw
// SPDX-License-Identifier: Apache-2.0
`timescale 1ns / 1ps

module axis_assertions #(
    parameter int DW = 128,
    parameter int UW = 16,
    parameter     LABEL = "axis"
) (
    input logic            clk,
    input logic            rstn,
    input logic            tvalid,
    input logic            tready,
    input logic [DW-1:0]   tdata,
    input logic [UW-1:0]   tuser,
    input logic            tlast
);

    // Stalled = valid asserted, ready low. The beat must not change.
    property p_tdata_stable;
        @(posedge clk) disable iff (!rstn) (tvalid && !tready) |=> $stable(tdata);
    endproperty
    property p_tuser_stable;
        @(posedge clk) disable iff (!rstn) (tvalid && !tready) |=> $stable(tuser);
    endproperty
    property p_tlast_stable;
        @(posedge clk) disable iff (!rstn) (tvalid && !tready) |=> $stable(tlast);
    endproperty
    property p_tvalid_held;
        @(posedge clk) disable iff (!rstn) (tvalid && !tready) |=> tvalid;
    endproperty
    // No X/Z on the data or sideband of an accepted beat.
    property p_no_x_on_xfer;
        @(posedge clk) disable iff (!rstn)
            (tvalid && tready) |-> (!$isunknown({tdata, tuser, tlast}));
    endproperty

    a_tdata_stable : assert property (p_tdata_stable)
        else $error("[%s] tdata changed while stalled", LABEL);
    a_tuser_stable : assert property (p_tuser_stable)
        else $error("[%s] tuser changed while stalled", LABEL);
    a_tlast_stable : assert property (p_tlast_stable)
        else $error("[%s] tlast changed while stalled", LABEL);
    a_tvalid_held  : assert property (p_tvalid_held)
        else $error("[%s] tvalid deasserted while stalled", LABEL);
    a_no_x_on_xfer : assert property (p_no_x_on_xfer)
        else $error("[%s] X on accepted beat", LABEL);

endmodule
