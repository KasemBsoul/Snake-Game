`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Nav_Buttons   Project: FPGA 7 - Snake
// Purpose: Debounces the five push buttons into single-cycle pulses (lab-4
//          Debouncer). Each consumer (menu controllers, Direction_Ctrl) gates
//          these pulses by the current screen, so no explicit router is needed.
//////////////////////////////////////////////////////////////////////////////////

module Nav_Buttons #(
    parameter COUNTER_BITS = 20
)(
    input  wire clk,
    input  wire btnU, btnD, btnL, btnR, btnC,
    output wire pU, pD, pL, pR, pC
);
    Debouncer #(.COUNTER_BITS(COUNTER_BITS)) dU (.clk(clk), .input_unstable(btnU), .output_stable(pU));
    Debouncer #(.COUNTER_BITS(COUNTER_BITS)) dD (.clk(clk), .input_unstable(btnD), .output_stable(pD));
    Debouncer #(.COUNTER_BITS(COUNTER_BITS)) dL (.clk(clk), .input_unstable(btnL), .output_stable(pL));
    Debouncer #(.COUNTER_BITS(COUNTER_BITS)) dR (.clk(clk), .input_unstable(btnR), .output_stable(pR));
    Debouncer #(.COUNTER_BITS(COUNTER_BITS)) dC (.clk(clk), .input_unstable(btnC), .output_stable(pC));
endmodule
