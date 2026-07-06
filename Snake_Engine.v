
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Snake_Engine   Project: FPGA 7 - Snake
// Purpose: Core game logic: circular body FIFO + 1-bit-per-cell occupancy grid.
//
//  IMPORTANT DESIGN RULE: the body FIFO is a memory with ONE write port, so at
//  most ONE body[] entry may be written per clock. Because of that, the snake
//  STARTS AS A SINGLE CELL and grows to INIT_LEN over the first ticks (the tail
//  is simply not popped while length < INIT_LEN). Initialising several FIFO
//  entries in one clock is impossible in hardware and was the cause of "ghost"
//  segments: uninitialised tail entries cleared the wrong cells.
//
//  Each move_tick: compute next head (wrap-around when enabled), test collision,
//  test eating, push head, then grow (eat / initial growth) or pop the tail.
//  Drives the swallow bulge: the eaten cell is drawn as a lump until the tail
//  slides past it.
//////////////////////////////////////////////////////////////////////////////////
 
module Snake_Engine #(
    parameter GRID_W = 40, GRID_H = 30,
    parameter MAX_LEN = 256, INIT_LEN = 3
)(
    input  wire                     clk, rstn,
    input  wire                     new_game,
    input  wire                     run,
    input  wire                     move_tick,
    input  wire [1:0]               dir,
    input  wire                     wrap_en,
    input  wire [5:0]               food_col,
    input  wire [4:0]               food_row,
    output reg  [5:0]               head_col,
    output reg  [4:0]               head_row,
    output wire [GRID_W*GRID_H-1:0] occ_grid,
    output reg                      collision,
    output reg                      ate_food,
    output reg                      score_inc,
    output reg                      bulge_active,
    output reg  [5:0]               bulge_col,
    output reg  [4:0]               bulge_row
);
    localparam [1:0] DIR_UP=2'd0, DIR_DOWN=2'd1, DIR_LEFT=2'd2, DIR_RIGHT=2'd3;
    localparam TOTAL    = GRID_W*GRID_H;
    localparam PTR_BITS = $clog2(MAX_LEN);
    localparam CX = GRID_W/2, CY = GRID_H/2;
 
    reg [TOTAL-1:0]    occ;   assign occ_grid = occ;
    reg [10:0]         body [0:MAX_LEN-1];   // one write port only!
    reg [PTR_BITS-1:0] head_ptr, tail_ptr;
    reg [PTR_BITS:0]   length;
 
    // ---- Next head, with wrap-around across the interior ----
    reg [5:0] nxt_col; reg [4:0] nxt_row;
    always @(*) begin
        nxt_col = head_col; nxt_row = head_row;
        case (dir)
            DIR_UP:    nxt_row = (wrap_en && head_row == 5'd1)        ? GRID_H-5'd2 : head_row - 5'd1;
            DIR_DOWN:  nxt_row = (wrap_en && head_row == GRID_H-5'd2) ? 5'd1        : head_row + 5'd1;
            DIR_LEFT:  nxt_col = (wrap_en && head_col == 6'd1)        ? GRID_W-6'd2 : head_col - 6'd1;
            DIR_RIGHT: nxt_col = (wrap_en && head_col == GRID_W-6'd2) ? 6'd1        : head_col + 6'd1;
        endcase
    end
    wire [10:0] nxt_idx = nxt_row*GRID_W + nxt_col;
 
    // ---- Current tail cell ----
    wire [10:0] tail_entry = body[tail_ptr];
    wire [5:0]  tail_col   = tail_entry[10:5];
    wire [4:0]  tail_row   = tail_entry[4:0];
    wire [10:0] tail_idx   = tail_row*GRID_W + tail_col;
 
    wire eating    = (nxt_col==food_col) && (nxt_row==food_row);
    wire growing   = (length < INIT_LEN);            // initial growth phase
    wire onto_tail = (nxt_col==tail_col) && (nxt_row==tail_row) && !growing;
 
    wire will_collide;
    Collision_Detect #(.GRID_W(GRID_W), .GRID_H(GRID_H)) u_col (
        .nxt_col(nxt_col), .nxt_row(nxt_row), .occ_next(occ[nxt_idx]),
        .onto_tail(onto_tail), .eating(eating), .wrap_en(wrap_en),
        .collision(will_collide));
 
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            // NOTE: body[] is deliberately NOT touched here (memories should not
            // be written on async reset). A game can only start via new_game,
            // which seeds body[0] below, so the FIFO is always valid in play.
            occ       <= {TOTAL{1'b0}};
            head_ptr  <= {PTR_BITS{1'b0}};
            tail_ptr  <= {PTR_BITS{1'b0}};
            length    <= 0;
            head_col  <= CX;  head_row <= CY;
            collision <= 1'b0; ate_food <= 1'b0; score_inc <= 1'b0;
            bulge_active <= 1'b0; bulge_col <= 0; bulge_row <= 0;
        end else if (new_game) begin
            // Seed a 1-cell snake at the centre (ONE body write = legal).
            occ                  <= {TOTAL{1'b0}};
            occ[CY*GRID_W + CX]  <= 1'b1;
            body[0]              <= (CX << 5) | CY;   // {col,row}
            head_ptr  <= 1;  tail_ptr <= 0;  length <= 1;
            head_col  <= CX;  head_row <= CY;
            collision <= 1'b0; ate_food <= 1'b0; score_inc <= 1'b0;
            bulge_active <= 1'b0; bulge_col <= 0; bulge_row <= 0;
        end else begin
            ate_food  <= 1'b0;
            score_inc <= 1'b0;
 
            if (run && move_tick && !collision) begin
                if (will_collide) begin
                    collision <= 1'b1;
                end else begin
                    // push new head (the ONLY body write in normal play)
                    body[head_ptr] <= {nxt_col, nxt_row};
                    occ[nxt_idx]   <= 1'b1;
                    head_ptr       <= head_ptr + 1'b1;
                    head_col       <= nxt_col;
                    head_row       <= nxt_row;
 
                    if (eating && (length < MAX_LEN-1)) begin
                        // grow by eating: keep the tail, score, start the bulge
                        length       <= length + 1'b1;
                        ate_food     <= 1'b1;
                        score_inc    <= 1'b1;
                        bulge_active <= 1'b1;
                        bulge_col    <= nxt_col;
                        bulge_row    <= nxt_row;
                    end else if (growing) begin
                        // initial growth: 1 -> INIT_LEN cells, no score
                        length <= length + 1'b1;
                    end else begin
                        // normal move: pop the tail
                        if (tail_idx != nxt_idx) occ[tail_idx] <= 1'b0;
                        tail_ptr <= tail_ptr + 1'b1;
                        if (bulge_active && (tail_col==bulge_col) && (tail_row==bulge_row))
                            bulge_active <= 1'b0;
                    end
                end
            end
        end
    end
endmodule