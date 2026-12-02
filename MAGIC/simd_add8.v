// =====================================================================
// simd_add8.v  --  Part-II: SIMD-reconfigurable 8-bit adder
//   built from two cla4 instances (cla4.v) plus a carry-gating cell
//
//   simd_mode = 0 : {cout, sum}      = a + b + cin          (8-bit)
//   simd_mode = 1 : {cout_lo, sum[3:0]} = a[3:0] + b[3:0] + cin
//                   {cout,    sum[7:4]} = a[7:4] + b[7:4]   (2 x 4-bit)
// =====================================================================

// ---------------------------------------------------------------------
// carry-gating cell: passes the carry in 8-bit mode, forces 0 in SIMD
// (same logic as the CMOS cell: NAND(cout0, ~mode) followed by INV)
// ---------------------------------------------------------------------
module carry_gate (
    input  wire cout0,
    input  wire simd_mode,
    output wire cin1
);
    assign cin1 = cout0 & ~simd_mode;
endmodule

// ---------------------------------------------------------------------
// combinational SIMD adder
// ---------------------------------------------------------------------
module simd_add8 (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,
    input  wire       simd_mode,
    output wire [7:0] sum,
    output wire       cout_lo,   // carry out of CLA0 (the low lane)
    output wire       cout       // carry out of CLA1 (the high lane)
);
    wire cin1;                    // carry into CLA1 after gating

    cla4 u_cla0 (.a(a[3:0]), .b(b[3:0]), .cin(cin),
                 .sum(sum[3:0]), .cout(cout_lo));

    carry_gate u_gate (.cout0(cout_lo), .simd_mode(simd_mode), .cin1(cin1));

    cla4 u_cla1 (.a(a[7:4]), .b(b[7:4]), .cin(cin1),
                 .sum(sum[7:4]), .cout(cout));
endmodule

// ---------------------------------------------------------------------
// baseline 8-bit adder (no gating) -- used only for comparison
// ---------------------------------------------------------------------
module add8_base (
    input  wire [7:0] a,
    input  wire [7:0] b,
    input  wire       cin,
    output wire [7:0] sum,
    output wire       cout_lo,
    output wire       cout
);
    cla4 u_cla0 (.a(a[3:0]), .b(b[3:0]), .cin(cin),
                 .sum(sum[3:0]), .cout(cout_lo));
    cla4 u_cla1 (.a(a[7:4]), .b(b[7:4]), .cin(cout_lo),
                 .sum(sum[7:4]), .cout(cout));
endmodule

// ---------------------------------------------------------------------
// registered version (input DFFs -> simd_add8 -> output DFFs),
// same structure and timing as cla4_reg
// ---------------------------------------------------------------------
module simd_add8_reg (
    input  wire       clk,
    input  wire       rst,
    input  wire       en,
    input  wire [7:0] a_in,
    input  wire [7:0] b_in,
    input  wire       cin_in,
    input  wire       mode_in,
    output reg  [7:0] sum_q,
    output reg        cout_lo_q,
    output reg        cout_q
);
    reg [7:0] a_q, b_q;
    reg       cin_q, mode_q;

    always @(posedge clk) begin
        if (rst) begin
            a_q <= 8'd0;  b_q <= 8'd0;  cin_q <= 1'b0;  mode_q <= 1'b0;
        end else if (en) begin
            a_q <= a_in;  b_q <= b_in;  cin_q <= cin_in; mode_q <= mode_in;
        end
    end

    wire [7:0] sum_c;
    wire       cout_lo_c, cout_c;

    simd_add8 u_add (.a(a_q), .b(b_q), .cin(cin_q), .simd_mode(mode_q),
                     .sum(sum_c), .cout_lo(cout_lo_c), .cout(cout_c));

    always @(posedge clk) begin
        if (rst) begin
            sum_q <= 8'd0;  cout_lo_q <= 1'b0;  cout_q <= 1'b0;
        end else if (en) begin
            sum_q <= sum_c; cout_lo_q <= cout_lo_c; cout_q <= cout_c;
        end
    end
endmodule
