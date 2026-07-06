`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Palette_ROM   Project: FPGA 7 - Snake
// Purpose: Maps a 3-bit colour index to a 12-bit RGB value. Settings pick the
//          indices for the snake and the board; gameplay and the preview read the
//          colours from here.
//////////////////////////////////////////////////////////////////////////////////

module Palette_ROM (
    input  wire [2:0]  idx,
    output reg  [11:0] color
);
    always @(*) begin
        case (idx)
            3'd0: color = 12'h000;  // black
            3'd1: color = 12'h0F0;  // green
            3'd2: color = 12'hF00;  // red
            3'd3: color = 12'h00F;  // blue
            3'd4: color = 12'hFF0;  // yellow
            3'd5: color = 12'h0FF;  // cyan
            3'd6: color = 12'hF0F;  // magenta
            3'd7: color = 12'hFFF;  // white
            default: color = 12'h000;
        endcase
    end
endmodule
