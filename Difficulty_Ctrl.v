`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Difficulty_Ctrl   Project: FPGA 7 - Snake
// Purpose: Maps the chosen mode to a BASE move interval (clocks at 100 MHz).
//          Tick_Gen then shortens this as the score rises. Easy is slow, Monster
//          is fast. Values are parameters so they are easy to tune.
//////////////////////////////////////////////////////////////////////////////////

module Difficulty_Ctrl #(
    parameter [31:0] DIV_EASY    = 32'd22_000_000,  // ~220 ms
    parameter [31:0] DIV_MEDIUM  = 32'd15_000_000,  // ~150 ms
    parameter [31:0] DIV_HARD    = 32'd10_000_000,  // ~100 ms
    parameter [31:0] DIV_MONSTER = 32'd6_000_000    // ~60 ms
)(
    input  wire [1:0]  difficulty,   // 0 Easy, 1 Medium, 2 Hard, 3 Monster
    output reg  [31:0] base_div
);
    always @(*) begin
        case (difficulty)
            2'd0:    base_div = DIV_EASY;
            2'd1:    base_div = DIV_MEDIUM;
            2'd2:    base_div = DIV_HARD;
            2'd3:    base_div = DIV_MONSTER;
            default: base_div = DIV_MEDIUM;
        endcase
    end
endmodule
