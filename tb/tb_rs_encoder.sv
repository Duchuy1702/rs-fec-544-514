`timescale 1ns/1ps
module tb_rs_encoder;
  import rs_pkg::*;

  localparam int NUM_CW = 200;

  logic clk = 1'b0, rst_n = 1'b0;
  always #5 clk = ~clk;

  logic                      in_valid, in_ready;
  logic [SPC-1:0][SYM_W-1:0] in_data;
  logic                      out_valid, out_sop, out_eop;
  logic [SPC-1:0][SYM_W-1:0] out_data;

  rs_encoder dut (.*);

  sym_t tx_data [0:K_SYM-1];
  sym_t rx_cw   [0:N_SYM-1];
  sym_t tx_hist [0:NUM_CW-1][0:K_SYM-1];

  int rx_cnt = 0, cw_done = 0, errors = 0;
  int wr_cw  = 0;

  always @(posedge clk) if (rst_n && out_valid) begin
    if (out_sop) rx_cnt = 0;
    for (int j = 0; j < SPC; j++) rx_cw[rx_cnt + j] = out_data[j];
    rx_cnt += SPC;

    if (out_eop) begin
      if (rx_cnt != N_SYM) begin
        $display("[ERR] cw %0d: so symbol = %0d (mong doi %0d)", cw_done, rx_cnt, N_SYM);
        errors++;
      end

      for (int j = 0; j < K_SYM; j++)
        if (rx_cw[j] !== tx_hist[cw_done][j]) begin
          $display("[ERR] cw %0d: data[%0d] sai", cw_done, j); errors++;
        end

      begin
        sym_t alpha_i, acc;
        alpha_i = 10'd1;
        for (int s = 0; s < NPAR; s++) begin
          acc = {SYM_W{1'b0}};
          for (int j = 0; j < N_SYM; j++)
            acc = gf_mul(acc, alpha_i) ^ rx_cw[j];
          if (acc !== 0) begin
            $display("[ERR] cw %0d: syndrome S%0d = %0d != 0", cw_done, s, acc); errors++;
          end
          alpha_i = gf_mul(alpha_i, 10'd2);
        end
      end
      cw_done++;
    end
  end

  initial begin
    in_valid = 1'b0; in_data = {(SPC*SYM_W){1'b0}};
    repeat (5) @(posedge clk);
    rst_n = 1'b1;
    repeat (2) @(posedge clk);

    for (wr_cw = 0; wr_cw < NUM_CW; wr_cw++) begin
      for (int j = 0; j < K_SYM; j++) begin
        tx_data[j]          = $urandom_range(0, 1023);
        tx_hist[wr_cw][j]   = tx_data[j];
      end
      for (int b = 0; b < DATA_BEATS; b++) begin

        if (($urandom % 4) == 0) begin
          in_valid <= 1'b0;
          repeat ($urandom_range(1, 2)) @(posedge clk);
        end
        in_valid <= 1'b1;
        for (int s = 0; s < SPC; s++)
          in_data[s] <= (b*SPC + s < K_SYM) ? tx_data[b*SPC + s]
                                            : $urandom_range(0, 1023);
        @(posedge clk);
        while (!in_ready) @(posedge clk);
      end
      in_valid <= 1'b0;
    end
    repeat (100) @(posedge clk);

    if (errors == 0 && cw_done == NUM_CW)
      $display("PASS: %0d codeword, 0 loi.", cw_done);
    else
      $display("FAIL: %0d codeword nhan duoc / %0d, %0d loi.", cw_done, NUM_CW, errors);
    $finish;
  end
endmodule
