`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Tick_Gen   Project: FPGA 7 - Snake
// Purpose: Produces move_tick. The interval is base_div (set by difficulty)
//          shortened by speed_level*SPEED_STEP (set by score), floored at MIN_DIV
//          so it never becomes unplayable. Counter is held reset while disabled.
//////////////////////////////////////////////////////////////////////////////////

module Tick_Gen #(
    parameter [31:0] SPEED_STEP = 32'd1_000_000,  // shorten per speed level
    parameter [31:0] MIN_DIV    = 32'd3_000_000,  // fastest allowed
    parameter        SPD_BITS   = 3
)(
    input  wire                clk,
    input  wire                rstn,
    input  wire                enable,       // = run
    input  wire [31:0]         base_div,     // from Difficulty_Ctrl
    input  wire [SPD_BITS-1:0] speed_level,  // from score
    output reg                 move_tick
);
    reg  [31:0] cnt;
    wire [31:0] reduce    = speed_level * SPEED_STEP;
    wire [31:0] threshold = ((base_div > reduce) && ((base_div - reduce) > MIN_DIV))
                            ? (base_div - reduce) : MIN_DIV;

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            cnt <= 32'd0; move_tick <= 1'b0;
        end else begin
            move_tick <= 1'b0;
            if (!enable)                     cnt <= 32'd0;
            else if (cnt >= threshold-32'd1) begin cnt <= 32'd0; move_tick <= 1'b1; end
            else                             cnt <= cnt + 32'd1;
        end
    end
endmodule
