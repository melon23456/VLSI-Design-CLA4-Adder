* =====================================================================
* simd8_cells.sp -- Part II : SIMD-reconfigurable 8-bit adder
* include AFTER TSMC_180nm.txt and cla4_cells.sp
* Karanam Sreenath Soumil, 2025102111
* =====================================================================

* ---------------------------------------------------------------------
* CLA4X : the same 4-bit CLA as Part I, with the inverted carry-out
*         c4b also brought out (needed only by the NOR gating option)
* ---------------------------------------------------------------------
.subckt cla4x a0 a1 a2 a3 b0 b1 b2 b3 c0 s0 s1 s2 s3 c4 c4b vdd gnd
Xpg0 a0 b0 p0 pb0 g0 vdd gnd pg
Xpg1 a1 b1 p1 pb1 g1 vdd gnd pg
Xpg2 a2 b2 p2 pb2 g2 vdd gnd pg
Xpg3 a3 b3 p3 pb3 g3 vdd gnd pg
Xi0  c0 c0b vdd gnd inv
Xc1  g0 p0 c0 c1b vdd gnd carry1
Xc2  g1 p1 g0 p0 c0 c2b vdd gnd carry2
Xc3  g2 p2 g1 p1 g0 p0 c0 c3b vdd gnd carry3
Xc4  g3 p3 g2 p2 g1 p1 g0 p0 c0 c4b vdd gnd carry4
Xi1  c1b c1 vdd gnd inv wn={4*KCI} wp={8*KCI}
Xi2  c2b c2 vdd gnd inv wn={4*KCI} wp={8*KCI}
Xi3  c3b c3 vdd gnd inv wn={4*KCI} wp={8*KCI}
Xi4  c4b c4 vdd gnd inv wn={4*KC4} wp={8*KC4}
Xs0 p0 pb0 c0 c0b s0 vdd gnd xor2 wn={8*KS} wp={16*KS}
Xs1 p1 pb1 c1 c1b s1 vdd gnd xor2 wn={8*KS} wp={16*KS}
Xs2 p2 pb2 c2 c2b s2 vdd gnd xor2 wn={8*KS} wp={16*KS}
Xs3 p3 pb3 c3 c3b s3 vdd gnd xor2 wn={8*KS} wp={16*KS}
.ends cla4x

* ---------------------------------------------------------------------
* CGATE : carry-gating cell (the one used)
*   cin1 = cout0 AND (NOT mode)
*   SIMD_MODE = 0 -> cin1 = cout0   (one 8-bit add)
*   SIMD_MODE = 1 -> cin1 = 0       (two independent 4-bit adds)
*   modeb = NOT mode     (mode is static during an add: off the path)
*   nb    = NAND(cout0, modeb)     3x NAND  (24L/24L)
*   cin1  = NOT nb                 6x INV   (24L/48L)
*   The two gates are sized by logical effort because cin1 drives the
*   whole carry-in load of the upper CLA4 (~260 lambda of gate width).
* ---------------------------------------------------------------------
.subckt cgate cout0 mode cin1 vdd gnd
Xm  mode modeb vdd gnd inv
Xn  cout0 modeb nb vdd gnd nand2k k=3
Xo  nb cin1 vdd gnd inv wn=24 wp=48
.ends cgate

* ---------------------------------------------------------------------
* CGATE_NOR : explored alternative (slower, kept for the comparison)
*   cin1 = NOR(c4b, mode): one gate instead of two, but it hangs a big
*   NOR on CLA0's slowest node (c4b), so the carry gets slower.
* ---------------------------------------------------------------------
.subckt cgate_nor c4b mode cin1 vdd gnd
Mp1 x    mode vdd vdd CMOSP W={64*LAMBDA} L={2*LAMBDA}
Mp2 cin1 c4b  x   vdd CMOSP W={64*LAMBDA} L={2*LAMBDA}
Mn1 cin1 c4b  gnd gnd CMOSN W={16*LAMBDA} L={2*LAMBDA}
Mn2 cin1 mode gnd gnd CMOSN W={16*LAMBDA} L={2*LAMBDA}
.ends cgate_nor

* ---------------------------------------------------------------------
* 8-bit adders. ports: a0..a7 b0..b7 cin mode s0..s7 cout0 cout vdd gnd
*   ADD8_BASE : baseline 8-bit CLA, cout0 wired straight to cin1
*               (mode is not used)
*   SIMD8     : SIMD adder with CGATE    (the final design)
*   SIMD8_NOR : SIMD adder with CGATE_NOR (explored, slower)
* ---------------------------------------------------------------------
.subckt add8_base a0 a1 a2 a3 a4 a5 a6 a7 b0 b1 b2 b3 b4 b5 b6 b7 cin mode
+ s0 s1 s2 s3 s4 s5 s6 s7 cout0 cout vdd gnd
X0 a0 a1 a2 a3 b0 b1 b2 b3 cin   s0 s1 s2 s3 cout0 c4b0 vdd gnd cla4x
X1 a4 a5 a6 a7 b4 b5 b6 b7 cout0 s4 s5 s6 s7 cout  c4b1 vdd gnd cla4x
.ends add8_base

.subckt simd8 a0 a1 a2 a3 a4 a5 a6 a7 b0 b1 b2 b3 b4 b5 b6 b7 cin mode
+ s0 s1 s2 s3 s4 s5 s6 s7 cout0 cout vdd gnd
X0 a0 a1 a2 a3 b0 b1 b2 b3 cin  s0 s1 s2 s3 cout0 c4b0 vdd gnd cla4x
XG cout0 mode cin1 vdd gnd cgate
X1 a4 a5 a6 a7 b4 b5 b6 b7 cin1 s4 s5 s6 s7 cout  c4b1 vdd gnd cla4x
.ends simd8

.subckt simd8_nor a0 a1 a2 a3 a4 a5 a6 a7 b0 b1 b2 b3 b4 b5 b6 b7 cin mode
+ s0 s1 s2 s3 s4 s5 s6 s7 cout0 cout vdd gnd
X0 a0 a1 a2 a3 b0 b1 b2 b3 cin  s0 s1 s2 s3 cout0 c4b0 vdd gnd cla4x
XG c4b0 mode cin1 vdd gnd cgate_nor
X1 a4 a5 a6 a7 b4 b5 b6 b7 cin1 s4 s5 s6 s7 cout  c4b1 vdd gnd cla4x
.ends simd8_nor
