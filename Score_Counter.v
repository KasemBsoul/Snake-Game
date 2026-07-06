`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company:      Tel Aviv University
// Engineer:     Kasem & Laian
// Module Name:  Score_Counter
// Project:      FPGA 7 - Snake
// Description:  4-digit BCD score, built from four lab-2 Lim_Inc(10) stages in a
//               ripple-carry chain (exactly the decimal-digit pattern from the
//               lab-2 Counter). The ones digit increments on each "inc" pulse;
//               carries propagate up the chain. The 16-bit "score" output feeds
//               straight into Seg_7_Display (x = {d3,d2,d1,d0}). "tens" is
//               exposed for the speed-scaling logic in the top module.
//////////////////////////////////////////////////////////////////////////////////

module Score_Counter (
    input  wire        clk,
    input  wire        clr,    // active-high level: hold score at 0 (driven by Game_FSM.clear)
    input  wire        inc,    // one-cycle increment pulse (from Snake_Engine.score_inc)
    output wire [15:0] score,
    output wire [3:0]  tens
);

    reg  [3:0] d0, d1, d2, d3;   // ones, tens, hundreds, thousands
    wire [3:0] s0, s1, s2, s3;
    wire       c0, c1, c2, c3;

    // Each Lim_Inc(10) outputs digit+ci, wrapping 9->0 and asserting co as the carry.
    Lim_Inc #() u0 (.a(d0), .ci(inc), .sum(s0), .co(c0));
    Lim_Inc #() u1 (.a(d1), .ci(c0),  .sum(s1), .co(c1));
    Lim_Inc #() u2 (.a(d2), .ci(c1),  .sum(s2), .co(c2));
    Lim_Inc #() u3 (.a(d3), .ci(c2),  .sum(s3), .co(c3));

    initial begin
        d0 = 4'd0; d1 = 4'd0; d2 = 4'd0; d3 = 4'd0;
    end

    always @(posedge clk) begin
        if (clr) begin
            d0 <= 4'd0; d1 <= 4'd0; d2 <= 4'd0; d3 <= 4'd0;
        end else if (inc) begin
            d0 <= s0; d1 <= s1; d2 <= s2; d3 <= s3;
        end
    end

    assign score = {d3, d2, d1, d0};
    assign tens  = d1;

endmodule
