
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Video_Compositor   Project: FPGA 7 - Snake
// Purpose: Top of the video pipeline. Per pixel, builds the base colour of the
//          active screen, then overlays text.
//
//          MENU is now a designed page: grass frame, subtle dark-checker
//          backdrop, two BUTTON BOXES (START / SETTINGS) with borders that
//          light up when selected, a pair of decorative apples flanking the 4x
//          "SNAKE" title, record and credits below.
//
//          PLAY/PAUSE/OVER: grass (or custom) checkerboard field, segmented
//          snake with direction-aware eyes, pulsing swallow bulge, apple sprite
//          (gold every 5th), dim+red-breathing game over, dim pause.
//////////////////////////////////////////////////////////////////////////////////
 
module Video_Compositor #(
    parameter GRID_W = 40, GRID_H = 30, CELL = 20
)(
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
 
    function [11:0] halfc;
        input [11:0] c;
        halfc = {1'b0, c[11:9], 1'b0, c[7:5], 1'b0, c[3:1]};
    endfunction
 
    // ---- Cell + in-cell offset ----
    wire [5:0] col  = XCoord / CELL;
    wire [5:0] row6 = YCoord / CELL;
    wire [4:0] row  = row6[4:0];
    wire [5:0] cx   = XCoord - col*CELL;
    wire [5:0] cy   = YCoord - row6*CELL;
 
    wire in_grid  = (col < GRID_W) && (row6 < GRID_H);
    wire is_wall  = (col==0) || (col>=GRID_W-1) || (row6==0) || (row6>=GRID_H-1);
    wire [10:0] idx = row*GRID_W + col;
    wire occupied = in_grid ? occ_grid[idx] : 1'b0;
    wire is_head  = (col==head_col) && (row==head_row);
    wire is_bulge = bulge_active && (col==bulge_col) && (row==bulge_row);
    wire is_food  = (col==food_col) && (row==food_row);
 
    // ---- Apple sprite (16x16 in a 20px cell); reused for menu decoration ----
    wire in_sprite = (cx>=6'd2) && (cx<=6'd17) && (cy>=6'd2) && (cy<=6'd17);
    wire [3:0] sx = cx - 6'd2;
    wire [3:0] sy = cy - 6'd2;
    wire spr_on;  wire [11:0] spr_color;
    Sprite_ROM u_apple (.sx(sx), .sy(sy), .gold(food_gold),
                        .on(spr_on), .color(spr_color));
    wire apple_on = is_food && in_sprite && spr_on;
 
    // ---- Playfield checkerboard (grass by default) ----
    wire        checker   = col[0] ^ row[0];
    wire        use_grass = (board_color == 12'h000);
    wire [11:0] tone_a    = use_grass ? 12'h141 : board_color;
    wire [11:0] tone_b    = use_grass ? 12'h252 : (board_color ^ 12'h222);
    wire [11:0] board_px  = checker ? tone_a : tone_b;
 
    wire seam = (cx == 6'd0) || (cy == 6'd0);
    reg eye;
    always @(*) begin
        case (dir)
            2'd0:    eye = (cy>=6'd4 && cy<=6'd6) && ((cx>=6'd5 && cx<=6'd7)||(cx>=6'd12 && cx<=6'd14)); // UP
            2'd1:    eye = (cy>=6'd13&& cy<=6'd15)&& ((cx>=6'd5 && cx<=6'd7)||(cx>=6'd12 && cx<=6'd14)); // DOWN
            2'd2:    eye = (cx>=6'd4 && cx<=6'd6) && ((cy>=6'd5 && cy<=6'd7)||(cy>=6'd12 && cy<=6'd14)); // LEFT
            default: eye = (cx>=6'd13&& cx<=6'd15)&& ((cy>=6'd5 && cy<=6'd7)||(cy>=6'd12 && cy<=6'd14)); // RIGHT
        endcase
    end
 
    wire [11:0] head_color  = snake_color | 12'h333;
    wire [11:0] bulge_color = anim[23] ? (snake_color | 12'h777)
                                       : (snake_color | 12'h333);
    wire [11:0] wall_px = wrap_en ? halfc(wall_color) : wall_color;
 
    // ---- Game field colour (PLAY / PAUSE / OVER) ----
    reg [11:0] game_base;
    always @(*) begin
        if      (is_wall)              game_base = wall_px;
        else if (apple_on)             game_base = spr_color;
        else if (occupied && is_head)  game_base = eye ? 12'h000 : head_color;
        else if (occupied && is_bulge) game_base = bulge_color;
        else if (occupied)             game_base = seam ? board_px : snake_color;
        else                           game_base = board_px;
    end
 
    // =====================  MENU page design  =====================
    // Subtle dark-green checker backdrop (also used on MODE).
    wire [11:0] menu_bg_px = checker ? 12'h010 : 12'h021;
    // Grass frame around the page.
    wire mframe = (XCoord < 11'd8) || (XCoord >= 11'd792) ||
                  (YCoord < 11'd8) || (YCoord >= 11'd592);
    // Two button boxes, same width, START above SETTINGS.
    wire bx      = (XCoord >= 11'd320) && (XCoord < 11'd480);
    wire b1y     = (YCoord >= 11'd150) && (YCoord < 11'd187);   // START box
    wire b2y     = (YCoord >= 11'd198) && (YCoord < 11'd235);   // SETTINGS box
    wire b1edge  = bx && b1y && ((XCoord<11'd323)||(XCoord>=11'd477)||(YCoord<11'd153)||(YCoord>=11'd184));
    wire b2edge  = bx && b2y && ((XCoord<11'd323)||(XCoord>=11'd477)||(YCoord<11'd201)||(YCoord>=11'd232));
    // Decorative apples flanking the title (title occupies x 320..479, y 64..95).
    wire deco_apple = ((col==6'd13) || (col==6'd26)) && (row6==6'd4) && in_sprite && spr_on;
 
    reg [11:0] menu_base;
    always @(*) begin
        if      (mframe)                 menu_base = 12'h141;                       // grass frame
        else if (deco_apple)             menu_base = spr_color;
        else if (b1edge)                 menu_base = (menu_cursor==1'b0) ? 12'h5F5 : 12'h343;
        else if (bx && b1y)              menu_base = (menu_cursor==1'b0) ? 12'h142 : 12'h021;
        else if (b2edge)                 menu_base = (menu_cursor==1'b1) ? 12'h5F5 : 12'h343;
        else if (bx && b2y)              menu_base = (menu_cursor==1'b1) ? 12'h142 : 12'h021;
        else                             menu_base = menu_bg_px;
    end
 
    // MODE screen: same backdrop + frame, classic highlight bar on the options.
    wire [7:0] trow = YCoord[10:3];
    wire [7:0] sel_trow = 8'd20 + {6'd0,mode_cursor}*8'd6;
    wire mode_hi = (trow == sel_trow);
    reg [11:0] mode_base;
    always @(*) begin
        if      (mframe)  mode_base = 12'h141;
        else if (mode_hi) mode_base = HILITE;
        else              mode_base = menu_bg_px;
    end
 
    // Animated title colour, matching the 4x titles:
    // MENU "SNAKE" y 64..95 (trow 8..11), OVER "GAME OVER" y 96..127 (trow 12..15).
    wire title_zone = ((screen==S_MENU) && (trow>=8'd8)  && (trow<=8'd11)) ||
                      ((screen==S_OVER) && (trow>=8'd12) && (trow<=8'd15));
    reg [11:0] title_color;
    always @(*) begin
        case (anim[25:24])
            2'd0: title_color = 12'h0F0;
            2'd1: title_color = 12'h0FF;
            2'd2: title_color = 12'hFF0;
            default: title_color = 12'h0F8;
        endcase
    end
 
    // ---- Settings swatches + preview ----
    wire in_left  = (XCoord>=11'd160) && (XCoord<11'd260) && (YCoord>=11'd150) && (YCoord<11'd220);
    wire in_right = (XCoord>=11'd480) && (XCoord<11'd580) && (YCoord>=11'd150) && (YCoord<11'd220);
    wire bd_left  = in_left  && ((XCoord<11'd162)||(XCoord>=11'd258)||(YCoord<11'd152)||(YCoord>=11'd218));
    wire bd_right = in_right && ((XCoord<11'd482)||(XCoord>=11'd578)||(YCoord<11'd152)||(YCoord>=11'd218));
 
    wire in_pv    = (XCoord>=11'd300) && (XCoord<11'd540) && (YCoord>=11'd340) && (YCoord<11'd470);
    wire bd_pv    = in_pv && ((XCoord<11'd302)||(XCoord>=11'd538)||(YCoord<11'd342)||(YCoord>=11'd468));
    wire [10:0] plx = XCoord - 11'd300;
    wire [10:0] ply = YCoord - 11'd340;
    wire pv_snake = in_pv && (ply>=11'd50) && (ply<11'd70) && (plx>=11'd20)  && (plx<11'd120);
    wire pv_apple = in_pv && (ply>=11'd50) && (ply<11'd70) && (plx>=11'd150) && (plx<11'd170);
 
    reg [11:0] set_base;
    always @(*) begin
        if      (bd_left)  set_base = (col_cursor==1'b0) ? YELLOW : GRAY;
        else if (in_left)  set_base = pend_snake_color;
        else if (bd_right) set_base = (col_cursor==1'b1) ? YELLOW : GRAY;
        else if (in_right) set_base = pend_board_color;
        else if (bd_pv)    set_base = WHITE;
        else if (pv_apple) set_base = RED;
        else if (pv_snake) set_base = pend_snake_color;
        else if (in_pv)    set_base = pend_board_color;
        else               set_base = MENU_BG;
    end
 
    // ---- Text overlay ----
    wire text_on;
    Text_Renderer u_text (
        .XCoord(XCoord), .YCoord(YCoord), .screen(screen), .blink(blink),
        .menu_cursor(menu_cursor), .mode_cursor(mode_cursor),
        .over_cursor(over_cursor), .col_cursor(col_cursor),
        .score(score), .record(record), .text_on(text_on));
 
    // ---- Select base by screen ----
    reg [11:0] base;
    always @(*) begin
        case (screen)
            S_PLAY:     base = game_base;
            S_PAUSE:    base = halfc(game_base);
            S_OVER:     base = halfc(game_base) | (blink ? 12'h400 : 12'h200);
            S_SETTINGS: base = set_base;
            S_MODE:     base = mode_base;
            default:    base = menu_base;   // MENU
        endcase
    end
 
    always @(*) begin
        if (text_on) pixel_color = title_zone ? title_color : WHITE;
        else         pixel_color = base;
    end
 
endmodule