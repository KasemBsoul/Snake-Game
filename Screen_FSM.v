`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Screen_FSM   Project: FPGA 7 - Snake
// Purpose: The conductor. One state per screen, plus PAUSE:
//            MENU 0, MODE 1, SETTINGS 2, PLAY 3, OVER 4, PAUSE 5
//          In PLAY, pC pauses; in PAUSE, pC resumes and pL quits to the menu.
//          Emits: screen, run (engine enable, only in PLAY), new_game (pulse ->
//          re-init engine/score/food/direction), over_ev (pulse -> latch record),
//          difficulty (latched on mode select).
//////////////////////////////////////////////////////////////////////////////////
 
module Screen_FSM (
    input  wire       clk,
    input  wire       rstn,
    input  wire       pC,            // confirm / select / pause
    input  wire       pL,            // back
    input  wire       menu_cursor,   // 0 = Start, 1 = Settings
    input  wire [1:0] mode_cursor,   // 0..3 difficulty
    input  wire       over_cursor,   // 0 = Restart, 1 = Main menu
    input  wire       settings_saved,
    input  wire       collision,
    output reg  [2:0] screen,
    output reg        run,
    output reg        new_game,
    output reg        over_ev,
    output reg  [1:0] difficulty
);
    localparam [2:0] S_MENU=3'd0, S_MODE=3'd1, S_SETTINGS=3'd2,
                     S_PLAY=3'd3, S_OVER=3'd4, S_PAUSE=3'd5;
 
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            screen     <= S_MENU;
            run        <= 1'b0;
            new_game   <= 1'b0;
            over_ev    <= 1'b0;
            difficulty <= 2'd0;
        end else begin
            new_game <= 1'b0;
            over_ev  <= 1'b0;
 
            case (screen)
                S_MENU: begin
                    run <= 1'b0;
                    if (pC) screen <= menu_cursor ? S_SETTINGS : S_MODE;
                end
 
                S_MODE: begin
                    if (pC) begin
                        difficulty <= mode_cursor;
                        screen     <= S_PLAY;
                        new_game   <= 1'b1;
                    end else if (pL) screen <= S_MENU;
                end
 
                S_SETTINGS: begin
                    // pL/pR pick the colour column INSIDE settings, so "back"
                    // must not listen to pL here. Save (pC) is the only exit.
                    if (settings_saved) screen <= S_MENU;
                end
 
                S_PLAY: begin
                    run <= 1'b1;
                    // collision is a LATCHED level from the previous game until
                    // the engine processes new_game (one cycle after we fire it).
                    // Without the !new_game guard, entering PLAY sees the stale
                    // collision=1 and bounces straight back to GAME OVER.
                    if (collision && !new_game) begin
                        screen  <= S_OVER;
                        run     <= 1'b0;
                        over_ev <= 1'b1;
                    end else if (pC) begin
                        screen <= S_PAUSE;    // pause
                        run    <= 1'b0;
                    end
                end
 
                S_PAUSE: begin
                    run <= 1'b0;
                    if (pC)      screen <= S_PLAY;   // resume
                    else if (pL) screen <= S_MENU;   // quit to menu
                end
 
                S_OVER: begin
                    run <= 1'b0;
                    if (pC) begin
                        if (over_cursor) screen <= S_MENU;
                        else begin
                            screen   <= S_PLAY;
                            new_game <= 1'b1;
                        end
                    end
                end
 
                default: screen <= S_MENU;
            endcase
        end
    end
endmodule
