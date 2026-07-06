`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Collision_Detect   Project: FPGA 7 - Snake
// Purpose: Combinational collision test. Wall hits are DISABLED in wrap-around
//          mode (sw[0]) because the engine teleports the head to the opposite
//          side instead; self-collision still applies.
//  Tail rule: stepping onto the tail cell is legal ONLY when not eating, because
//  the tail vacates that cell on the same tick.
//////////////////////////////////////////////////////////////////////////////////

module Collision_Detect #(
    parameter GRID_W = 40,
    parameter GRID_H = 30
)(
    input  wire [5:0] nxt_col,
    input  wire [4:0] nxt_row,
    input  wire       occ_next,
    input  wire       onto_tail,
    input  wire       eating,
    input  wire       wrap_en,     // 1 = wrap-around mode, walls don't kill
    output wire       collision
);
    wire hit_wall = !wrap_en && ((nxt_col == 0) || (nxt_col >= GRID_W-1) ||
                                 (nxt_row == 0) || (nxt_row >= GRID_H-1));
    wire allowed_tail = onto_tail && !eating;
    wire hit_self     = occ_next && !allowed_tail;
    assign collision  = hit_wall || hit_self;
endmodule
