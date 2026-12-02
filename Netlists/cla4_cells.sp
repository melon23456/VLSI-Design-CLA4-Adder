* =====================================================================
* cla4_cells.sp  --  cell library, 4-bit CLA (Part I) + TSPC flip-flop
* 180 nm (TSMC_180nm.txt, CMOSN/CMOSP), VDD = 1.8 V, lambda = 0.09 um
* Karanam Sreenath Soumil, 2025102111
*
* All widths are multiples of lambda so the MAGIC layout uses exactly
* the same sizes. Sizing knobs (chosen by a delay sweep, see report):
*   KI  input inverters of the P/G cell   (x unit inverter 4L/8L)
*   KX  propagate XOR                     (x 8L/16L, 2-high stacks)
*   KPB p-bar inverter
*   KN  generate NAND                     (x 8L/8L)
*   KG  generate inverter
*   KC  carry AOI gates                   (x stack-height sizing)
*   KCI carry inverters c1..c3
*   KC4 carry-out inverter c4
*   KS  sum XOR
* Un-optimised first version: KI=KX=KPB=KN=KG=KC=KCI=1, KC4=KS=2.
* =====================================================================
.param KI=2 KX=4 KPB=1 KN=2 KG=4 KC=1.25 KCI=2 KC4=4 KS=1.5 KQ=4 K3=2 K2=2
.param LAMBDA = 0.09u

* ---------------------------------------------------------------------
* INV : static CMOS inverter
* ports : in out vdd gnd
* params: wn, wp = widths in lambda ; l = channel length in lambda
* ---------------------------------------------------------------------
.subckt inv in out vdd gnd wn=4 wp=8 l=2
* PMOS: drain=out gate=in source=vdd body=vdd -> pulls out HIGH when in=0
Mp out in vdd vdd CMOSP W={wp*LAMBDA} L={l*LAMBDA}
* NMOS: drain=out gate=in source=gnd body=gnd -> pulls out LOW when in=1
Mn out in gnd gnd CMOSN W={wn*LAMBDA} L={l*LAMBDA}
.ends inv

* ---------------------------------------------------------------------
* NAND2 :  y = NOT(a AND b)
* Two NMOS in series (each 2x wide = 8L), two PMOS in parallel (8L).
* ---------------------------------------------------------------------
.subckt nand2k a b y vdd gnd k=1
Mp1 y a vdd vdd CMOSP W={8*k*LAMBDA} L={2*LAMBDA}
Mp2 y b vdd vdd CMOSP W={8*k*LAMBDA} L={2*LAMBDA}
Mn1 y  a n1  gnd CMOSN W={8*k*LAMBDA} L={2*LAMBDA}
Mn2 n1 b gnd gnd CMOSN W={8*k*LAMBDA} L={2*LAMBDA}
.ends nand2k

.subckt nand2 a b y vdd gnd
* parallel pull-up: either input low -> y high
Mp1 y a vdd vdd CMOSP W={8*LAMBDA} L={2*LAMBDA}
Mp2 y b vdd vdd CMOSP W={8*LAMBDA} L={2*LAMBDA}
* series pull-down: both inputs high -> y low. n1 is the mid node.
Mn1 y  a n1  gnd CMOSN W={8*LAMBDA} L={2*LAMBDA}
Mn2 n1 b gnd gnd CMOSN W={8*LAMBDA} L={2*LAMBDA}
.ends nand2

* ---------------------------------------------------------------------
* XOR2 (static complementary, 8 transistors + needs both polarities)
*   y = a XOR b
* Pull-down conducts when a == b :  (a.b) + (a'.b')
* Pull-up   conducts when a != b :  (a'+b').(a+b)   [dual network]
* ports : a ab b bb y vdd gnd      (ab = NOT a, bb = NOT b)
* ---------------------------------------------------------------------
.subckt xor2 a ab b bb y vdd gnd wn=8 wp=16
* --- pull-down branch 1 : a AND b
Mn1 y  a  n1 gnd CMOSN W={wn*LAMBDA} L={2*LAMBDA}
Mn2 n1 b  gnd gnd CMOSN W={wn*LAMBDA} L={2*LAMBDA}
* --- pull-down branch 2 : a' AND b'
Mn3 y  ab n2 gnd CMOSN W={wn*LAMBDA} L={2*LAMBDA}
Mn4 n2 bb gnd gnd CMOSN W={wn*LAMBDA} L={2*LAMBDA}
* --- pull-up first level : (a' + b')  i.e. PMOS on a, b in parallel
Mp1 x  a  vdd vdd CMOSP W={wp*LAMBDA} L={2*LAMBDA}
Mp2 x  b  vdd vdd CMOSP W={wp*LAMBDA} L={2*LAMBDA}
* --- pull-up second level : (a + b)  i.e. PMOS on a', b' in parallel
Mp3 y  ab x   vdd CMOSP W={wp*LAMBDA} L={2*LAMBDA}
Mp4 y  bb x   vdd CMOSP W={wp*LAMBDA} L={2*LAMBDA}
.ends xor2

