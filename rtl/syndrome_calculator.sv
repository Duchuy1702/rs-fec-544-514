module syndrome_calculator
  import rs_pkg::*;
(
  input  logic                        clk,
  input  logic                        rst_n,

  input  logic                        in_valid,
  input  logic                        in_sop,
  input  logic                        in_eop,
  input  logic [SPC-1:0][SYM_W-1:0]   in_data,

  output logic                        syn_valid,
  output logic                        syn_zero,
  output logic [NPAR-1:0][SYM_W-1:0]  syndrome
);

  function automatic sym_t alpha_pow(input int n);
    sym_t v;
    v = 10'd1;
    for (int i = 0; i < n; i++)
      v = v[SYM_W-1] ? ((v << 1) ^ 10'h009) : (v << 1);
    return v;
  endfunction

  logic [NPAR-1:0][SYM_W-1:0] s_q;
  logic [NPAR-1:0][SYM_W-1:0] s_prev;
  logic [NPAR-1:0][SYM_W-1:0] s_next;

  assign s_prev = in_sop ? {(NPAR*SYM_W){1'b0}} : s_q;

  for (genvar j = 0; j < NPAR; j++) begin : g_syn
    localparam sym_t A_FB = alpha_pow(16*j);
    sym_t term [0:SPC];
    sym_t acc;

    assign term[0] = gf_mul(s_prev[j], A_FB);

    for (genvar k = 0; k < SPC; k++) begin : g_k
      localparam sym_t A_K = alpha_pow(j*(SPC-1-k));
      assign term[k+1] = gf_mul(in_data[k], A_K);
    end

    always_comb begin
      acc = {SYM_W{1'b0}};
      for (int t = 0; t <= SPC; t++) acc = acc ^ term[t];
    end

    assign s_next[j] = acc;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      s_q       <= {(NPAR*SYM_W){1'b0}};
      syn_valid <= 1'b0;
    end else begin
      syn_valid <= 1'b0;
      if (in_valid) begin
        s_q       <= s_next;
        syn_valid <= in_eop;
      end
    end
  end

  assign syndrome = s_q;
  assign syn_zero = (s_q == {(NPAR*SYM_W){1'b0}});

endmodule
