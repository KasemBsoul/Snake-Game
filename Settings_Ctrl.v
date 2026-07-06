`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Settings_Ctrl   Project: FPGA 7 - Snake
// Purpose: Colour customisation. Two columns (snake | board); pL/pR pick the
//          column, pU/pD cycle that column's colour (pending), pC saves.
//          RULE: the snake colour can never equal the board colour - when
//          cycling would land on the other column's colour, it skips past it.
//          Because both cycles skip the clash, pending (and therefore committed)
//          colours are different by construction.
//////////////////////////////////////////////////////////////////////////////////
 
module Settings_Ctrl #(
    parameter N_COLORS = 8
)(
    input  wire       clk, rstn,
    input  wire       active,      // screen == SETTINGS
    input  wire       pU, pD, pL, pR, pC,
    output reg  [2:0] snake_idx,   // committed -> gameplay
    output reg  [2:0] board_idx,
    output reg  [2:0] pend_snake,  // pending  -> preview
    output reg  [2:0] pend_board,
    output reg        col_cursor,  // 0 = snake column, 1 = board column
    output reg        saved        // 1-cycle pulse on save
);
    reg active_d;
    reg [2:0] cand;   // temp for the skip-the-clash cycle
 
    function [2:0] step_up(input [2:0] v);
        step_up = (v == N_COLORS-1) ? 3'd0 : v + 3'd1;
    endfunction
    function [2:0] step_dn(input [2:0] v);
        step_dn = (v == 3'd0) ? (N_COLORS-1) : v - 3'd1;
    endfunction
 
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            snake_idx  <= 3'd1;         // green
            board_idx  <= 3'd0;         // black -> drawn as grass
            pend_snake <= 3'd1;
            pend_board <= 3'd0;
            col_cursor <= 1'b0;
            saved      <= 1'b0;
            active_d   <= 1'b0;
        end else begin
            saved    <= 1'b0;
            active_d <= active;
 
            if (active && !active_d) begin
                pend_snake <= snake_idx;
                pend_board <= board_idx;
                col_cursor <= 1'b0;
            end else if (active) begin
                if (pL) col_cursor <= 1'b0;
                if (pR) col_cursor <= 1'b1;
 
                if (pU | pD) begin
                    if (!col_cursor) begin
                        // cycle the snake colour, skipping the board colour
                        cand = pD ? step_up(pend_snake) : step_dn(pend_snake);
                        if (cand == pend_board)
                            cand = pD ? step_up(cand) : step_dn(cand);
                        pend_snake <= cand;
                    end else begin
                        // cycle the board colour, skipping the snake colour
                        cand = pD ? step_up(pend_board) : step_dn(pend_board);
                        if (cand == pend_snake)
                            cand = pD ? step_up(cand) : step_dn(cand);
                        pend_board <= cand;
                    end
                end
 
                if (pC) begin
                    snake_idx <= pend_snake;
                    board_idx <= pend_board;
                    saved     <= 1'b1;
                end
            end
        end
    end
endmodule
 