* ---------------------------------------------------------------------
* PG : Propagate / Generate cell for one bit
*   p = a XOR b ,  pb = NOT p ,  g = a AND b
* ---------------------------------------------------------------------
.subckt pg a b p pb g vdd gnd
* complements of the inputs, needed by the static XOR
Xia a ab vdd gnd inv wn={4*KI} wp={8*KI}
Xib b bb vdd gnd inv wn={4*KI} wp={8*KI}
* propagate (XOR); sized up because p fans out to all four carry gates
Xx  a ab b bb p vdd gnd xor2 wn={8*KX} wp={16*KX}
* inverted propagate, needed later by the sum XOR
Xip p pb vdd gnd inv wn={4*KPB} wp={8*KPB}
* generate = AND = NAND followed by INV
Xn  a b gb vdd gnd nand2k k={KN}
Xig gb g vdd gnd inv wn={4*KG} wp={8*KG}
.ends pg

* =====================================================================
* CARRY LOOK-AHEAD GATES
* Each carry is produced by ONE complex AOI gate driven only by p, g
* and c0 -- no carry waits for the previous carry gate. The gate output
* is the inverted carry (cXb); an inverter then gives cX. Both are used
* by the sum XOR.
*
* Factored form used (fewest transistors):
*   c1 = g0 + p0.c0
*   c2 = g1 + p1.(g0 + p0.c0)
*   c3 = g2 + p2.(g1 + p1.(g0 + p0.c0))
*   c4 = g3 + p3.(g2 + p2.(g1 + p1.(g0 + p0.c0)))
*
* Pull-down (makes cXb = 0 when cX = 1): g in PARALLEL, p in SERIES.
* Pull-up   (dual)                     : g in SERIES,  p in PARALLEL.
* Width of each device = (longest series path through it) x unit.
*   NMOS unit 4L, PMOS unit 8L.
* =====================================================================

* ---------------- c1b = NOT(g0 + p0.c0)  (AOI21) ---------------------
.subckt carry1 g0 p0 c0 c1b vdd gnd
* pull-down
Mn1 c1b g0 gnd gnd CMOSN W={4*KC*LAMBDA}  L={2*LAMBDA}
Mn2 c1b p0 m0  gnd CMOSN W={8*KC*LAMBDA}  L={2*LAMBDA}
Mn3 m0  c0 gnd gnd CMOSN W={8*KC*LAMBDA}  L={2*LAMBDA}
* pull-up
Mp1 x0  g0 vdd vdd CMOSP W={16*KC*LAMBDA} L={2*LAMBDA}
Mp2 c1b p0 x0  vdd CMOSP W={16*KC*LAMBDA} L={2*LAMBDA}
Mp3 c1b c0 x0  vdd CMOSP W={16*KC*LAMBDA} L={2*LAMBDA}
.ends carry1

* ---------------- c2b = NOT(g1 + p1.(g0 + p0.c0)) -------------------
.subckt carry2 g1 p1 g0 p0 c0 c2b vdd gnd
* pull-down : g1 | p1-(g0 | p0-c0)
Mn1 c2b g1 gnd gnd CMOSN W={4*KC*LAMBDA}  L={2*LAMBDA}
Mn2 c2b p1 m1  gnd CMOSN W={12*KC*LAMBDA} L={2*LAMBDA}
Mn3 m1  g0 gnd gnd CMOSN W={8*KC*LAMBDA}  L={2*LAMBDA}
Mn4 m1  p0 m0  gnd CMOSN W={12*KC*LAMBDA} L={2*LAMBDA}
Mn5 m0  c0 gnd gnd CMOSN W={12*KC*LAMBDA} L={2*LAMBDA}
* pull-up : g1 - ( p1 | g0 - (p0 | c0) )
Mp1 x1  g1 vdd vdd CMOSP W={24*KC*LAMBDA} L={2*LAMBDA}
Mp2 c2b p1 x1  vdd CMOSP W={16*KC*LAMBDA} L={2*LAMBDA}
Mp3 x0  g0 x1  vdd CMOSP W={24*KC*LAMBDA} L={2*LAMBDA}
Mp4 c2b p0 x0  vdd CMOSP W={24*KC*LAMBDA} L={2*LAMBDA}
Mp5 c2b c0 x0  vdd CMOSP W={24*KC*LAMBDA} L={2*LAMBDA}
.ends carry2

