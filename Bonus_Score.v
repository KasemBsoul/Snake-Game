`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Bonus_Score   Project: FPGA 7 - Snake
// Purpose: Converts one "ate" event into 1 or 3 score increments. The Score
//          Counter (Lim_Inc chain) adds 1 per cycle that inc is high, so a golden
//          apple is scored by simply holding inc high for 3 consecutive cycles.
//          Load on the event, count down, emit while non-zero.
//////////////////////////////////////////////////////////////////////////////////

module Bonus_Score (
    input  wire clk,
    input  wire rstn,
    input  wire inc_in,     // 1-cycle pulse from Snake_Engine (score_inc)
    input  wire gold,       // eaten apple was golden (from Food_Gen)
    output wire inc_out     // 1 or 3 consecutive cycles high
);
    reg [1:0] cnt;
    always @(posedge clk or negedge rstn) begin
        if (!rstn)          cnt <= 2'd0;
        else if (inc_in)    cnt <= gold ? 2'd3 : 2'd1;
        else if (cnt != 0)  cnt <= cnt - 2'd1;
    end
    assign inc_out = (cnt != 2'd0);
endmodule
