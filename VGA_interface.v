`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University
// Engineer: Kasem & Laian
// 
// Create Date: 06/14/2026 04:11:53 PM
// Design Name: 
// Module Name: VGA_interface
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module VGA_Interface(
    input  wire        clk,
    input  wire        rstn,
    input  wire [11:0] pixel_color,
    output reg  [3:0]  vgaRed,
    output reg  [3:0]  vgaGreen,
    output reg  [3:0]  vgaBlue,
    output reg         Hsync,
    output reg         Vsync,
    output wire [10:0] XCoord,
    output wire [10:0] YCoord
);

    // ------------------------------------------------------------
    // VGA timing parameters for 800 x 600 @ 72 Hz, 50 MHz pixel clock
    // ------------------------------------------------------------
    localparam H_VISIBLE    = 11'd800;
    localparam H_TOTAL      = 11'd1040;
    localparam H_SYNC_START = 11'd856;
    localparam H_SYNC_END   = 11'd976;

    localparam V_VISIBLE    = 11'd600;
    localparam V_TOTAL      = 11'd666;
    localparam V_SYNC_START = 11'd637;
    localparam V_SYNC_END   = 11'd643;

    // ------------------------------------------------------------
    // Internal signals
    // ------------------------------------------------------------
    reg        pixel_clk_div;
    reg [10:0] hcount;
    reg [10:0] vcount;

    wire pixel_tick;
    wire visible_area;
    wire hsync_active;
    wire vsync_active;

    // Pixel tick occurs every second 100 MHz clock cycle.
    // This creates an effective 50 MHz pixel update rate.
    assign pixel_tick = (pixel_clk_div == 1'b0);

    assign visible_area = (hcount < H_VISIBLE) && (vcount < V_VISIBLE);

    // Sync signals are active-low
    assign hsync_active = (hcount >= H_SYNC_START) && (hcount < H_SYNC_END);
    assign vsync_active = (vcount >= V_SYNC_START) && (vcount < V_SYNC_END);

    // Output current VGA coordinates
    assign XCoord = hcount;
    assign YCoord = vcount;

    // ------------------------------------------------------------
    // Main VGA timing logic
    // ------------------------------------------------------------
    always @(posedge clk or negedge rstn) begin
        if (!rstn) begin
            pixel_clk_div <= 1'b0;

            hcount <= 11'd0;
            vcount <= 11'd0;

            vgaRed   <= 4'd0;
            vgaGreen <= 4'd0;
            vgaBlue  <= 4'd0;

            Hsync <= 1'b1;
            Vsync <= 1'b1;
        end else begin
            // Divide the 100 MHz clock by 2
            pixel_clk_div <= ~pixel_clk_div;

            // Update VGA logic only at the effective 50 MHz pixel rate
            if (pixel_tick) begin

                // ------------------------------------------------
                // Registered RGB output
                // ------------------------------------------------
                if (visible_area) begin
                    vgaRed   <= pixel_color[11:8];
                    vgaGreen <= pixel_color[7:4];
                    vgaBlue  <= pixel_color[3:0];
                end else begin
                    vgaRed   <= 4'h0;
                    vgaGreen <= 4'h0;
                    vgaBlue  <= 4'h0;
                end

                // ------------------------------------------------
                // Registered active-low sync outputs
                // ------------------------------------------------
                Hsync <= ~hsync_active;
                Vsync <= ~vsync_active;

                // ------------------------------------------------
                // Horizontal and vertical counters
                // ------------------------------------------------
                if (hcount == H_TOTAL - 1) begin
                    hcount <= 11'd0;

                    if (vcount == V_TOTAL - 1)
                        vcount <= 11'd0;
                    else
                        vcount <= vcount + 11'd1;

                end else begin
                    hcount <= hcount + 11'd1;
                end
            end
        end
    end

endmodule