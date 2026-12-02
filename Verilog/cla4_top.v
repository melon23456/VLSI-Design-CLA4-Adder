// =====================================================================
// cla4_top.v  --  the full circuit of Fig. 1(i)
//
//   a, b, cin --> [ input DFFs (9 bits) ] --> cla4 --> [ output DFFs (5 bits) ] --> sum, cout
//
// Inputs present before one rising clock edge give their result after
// the NEXT rising edge (1 clock of latency).
// Needs: dff.v, cla4.v
// =====================================================================
module cla4_top (
    input  wire       clk,
    input  wire       rst,      // synchronous, active-high
    input  wire       en,       // clock enable (tie to 1'b1 if unused)
    input  wire [3:0] a,
    input  wire [3:0] b,
    input  wire       cin,
    output wire [3:0] sum,
    output wire       cout
);
    // ---- input register : {cin, b, a} = 9 bits
    wire [3:0] a_q, b_q;
    wire       cin_q;
    dff #(.W(9)) u_in_reg (
        .clk(clk), .rst(rst), .en(en),
        .d({cin, b, a}),
        .q({cin_q, b_q, a_q})
    );

    // ---- the combinational CLA adder (P/G -> CLA -> Sum)
    wire [3:0] sum_c;
    wire       cout_c;
    cla4 u_cla4 (
        .a(a_q), .b(b_q), .cin(cin_q),
        .sum(sum_c), .cout(cout_c)
    );

    // ---- output register : {cout, sum} = 5 bits
    dff #(.W(5)) u_out_reg (
        .clk(clk), .rst(rst), .en(en),
        .d({cout_c, sum_c}),
        .q({cout, sum})
    );
endmodule