* ---------------- c3b = NOT(g2 + p2.(g1 + p1.(g0 + p0.c0))) ---------
.subckt carry3 g2 p2 g1 p1 g0 p0 c0 c3b vdd gnd
* pull-down
Mn1 c3b g2 gnd gnd CMOSN W={4*KC*LAMBDA}  L={2*LAMBDA}
Mn2 c3b p2 m2  gnd CMOSN W={16*KC*LAMBDA} L={2*LAMBDA}
Mn3 m2  g1 gnd gnd CMOSN W={8*KC*LAMBDA}  L={2*LAMBDA}
Mn4 m2  p1 m1  gnd CMOSN W={16*KC*LAMBDA} L={2*LAMBDA}
Mn5 m1  g0 gnd gnd CMOSN W={12*KC*LAMBDA} L={2*LAMBDA}
Mn6 m1  p0 m0  gnd CMOSN W={16*KC*LAMBDA} L={2*LAMBDA}
Mn7 m0  c0 gnd gnd CMOSN W={16*KC*LAMBDA} L={2*LAMBDA}
* pull-up
Mp1 x2  g2 vdd vdd CMOSP W={32*KC*LAMBDA} L={2*LAMBDA}
Mp2 c3b p2 x2  vdd CMOSP W={16*KC*LAMBDA} L={2*LAMBDA}
Mp3 x1  g1 x2  vdd CMOSP W={32*KC*LAMBDA} L={2*LAMBDA}
Mp4 c3b p1 x1  vdd CMOSP W={24*KC*LAMBDA} L={2*LAMBDA}
Mp5 x0  g0 x1  vdd CMOSP W={32*KC*LAMBDA} L={2*LAMBDA}
Mp6 c3b p0 x0  vdd CMOSP W={32*KC*LAMBDA} L={2*LAMBDA}
Mp7 c3b c0 x0  vdd CMOSP W={32*KC*LAMBDA} L={2*LAMBDA}
.ends carry3

* ------- c4b = NOT(g3 + p3.(g2 + p2.(g1 + p1.(g0 + p0.c0)))) --------
.subckt carry4 g3 p3 g2 p2 g1 p1 g0 p0 c0 c4b vdd gnd
* pull-down
Mn1 c4b g3 gnd gnd CMOSN W={4*KC*LAMBDA}  L={2*LAMBDA}
Mn2 c4b p3 m3  gnd CMOSN W={20*KC*LAMBDA} L={2*LAMBDA}
Mn3 m3  g2 gnd gnd CMOSN W={8*KC*LAMBDA}  L={2*LAMBDA}
Mn4 m3  p2 m2  gnd CMOSN W={20*KC*LAMBDA} L={2*LAMBDA}
Mn5 m2  g1 gnd gnd CMOSN W={12*KC*LAMBDA} L={2*LAMBDA}
Mn6 m2  p1 m1  gnd CMOSN W={20*KC*LAMBDA} L={2*LAMBDA}
Mn7 m1  g0 gnd gnd CMOSN W={16*KC*LAMBDA} L={2*LAMBDA}
Mn8 m1  p0 m0  gnd CMOSN W={20*KC*LAMBDA} L={2*LAMBDA}
Mn9 m0  c0 gnd gnd CMOSN W={20*KC*LAMBDA} L={2*LAMBDA}
* pull-up
Mp1 x3  g3 vdd vdd CMOSP W={40*KC*LAMBDA} L={2*LAMBDA}
Mp2 c4b p3 x3  vdd CMOSP W={16*KC*LAMBDA} L={2*LAMBDA}
Mp3 x2  g2 x3  vdd CMOSP W={40*KC*LAMBDA} L={2*LAMBDA}
Mp4 c4b p2 x2  vdd CMOSP W={24*KC*LAMBDA} L={2*LAMBDA}
Mp5 x1  g1 x2  vdd CMOSP W={40*KC*LAMBDA} L={2*LAMBDA}
Mp6 c4b p1 x1  vdd CMOSP W={32*KC*LAMBDA} L={2*LAMBDA}
Mp7 x0  g0 x1  vdd CMOSP W={40*KC*LAMBDA} L={2*LAMBDA}
Mp8 c4b p0 x0  vdd CMOSP W={40*KC*LAMBDA} L={2*LAMBDA}
Mp9 c4b c0 x0  vdd CMOSP W={40*KC*LAMBDA} L={2*LAMBDA}
.ends carry4

