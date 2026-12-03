`timescale 1ns/1ps

primitive udp_dff_rn (Q, D, CK, RN);
  output Q; reg Q;
  input  D, CK, RN;
  table

      ?   ?    0   : ? : 0 ;
      0   r    1   : ? : 0 ;
      1   r    1   : ? : 1 ;
      ?   n    1   : ? : - ;
      *   ?    1   : ? : - ;
      ?   ?    r   : ? : - ;
  endtable
endprimitive

`celldefine

module INV_X1  (A, ZN); input A; output ZN; not g (ZN, A); endmodule
module INV_X2  (A, ZN); input A; output ZN; not g (ZN, A); endmodule
module BUF_X1  (A, Z);  input A; output Z;  buf g (Z, A);  endmodule
module BUF_X2  (A, Z);  input A; output Z;  buf g (Z, A);  endmodule
module BUF_X4  (A, Z);  input A; output Z;  buf g (Z, A);  endmodule
module BUF_X32 (A, Z);  input A; output Z;  buf g (Z, A);  endmodule
module CLKBUF_X1 (A, Z); input A; output Z; buf g (Z, A); endmodule
module CLKBUF_X2 (A, Z); input A; output Z; buf g (Z, A); endmodule
module CLKBUF_X3 (A, Z); input A; output Z; buf g (Z, A); endmodule

module AND2_X1 (A1, A2, ZN); input A1, A2; output ZN; and g (ZN, A1, A2); endmodule
module AND2_X2 (A1, A2, ZN); input A1, A2; output ZN; and g (ZN, A1, A2); endmodule
module AND4_X1 (A1, A2, A3, A4, ZN); input A1, A2, A3, A4; output ZN; and g (ZN, A1, A2, A3, A4); endmodule
module NAND2_X1 (A1, A2, ZN); input A1, A2; output ZN; nand g (ZN, A1, A2); endmodule
module OR2_X1  (A1, A2, ZN); input A1, A2; output ZN; or g (ZN, A1, A2); endmodule
module OR3_X1  (A1, A2, A3, ZN); input A1, A2, A3; output ZN; or g (ZN, A1, A2, A3); endmodule
module NOR2_X1 (A1, A2, ZN); input A1, A2; output ZN; nor g (ZN, A1, A2); endmodule
module NOR2_X2 (A1, A2, ZN); input A1, A2; output ZN; nor g (ZN, A1, A2); endmodule
module NOR3_X1 (A1, A2, A3, ZN); input A1, A2, A3; output ZN; nor g (ZN, A1, A2, A3); endmodule
module NOR4_X1 (A1, A2, A3, A4, ZN); input A1, A2, A3, A4; output ZN; nor g (ZN, A1, A2, A3, A4); endmodule

module XOR2_X1  (A, B, Z);  input A, B; output Z;  xor  g (Z, A, B);  endmodule
module XOR2_X2  (A, B, Z);  input A, B; output Z;  xor  g (Z, A, B);  endmodule
module XNOR2_X1 (A, B, ZN); input A, B; output ZN; xnor g (ZN, A, B); endmodule
module XNOR2_X2 (A, B, ZN); input A, B; output ZN; xnor g (ZN, A, B); endmodule

module AOI22_X1 (A1, A2, B1, B2, ZN);
  input A1, A2, B1, B2; output ZN; wire a, b;
  and g1 (a, A1, A2); and g2 (b, B1, B2); nor g3 (ZN, a, b);
endmodule
module AOI22_X2 (A1, A2, B1, B2, ZN);
  input A1, A2, B1, B2; output ZN; wire a, b;
  and g1 (a, A1, A2); and g2 (b, B1, B2); nor g3 (ZN, a, b);
endmodule

module AOI222_X1 (A1, A2, B1, B2, C1, C2, ZN);
  input A1, A2, B1, B2, C1, C2; output ZN; wire a, b, c;
  and g1 (a, A1, A2); and g2 (b, B1, B2); and g3 (c, C1, C2); nor g4 (ZN, a, b, c);
endmodule

module OAI22_X1 (A1, A2, B1, B2, ZN);
  input A1, A2, B1, B2; output ZN; wire a, b;
  or g1 (a, A1, A2); or g2 (b, B1, B2); nand g3 (ZN, a, b);
endmodule
module OAI22_X2 (A1, A2, B1, B2, ZN);
  input A1, A2, B1, B2; output ZN; wire a, b;
  or g1 (a, A1, A2); or g2 (b, B1, B2); nand g3 (ZN, a, b);
endmodule

module HA_X1 (A, B, CO, S);
  input A, B; output CO, S;
  and g1 (CO, A, B); xor g2 (S, A, B);
endmodule

module SDFFR_X1 (D, RN, SE, SI, CK, Q, QN);
  input D, RN, SE, SI, CK; output Q, QN;
  wire se_n, d0, d1, dm;
  not g1 (se_n, SE);
  and g2 (d0, D, se_n);
  and g3 (d1, SI, SE);
  or  g4 (dm, d0, d1);
  udp_dff_rn ff (Q, dm, CK, RN);
  not g5 (QN, Q);
endmodule
`endcelldefine
