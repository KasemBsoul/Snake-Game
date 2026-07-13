`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Video_Compositor   Project: FPGA 7 - Snake
// Purpose: The painter, as a 4-STAGE PIPELINE - the final timing-clean form.
//
//    S1  (reg): pixel -> cell           the two constant dividers, alone
//    S1b (reg): cell  -> grid index     the x40 multiply, alone; coords delayed
//    S2  (reg): index -> facts          the 1200:1 occupancy mux ALONE, plus
//                                       region flags, in-cell offsets, text_on
//    S3  (reg): facts -> colour         priority chains, sprite, dim/tint
//
//  No single cycle contains more than one heavy operation. Text_Renderer is
//  fed at S1 and is itself 2-stage, so its result lands exactly at S2 -
//  text and playfield stay pixel-aligned by construction.
//
//  Latency: 4 clk = 2 pixels at the 50 MHz pixel rate. The entire image
//  (borders, text, snake - everything) shifts uniformly ~2 px right, which is
//  invisible; nothing can misalign because every layer rides the same delay.
//////////////////////////////////////////////////////////////////////////////////
 
module Video_Compositor #(
    parameter GRID_W = 40, GRID_H = 30, CELL = 20
)(
    input  wire                     clk,
    input  wire                     rstn,
    input  wire [10:0]              XCoord,
    input  wire [10:0]              YCoord,
    input  wire [2:0]               screen,
    input  wire [25:0]              anim,
    input  wire [1:0]               dir,
    input  wire                     wrap_en,
    input  wire [GRID_W*GRID_H-1:0] occ_grid,
    input  wire [5:0]               head_col, food_col,
    input  wire [4:0]               head_row, food_row,
    input  wire                     food_gold,
    input  wire                     bulge_active,
    input  wire [5:0]               bulge_col,
    input  wire [4:0]               bulge_row,
    input  wire [11:0]              snake_color, board_color, wall_color,
    input  wire [11:0]              pend_snake_color, pend_board_color,
    input  wire                     menu_cursor,
    input  wire [1:0]               mode_cursor,
    input  wire                     over_cursor,
    input  wire                     col_cursor,
    input  wire [15:0]              score, record,
    output reg  [11:0]              pixel_color
);
    localparam [2:0] S_MENU=3'd0, S_MODE=3'd1, S_SETTINGS=3'd2,
                     S_PLAY=3'd3, S_OVER=3'd4, S_PAUSE=3'd5;
    localparam [11:0] WHITE=12'hFFF, YELLOW=12'hFF0, GRAY=12'h555,
                      RED=12'hF00,   MENU_BG=12'h001, HILITE=12'h124;
 
    wire blink = anim[25];
 
    function [11:0] halfc;             // per-channel halve (a packed >>1 would
        input [11:0] c;                // bleed bits between channels)
        halfc = {1'b0, c[11:9], 1'b0, c[7:5], 1'b0, c[3:1]};
    endfunction
 
    // =========================================================================
    // STAGE 1: pixel -> cell. The constant dividers get a whole cycle.
    // =========================================================================
    reg [10:0] x1, y1;
    reg [5:0]  col1, row6_1;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            x1 <= 0; y1 <= 0; col1 <= 0; row6_1 <= 0;
        end else begin
            x1     <= XCoord;
            y1     <= YCoord;
            col1   <= XCoord / CELL;
            row6_1 <= YCoord / CELL;
        end
    end
 
    // text layer: fed here (S1 coords); it is internally 2-stage, so its
    // combinational output is valid exactly when S2 samples it. Aligned.
    wire text_on_c;
    Text_Renderer u_text (
        .clk(clk), .rstn(rstn),
        .XCoord(x1), .YCoord(y1), .screen(screen), .blink(blink),
        .menu_cursor(menu_cursor), .mode_cursor(mode_cursor),
        .over_cursor(over_cursor), .col_cursor(col_cursor),
        .score(score), .record(record), .text_on(text_on_c));
 
    // =========================================================================
    // STAGE 1b: the x40 index multiply, alone; everything else just delayed.
    // =========================================================================
    reg [10:0] x1b, y1b;
    reg [5:0]  col1b, row6_1b;
    reg [10:0] idx1b;
    reg        in_grid1b;
    wire [4:0] row1 = row6_1[4:0];
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            x1b<=0; y1b<=0; col1b<=0; row6_1b<=0; idx1b<=0; in_grid1b<=0;
        end else begin
            x1b       <= x1;
            y1b       <= y1;
            col1b     <= col1;
            row6_1b   <= row6_1;
            idx1b     <= ({6'd0,row1} << 5) + ({6'd0,row1} << 3) + {5'd0,col1}; // row*40+col
            in_grid1b <= (col1 < GRID_W) && (row6_1 < GRID_H);
        end
    end
    wire [4:0] row1b = row6_1b[4:0];
 
    // ---- Stage-2 candidates, combinational from S1b registers ----
    wire [10:0] colx20 = ({5'd0,col1b}   << 4) + ({5'd0,col1b}   << 2);
    wire [10:0] rowx20 = ({5'd0,row6_1b} << 4) + ({5'd0,row6_1b} << 2);
    wire [5:0]  cx_c   = x1b[5:0] - colx20[5:0];
    wire [5:0]  cy_c   = y1b[5:0] - rowx20[5:0];
 
    wire mframe_c = (x1b < 11'd8) || (x1b >= 11'd792) || (y1b < 11'd8) || (y1b >= 11'd592);
    wire bx_c     = (x1b >= 11'd320) && (x1b < 11'd480);
    wire b1y_c    = (y1b >= 11'd150) && (y1b < 11'd187);
    wire b2y_c    = (y1b >= 11'd198) && (y1b < 11'd235);
    wire b1edge_c = bx_c && b1y_c && ((x1b<11'd323)||(x1b>=11'd477)||(y1b<11'd153)||(y1b>=11'd184));
    wire b2edge_c = bx_c && b2y_c && ((x1b<11'd323)||(x1b>=11'd477)||(y1b<11'd201)||(y1b>=11'd232));
    wire deco_c   = ((col1b==6'd13) || (col1b==6'd26)) && (row6_1b==6'd4);
 
    wire inL_c  = (x1b>=11'd160) && (x1b<11'd260) && (y1b>=11'd150) && (y1b<11'd220);
    wire inR_c  = (x1b>=11'd480) && (x1b<11'd580) && (y1b>=11'd150) && (y1b<11'd220);
    wire bdL_c  = inL_c && ((x1b<11'd162)||(x1b>=11'd258)||(y1b<11'd152)||(y1b>=11'd218));
    wire bdR_c  = inR_c && ((x1b<11'd482)||(x1b>=11'd578)||(y1b<11'd152)||(y1b>=11'd218));
    wire inPV_c = (x1b>=11'd300) && (x1b<11'd540) && (y1b>=11'd340) && (y1b<11'd470);
    wire bdPV_c = inPV_c && ((x1b<11'd302)||(x1b>=11'd538)||(y1b<11'd342)||(y1b>=11'd468));
    wire [10:0] plx = x1b - 11'd300;
    wire [10:0] ply = y1b - 11'd340;
    wire pvS_c  = inPV_c && (ply>=11'd50) && (ply<11'd70) && (plx>=11'd20)  && (plx<11'd120);
    wire pvA_c  = inPV_c && (ply>=11'd50) && (ply<11'd70) && (plx>=11'd150) && (plx<11'd170);
 
    // =========================================================================
    // STAGE 2: the 1200:1 occupancy mux, ALONE (registered address), + facts.
    // =========================================================================
    reg [5:0] cx2, cy2;
    reg       occupied2, is_wall2, is_head2, is_bulge2, is_food2;
    reg       checker2, mframe2, b1edge2, b1in2, b2edge2, b2in2, deco2;
    reg       bdL2, inL2, bdR2, inR2, bdPV2, inPV2, pvS2, pvA2;
    reg [7:0] trow2;
    reg       text_on2;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            cx2<=0; cy2<=0; occupied2<=0; is_wall2<=0;
            is_head2<=0; is_bulge2<=0; is_food2<=0; checker2<=0;
            mframe2<=0; b1edge2<=0; b1in2<=0; b2edge2<=0; b2in2<=0; deco2<=0;
            bdL2<=0; inL2<=0; bdR2<=0; inR2<=0; bdPV2<=0; inPV2<=0; pvS2<=0; pvA2<=0;
            trow2<=0; text_on2<=0;
        end else begin
            cx2       <= cx_c;
            cy2       <= cy_c;
            occupied2 <= in_grid1b ? occ_grid[idx1b] : 1'b0;   // mux only - addr is a register
            is_wall2  <= (col1b==0) || (col1b>=GRID_W-1) || (row6_1b==0) || (row6_1b>=GRID_H-1);
            is_head2  <= (col1b==head_col)  && (row1b==head_row);
            is_bulge2 <= bulge_active && (col1b==bulge_col) && (row1b==bulge_row);
            is_food2  <= (col1b==food_col)  && (row1b==food_row);
            checker2  <= col1b[0] ^ row1b[0];
            mframe2   <= mframe_c;
            b1edge2   <= b1edge_c;  b1in2 <= bx_c && b1y_c;
            b2edge2   <= b2edge_c;  b2in2 <= bx_c && b2y_c;
            deco2     <= deco_c;
            bdL2<=bdL_c; inL2<=inL_c; bdR2<=bdR_c; inR2<=inR_c;
            bdPV2<=bdPV_c; inPV2<=inPV_c; pvS2<=pvS_c; pvA2<=pvA_c;
            trow2     <= y1b[10:3];
            text_on2  <= text_on_c;
        end
    end
 
    // =========================================================================
    // STAGE 3: facts -> colour.
    // =========================================================================
    wire in_sprite = (cx2>=6'd2) && (cx2<=6'd17) && (cy2>=6'd2) && (cy2<=6'd17);
    wire [3:0] sx = cx2 - 6'd2;
    wire [3:0] sy = cy2 - 6'd2;
    wire spr_on;  wire [11:0] spr_color;
    Sprite_ROM u_apple (.sx(sx), .sy(sy), .gold(food_gold),
                        .on(spr_on), .color(spr_color));
    wire apple_on   = is_food2 && in_sprite && spr_on;
    wire deco_apple = deco2 && in_sprite && spr_on;
 
    wire use_grass = (board_color == 12'h000);
    wire [11:0] tone_a   = use_grass ? 12'h141 : board_color;
    wire [11:0] tone_b   = use_grass ? 12'h252 : (board_color ^ 12'h222);
    wire [11:0] board_px = checker2 ? tone_a : tone_b;
 
    wire seam = (cx2 == 6'd0) || (cy2 == 6'd0);
    reg eye;
    always @(*) begin
        case (dir)
            2'd0:    eye = (cy2>=6'd4 && cy2<=6'd6) && ((cx2>=6'd5 && cx2<=6'd7)||(cx2>=6'd12 && cx2<=6'd14));
            2'd1:    eye = (cy2>=6'd13&& cy2<=6'd15)&& ((cx2>=6'd5 && cx2<=6'd7)||(cx2>=6'd12 && cx2<=6'd14));
            2'd2:    eye = (cx2>=6'd4 && cx2<=6'd6) && ((cy2>=6'd5 && cy2<=6'd7)||(cy2>=6'd12 && cy2<=6'd14));
            default: eye = (cx2>=6'd13&& cx2<=6'd15)&& ((cy2>=6'd5 && cy2<=6'd7)||(cy2>=6'd12 && cy2<=6'd14));
        endcase
    end
 
    wire [11:0] head_color  = snake_color | 12'h333;
    wire [11:0] bulge_color = anim[23] ? (snake_color | 12'h777) : (snake_color | 12'h333);
    wire [11:0] wall_px = wrap_en ? halfc(wall_color) : wall_color;
 
    reg [11:0] game_base;
    always @(*) begin
        if      (is_wall2)               game_base = wall_px;
        else if (apple_on)               game_base = spr_color;
        else if (occupied2 && is_head2)  game_base = eye ? 12'h000 : head_color;
        else if (occupied2 && is_bulge2) game_base = bulge_color;
        else if (occupied2)              game_base = seam ? board_px : snake_color;
        else                             game_base = board_px;
    end
 
    wire [11:0] menu_bg_px = checker2 ? 12'h010 : 12'h021;
    reg [11:0] menu_base;
    always @(*) begin
        if      (mframe2)     menu_base = 12'h141;
        else if (deco_apple)  menu_base = spr_color;
        else if (b1edge2)     menu_base = (menu_cursor==1'b0) ? 12'h5F5 : 12'h343;
        else if (b1in2)       menu_base = (menu_cursor==1'b0) ? 12'h142 : 12'h021;
        else if (b2edge2)     menu_base = (menu_cursor==1'b1) ? 12'h5F5 : 12'h343;
        else if (b2in2)       menu_base = (menu_cursor==1'b1) ? 12'h142 : 12'h021;
        else                  menu_base = menu_bg_px;
    end
 
    wire [7:0] sel_trow = 8'd20 + {6'd0,mode_cursor}*8'd6;
    wire mode_hi = (trow2 == sel_trow);
    reg [11:0] mode_base;
    always @(*) begin
        if      (mframe2) mode_base = 12'h141;
        else if (mode_hi) mode_base = HILITE;
        else              mode_base = menu_bg_px;
    end
 
    wire title_zone = ((screen==S_MENU) && (trow2>=8'd8)  && (trow2<=8'd11)) ||
                      ((screen==S_OVER) && (trow2>=8'd12) && (trow2<=8'd15));
    reg [11:0] title_color;
    always @(*) begin
        case (anim[25:24])
            2'd0: title_color = 12'h0F0;
            2'd1: title_color = 12'h0FF;
            2'd2: title_color = 12'hFF0;
            default: title_color = 12'h0F8;
        endcase
    end
 
    reg [11:0] set_base;
    always @(*) begin
        if      (bdL2)  set_base = (col_cursor==1'b0) ? YELLOW : GRAY;
        else if (inL2)  set_base = pend_snake_color;
        else if (bdR2)  set_base = (col_cursor==1'b1) ? YELLOW : GRAY;
        else if (inR2)  set_base = pend_board_color;
        else if (bdPV2) set_base = WHITE;
        else if (pvA2)  set_base = RED;
        else if (pvS2)  set_base = pend_snake_color;
        else if (inPV2) set_base = pend_board_color;
        else            set_base = MENU_BG;
    end
 
    reg [11:0] base;
    always @(*) begin
        case (screen)
            S_PLAY:     base = game_base;
            S_PAUSE:    base = halfc(game_base);
            S_OVER:     base = halfc(game_base) | (blink ? 12'h400 : 12'h200);
            S_SETTINGS: base = set_base;
            S_MODE:     base = mode_base;
            default:    base = menu_base;
        endcase
    end
 
    always @(posedge clk or negedge rstn) begin
        if (!rstn) pixel_color <= 12'h000;
        else       pixel_color <= text_on2 ? (title_zone ? title_color : WHITE) : base;
    end
 
endmodule