* ---------------------------------------------------------------------
* CLA_LOGIC : all four carries + their complements
* ---------------------------------------------------------------------
.subckt cla_logic p0 p1 p2 p3 g0 g1 g2 g3 c0
+ c0b c1 c1b c2 c2b c3 c3b c4 vdd gnd
* c0b needed by the sum XOR of bit 0
Xi0  c0 c0b vdd gnd inv
* carry gates (output = inverted carry)
Xc1  g0 p0 c0 c1b vdd gnd carry1
Xc2  g1 p1 g0 p0 c0 c2b vdd gnd carry2
Xc3  g2 p2 g1 p1 g0 p0 c0 c3b vdd gnd carry3
Xc4  g3 p3 g2 p2 g1 p1 g0 p0 c0 c4b vdd gnd carry4
* restore true polarity; c4 inverter is KC4 (4x): in Part II it drives the next block
Xi1  c1b c1 vdd gnd inv wn={4*KCI} wp={8*KCI}
Xi2  c2b c2 vdd gnd inv wn={4*KCI} wp={8*KCI}
Xi3  c3b c3 vdd gnd inv wn={4*KCI} wp={8*KCI}
Xi4  c4b c4 vdd gnd inv wn={4*KC4} wp={8*KC4}
.ends cla_logic

* ---------------------------------------------------------------------
* CLA4 : the complete combinational 4-bit CLA adder (Fig. 1(ii))
*   P/G block -> CLA block -> Sum block
* ports : a0..a3 b0..b3 c0  s0..s3 c4  vdd gnd
* ---------------------------------------------------------------------
.subckt cla4 a0 a1 a2 a3 b0 b1 b2 b3 c0 s0 s1 s2 s3 c4 vdd gnd
* ---- Propagate / Generate block
Xpg0 a0 b0 p0 pb0 g0 vdd gnd pg
Xpg1 a1 b1 p1 pb1 g1 vdd gnd pg
Xpg2 a2 b2 p2 pb2 g2 vdd gnd pg
Xpg3 a3 b3 p3 pb3 g3 vdd gnd pg
* ---- Carry look-ahead block
Xcla p0 p1 p2 p3 g0 g1 g2 g3 c0
+    c0b c1 c1b c2 c2b c3 c3b c4 vdd gnd cla_logic
* ---- Sum block : s_i = p_i XOR c_i  (KS-sized: drives the 20L/10L load + output DFF)
Xs0 p0 pb0 c0 c0b s0 vdd gnd xor2 wn={8*KS} wp={16*KS}
Xs1 p1 pb1 c1 c1b s1 vdd gnd xor2 wn={8*KS} wp={16*KS}
Xs2 p2 pb2 c2 c2b s2 vdd gnd xor2 wn={8*KS} wp={16*KS}
Xs3 p3 pb3 c3 c3b s3 vdd gnd xor2 wn={8*KS} wp={16*KS}
.ends cla4

* =====================================================================
* TG : transmission gate (NMOS + PMOS in parallel)
*   conducts when en = 1 (enb = 0)
* =====================================================================
.subckt tg in out en enb vdd gnd
Mn out en  in gnd CMOSN W={4*LAMBDA} L={2*LAMBDA}
Mp out enb in vdd CMOSP W={8*LAMBDA} L={2*LAMBDA}
.ends tg

