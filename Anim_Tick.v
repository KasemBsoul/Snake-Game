`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Anim_Tick   Project: FPGA 7 - Snake
// Purpose: A free-running counter used as the ANIMATION timebase. Different bits
//          give different periods at 100 MHz:
//            anim[25] ~ 0.34 s toggle  -> menu cursor blink, game-over pulse
//            anim[23] ~ 84 ms toggle   -> swallow-bulge pulse
//            anim[25:24]               -> title colour cycling
//          Keeping one shared counter means every effect is frequency-locked and
//          costs almost nothing.
//////////////////////////////////////////////////////////////////////////////////

module Anim_Tick (
    input  wire        clk,
    input  wire        rstn,
    output reg  [25:0] anim
);
    always @(posedge clk or negedge rstn) begin
        if (!rstn) anim <= 26'd0;
        else       anim <= anim + 26'd1;
    end
endmodule
