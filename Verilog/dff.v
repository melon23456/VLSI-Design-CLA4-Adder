// =====================================================================
// dff.v  --  positive-edge D flip-flop (register), W bits wide
//   rst : synchronous, active-high -> q becomes 0 on the next edge
//   en  : clock enable             -> q only loads d when en = 1
//   (tie en to 1'b1 for a plain D flip-flop)
// =====================================================================
module dff #(
    parameter integer W = 1          // number of bits
)(
    input  wire         clk,
    input  wire         rst,
    input  wire         en,
    input  wire [W-1:0] d,
    output reg  [W-1:0] q
);
    always @(posedge clk) begin
        if (rst)
            q <= {W{1'b0}};
        else if (en)
            q <= d;
    end
endmodule
