`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Modules: Menu_Ctrl, Mode_Select_Ctrl, Over_Ctrl
// Project: FPGA 7 - Snake
// Purpose: Simple cursor registers for the navigation screens. Each moves its
//          cursor with pU/pD while its screen is active, and resets to the top
//          option when its screen is not active. Screen_FSM reads the cursor and
//          confirms with pC.
//////////////////////////////////////////////////////////////////////////////////

// Main menu: 2 options (0 = Start, 1 = Settings)
module Menu_Ctrl (
    input  wire clk, rstn,
    input  wire active,       // screen == MENU
    input  wire pU, pD,
    output reg  cursor
);
    always @(posedge clk or negedge rstn) begin
        if (!rstn)        cursor <= 1'b0;
        else if (!active) cursor <= 1'b0;
        else if (pU | pD) cursor <= ~cursor;   // only two options
    end
endmodule


// Mode select: 4 options (0 Easy, 1 Medium, 2 Hard, 3 Monster)
module Mode_Select_Ctrl (
    input  wire       clk, rstn,
    input  wire       active,     // screen == MODE
    input  wire       pU, pD,
    output reg  [1:0] cursor
);
    always @(posedge clk or negedge rstn) begin
        if (!rstn)        cursor <= 2'd0;
        else if (!active) cursor <= 2'd0;
        else if (pU)      cursor <= (cursor == 2'd0) ? 2'd3 : cursor - 2'd1;
        else if (pD)      cursor <= (cursor == 2'd3) ? 2'd0 : cursor + 2'd1;
    end
endmodule


// Game over: 2 options (0 = Restart, 1 = Main menu)
module Over_Ctrl (
    input  wire clk, rstn,
    input  wire active,       // screen == OVER
    input  wire pU, pD,
    output reg  cursor
);
    always @(posedge clk or negedge rstn) begin
        if (!rstn)        cursor <= 1'b0;
        else if (!active) cursor <= 1'b0;
        else if (pU | pD) cursor <= ~cursor;
    end
endmodule
