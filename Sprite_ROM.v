`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Sprite_ROM   Project: FPGA 7 - Snake
// Purpose: 16x16 apple sprite. Red body (gold when the apple is golden), green
//          stem, white highlight. Given the pixel offset (sx,sy) inside the
//          sprite, returns whether the pixel is opaque and its colour.
//////////////////////////////////////////////////////////////////////////////////

module Sprite_ROM (
    input  wire [3:0]  sx,
    input  wire [3:0]  sy,
    input  wire        gold,    // golden apple
    output wire        on,
    output reg  [11:0] color
);
    localparam [11:0] RED=12'hF00, GOLD=12'hFC0, GREEN=12'h0F0, WHITE=12'hFFF;

    reg [15:0] rowmask;
    always @(*) begin
        case (sy)
            4'd2:    rowmask = 16'b0000111111000000;
            4'd3:    rowmask = 16'b0011111111110000;
            4'd4:    rowmask = 16'b0111111111111000;
            4'd5:    rowmask = 16'b0111111111111000;
            4'd6:    rowmask = 16'b1111111111111100;
            4'd7:    rowmask = 16'b1111111111111100;
            4'd8:    rowmask = 16'b1111111111111100;
            4'd9:    rowmask = 16'b1111111111111100;
            4'd10:   rowmask = 16'b0111111111111100;
            4'd11:   rowmask = 16'b0111111111111000;
            4'd12:   rowmask = 16'b0011111111110000;
            4'd13:   rowmask = 16'b0011111111110000;
            4'd14:   rowmask = 16'b0000111111000000;
            default: rowmask = 16'b0000000000000000;
        endcase
    end

    wire body = rowmask[15 - sx];
    wire stem = (sy <= 4'd1) && (sx == 4'd7 || sx == 4'd8);
    wire hi   = (sy == 4'd5) && (sx == 4'd3 || sx == 4'd4);

    assign on = body | stem | hi;
    always @(*) begin
        if      (hi)   color = WHITE;
        else if (stem) color = GREEN;
        else           color = gold ? GOLD : RED;
    end
endmodule
