`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University
// Engineer: Kasem and Layan 
// 
// Create Date: 06/12/2026 10:24:25 PM
// Design Name: Ps2_Interface
// Module Name: Ps2_Interface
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


module Ps2_Interface(
    input  wire       PS2Clk,
    input  wire       PS2Data,
    input  wire       rstn,
    output reg  [7:0] scancode,
    output reg        keyPressed
);

    reg [21:0] shift_reg;       // stores last 22 received bits, useful for history/debug
    reg [3:0]  bit_count;       // counts bits inside one 11-bit PS/2 packet
    reg [7:0]  received_byte;   // stores the 8 data bits of the current packet

    reg key_held;               // prevents repeated keyPressed pulses
    reg break_code;             // becomes 1 after receiving F0
    reg extended_code;          // becomes 1 after receiving E0
    reg start_ok;               // remembers if start bit was valid

    reg [7:0] held_code;        // remembers the currently held key

    wire parity_ok;

    // PS/2 uses odd parity:
    // data bits + parity bit should contain an odd number of ones.
    assign parity_ok = ^{received_byte, PS2Data};

    always @(negedge PS2Clk or negedge rstn) begin
        if (!rstn) begin
            shift_reg     <= 22'b0;
            bit_count     <= 4'd0;
            received_byte <= 8'b0;
            scancode      <= 8'b0;
            keyPressed    <= 1'b0;

            key_held      <= 1'b0;
            break_code    <= 1'b0;
            extended_code <= 1'b0;
            start_ok      <= 1'b0;
            held_code     <= 8'b0;
        end

        else begin
            // By default, keyPressed is 0.
            // It becomes 1 only for one PS2Clk cycle when a new key press is detected.
            keyPressed <= 1'b0;

            // Keep last 22 bits for history/debug
            shift_reg <= {shift_reg[20:0], PS2Data};

            case (bit_count)

                // Start bit
                4'd0: begin
                    start_ok  <= (PS2Data == 1'b0);
                    bit_count <= 4'd1;
                end

                // 8 data bits, LSB first
                4'd1: begin
                    received_byte[0] <= PS2Data;
                    bit_count <= 4'd2;
                end

                4'd2: begin
                    received_byte[1] <= PS2Data;
                    bit_count <= 4'd3;
                end

                4'd3: begin
                    received_byte[2] <= PS2Data;
                    bit_count <= 4'd4;
                end

                4'd4: begin
                    received_byte[3] <= PS2Data;
                    bit_count <= 4'd5;
                end

                4'd5: begin
                    received_byte[4] <= PS2Data;
                    bit_count <= 4'd6;
                end

                4'd6: begin
                    received_byte[5] <= PS2Data;
                    bit_count <= 4'd7;
                end

                4'd7: begin
                    received_byte[6] <= PS2Data;
                    bit_count <= 4'd8;
                end

                4'd8: begin
                    received_byte[7] <= PS2Data;
                    bit_count <= 4'd9;
                end

                // Parity bit
                // At this point received_byte already contains the complete scan-code byte.
                4'd9: begin
                    if (start_ok && parity_ok) begin

                        // E0 is an extended-code prefix.
                        // We ignore it as a scan-code.
                        if (received_byte == 8'hE0) begin
                            extended_code <= 1'b1;
                        end

                        // F0 is a break-code prefix.
                        // It means the next byte is a release code.
                        else if (received_byte == 8'hF0) begin
                            break_code <= 1'b1;
                        end

                        // If break_code is active, this byte belongs to a key release.
                        // Do not generate keyPressed.
                        else if (break_code) begin
                            break_code    <= 1'b0;
                            extended_code <= 1'b0;
                            key_held      <= 1'b0;
                        end

                        // Otherwise, this is a make-code, meaning a key press.
                        else begin
                            // Generate keyPressed only if this is not a repeated make-code.
                            if (!key_held || (received_byte != held_code)) begin
                                scancode   <= received_byte;
                                held_code  <= received_byte;
                                key_held   <= 1'b1;
                                keyPressed <= 1'b1;
                            end

                            extended_code <= 1'b0;
                        end
                    end

                    bit_count <= 4'd10;
                end

                // Stop bit
                // We do not analyze here, because after the stop bit the PS2 clock may become idle.
                4'd10: begin
                    bit_count <= 4'd0;
                end

                default: begin
                    bit_count <= 4'd0;
                end

            endcase
        end
    end

endmodule
