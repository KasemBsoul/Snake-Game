`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Direction_Ctrl   Project: FPGA 7 - Snake
// Purpose: Produces the snake direction from BOTH the PS/2 keyboard (8/5/4/6, the
//          assignment requirement) and the four board buttons (the new brief).
//          Rejects the exact reverse (dir ^ 2'b01) and commits only on move_tick,
//          so no fast double-press can fold the snake into its neck.
//          keyPressed is crossed from the PS/2 clock domain with the lab-5
//          3-FF synchroniser; the buttons are already system-clock pulses.
//
//  dir: UP=0, DOWN=1, LEFT=2, RIGHT=3
//////////////////////////////////////////////////////////////////////////////////

module Direction_Ctrl (
    input  wire       clk, rstn,
    input  wire [7:0] scancode,     // from Ps2_Interface
    input  wire       keyPressed,   // PS/2 clock domain
    input  wire       bU, bD, bL, bR,  // debounced button pulses (system clock)
    input  wire       move_tick,
    input  wire       new_game,     // reset direction to RIGHT
    output reg  [1:0] dir
);
    localparam [1:0] DIR_UP=2'd0, DIR_DOWN=2'd1, DIR_LEFT=2'd2, DIR_RIGHT=2'd3;

    // Keypad make codes (confirm with the lab-5 display on your keyboard).
    localparam [7:0] KEY_UP=8'h75, KEY_DOWN=8'h73, KEY_LEFT=8'h6B, KEY_RIGHT=8'h74;

    // CDC for keyPressed (Ps2_Display pattern)
    reg kp_meta, kp_sync, kp_sync_d;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) {kp_meta,kp_sync,kp_sync_d} <= 3'b0;
        else begin kp_meta<=keyPressed; kp_sync<=kp_meta; kp_sync_d<=kp_sync; end
    end
    wire kp_rise = kp_sync & ~kp_sync_d;

    // Decode the keyboard scancode.
    reg [1:0] kdec; reg kdec_valid;
    always @(*) begin
        kdec_valid = 1'b1;
        case (scancode)
            KEY_UP:    kdec = DIR_UP;
            KEY_DOWN:  kdec = DIR_DOWN;
            KEY_LEFT:  kdec = DIR_LEFT;
            KEY_RIGHT: kdec = DIR_RIGHT;
            default:   begin kdec = DIR_RIGHT; kdec_valid = 1'b0; end
        endcase
    end

    // Merge keyboard event and button events into one request this cycle.
    reg [1:0] ev_dir; reg ev_valid;
    always @(*) begin
        ev_valid = 1'b1;
        if (kp_rise && kdec_valid) ev_dir = kdec;
        else if (bU)               ev_dir = DIR_UP;
        else if (bD)               ev_dir = DIR_DOWN;
        else if (bL)               ev_dir = DIR_LEFT;
        else if (bR)               ev_dir = DIR_RIGHT;
        else begin ev_dir = DIR_RIGHT; ev_valid = 1'b0; end
    end

    reg [1:0] req_dir; reg req_valid;
    always @(posedge clk or negedge rstn) begin
        if (!rstn || new_game) begin
            dir <= DIR_RIGHT; req_dir <= DIR_RIGHT; req_valid <= 1'b0;
        end else begin
            // Latch the latest legal request (not the exact reverse of dir).
            if (ev_valid && (ev_dir != (dir ^ 2'b01))) begin
                req_dir <= ev_dir; req_valid <= 1'b1;
            end
            // Commit once per step.
            if (move_tick) begin
                if (req_valid) dir <= req_dir;
                req_valid <= 1'b0;
            end
        end
    end
endmodule
