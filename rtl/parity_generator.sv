module parity_generator
  import rs_pkg::*;
(
  input  logic                       clk,
  input  logic                       rst_n,
  input  logic                       clr,
  input  logic                       en,
  input  logic [SPC-1:0]             sym_vld,
  input  logic [SPC-1:0][SYM_W-1:0]  d_in,
  output logic [NPAR-1:0][SYM_W-1:0] parity_next,
  output logic [NPAR-1:0][SYM_W-1:0] parity_q
);

  sym_t stage [0:SPC][0:NPAR-1];
  sym_t fb    [0:SPC-1];

  always_comb begin

    for (int i = 0; i < NPAR; i++)
      stage[0][i] = parity_q[i];

    for (int k = 0; k < SPC; k++) begin

      fb[k] = stage[k][NPAR-1] ^ d_in[k];

      for (int i = 0; i < NPAR; i++) begin
        if (sym_vld[k]) begin
          if (i == 0)
            stage[k+1][0] = gf_mul(fb[k], g_coeff(0));
          else
            stage[k+1][i] = stage[k][i-1] ^ gf_mul(fb[k], g_coeff(i));
        end else begin
          stage[k+1][i] = stage[k][i];
        end
      end
    end

    for (int i = 0; i < NPAR; i++)
      parity_next[i] = stage[SPC][i];
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n)
      parity_q <= {(NPAR*SYM_W){1'b0}};
    else if (clr)
      parity_q <= {(NPAR*SYM_W){1'b0}};
    else if (en)
      parity_q <= parity_next;
  end

endmodule
