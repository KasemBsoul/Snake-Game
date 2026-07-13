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
 
    // TIMING: multiply + subtract + guard-compares + 32-bit compare in one
    // cycle was the design's worst remaining path. The threshold arithmetic is
    // now REGISTERED (it only changes when the score's tens digit changes, so
    // one cycle of lag is meaningless), leaving just a clean 32-bit compare in
    // front of the counter. thr_m1_r stores threshold-1 so even that subtract
    // is precomputed. Reset value is huge so no spurious pulse can fire.
    wire [31:0] reduce = speed_level * SPEED_STEP;
    wire [31:0] thr_c  = ((base_div > reduce) && ((base_div - reduce) > MIN_DIV))
                         ? (base_div - reduce) : MIN_DIV;
    reg  [31:0] thr_m1_r;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) thr_m1_r <= 32'hFFFF_FFFF;
        else       thr_m1_r <= thr_c - 32'd1;
    end
 
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            cnt <= 32'd0; move_tick <= 1'b0;
        end else begin
            move_tick <= 1'b0;
            if (!enable)               cnt <= 32'd0;
            else if (cnt >= thr_m1_r) begin cnt <= 32'd0; move_tick <= 1'b1; end
            else                       cnt <= cnt + 32'd1;
        end
    end
endmodule
