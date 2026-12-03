`timescale 1ns/1ps
module tb_chien_forney;
  import rs_pkg::*;

  localparam int NUM_TRIALS = 80;

  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  logic                        syn_valid = 1'b0, syn_zero = 1'b0;
  logic [NPAR-1:0][SYM_W-1:0]  syndrome  = {(NPAR*SYM_W){1'b0}};
  logic                        bm_busy, bm_overrun, bm_valid, bm_fail;
  logic [15:0][SYM_W-1:0]      lambda;
  logic [4:0]                  bm_L;

  bm_solver u_bm (.clk, .rst_n, .syn_valid, .syn_zero, .syndrome,
                  .busy(bm_busy), .overrun(bm_overrun), .bm_valid, .lambda, .bm_L, .bm_fail);

  logic                        cf_overrun, err_valid, uncorrectable;
  logic [3:0]                  n_err;
  logic [14:0][SYM_W-1:0]      err_pos, err_val;

  chien_forney dut (.clk, .rst_n, .start(bm_valid), .lambda, .bm_L, .bm_fail, .syndrome,
                    .overrun(cf_overrun), .err_valid, .uncorrectable, .n_err, .err_pos, .err_val);

  sym_t alpha_tab [0:1022];

  int   exp_n   [0:NUM_TRIALS-1];
  int   exp_pos [0:NUM_TRIALS-1][0:14];
  sym_t exp_val [0:NUM_TRIALS-1][0:14];

  int errors = 0, got = 0, ok_corr = 0, ok_unc = 0;

  always @(posedge clk) begin
    if (rst_n && (bm_overrun || cf_overrun)) begin
      $display("[ERR] overrun (bm=%b chien_forney=%b)", bm_overrun, cf_overrun); errors++;
    end
    if (rst_n && err_valid) begin
      int k;
      k = got;
      if (exp_n[k] > 15) begin
        if (!uncorrectable) begin $display("[ERR] trial %0d: %0d loi nhung uncorrectable=1'b0", k, exp_n[k]); errors++; end
        else ok_unc++;
      end else begin
        if (uncorrectable) begin $display("[ERR] trial %0d: sua duoc (%0d loi) nhung uncorrectable=1'b1", k, exp_n[k]); errors++; end
        else if (n_err !== exp_n[k]) begin $display("[ERR] trial %0d: n_err=%0d, mong doi %0d", k, n_err, exp_n[k]); errors++; end
        else begin
          for (int j = 0; j < exp_n[k]; j++) begin
            if (err_pos[j] !== exp_pos[k][j]) begin
              $display("[ERR] trial %0d: pos[%0d]=%0d, mong doi %0d", k, j, err_pos[j], exp_pos[k][j]); errors++;
            end
            if (err_val[j] !== exp_val[k][j]) begin
              $display("[ERR] trial %0d: val[%0d]=%0d, mong doi %0d", k, j, err_val[j], exp_val[k][j]); errors++;
            end
          end
          ok_corr++;
        end
      end
      got++;
    end
  end

  initial begin
    alpha_tab[0] = 10'd1;
    for (int e = 1; e < 1023; e++) alpha_tab[e] = gf_mul(alpha_tab[e-1], 10'd2);
    repeat (5) @(posedge clk); rst_n = 1'b1; repeat (3) @(posedge clk);

    for (int t = 0; t < NUM_TRIALS; t++) begin
      int n, p, used, tp;
      sym_t e_val, tv, s [0:NPAR-1];
      int pl [0:30];
      sym_t vl [0:30];
      bit dup;

      if      (t == 0) n = 0;
      else if (t == 1) n = 1;
      else if (t == 2) n = 15;
      else if (t == 3) n = 16;
      else if (t == 4) n = 2;
      else if ($urandom % 7 == 0) n = $urandom_range(16, 30);
      else n = $urandom_range(0, 15);

      for (int j = 0; j < NPAR; j++) s[j] = {SYM_W{1'b0}};
      used = 0;
      while (used < n) begin

        if      (t == 4 && used == 0) p = 0;
        else if (t == 4 && used == 1) p = N_SYM-1;
        else if (t == 2 && used < 15) p = (used < 8) ? 16*used + 5 : 543 - (used-8);
        else p = $urandom_range(0, N_SYM-1);
        dup = 0;
        for (int i = 0; i < used; i++) if (pl[i] == p) dup = 1;
        if (!dup) begin
          e_val = $urandom_range(1, 1023);
          pl[used] = p; vl[used] = e_val;
          for (int j = 0; j < NPAR; j++)
            s[j] = s[j] ^ gf_mul(e_val, alpha_tab[(j * (N_SYM-1-p)) % 1023]);
          used++;
        end
      end

      for (int i = 0; i < n; i++)
        for (int j = i+1; j < n; j++)
          if (pl[j] < pl[i]) begin
            tp = pl[i]; pl[i] = pl[j]; pl[j] = tp;
            tv = vl[i]; vl[i] = vl[j]; vl[j] = tv;
          end
      exp_n[t] = n;
      for (int i = 0; i < n && i < 15; i++) begin exp_pos[t][i] = pl[i]; exp_val[t][i] = vl[i]; end

      @(posedge clk);
      for (int j = 0; j < NPAR; j++) syndrome[j] <= s[j];
      syn_zero  <= (n == 0);
      syn_valid <= 1'b1;
      @(posedge clk);
      syn_valid <= 1'b0;
      repeat (34 + $urandom_range(0, 3)) @(posedge clk);
    end

    repeat (150) @(posedge clk);
    if (errors == 0 && got == NUM_TRIALS)
      $display("PASS: %0d lan thu (%0d sua duoc khop vi tri+gia tri, %0d bao uncorrectable dung), 0 loi.", got, ok_corr, ok_unc);
    else
      $display("FAIL: nhan %0d/%0d ket qua, %0d loi.", got, NUM_TRIALS, errors);
    $finish;
  end
endmodule
