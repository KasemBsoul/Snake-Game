`timescale 1ns/10ps
//////////////////////////////////////////////////////////////////////////////////
// Company:         Tel Aviv University
// Engineer:        Kasem & Laian
// 
// Create Date:     3/5/2026 08:59:38 PM
// Design Name:     EE3 lab1
// Module Name:     Lim_Inc
// Project Name:    Electrical Lab 3, FPGA Experiment #2
// Target Devices:  Xilinx BASYS3 Board, FPGA model XC7A35T-lcpg236C
// Tool Versions:   Vivado 2016.4
// Description:     Incrementor modulo L, where the input a is *saturated* at L 
//                  If a+ci>L, then the output will be s=0,co=1 anyway.
// 
// Dependencies:    Lim_Inc
// 
// Revision:        2.0
// Revision         2.1 - Fall 20126 - changed parameter to localparam
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////
module Lim_Inc(a, ci, sum, co);
    
    parameter L = 10;
    localparam N = $clog2(L);
    
    input [N-1:0] a;
    input ci;
    output [N-1:0] sum;
    output co;

    wire [N-1:0] csa_sum;
wire csa_co;
wire reached_limit;

CSA #(N) csa_inst (
    .a(a),
    .b({{(N-1){1'b0}}, ci}),
    .ci(1'b0),
    .sum(csa_sum),
    .co(csa_co)
);

assign reached_limit = (csa_sum >= L) || csa_co;

assign sum = reached_limit ? {N{1'b0}} : csa_sum;
assign co  = reached_limit;
    
endmodule
