`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Food_Gen   Project: FPGA 7 - Snake
// Purpose: Places the apple on a random free interior cell (LFSR + re-roll);
//          every 5th apple is golden (x3 points via Bonus_Score).
//
//  TIMING PIPELINE: the candidate now flows through registers -
//    stage 1: modulo-map the LFSR into interior col/row
//    stage 2: multiply into a grid index
//    stage 3: test the occupancy bit and accept if free
//  A candidate takes 3 cycles instead of 1, which is irrelevant (30 ns against
//  a >=30 ms move step) but removes the former single-cycle chain of
//  two modulos + multiply + 1200:1 mux that failed 100 MHz setup timing.
//  The LFSR free-runs every clock, so pipeline entries are always fresh
//  pseudo-random candidates.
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
    localparam CX = GRID_W/2, CY = GRID_H/2;
 
    reg [15:0] lfsr;
    reg        searching;
    reg [2:0]  apple_cnt;
 
    // 16-bit maximal LFSR, free-running (taps 16,14,13,11)
    wire fb = lfsr[15] ^ lfsr[13] ^ lfsr[12] ^ lfsr[10];
 
    // ---- Candidate pipeline ----
    reg [5:0]  c1_col;  reg [4:0] c1_row;               // stage 1: modulo
    reg [5:0]  c2_col;  reg [4:0] c2_row;               // stage 2 (aligned copy)
    reg [10:0] c2_idx;                                  // stage 2: index
 
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            lfsr   <= 16'hACE1;               // any non-zero seed
            c1_col <= CX;  c1_row <= CY;      // safe interior defaults
            c2_col <= CX;  c2_row <= CY;
            c2_idx <= CY*GRID_W + CX;
        end else begin
            lfsr   <= {lfsr[14:0], fb};
            c1_col <= 6'd1 + (lfsr[7:0]  % SPAN_W);     // interior cols 1..W-2
            c1_row <= 5'd1 + (lfsr[15:8] % SPAN_H);     // interior rows 1..H-2
            c2_col <= c1_col;
            c2_row <= c1_row;
            c2_idx <= c1_row * GRID_W + c1_col;
        end
    end
 
    // ---- Search control + golden cadence ----
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            food_col  <= GRID_W - 6'd3;
            food_row  <= GRID_H / 2;
            food_gold <= 1'b0;
            apple_cnt <= 3'd0;
            searching <= 1'b1;
        end else begin
            if (clear) begin
                apple_cnt <= 3'd0;
                food_gold <= 1'b0;
                searching <= 1'b1;
            end else if (ate_food) begin
                // decide NOW whether the NEXT apple (the 5th) is golden;
                // food_gold still describes the apple being eaten this cycle
                apple_cnt <= (apple_cnt == 3'd4) ? 3'd0 : apple_cnt + 3'd1;
                food_gold <= (apple_cnt == 3'd3);
                searching <= 1'b1;
            end else if (searching && !occ_grid[c2_idx]) begin
                food_col  <= c2_col;          // aligned with the tested index
                food_row  <= c2_row;
                searching <= 1'b0;
            end
        end
    end
endmodule
