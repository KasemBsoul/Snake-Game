`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: Tel Aviv University   Engineer: Kasem & Laian
// Module:  Record_Reg   Project: FPGA 7 - Snake
// Purpose: Keeps the highest score. At game over (over_ev), if the final score
//          beats the stored record, it replaces it. Both are packed BCD, and
//          because every nibble is 0..9 an unsigned compare of the packed value
//          gives the correct decimal ordering.
//
//  Note: this is a register, so the record survives new games but not a power
//        cycle. Non-volatile storage would need the board's SPI flash.
//////////////////////////////////////////////////////////////////////////////////

module Record_Reg (
    input  wire        clk, rstn,
    input  wire        over_ev,       // pulse at game over
    input  wire [15:0] score,         // final score (BCD)
    output reg  [15:0] record         // best score (BCD)
);
    always @(posedge clk or negedge rstn) begin
        if (!rstn)                       record <= 16'h0000;
        else if (over_ev && (score > record)) record <= score;
    end
endmodule
