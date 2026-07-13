`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Text_Renderer   Project: FPGA 7 - Snake
// Purpose: Per-pixel text overlay in three sizes (8/16/32 px) from one font.
//
//  TIMING (v2): now internally a 2-STAGE PIPELINE.
//    stage A (comb->reg): which character (if any) covers this pixel, per layer
//                         - the label comparator chains
//    stage B (comb out):  font ROM lookup + column-bit select
//  Each stage fits comfortably in 10 ns; the single-cycle version chained both.
//  Latency: 1 clock. The compositor feeds coordinates one stage early and
//  samples text_on one stage later, so text stays perfectly aligned with the
//  playfield - both ride the same total delay.
//////////////////////////////////////////////////////////////////////////////////
 
module Text_Renderer (
    input  wire        clk,
    input  wire        rstn,
    input  wire [10:0] XCoord,
    input  wire [10:0] YCoord,
    input  wire [2:0]  screen,       // MENU0 MODE1 SETTINGS2 PLAY3 OVER4 PAUSE5
    input  wire        blink,
    input  wire        menu_cursor,
    input  wire [1:0]  mode_cursor,
    input  wire        over_cursor,
    input  wire        col_cursor,
    input  wire [15:0] score,
    input  wire [15:0] record,
    output wire        text_on
);
    // character grids at the three scales (pure bit-slicing)
    wire [7:0] tcol = XCoord[10:3];
    wire [7:0] trow = YCoord[10:3];
    wire [2:0] px   = XCoord[2:0];
    wire [2:0] py   = YCoord[2:0];
    wire [7:0] bcol = XCoord[10:4];
    wire [7:0] brow = YCoord[10:4];
    wire [2:0] bpx  = XCoord[3:1];
    wire [2:0] bpy  = YCoord[3:1];
    wire [7:0] qcol = {2'd0, XCoord[10:5]};
    wire [7:0] qrow = {2'd0, YCoord[10:5]};
    wire [2:0] qpx  = XCoord[4:2];
    wire [2:0] qpy  = YCoord[4:2];
 
    function [7:0] cw;
        input [7:0] r, c0;
        input [3:0] len;
        input [63:0] str;
        input [7:0] tc, tr;
        reg [3:0] idx;
        begin
            if (tr == r && tc >= c0 && tc < (c0 + len)) begin
                idx = tc - c0;
                cw  = str[(56 - idx*8) +: 8];
            end else cw = 8'd0;
        end
    endfunction
 
    function [7:0] numch;
        input [7:0] r, dc;
        input [15:0] val;
        input [7:0] tc, tr;
        reg [3:0] nib;
        begin
            if (tr == r && tc >= dc && tc < dc + 8'd4) begin
                case (tc - dc)
                    8'd0: nib = val[15:12];
                    8'd1: nib = val[11:8];
                    8'd2: nib = val[7:4];
                    default: nib = val[3:0];
                endcase
                numch = "0" + nib;
            end else numch = 8'd0;
        end
    endfunction
 
    wire new_rec = (score == record) && (score != 16'd0);
 
    // -------------------- stage A (combinational): pick characters ----------
    reg [7:0] ch;
    always @(*) begin
        ch = 8'd0;
        case (screen)
            3'd0: begin // MENU: record + credits (buttons/title on other layers)
                if (ch==0) ch = cw(8'd52,8'd40, 4'd6, {"RECORD",16'd0}, tcol, trow);
                if (ch==0) ch = numch(8'd52,8'd47, record, tcol, trow);
                if (ch==0) ch = cw(8'd66,8'd42, 4'd8, "BY KASEM", tcol, trow);
                if (ch==0) ch = cw(8'd66,8'd51, 4'd7, {"& LAIAN",8'd0}, tcol, trow);
            end
            3'd1: begin // MODE
                if (ch==0) ch = cw(8'd6, 8'd48, 4'd4, {"MODE",32'd0}, tcol, trow);
                if (ch==0) ch = cw(8'd20,8'd48, 4'd4, {"EASY",32'd0}, tcol, trow);
                if (ch==0) ch = cw(8'd26,8'd47, 4'd6, {"MEDIUM",16'd0}, tcol, trow);
                if (ch==0) ch = cw(8'd32,8'd48, 4'd4, {"HARD",32'd0}, tcol, trow);
                if (ch==0) ch = cw(8'd38,8'd46, 4'd7, {"MONSTER",8'd0}, tcol, trow);
                if (ch==0 && blink && mode_cursor==2'd0) ch = cw(8'd20,8'd46,4'd1,{">",56'd0},tcol,trow);
                if (ch==0 && blink && mode_cursor==2'd1) ch = cw(8'd26,8'd45,4'd1,{">",56'd0},tcol,trow);
                if (ch==0 && blink && mode_cursor==2'd2) ch = cw(8'd32,8'd46,4'd1,{">",56'd0},tcol,trow);
                if (ch==0 && blink && mode_cursor==2'd3) ch = cw(8'd38,8'd44,4'd1,{">",56'd0},tcol,trow);
            end
            3'd2: begin // SETTINGS
                if (ch==0) ch = cw(8'd4, 8'd46, 4'd8, "SETTINGS", tcol, trow);
                if (ch==0) ch = cw(8'd16,8'd22, 4'd5, {"SNAKE",24'd0}, tcol, trow);
                if (ch==0) ch = cw(8'd16,8'd62, 4'd5, {"BOARD",24'd0}, tcol, trow);
                if (ch==0 && blink && col_cursor==1'b0) ch = cw(8'd16,8'd20,4'd1,{">",56'd0},tcol,trow);
                if (ch==0 && blink && col_cursor==1'b1) ch = cw(8'd16,8'd60,4'd1,{">",56'd0},tcol,trow);
                if (ch==0) ch = cw(8'd40,8'd46, 4'd7, {"PREVIEW",8'd0}, tcol, trow);
                if (ch==0) ch = cw(8'd66,8'd48, 4'd4, {"SAVE",32'd0}, tcol, trow);
            end
            3'd3: begin // PLAY
                if (ch==0) ch = cw(8'd1, 8'd2, 4'd5, {"SCORE",24'd0}, tcol, trow);
                if (ch==0) ch = numch(8'd1,8'd8, score, tcol, trow);
            end
            3'd4: begin // OVER (title on the 4x layer)
                if (ch==0 && new_rec && blink) ch = cw(8'd20,8'd45,4'd3,{"NEW",40'd0},tcol,trow);
                if (ch==0 && new_rec && blink) ch = cw(8'd20,8'd49,4'd6,{"RECORD",16'd0},tcol,trow);
                if (ch==0) ch = cw(8'd30,8'd40, 4'd5, {"SCORE",24'd0}, tcol, trow);
                if (ch==0) ch = numch(8'd30,8'd47, score, tcol, trow);
                if (ch==0) ch = cw(8'd38,8'd40, 4'd6, {"RECORD",16'd0}, tcol, trow);
                if (ch==0) ch = numch(8'd38,8'd47, record, tcol, trow);
                if (ch==0) ch = cw(8'd50,8'd46, 4'd7, {"RESTART",8'd0}, tcol, trow);
                if (ch==0) ch = cw(8'd56,8'd48, 4'd4, {"MENU",32'd0}, tcol, trow);
                if (ch==0 && blink && over_cursor==1'b0) ch = cw(8'd50,8'd44,4'd1,{">",56'd0},tcol,trow);
                if (ch==0 && blink && over_cursor==1'b1) ch = cw(8'd56,8'd46,4'd1,{">",56'd0},tcol,trow);
            end
            3'd5: begin // PAUSE
                if (ch==0) ch = cw(8'd34,8'd47, 4'd6, {"PAUSED",16'd0}, tcol, trow);
            end
            default: ch = 8'd0;
        endcase
    end
 
    reg [7:0] ch2;
    always @(*) begin
        ch2 = 8'd0;
        if (screen == 3'd0) begin
            if (ch2==0) ch2 = cw(8'd10,8'd22, 4'd5, {"START",24'd0}, bcol, brow);
            if (ch2==0) ch2 = cw(8'd13,8'd21, 4'd8, "SETTINGS", bcol, brow);
            if (ch2==0 && blink && menu_cursor==1'b0) ch2 = cw(8'd10,8'd18,4'd1,{">",56'd0},bcol,brow);
            if (ch2==0 && blink && menu_cursor==1'b1) ch2 = cw(8'd13,8'd18,4'd1,{">",56'd0},bcol,brow);
        end
    end
 
    reg [7:0] ch3;
    always @(*) begin
        ch3 = 8'd0;
        case (screen)
            3'd0: begin
                if (ch3==0) ch3 = cw(8'd2, 8'd10, 4'd5, {"SNAKE",24'd0}, qcol, qrow);
            end
            3'd4: begin
                if (ch3==0) ch3 = cw(8'd3, 8'd8,  4'd4, {"GAME",32'd0}, qcol, qrow);
                if (ch3==0) ch3 = cw(8'd3, 8'd13, 4'd4, {"OVER",32'd0}, qcol, qrow);
            end
            default: ch3 = 8'd0;
        endcase
    end
 
    // -------------------- stage A registers --------------------
    reg [7:0] ch_r, ch2_r, ch3_r;
    reg [2:0] px_r, py_r, bpx_r, bpy_r, qpx_r, qpy_r;
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            ch_r<=0; ch2_r<=0; ch3_r<=0;
            px_r<=0; py_r<=0; bpx_r<=0; bpy_r<=0; qpx_r<=0; qpy_r<=0;
        end else begin
            ch_r  <= ch;   ch2_r <= ch2;  ch3_r <= ch3;
            px_r  <= px;   py_r  <= py;
            bpx_r <= bpx;  bpy_r <= bpy;
            qpx_r <= qpx;  qpy_r <= qpy;
        end
    end
 
    // -------------------- stage B (combinational): ROM + bit select ---------
    wire [7:0] fb_s, fb_b, fb_q;
    Char_ROM u_font  (.ascii(ch_r),  .row(py_r),  .bits(fb_s));
    Char_ROM u_fontB (.ascii(ch2_r), .row(bpy_r), .bits(fb_b));
    Char_ROM u_fontQ (.ascii(ch3_r), .row(qpy_r), .bits(fb_q));
 
    assign text_on = ((ch_r  != 8'd0) && fb_s[7 - px_r])
                   | ((ch2_r != 8'd0) && fb_b[7 - bpx_r])
                   | ((ch3_r != 8'd0) && fb_q[7 - qpx_r]);
endmodule
