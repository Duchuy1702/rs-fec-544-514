module rs_encoder
  import rs_pkg::*;
(
  input  logic                       clk,
  input  logic                       rst_n,

  input  logic                       in_valid,
  output logic                       in_ready,
  input  logic [SPC-1:0][SYM_W-1:0]  in_data,

  output logic                       out_valid,
  output logic                       out_sop,
  output logic                       out_eop,
  output logic [SPC-1:0][SYM_W-1:0]  out_data
);

  logic                       acc_en, first_beat, last_beat, tail;
  logic [SPC-1:0]             sym_vld;
  logic [NPAR-1:0][SYM_W-1:0] parity_next, parity_q;

  encoder_controller u_ctrl (
    .clk, .rst_n,
    .in_valid, .in_ready,
    .acc_en, .first_beat, .last_beat, .sym_vld, .tail
  );

  parity_generator u_par (
    .clk, .rst_n,
    .clr         (tail),
    .en          (acc_en),
    .sym_vld     (sym_vld),
    .d_in        (in_data),
    .parity_next (parity_next),
    .parity_q    (parity_q)
  );

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      out_valid <= 1'b0;
      out_sop   <= 1'b0;
      out_eop   <= 1'b0;
      out_data  <= {(SPC*SYM_W){1'b0}};
    end else begin
      out_valid <= 1'b0;
      out_sop   <= 1'b0;
      out_eop   <= 1'b0;

      if (acc_en) begin
        out_valid <= 1'b1;
        out_sop   <= first_beat;
        if (!last_beat) begin
          out_data <= in_data;
        end else begin

          out_data[0] <= in_data[0];
          out_data[1] <= in_data[1];
          for (int j = 0; j < 14; j++)
            out_data[2+j] <= parity_next[NPAR-1-j];
        end
      end else if (tail) begin

        out_valid <= 1'b1;
        out_eop   <= 1'b1;
        for (int j = 0; j < 16; j++)
          out_data[j] <= parity_q[15-j];
      end
    end
  end

endmodule
