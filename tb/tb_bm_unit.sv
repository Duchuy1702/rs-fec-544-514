`timescale 1ns/1ps
module tb_bm_unit;
  import rs_pkg::*;

  localparam int NUM_TRIALS = 400;

  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  logic                        syn_valid = 1'b0, syn_zero = 1'b0;
  logic [NPAR-1:0][SYM_W-1:0]  syndrome  = {(NPAR*SYM_W){1'b0}};
  logic                        busy, overrun, bm_valid, bm_fail;
  logic [15:0][SYM_W-1:0]      lambda;
  logic [4:0]                  bm_L;

  bm_solver dut (.*);

  sym_t alpha_tab [0:1022];
  int   errors = 0, got_valid = 0;

  int   exp_n;
  int   exp_pos [0:15];
  logic check_en;

  always @(posedge clk) begin
    if (rst_n && overrun) begin $display("[ERR] BM overrun"); errors++; end
    if (rst_n && bm_valid) begin
      got_valid++;
      if (check_en) begin
        if (bm_L !== exp_n || bm_fail) begin
          $display("[ERR] trial %0d: L=%0d fail=%b, so loi that = %0d", got_valid-1, bm_L, bm_fail, exp_n);
          errors++;
        end
        if (lambda[0] == 0) begin $display("[ERR] trial %0d: Lambda0 = 0", got_valid-1); errors++; end
        for (int j = 0; j < 16; j++)
          if (j > bm_L && lambda[j] != 0) begin
            $display("[ERR] trial %0d: Lambda%0d != 0 voi j > L", got_valid-1, j); errors++;
          end
        for (int i = 0; i < exp_n; i++) begin
          sym_t y, acc;
          y   = alpha_tab[(1023 - ((N_SYM-1-exp_pos[i]) % 1023)) % 1023];
          acc = {SYM_W{1'b0}};
          for (int j = 15; j >= 0; j--) acc = gf_mul(acc, y) ^ lambda[j];
          if (acc != 0) begin
            $display("[ERR] trial %0d: Lambda(X^-1) != 0 tai vi tri %0d", got_valid-1, exp_pos[i]); errors++;
          end
        end
      end
    end
  end

  initial begin
    alpha_tab[0] = 10'd1;
    for (int e = 1; e < 1023; e++) alpha_tab[e] = gf_mul(alpha_tab[e-1], 10'd2);
    check_en = 1'b0;
    repeat (5) @(posedge clk); rst_n = 1'b1; repeat (3) @(posedge clk);

    for (int t = 0; t < NUM_TRIALS; t++) begin
      int n, p, used;
      sym_t e_val, s [0:NPAR-1];
      bit dup;

      if      (t == 0) n = 0;
      else if (t == 1) n = 1;
      else if (t == 2) n = 15;
      else if ($urandom % 20 == 0) n = $urandom_range(16, 30);
      else n = $urandom_range(0, 15);

      for (int j = 0; j < NPAR; j++) s[j] = {SYM_W{1'b0}};
      used = 0;
      while (used < n) begin
        p = $urandom_range(0, N_SYM-1);
        dup = 0;
        for (int i = 0; i < used && i < 16; i++) if (exp_pos[i] == p) dup = 1;
        if (n > 16 && used >= 16) dup = 0;
        if (!dup) begin
          e_val = $urandom_range(1, 1023);
          if (used < 16) exp_pos[used] = p;
          for (int j = 0; j < NPAR; j++)
            s[j] = s[j] ^ gf_mul(e_val, alpha_tab[(j * (N_SYM-1-p)) % 1023]);
          used++;
        end
      end
      exp_n    = n;
      check_en = (n <= 15);

      @(posedge clk);
      for (int j = 0; j < NPAR; j++) syndrome[j] <= s[j];
      syn_zero  <= (n == 0);
      syn_valid <= 1'b1;
      @(posedge clk);
      syn_valid <= 1'b0;

      repeat (34 + $urandom_range(0, 6)) @(posedge clk);
    end

    repeat (50) @(posedge clk);
    if (errors == 0 && got_valid == NUM_TRIALS)
      $display("PASS: %0d lan thu (0..15 loi kiem tra day du), 0 loi.", got_valid);
    else
      $display("FAIL: nhan %0d/%0d ket qua, %0d loi.", got_valid, NUM_TRIALS, errors);
    $finish;
  end
endmodule
