package rs_pkg;

  localparam int SYM_W      = 10;
  localparam int N_SYM      = 544;
  localparam int K_SYM      = 514;
  localparam int NPAR       = 30;
  localparam int SPC        = 16;
  localparam int DATA_BEATS = 33;
  localparam int LAST_VLD   = 2;

  typedef logic [SYM_W-1:0] sym_t;

  function automatic sym_t g_coeff(input int i);
    case (i)
      0:  return 10'd523;  1:  return 10'd834;  2:  return 10'd128;  3:  return 10'd158;
      4:  return 10'd185;  5:  return 10'd127;  6:  return 10'd392;  7:  return 10'd193;
      8:  return 10'd610;  9:  return 10'd788;  10: return 10'd361;  11: return 10'd883;
      12: return 10'd503;  13: return 10'd942;  14: return 10'd385;  15: return 10'd495;
      16: return 10'd720;  17: return 10'd94;   18: return 10'd132;  19: return 10'd593;
      20: return 10'd249;  21: return 10'd282;  22: return 10'd565;  23: return 10'd108;
      24: return 10'd1;    25: return 10'd552;  26: return 10'd230;  27: return 10'd187;
      28: return 10'd552;  29: return 10'd575;
      default: return 10'd0;
    endcase
  endfunction

  function automatic sym_t gf_mul(input sym_t a, input sym_t b);
    sym_t aa, res;
    aa  = a;
    res = {SYM_W{1'b0}};
    for (int j = 0; j < SYM_W; j++) begin
      if (b[j]) res = res ^ aa;
      aa = aa[SYM_W-1] ? ((aa << 1) ^ 10'h009)
                       :  (aa << 1);
    end
    return res;
  endfunction

endpackage
