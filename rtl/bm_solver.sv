module bm_solver
  import rs_pkg::*;
(
  input  logic                        clk,
  input  logic                        rst_n,

  input  logic                        syn_valid,
  input  logic                        syn_zero,
  input  logic [NPAR-1:0][SYM_W-1:0]  syndrome,

  output logic                        busy,
  output logic                        overrun,

  output logic                        bm_valid,
  output logic [15:0][SYM_W-1:0]      lambda,
  output logic [4:0]                  bm_L,
  output logic                        bm_fail
);

  localparam int T = NPAR/2;

  typedef enum logic {S_IDLE, S_RUN} state_t;
  state_t state_q;

  logic [T:0][SYM_W-1:0]      lam_q;
  logic [T:0][SYM_W-1:0]      b_q;
  sym_t                       gamma_q;
  logic [4:0]                 L_q;
  logic [4:0]                 n_q;
  logic [NPAR-1:0][SYM_W-1:0] s_src;
  logic [T-1:0][SYM_W-1:0]    h_q;

  sym_t                       delta;
  logic                       upd;
  logic [T:0][SYM_W-1:0]      lam_n, b_n;
  logic [NPAR-1:0][SYM_W-1:0] s_n;
  logic [T-1:0][SYM_W-1:0]    h_n;
  logic [T:0][SYM_W-1:0]      win;

  always_comb begin

    win[0] = s_src[0];
    for (int i = 1; i <= T; i++) win[i] = h_q[i-1];

    delta = {SYM_W{1'b0}};
    for (int i = 0; i <= T; i++)
      delta = delta ^ gf_mul(lam_q[i], win[i]);

    lam_n[0] = gf_mul(gamma_q, lam_q[0]);
    for (int i = 1; i <= T; i++)
      lam_n[i] = gf_mul(gamma_q, lam_q[i]) ^ gf_mul(delta, b_q[i-1]);

    upd = (delta != {SYM_W{1'b0}}) && ({1'b0, L_q, 1'b0} <= {2'b0, n_q});

    if (upd) b_n = lam_q;
    else     b_n = {b_q[T-1:0], 10'd0};

    h_n = {h_q[T-2:0], s_src[0]};
    s_n = {10'd0, s_src[NPAR-1:1]};
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      state_q  <= S_IDLE;
      bm_valid <= 1'b0;
      overrun  <= 1'b0;
      gamma_q  <= 10'd1;
      L_q      <= 5'd0;
      n_q      <= 5'd0;
      lam_q    <= {((T+1)*SYM_W){1'b0}};
      b_q      <= {((T+1)*SYM_W){1'b0}};
      h_q      <= {(T*SYM_W){1'b0}};
      s_src    <= {(NPAR*SYM_W){1'b0}};
    end else begin
      bm_valid <= 1'b0;
      overrun  <= 1'b0;

      case (state_q)

        S_IDLE: if (syn_valid) begin

          lam_q   <= {{T{10'd0}}, 10'd1};
          b_q     <= {{T{10'd0}}, 10'd1};
          gamma_q <= 10'd1;
          L_q     <= 5'd0;
          n_q     <= 5'd0;
          h_q     <= {(T*SYM_W){1'b0}};
          s_src   <= syndrome;

          state_q <= S_RUN;
        end

        S_RUN: begin
          if (syn_valid) overrun <= 1'b1;

          lam_q <= lam_n;
          b_q   <= b_n;
          h_q   <= h_n;
          s_src <= s_n;
          if (upd) begin
            L_q     <= n_q + 5'd1 - L_q;
            gamma_q <= delta;
          end

          n_q <= n_q + 5'd1;
          if (n_q == NPAR-1) begin
            state_q  <= S_IDLE;
            bm_valid <= 1'b1;
          end
        end
      endcase
    end
  end

  assign busy    = (state_q == S_RUN);
  assign lambda  = lam_q;
  assign bm_L    = L_q;
  assign bm_fail = (L_q > T);

endmodule
