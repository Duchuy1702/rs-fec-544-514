`timescale 1ns/1ps
module tb_rs_system;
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
    for (int k = 0; k < SPC; k++) c_data[k] = e_data[k] ^ err_hist[out_cw][bi*SPC + k];
  end
  always @(posedge clk) if (rst_n && e_valid) begin
    if (e_eop) begin out_cw <= out_cw + 1; beat_idx <= 0; end
    else       beat_idx <= (e_sop ? 0 : beat_idx) + 1;
  end

  logic                      d_valid, d_sop, d_eop, d_unc, st_overrun, st_overflow;
  logic [SPC-1:0]            d_keep;
  logic [SPC-1:0][SYM_W-1:0] d_data;
  logic [3:0]                d_nerr;

  rs_decoder dut (.clk, .rst_n,
                  .in_valid(e_valid), .in_sop(e_sop), .in_eop(e_eop), .in_data(c_data),
                  .out_valid(d_valid), .out_sop(d_sop), .out_eop(d_eop), .out_keep(d_keep),
                  .out_data(d_data), .out_uncorrectable(d_unc), .out_n_err(d_nerr),
                  .status_overrun(st_overrun), .status_overflow(st_overflow));

  sym_t tx_hist [0:NUM_CW-1][0:K_SYM-1];

  sym_t rx [0:K_SYM+13];
  int   rx_n = 0, got = 0, errors = 0, ok_corr = 0, ok_unc = 0, nbeats = 0;
  always @(posedge clk) if (rst_n && d_valid) begin
    if (d_sop) begin rx_n = 0; nbeats = 0; end
    nbeats++;
    for (int k = 0; k < SPC; k++) if (d_keep[k]) begin rx[rx_n] = d_data[k]; rx_n++; end
    if (d_eop) begin
      int k, in_cw_errs;
      k = got;
      if (rx_n != K_SYM || nbeats != DATA_BEATS) begin
        $display("[ERR] cw %0d: nhan %0d symbol / %0d beat (mong doi %0d / %0d)", k, rx_n, nbeats, K_SYM, DATA_BEATS);
        errors++;
      end
      if (err_cnt[k] > 15) begin
        if (!d_unc) begin $display("[ERR] cw %0d: %0d loi nhung uncorrectable=0", k, err_cnt[k]); errors++; end
        else ok_unc++;
      end else begin
        if (d_unc) begin $display("[ERR] cw %0d: %0d loi sua duoc nhung uncorrectable=1", k, err_cnt[k]); errors++; end
        else begin
          for (int j = 0; j < K_SYM; j++)
            if (rx[j] !== tx_hist[k][j]) begin
              $display("[ERR] cw %0d: data[%0d] = %0d, dung la %0d", k, j, rx[j], tx_hist[k][j]); errors++;
            end
          in_cw_errs = 0;
          for (int j = 0; j < N_SYM; j++) if (err_hist[k][j] != 0) in_cw_errs++;
          if (d_nerr !== in_cw_errs) begin
            $display("[ERR] cw %0d: n_err=%0d, so loi chen = %0d", k, d_nerr, in_cw_errs); errors++;
          end
          ok_corr++;
        end
      end
      got++;
    end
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
      begin
        int n, p;
        if      (c == 0) n = 0;
        else if (c == 1) n = 1;
        else if (c == 2) n = 15;
        else if (c == 3) n = 16;
        else if ($urandom % 8 == 0) n = $urandom_range(16, 25);
        else n = $urandom_range(0, 15);
        while (err_cnt[c] < n) begin
          p = $urandom_range(0, N_SYM-1);
          if (c == 1) p = 513;
          if (c == 2 && err_cnt[c] < 15) p = err_cnt[c];
          if (err_hist[c][p] == 0) begin
            err_hist[c][p] = $urandom_range(1, 1023);
            err_cnt[c]++;
          end
        end
      end
      for (int i = 0; i < K_SYM; i++) begin tx[i] = $urandom_range(0, 1023); tx_hist[c][i] = tx[i]; end
      for (int b = 0; b < DATA_BEATS; b++) begin
        in_valid <= 1'b1;
        for (int s = 0; s < SPC; s++)
          in_data[s] <= (b*SPC+s < K_SYM) ? tx[b*SPC+s] : $urandom_range(0,1023);
        @(posedge clk);
        while (!in_ready) @(posedge clk);
      end
      in_valid <= 1'b0;
      in_valid <= (c != NUM_CW-1);
    end
    in_valid <= 1'b0;
    repeat (400) @(posedge clk);
    if (errors == 0 && got == NUM_CW && !st_overrun && !st_overflow)
      $display("PASS: %0d codeword (%0d sua duoc dung het data, %0d bao uncorrectable dung), 0 loi, khong overrun/overflow.", got, ok_corr, ok_unc);
    else
      $display("FAIL: nhan %0d/%0d codeword, %0d loi, overrun=%b overflow=%b.", got, NUM_CW, errors, st_overrun, st_overflow);
    $finish;
  end
endmodule
