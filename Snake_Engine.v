`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Snake_Engine   Project: FPGA 7 - Snake
// Purpose: Core game logic: circular body FIFO + 1-bit-per-cell occupancy grid.
//          Move = push head, pop tail; eat/hatch = push head, keep tail.
//
//  TIMING PIPELINE: the expensive lookups (constant multiply, the 1200:1 grid
//  mux, the 256:1 FIFO read) are PRE-COMPUTED into registers every clock.
//  This is safe because everything they depend on (head, dir, occ, food, tail)
//  only changes on move_tick / new_game, and the next tick is millions of
//  cycles away - a value registered 1-2 cycles "late" is always settled and
//  correct at the moment the tick consumes it. This splits the former long
//  combinational cone across clock cycles and is what lets the design meet
//  100 MHz setup timing.
//
//  One-write-port rule: at most ONE body[] write per clock (seed on new_game,
//  or head push on a tick). The snake hatches from 1 cell to INIT_LEN.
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
 
    // ---- Next head (combinational - a cheap 4-way mux) ----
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
 
    wire growing = (length < INIT_LEN);   // initial hatch phase
 
    // ---- TIMING PIPELINE: heavy lookups pre-registered every clock ----
    // Stage A registers, then stage B registers read from stage-A addresses,
    // so no single cycle ever contains multiply + big mux + decision logic.
    reg [10:0] nxt_idx_r;     // A: where the head is going (index)
    reg        occ_next_r;    // B: grid bit there   (1200:1 mux, registered addr)
    reg        eating_r;      // A: next cell is the apple
    reg [10:0] tail_cell_r;   // A: body[tail_ptr]   (256:1 FIFO read)
    reg [10:0] tail_idx_r;    // B: tail cell as grid index
    reg        onto_tail_r;   // B: head is stepping onto the tail cell
 
    wire [5:0] tail_col = tail_cell_r[10:5];
    wire [4:0] tail_row = tail_cell_r[4:0];
 
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            nxt_idx_r   <= CY*GRID_W + CX;
            occ_next_r  <= 1'b0;
            eating_r    <= 1'b0;
            tail_cell_r <= (CX << 5) | CY;
            tail_idx_r  <= CY*GRID_W + CX;
            onto_tail_r <= 1'b0;
        end else begin
            nxt_idx_r   <= nxt_row * GRID_W + nxt_col;
            occ_next_r  <= occ[nxt_idx_r];
            eating_r    <= (nxt_col == food_col) && (nxt_row == food_row);
            tail_cell_r <= body[tail_ptr];
            tail_idx_r  <= tail_row * GRID_W + tail_col;
            onto_tail_r <= (nxt_col == tail_col) && (nxt_row == tail_row) && !growing;
        end
    end
 
    wire will_collide;
    Collision_Detect #(.GRID_W(GRID_W), .GRID_H(GRID_H)) u_col (
        .nxt_col(nxt_col), .nxt_row(nxt_row), .occ_next(occ_next_r),
        .onto_tail(onto_tail_r), .eating(eating_r), .wrap_en(wrap_en),
        .collision(will_collide));
 
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            // body[] deliberately untouched (memories aren't written on async
            // reset). PLAY is only entered via new_game, which seeds body[0].
            occ       <= {TOTAL{1'b0}};
            head_ptr  <= {PTR_BITS{1'b0}};
            tail_ptr  <= {PTR_BITS{1'b0}};
            length    <= 0;
            head_col  <= CX;  head_row <= CY;
            collision <= 1'b0; ate_food <= 1'b0; score_inc <= 1'b0;
            bulge_active <= 1'b0; bulge_col <= 0; bulge_row <= 0;
        end else if (new_game) begin
            occ                  <= {TOTAL{1'b0}};
            occ[CY*GRID_W + CX]  <= 1'b1;
            body[0]              <= (CX << 5) | CY;   // ONE seed write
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
                    occ[nxt_idx_r] <= 1'b1;      // pre-registered index
                    head_ptr       <= head_ptr + 1'b1;
                    head_col       <= nxt_col;
                    head_row       <= nxt_row;
 
                    if (eating_r && (length < MAX_LEN-1)) begin
                        length       <= length + 1'b1;
                        ate_food     <= 1'b1;
                        score_inc    <= 1'b1;
                        bulge_active <= 1'b1;
                        bulge_col    <= nxt_col;
                        bulge_row    <= nxt_row;
                    end else if (growing) begin
                        length <= length + 1'b1;    // hatch: keep tail, no score
                    end else begin
                        // normal move: pop the tail (guard: don't erase the
                        // head if it landed exactly on the vacated tail cell)
                        if (tail_idx_r != nxt_idx_r) occ[tail_idx_r] <= 1'b0;
                        tail_ptr <= tail_ptr + 1'b1;
                        if (bulge_active && (tail_col==bulge_col) && (tail_row==bulge_row))
                            bulge_active <= 1'b0;
                    end
                end
            end
        end
    end
endmodule
