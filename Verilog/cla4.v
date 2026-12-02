// =====================================================================
// cla4.v  --  4-bit Carry Look-Ahead adder, split into the same three
//             blocks as Fig. 1(ii): P/G  ->  CLA  ->  Sum
// =====================================================================

// ---------------------------------------------------------------------
// Propagate / Generate block:  p_i = a_i ^ b_i ,  g_i = a_i & b_i
// ---------------------------------------------------------------------
module pg_block (
    input  wire [3:0] a,      // operand A
    input  wire [3:0] b,      // operand B
    output wire [3:0] p,      // propagate
    output wire [3:0] g       // generate
);
    assign p = a ^ b;         // bit-wise XOR, all 4 bits at once
    assign g = a & b;         // bit-wise AND
endmodule

// ---------------------------------------------------------------------
// Carry look-ahead block: every carry written directly in terms of
// p, g and c0 (no carry waits for the previous one)
// ---------------------------------------------------------------------
module cla_block (
    input  wire [3:0] p,
    input  wire [3:0] g,
    input  wire       c0,     // carry in
    output wire [4:0] c       // c[0] = c0 ... c[4] = carry out
);
    assign c[0] = c0;
    assign c[1] = g[0] | (p[0] & c0);
    assign c[2] = g[1] | (p[1] & g[0]) | (p[1] & p[0] & c0);
    assign c[3] = g[2] | (p[2] & g[1]) | (p[2] & p[1] & g[0])
                       | (p[2] & p[1] & p[0] & c0);
    assign c[4] = g[3] | (p[3] & g[2]) | (p[3] & p[2] & g[1])
                       | (p[3] & p[2] & p[1] & g[0])
                       | (p[3] & p[2] & p[1] & p[0] & c0);
endmodule

// ---------------------------------------------------------------------
// Sum block:  s_i = p_i ^ c_i
// ---------------------------------------------------------------------
module sum_block (
    input  wire [3:0] p,
    input  wire [3:0] c,      // c0..c3 only
    output wire [3:0] s
);
    assign s = p ^ c;
endmodule

// ---------------------------------------------------------------------
// cla4 : connects the three blocks (purely combinational)
// ---------------------------------------------------------------------
module cla4 (
    input  wire [3:0] a,
    input  wire [3:0] b,
    input  wire       cin,
    output wire [3:0] sum,
    output wire       cout
);
    wire [3:0] p, g;          // internal wires between blocks
    wire [4:0] c;

    pg_block  u_pg  (.a(a), .b(b), .p(p), .g(g));
    cla_block u_cla (.p(p), .g(g), .c0(cin), .c(c));
    sum_block u_sum (.p(p), .c(c[3:0]), .s(sum));

    assign cout = c[4];
endmodule