* =====================================================================
* DFF_TG : positive-edge-triggered static master-slave flip-flop
*          (previous design, kept for comparison; not used by default)
*       (transmission-gate type, Weste & Harris Fig. 10.19 style)
*
*  clk = 0 : master transparent (TG1 on), slave holds  (TG4 on)
*  clk = 1 : master holds       (TG2 on), slave passes (TG3 on)
*  -> Q takes the value of D present just before clk rises.
*
*  d -> INV -> TG1 -> x -> INV -> y -> TG3 -> u -> INV -> v -> INV -> q
*                     ^             |          ^            |
*                     +-TG2-INV(w)--+          +--TG4-INV(w)+
* Feedback (keeper) inverters are weak: 4L wide (smallest that fits a
* diffusion contact), 2x long.
* =====================================================================
.subckt dff_tg d clk q vdd gnd
* local clock complement
Xck  clk clkb vdd gnd inv
* input buffer (isolates D source, gives D')
Xin  d   db  vdd gnd inv
* ---- master latch
Xtg1 db  x   clkb clk vdd gnd tg
Xm1  x   y   vdd gnd inv
Xm2  y   fm  vdd gnd inv wn=4 wp=4 l=4
Xtg2 fm  x   clk clkb vdd gnd tg
* ---- slave latch
Xtg3 y   u   clk clkb vdd gnd tg
Xs1  u   v   vdd gnd inv
Xs2  v   fs  vdd gnd inv wn=4 wp=4 l=4
Xtg4 fs  u   clkb clk vdd gnd tg
* ---- output buffer (2x) so Q's load does not disturb the latch
Xout v   q   vdd gnd inv wn=8 wp=16
.ends dff_tg

* =====================================================================
* DFF : TSPC (True Single-Phase Clock) positive-edge D flip-flop
*       Yuan-Svensson type, 9 transistors + output inverter = 11
*       *** this is the flip-flop used everywhere (subckt name "dff") ***
*
*  Only ONE clock wire, no inverted clock needed.
*  stage 1 (p-latch):  clk = 0 -> X = NOT D   (transparent)
*                      clk = 1 -> X can only be pulled LOW (holds)
*  stage 2 (precharge):clk = 0 -> Y precharged to 1
*                      clk = 1 -> Y = NOT X   (evaluates)
*  stage 3 (n-latch):  clk = 1 -> QB = NOT Y  (= NOT D)
*                      clk = 0 -> QB holds (stored as charge = DYNAMIC)
*  output inverter:    Q = NOT QB = D sampled at the rising clock edge
*
*  Dynamic storage: the value lasts as long as the clock keeps running
*  (fine at MHz-GHz; not for a stopped clock).
*  Sizing: stage 1 as the first version (PMOS stack 16L, NMOS 4L);
*  stage 2 NMOS stack K2 x 8L, stage 3 K3 x 8L, output inverter KQ x
*  (4L/8L). These were raised from 1/1/2 because Q drives the large
*  P/G-cell and carry-in loads of the adder (tcq with the real load:
*  181/224 ps -> 123/176 ps for the c0 flip-flop).
* =====================================================================
.subckt dff d clk q vdd gnd
* ---- stage 1 : two PMOS in series (D, clk) + one NMOS (D)
M1 n1 d   vdd vdd CMOSP W={16*LAMBDA} L={2*LAMBDA}
M2 x  clk n1  vdd CMOSP W={16*LAMBDA} L={2*LAMBDA}
M3 x  d   gnd gnd CMOSN W={4*LAMBDA}  L={2*LAMBDA}
* ---- stage 2 : precharge PMOS (clk) + two NMOS in series (X, clk)
M4 y  clk vdd vdd CMOSP W={8*LAMBDA}  L={2*LAMBDA}
M5 y  x   n2  gnd CMOSN W={8*K2*LAMBDA}  L={2*LAMBDA}
M6 n2 clk gnd gnd CMOSN W={8*K2*LAMBDA}  L={2*LAMBDA}
* ---- stage 3 : PMOS (Y) + two NMOS in series (clk, Y)
M7 qb y   vdd vdd CMOSP W={8*K3*LAMBDA}  L={2*LAMBDA}
M8 qb clk n3  gnd CMOSN W={8*K3*LAMBDA}  L={2*LAMBDA}
M9 n3 y   gnd gnd CMOSN W={8*K3*LAMBDA}  L={2*LAMBDA}
* ---- output inverter (KQ = 4x) restores Q and isolates the stored node
Xout qb q vdd gnd inv wn={4*KQ} wp={8*KQ}
.ends dff

* =====================================================================
* LOADINV : the specified output load, Wp/Wn = 20L/10L, L = 2L
* =====================================================================
.subckt loadinv in out vdd gnd
Mp out in vdd vdd CMOSP W={20*LAMBDA} L={2*LAMBDA}
Mn out in gnd gnd CMOSN W={10*LAMBDA} L={2*LAMBDA}
.ends loadinv


