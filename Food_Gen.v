`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Food_Gen   Project: FPGA 7 - Snake
// Purpose: Places the apple on a random free interior cell using a free-running
//          16-bit maximal LFSR, re-rolling while the candidate cell is occupied.
//          A search takes a few clocks at 100 MHz, so the food is ready long
//          before the next move tick.
//
//          GOLDEN APPLE: every 5th apple is golden (food_gold = 1). A golden
//          apple is worth 3 points (see Bonus_Score) and is drawn gold by the
//          sprite. food_gold stays valid for the CURRENT apple, so at the moment
//          the engine pulses ate_food, food_gold still describes the eaten apple.
//////////////////////////////////////////////////////////////////////////////////

module Food_Gen #(
    parameter GRID_W = 40,
    parameter GRID_H = 30
)(
    input  wire                     clk,
    input  wire                     rstn,
    input  wire                     clear,      // new game -> re-seed
    input  wire                     ate_food,   // snake ate -> new apple
    input  wire [GRID_W*GRID_H-1:0] occ_grid,
    output reg  [5:0]               food_col,
    output reg  [4:0]               food_row,
    output reg                      food_gold   // current apple is golden
);
    localparam SPAN_W = GRID_W - 2;
    localparam SPAN_H = GRID_H - 2;

    reg [15:0] lfsr;
    reg        searching;
    reg [2:0]  apple_cnt;   // counts apples 0..4; the 5th is golden

    wire [5:0]  cand_col  = 6'd1 + (lfsr[7:0]  % SPAN_W);
    wire [4:0]  cand_row  = 5'd1 + (lfsr[15:8] % SPAN_H);
    wire [10:0] cand_idx  = cand_row * GRID_W + cand_col;
    wire        cand_free = ~occ_grid[cand_idx];

    wire fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];

    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            lfsr      <= 16'hACE1;
            food_col  <= GRID_W - 6'd3;
            food_row  <= GRID_H / 2;
            food_gold <= 1'b0;
            apple_cnt <= 3'd0;
            searching <= 1'b1;
        end else begin
            if (searching) lfsr <= {lfsr[14:0], fb};

            if (clear) begin
                apple_cnt <= 3'd0;
                food_gold <= 1'b0;
                searching <= 1'b1;
            end else if (ate_food) begin
                // decide NOW whether the NEXT apple is the golden one
                apple_cnt <= (apple_cnt == 3'd4) ? 3'd0 : apple_cnt + 3'd1;
                food_gold <= (apple_cnt == 3'd3);   // next apple = 5th -> golden
                searching <= 1'b1;
            end else if (searching && cand_free) begin
                food_col  <= cand_col;
                food_row  <= cand_row;
                searching <= 1'b0;
            end
        end
    end
endmodule
