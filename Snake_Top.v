`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Snake_Top   Project: FPGA 7 - Snake
// Purpose: Board-level integration of the full game with the polish features:
//          menus, settings + live preview, difficulty modes, pause, wrap-around
//          mode (sw[0]), golden apples (x3 points), animated visuals, score,
//          record, and game over.
//
//  Reset:    rstn = ~sw[15]
//  Wrap:     sw[0] = 1 -> walls teleport instead of kill (drawn dim)
//  Buttons:  btnU/D/L/R = nav + direction; btnC = confirm / PAUSE in game
//  Keyboard: 8/5/4/6 also steer the snake (assignment requirement)
//  7-seg:    score during PLAY/PAUSE, record on the menus / game over
//  LEDs:     led[2:0] = speed level, led[5:4] = difficulty, led[15] = wrap mode
//////////////////////////////////////////////////////////////////////////////////
 
module Snake_Top (
    input  wire        clk,
    input  wire        btnU, btnD, btnL, btnR, btnC,
    input  wire [15:0] sw,
    input  wire        PS2Clk,
    input  wire        PS2Data,
    output wire [3:0]  vgaRed, vgaGreen, vgaBlue,
    output wire        Hsync, Vsync,
    output wire [6:0]  seg,
    output wire [3:0]  an,
    output wire        dp,
    output wire [15:0] led
);
    localparam GW = 40, GH = 30;
    localparam [2:0] S_MENU=3'd0, S_MODE=3'd1, S_SETTINGS=3'd2,
                     S_PLAY=3'd3, S_OVER=3'd4, S_PAUSE=3'd5;
 
    wire rstn    = ~sw[15];
    wire wrap_en = sw[0];
 
    // ---- Animation timebase ----
    wire [25:0] anim;
    Anim_Tick u_anim (.clk(clk), .rstn(rstn), .anim(anim));
 
    // ---- Buttons ----
    wire pU, pD, pL, pR, pC;
    Nav_Buttons #(.COUNTER_BITS(20)) u_btn (
        .clk(clk), .btnU(btnU), .btnD(btnD), .btnL(btnL), .btnR(btnR), .btnC(btnC),
        .pU(pU), .pD(pD), .pL(pL), .pR(pR), .pC(pC));
 
    // ---- Keyboard ----
    wire [7:0] scancode;  wire keyPressed;
    Ps2_Interface u_ps2 (
        .PS2Clk(PS2Clk), .PS2Data(PS2Data), .rstn(rstn),
        .scancode(scancode), .keyPressed(keyPressed));
 
    // ---- Screen FSM ----
    wire [2:0] screen;
    wire       run, new_game, over_ev;
    wire [1:0] difficulty;
    wire       collision;
    wire       menu_cursor, over_cursor, settings_saved, col_cursor;
    wire [1:0] mode_cursor;
    Screen_FSM u_fsm (
        .clk(clk), .rstn(rstn), .pC(pC), .pL(pL),
        .menu_cursor(menu_cursor), .mode_cursor(mode_cursor), .over_cursor(over_cursor),
        .settings_saved(settings_saved), .collision(collision),
        .screen(screen), .run(run), .new_game(new_game), .over_ev(over_ev),
        .difficulty(difficulty));
 
    // ---- Per-screen cursors ----
    Menu_Ctrl        u_menu (.clk(clk), .rstn(rstn), .active(screen==S_MENU),
                             .pU(pU), .pD(pD), .cursor(menu_cursor));
    Mode_Select_Ctrl u_mode (.clk(clk), .rstn(rstn), .active(screen==S_MODE),
                             .pU(pU), .pD(pD), .cursor(mode_cursor));
    Over_Ctrl        u_over (.clk(clk), .rstn(rstn), .active(screen==S_OVER),
                             .pU(pU), .pD(pD), .cursor(over_cursor));
 
    // ---- Settings (colours) ----
    wire [2:0] snake_idx, board_idx, pend_snake, pend_board;
    Settings_Ctrl u_set (
        .clk(clk), .rstn(rstn), .active(screen==S_SETTINGS),
        .pU(pU), .pD(pD), .pL(pL), .pR(pR), .pC(pC),
        .snake_idx(snake_idx), .board_idx(board_idx),
        .pend_snake(pend_snake), .pend_board(pend_board),
        .col_cursor(col_cursor), .saved(settings_saved));
 
    // ---- Speed: difficulty base + score scaling ----
    wire [31:0] base_div;
    Difficulty_Ctrl u_diff (.difficulty(difficulty), .base_div(base_div));
 
    wire [15:0] score, record;
    wire [3:0]  tens;
    wire        score_inc, ate_food, food_gold, inc_stretched;
    Bonus_Score u_bonus (.clk(clk), .rstn(rstn), .inc_in(score_inc),
                         .gold(food_gold), .inc_out(inc_stretched));
    Score_Counter u_score (.clk(clk), .clr(new_game), .inc(inc_stretched),
                           .score(score), .tens(tens));
    wire [2:0] speed_level = (tens > 4'd7) ? 3'd7 : tens[2:0];
 
    wire move_tick;
    Tick_Gen #(.SPD_BITS(3)) u_tick (
        .clk(clk), .rstn(rstn), .enable(run),
        .base_div(base_div), .speed_level(speed_level), .move_tick(move_tick));
 
    // ---- Direction (keyboard + buttons) ----
    wire [1:0] dir;
    Direction_Ctrl u_dir (
        .clk(clk), .rstn(rstn), .scancode(scancode), .keyPressed(keyPressed),
        .bU(pU), .bD(pD), .bL(pL), .bR(pR),
        .move_tick(move_tick), .new_game(new_game), .dir(dir));
 
    // ---- Engine + food ----
    wire [GW*GH-1:0] occ_grid;
    wire [5:0] head_col, food_col, bulge_col;
    wire [4:0] head_row, food_row, bulge_row;
    wire       bulge_active;
    Snake_Engine #(.GRID_W(GW), .GRID_H(GH)) u_eng (
        .clk(clk), .rstn(rstn), .new_game(new_game), .run(run), .move_tick(move_tick),
        .dir(dir), .wrap_en(wrap_en),
        .food_col(food_col), .food_row(food_row),
        .head_col(head_col), .head_row(head_row), .occ_grid(occ_grid),
        .collision(collision), .ate_food(ate_food), .score_inc(score_inc),
        .bulge_active(bulge_active), .bulge_col(bulge_col), .bulge_row(bulge_row));
 
    Food_Gen #(.GRID_W(GW), .GRID_H(GH)) u_food (
        .clk(clk), .rstn(rstn), .clear(new_game), .ate_food(ate_food),
        .occ_grid(occ_grid), .food_col(food_col), .food_row(food_row),
        .food_gold(food_gold));
 
    // ---- Record ----
    Record_Reg u_rec (.clk(clk), .rstn(rstn), .over_ev(over_ev),
                      .score(score), .record(record));
 
    // ---- Colours ----
    wire [11:0] snake_color, board_color, pend_snake_color, pend_board_color;
    Palette_ROM u_p0 (.idx(snake_idx),  .color(snake_color));
    Palette_ROM u_p1 (.idx(board_idx),  .color(board_color));
    Palette_ROM u_p2 (.idx(pend_snake), .color(pend_snake_color));
    Palette_ROM u_p3 (.idx(pend_board), .color(pend_board_color));
    wire [11:0] wall_color = 12'h00F;
 
    // ---- Video ----
    wire [11:0] pixel_color;
    wire [10:0] XCoord, YCoord;
    Video_Compositor #(.GRID_W(GW), .GRID_H(GH), .CELL(20)) u_vid (
        .clk(clk), .rstn(rstn),
        .XCoord(XCoord), .YCoord(YCoord), .screen(screen), .anim(anim),
        .dir(dir), .wrap_en(wrap_en),
        .occ_grid(occ_grid), .head_col(head_col), .food_col(food_col),
        .head_row(head_row), .food_row(food_row), .food_gold(food_gold),
        .bulge_active(bulge_active), .bulge_col(bulge_col), .bulge_row(bulge_row),
        .snake_color(snake_color), .board_color(board_color), .wall_color(wall_color),
        .pend_snake_color(pend_snake_color), .pend_board_color(pend_board_color),
        .menu_cursor(menu_cursor), .mode_cursor(mode_cursor),
        .over_cursor(over_cursor), .col_cursor(col_cursor),
        .score(score), .record(record), .pixel_color(pixel_color));
 
    VGA_Interface u_vga (
        .clk(clk), .rstn(rstn), .pixel_color(pixel_color),
        .vgaRed(vgaRed), .vgaGreen(vgaGreen), .vgaBlue(vgaBlue),
        .Hsync(Hsync), .Vsync(Vsync), .XCoord(XCoord), .YCoord(YCoord));
 
    // ---- 7-seg: score in game, record elsewhere ----
    // The lab-3 module drives the decimal point itself (a leftover from its
    // original use). A score has no decimal point, so leave that output
    // unconnected and force the pin OFF (segments are active-low: off = 1).
    wire [15:0] seg_val = (screen==S_PLAY || screen==S_PAUSE) ? score : record;
    Seg_7_Display u_seg (.x(seg_val), .clk(clk), .clr(~rstn),
                         .a_to_g(seg), .an(an), .dp());
    assign dp = 1'b1;   // decimal point permanently off
 
    // ---- LEDs: live status ----
    assign led = {wrap_en, 9'd0, difficulty, 1'b0, speed_level};
 
endmodule
