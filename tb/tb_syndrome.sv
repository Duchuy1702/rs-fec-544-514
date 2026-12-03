`timescale 1ns/1ps
module tb_syndrome;
  import rs_pkg::*;

  localparam int NUM_CW = 40;

  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  logic                      in_valid, in_ready;
  logic [SPC-1:0][SYM_W-1:0] in_data;
  logic                      e_valid, e_sop, e_eop;
  logic [SPC-1:0][SYM_W-1:0] e_data;

  rs_encoder u_enc (.clk, .rst_n, .in_valid, .in_ready, .in_data,
                    .out_valid(e_valid), .out_sop(e_sop), .out_eop(e_eop), .out_data(e_data));

  sym_t err_hist [0:NUM_CW-1][0:N_SYM-1];
  int   err_cnt  [0:NUM_CW-1];
  int   out_cw = 0, beat_idx = 0;

  logic [SPC-1:0][SYM_W-1:0] c_data;
  always_comb begin
    int bi;
    bi = e_sop ? 0 : beat_idx;
    for (int k = 0; k < SPC; k++)
      c_data[k] = e_data[k] ^ err_hist[out_cw][bi*SPC + k];
  end

  always @(posedge clk) if (rst_n && e_valid) begin
    if (e_eop) begin out_cw <= out_cw + 1; beat_idx <= 0; end
    else       beat_idx <= (e_sop ? 0 : beat_idx) + 1;
  end

  logic                        syn_valid, syn_zero;
  logic [NPAR-1:0][SYM_W-1:0]  syndrome;

  syndrome_calculator dut (.clk, .rst_n, .in_valid(e_valid), .in_sop(e_sop), .in_eop(e_eop),
                           .in_data(c_data), .syn_valid, .syn_zero, .syndrome);

  sym_t cw_buf [0:N_SYM-1];
  sym_t exp_syn [0:NUM_CW-1][0:NPAR-1];
  int   rx_cnt = 0, mon_cw = 0, chk_cw = 0, errors = 0;

  always @(posedge clk) if (rst_n && e_valid) begin
    if (e_sop) rx_cnt = 0;
    for (int k = 0; k < SPC; k++) cw_buf[rx_cnt + k] = c_data[k];
    rx_cnt += SPC;
    if (e_eop) begin
      sym_t a_i, acc;
      a_i = 10'd1;
      for (int j = 0; j < NPAR; j++) begin
        acc = {SYM_W{1'b0}};
        for (int i = 0; i < N_SYM; i++) acc = gf_mul(acc, a_i) ^ cw_buf[i];
        exp_syn[mon_cw][j] = acc;
        a_i = gf_mul(a_i, 10'd2);
      end
      mon_cw++;
    end
  end

  always @(posedge clk) if (rst_n && syn_valid) begin
    for (int j = 0; j < NPAR; j++)
      if (syndrome[j] !== exp_syn[chk_cw][j]) begin
        $display("[ERR] cw %0d: S%0d = %0d, mong doi %0d", chk_cw, j, syndrome[j], exp_syn[chk_cw][j]);
        errors++;
      end
    if (syn_zero !== (err_cnt[chk_cw] == 0)) begin
      $display("[ERR] cw %0d: syn_zero=%b nhung so loi=%0d", chk_cw, syn_zero, err_cnt[chk_cw]);
      errors++;
    end
    chk_cw++;
  end

  sym_t tx [0:K_SYM-1];
  initial begin
    for (int c = 0; c < NUM_CW; c++) begin
      err_cnt[c] = 0;
      for (int i = 0; i < N_SYM; i++) err_hist[c][i] = {SYM_W{1'b0}};
    end
    in_valid = 1'b0; in_data = {(SPC*SYM_W){1'b0}};
    repeat (5) @(posedge clk); rst_n = 1'b1; repeat (2) @(posedge clk);

    for (int c = 0; c < NUM_CW; c++) begin

      if ($urandom % 3 != 0) begin
        int n, p;
        n = $urandom_range(1, 20);
        while (err_cnt[c] < n) begin
          p = $urandom_range(0, N_SYM-1);
          if (err_hist[c][p] == 0) begin
            err_hist[c][p] = $urandom_range(1, 1023);
            err_cnt[c]++;
          end
        end
      end
      for (int i = 0; i < K_SYM; i++) tx[i] = $urandom_range(0, 1023);
      for (int b = 0; b < DATA_BEATS; b++) begin
        if ($urandom % 4 == 0) begin in_valid <= 1'b0; repeat ($urandom_range(1,2)) @(posedge clk); end
        in_valid <= 1'b1;
        for (int s = 0; s < SPC; s++)
          in_data[s] <= (b*SPC+s < K_SYM) ? tx[b*SPC+s] : $urandom_range(0,1023);
        @(posedge clk);
        while (!in_ready) @(posedge clk);
      end
      in_valid <= 1'b0;
    end
    repeat (100) @(posedge clk);
    if (errors == 0 && chk_cw == NUM_CW) $display("PASS: %0d codeword, 0 loi.", chk_cw);
    else $display("FAIL: da kiem tra %0d/%0d codeword, %0d loi.", chk_cw, NUM_CW, errors);
    $finish;
  end
endmodule
