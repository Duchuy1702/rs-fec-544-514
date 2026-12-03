module chien_forney
  import rs_pkg::*;
  import gf_inv_pkg::*;
(
  input  logic                        clk,
  input  logic                        rst_n,

  input  logic                        start,
  input  logic [15:0][SYM_W-1:0]      lambda,
  input  logic [4:0]                  bm_L,
  input  logic                        bm_fail,
  input  logic [NPAR-1:0][SYM_W-1:0]  syndrome,

  output logic                        overrun,

  output logic                        err_valid,
  output logic                        uncorrectable,
  output logic [3:0]                  n_err,
  output logic [14:0][SYM_W-1:0]      err_pos,
  output logic [14:0][SYM_W-1:0]      err_val
);

  localparam int T = NPAR/2;

  function automatic sym_t alpha_pow(input int n);
    sym_t v;
    v = 10'd1;
    for (int i = 0; i < n; i++)
      v = v[SYM_W-1] ? ((v << 1) ^ 10'h009) : (v << 1);
    return v;
  endfunction

  logic                       a_busy, b_start;
  logic [3:0]                 a_k;
  logic [15:0][SYM_W-1:0]     lam_a;
  logic [4:0]                 L_a;
  logic                       fail_a;
  logic [NPAR-1:0][SYM_W-1:0] a_src;
  logic [T-1:0][SYM_W-1:0]    a_h;
  logic [T-1:0][SYM_W-1:0]    om_a;

  logic [15:0][SYM_W-1:0]     a_win;
  sym_t                       om_k;
  logic [T-1:0][SYM_W-1:0]    om_n;

  always_comb begin
    a_win[0] = a_src[0];
    for (int i = 1; i <= 15; i++) a_win[i] = a_h[i-1];
    om_k = {SYM_W{1'b0}};
    for (int i = 0; i <= 15; i++) om_k = om_k ^ gf_mul(lam_a[i], a_win[i]);
    for (int j = 0; j < T; j++)
      om_n[j] = (j == a_k) ? om_k : om_a[j];
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      a_busy <= 1'b0; b_start <= 1'b0; a_k <= 4'd0;
      lam_a <= {(16*SYM_W){1'b0}}; L_a <= 5'd0; fail_a <= 1'b0; a_src <= {(NPAR*SYM_W){1'b0}}; a_h <= {(T*SYM_W){1'b0}}; om_a <= {(T*SYM_W){1'b0}};
    end else begin
      b_start <= 1'b0;
      if (start && !a_busy) begin
        a_busy <= 1'b1; a_k <= 4'd0;
        lam_a  <= lambda; L_a <= bm_L; fail_a <= bm_fail;
        a_src  <= syndrome; a_h <= {(T*SYM_W){1'b0}}; om_a <= {(T*SYM_W){1'b0}};
      end else if (a_busy) begin
        om_a  <= om_n;
        a_h   <= {a_h[T-2:0], a_src[0]};
        a_src <= {10'd0, a_src[NPAR-1:1]};
        a_k   <= a_k + 4'd1;
        if (a_k == T-1) begin a_busy <= 1'b0; b_start <= 1'b1; end
      end
    end
  end

  logic                       b_busy, c_start;
  logic [5:0]                 b_k;
  logic [15:0][SYM_W-1:0]     R_q;
  logic [T-1:0][SYM_W-1:0]    Q_q;
  logic [4:0]                 L_b;
  logic                       fail_b;
  logic [4:0]                 cnt_q;
  logic                       b_last;
  assign b_last = b_busy && (b_k == 6'd33);
  logic [T-1:0][SYM_W-1:0]    rp_q, rn_q, rd_q;

  logic [15:0][SYM_W-1:0]     r_init, r_step;
  logic [T-1:0][SYM_W-1:0]    q_init, q_step;
  for (genvar i = 0; i < 16; i++) begin : g_rc
    localparam sym_t A_INIT = alpha_pow((480*i) % 1023);
    localparam sym_t A_STEP = alpha_pow((16*i)  % 1023);
    assign r_init[i] = gf_mul(lam_a[i], A_INIT);
    assign r_step[i] = gf_mul(R_q[i],   A_STEP);
    if (i < T) begin : g_q
      assign q_init[i] = gf_mul(om_a[i], A_INIT);
      assign q_step[i] = gf_mul(Q_q[i],  A_STEP);
    end
  end

  logic [15:0]                root;
  logic [15:0][SYM_W-1:0]     pos_om, pos_od;
  for (genvar k = 0; k < 16; k++) begin : g_pos
    sym_t lt [0:15];
    sym_t qt [0:T-1];
    for (genvar i = 0; i < 16; i++) begin : g_i
      localparam sym_t A_IK = alpha_pow((i*k) % 1023);
      assign lt[i] = gf_mul(R_q[i], A_IK);
      if (i < T) begin : g_q
        assign qt[i] = gf_mul(Q_q[i], A_IK);
      end
    end
    sym_t ev, od, om;
    always_comb begin
      ev = {SYM_W{1'b0}}; od = {SYM_W{1'b0}}; om = {SYM_W{1'b0}};
      for (int i = 0; i < 16; i++) begin
        if (i % 2 == 0) ev = ev ^ lt[i]; else od = od ^ lt[i];
      end
      for (int i = 0; i < T; i++) om = om ^ qt[i];
    end
    assign root[k]   = (ev == od);
    assign pos_om[k] = om;
    assign pos_od[k] = od;
  end

  logic [T-1:0][SYM_W-1:0]    rp_n, rn_n, rd_n;
  logic [5:0]                 cnt_n;
  logic [15:0][5:0]           slot;
  always_comb begin
    logic [5:0] run;
    run = {1'b0, cnt_q};
    for (int k = 0; k < 16; k++) begin
      slot[k] = run;
      if (root[k]) run = run + 6'd1;
    end
    cnt_n = (run > 6'd31) ? 6'd31 : run;
    for (int j = 0; j < T; j++) begin
      rp_n[j] = rp_q[j]; rn_n[j] = rn_q[j]; rd_n[j] = rd_q[j];
      for (int k = 0; k < 16; k++)
        if (root[k] && slot[k] == j) begin
          rp_n[j] = {b_k[5:0], 4'd0} + k;
          rn_n[j] = pos_om[k];
          rd_n[j] = pos_od[k];
        end
    end
  end

  logic                       c_busy;
  logic [3:0]                 c_i;
  logic [4:0]                 c_cnt;
  logic                       c_unc;
  logic                       c_den0;
  logic [T-1:0][SYM_W-1:0]    c_pos, c_num, c_den, c_val;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      b_busy <= 1'b0; c_start <= 1'b0; b_k <= 6'd0;
      R_q <= {(16*SYM_W){1'b0}}; Q_q <= {(T*SYM_W){1'b0}}; L_b <= 5'd0; fail_b <= 1'b0; cnt_q <= 5'd0;
      rp_q <= {(T*SYM_W){1'b0}}; rn_q <= {(T*SYM_W){1'b0}}; rd_q <= {(T*SYM_W){1'b0}};
      c_cnt <= 5'd0; c_unc <= 1'b0; c_pos <= {(T*SYM_W){1'b0}}; c_num <= {(T*SYM_W){1'b0}}; c_den <= {(T*SYM_W){1'b0}};
    end else begin
      c_start <= 1'b0;

      if (b_busy) begin
        R_q   <= r_step;
        Q_q   <= q_step;
        rp_q  <= rp_n; rn_q <= rn_n; rd_q <= rd_n;
        cnt_q <= cnt_n[4:0];
        b_k   <= b_k + 6'd1;
        if (b_last) begin
          b_busy  <= 1'b0;
          c_start <= 1'b1;
          c_cnt   <= cnt_n[4:0];
          c_unc   <= fail_b || (cnt_n[4:0] != L_b) || (cnt_n > T);
          c_pos   <= rp_n; c_num <= rn_n; c_den <= rd_n;
        end
      end

      if (b_start && (!b_busy || b_last)) begin
        b_busy <= 1'b1; b_k <= 6'd0;
        R_q <= r_init; Q_q <= q_init;
        L_b <= L_a; fail_b <= fail_a;
        cnt_q <= 5'd0; rp_q <= {(T*SYM_W){1'b0}}; rn_q <= {(T*SYM_W){1'b0}}; rd_q <= {(T*SYM_W){1'b0}};
      end
    end
  end

  logic [T-1:0][SYM_W-1:0]    val_n;
  logic                       den0_n;
  logic                       c_last, c_active, c_unc_f;
  sym_t                       cur_num, cur_den, cur_val;
  always_comb begin
    cur_num  = c_num[c_i];
    cur_den  = c_den[c_i];
    cur_val  = gf_mul(cur_num, gf_inv(cur_den));
    c_active = !c_cnt[4] && !c_unc && (c_i < c_cnt[3:0]);
    den0_n   = c_den0 || (c_active && cur_den == {SYM_W{1'b0}});
    for (int j = 0; j < T; j++)
      val_n[j] = (c_active && j == c_i && cur_den != {SYM_W{1'b0}}) ? cur_val : c_val[j];
    c_last   = (c_i == 4'd14);
    c_unc_f  = c_unc || den0_n;
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      c_busy <= 1'b0; c_i <= 4'd0; c_val <= {(T*SYM_W){1'b0}}; c_den0 <= 1'b0;
      err_valid <= 1'b0; uncorrectable <= 1'b0; n_err <= 4'd0; err_pos <= {(15*SYM_W){1'b0}}; err_val <= {(15*SYM_W){1'b0}};
    end else begin
      err_valid <= 1'b0;
      if (c_start && !c_busy) begin
        c_busy <= 1'b1; c_i <= 4'd0; c_val <= {(T*SYM_W){1'b0}}; c_den0 <= 1'b0;
      end else if (c_busy) begin
        c_val  <= val_n;
        c_den0 <= den0_n;
        c_i    <= c_i + 4'd1;
        if (c_last) begin
          c_busy        <= 1'b0;
          err_valid     <= 1'b1;
          uncorrectable <= c_unc_f;
          n_err         <= c_unc_f ? 4'd0 : c_cnt[3:0];
          err_pos       <= c_unc_f ? {(15*SYM_W){1'b0}} : c_pos;
          err_val       <= c_unc_f ? {(15*SYM_W){1'b0}} : val_n;
        end
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) overrun <= 1'b0;
    else        overrun <= (start && a_busy) || (b_start && b_busy && !b_last) || (c_start && c_busy);
  end

endmodule
