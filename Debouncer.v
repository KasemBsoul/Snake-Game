`timescale 1ns/10ps
//////////////////////////////////////////////////////////////////////////////////
// Company:         Tel Aviv University
// Engineer:        Kasem & Laian
// 
// Create Date:     05/05/2019 02:59:38 AM
// Design Name:     EE3 lab1
// Module Name:     Debouncer
// Project Name:    Electrical Lab 3, FPGA Experiment #1
// Target Devices: 
// Tool versions: 
// Description:     receives an unstable (toggling) digital signal as an input
//                  outputs a single cycle high (1) pulse upon receiving 2**(COUNTER_BITS-1) more ones than zeros.
//                  This creates a hysteresis phenomenon, robust to toggling.
//              
//                  This module should be used to process a normally-off signal and to catch its long lasting "1" period and
//                  shrinking them into a single cycle "1".
//
// Dependencies:    None
//
// Revision:        3.0
// Additional Comments: 
//
//////////////////////////////////////////////////////////////////////////////////

module Debouncer(clk, input_unstable, output_stable);

   input clk, input_unstable;
   output reg output_stable;
   
   parameter COUNTER_BITS = 7;
   
   reg [COUNTER_BITS-1:0] counter; // Hysteresis counter
   reg pressed_mode;

   localparam [COUNTER_BITS-1:0] MAX_COUNT = {COUNTER_BITS{1'b1}};
   localparam [COUNTER_BITS-1:0] THRESHOLD = (1 << (COUNTER_BITS-1));

   initial begin
      counter = {COUNTER_BITS{1'b0}};
      output_stable = 1'b0;
      pressed_mode = 1'b0;
   end
   
   always @(posedge clk)
     begin

        // Default: output is usually 0.
        // It becomes 1 only for one clock cycle.
        output_stable <= 1'b0;

        // Update the saturated counter.
        if (input_unstable == 1'b1)
            counter <= (counter < MAX_COUNT) ? counter + 1'b1 : counter;
        else
            counter <= (counter > {COUNTER_BITS{1'b0}}) ? counter - 1'b1 : counter;
            
        // Generate a one-clock-cycle pulse when the counter crosses the threshold upward.
        if ((pressed_mode == 1'b0) && (input_unstable == 1'b1) && (counter == THRESHOLD - 1'b1)) begin
            output_stable <= 1'b1;
            pressed_mode <= 1'b1;
        end

        // Rearm the debouncer only after the button is released enough
        // and the counter returns to zero.
        if ((pressed_mode == 1'b1) && (input_unstable == 1'b0) && (counter == {{(COUNTER_BITS-1){1'b0}}, 1'b1})) begin
            pressed_mode <= 1'b0;
        end

     end
       
endmodule