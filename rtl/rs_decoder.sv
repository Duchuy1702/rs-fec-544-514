module rs_decoder
  import rs_pkg::*;
#(
  parameter int NSLOT = 8
)(
  input  logic                        clk,
  input  logic                        rst_n,

  input  logic                        in_valid,
  input  logic                        in_sop,
  input  logic                        in_eop,
  input  logic [SPC-1:0][SYM_W-1:0]   in_data,

  output logic                        out_valid,
  output logic                        out_sop,
  output logic                        out_eop,
  output logic [SPC-1:0]              out_keep,
  output logic [SPC-1:0][SYM_W-1:0]   out_data,
  output logic                        out_uncorrectable,
  output logic [3:0]                  out_n_err,

  output logic                        status_overrun,
  output logic                        status_overflow
);

  localparam int SW = $clog2(NSLOT);

  logic                        syn_valid, syn_zero;
  logic [NPAR-1:0][SYM_W-1:0]  syndrome, syn_snap;

  syndrome_calculator u_syn (
    .clk, .rst_n,
    .in_valid, .in_sop, .in_eop, .in_data,
    .syn_valid, .syn_zero, .syndrome
  );

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n)         syn_snap <= {(NPAR*SYM_W){1'b0}};
    else if (syn_valid) syn_snap <= syndrome;

  logic                        bm_busy, bm_overrun, bm_valid, bm_fail;
  logic [15:0][SYM_W-1:0]      lambda;
  logic [4:0]                  bm_L;

  bm_solver u_bm (
    .clk, .rst_n,
    .syn_valid, .syn_zero, .syndrome,
    .busy(bm_busy), .overrun(bm_overrun),
    .bm_valid, .lambda, .bm_L, .bm_fail
  );

  logic                        cf_overrun, err_valid, uncorrectable;
  logic [3:0]                  n_err;
  logic [14:0][SYM_W-1:0]      err_pos, err_val;

  chien_forney u_cf (
    .clk, .rst_n,
    .start(bm_valid), .lambda, .bm_L, .bm_fail, .syndrome(syn_snap),
    .overrun(cf_overrun),
    .err_valid, .uncorrectable, .n_err, .err_pos, .err_val
  );

  logic [SPC-1:0][SYM_W-1:0] mem [0:NSLOT*64-1];
  logic [5:0]                wbeat_q;
  logic [SW-1:0]             wr_slot_q;
  logic [5:0]                widx;
  assign widx = in_sop ? 6'd0 : wbeat_q;

  logic [SW:0]               occ_q;
  logic                      slot_free;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      wbeat_q <= 6'd0; wr_slot_q <= {SW{1'b0}}; occ_q <= {(SW+1){1'b0}}; status_overflow <= 1'b0;
    end else begin
      if (in_valid) begin
        mem[{wr_slot_q, widx}] <= in_data;
        wbeat_q <= widx + 6'd1;
        if (in_eop) begin wbeat_q <= 6'd0; wr_slot_q <= wr_slot_q + 1'b1; end
      end
      case ({in_valid && in_sop, slot_free})
        2'b10: begin
          occ_q <= occ_q + 1'b1;
          if (occ_q == NSLOT) status_overflow <= 1'b1;
        end
        2'b01: occ_q <= occ_q - 1'b1;
        default: ;
      endcase
    end
  end

  logic                        o_busy;
  logic [5:0]                  o_b;
  logic [SW-1:0]               rd_slot_q;
  logic [3:0]                  res_n;
  logic                        res_unc;
  logic [14:0][SYM_W-1:0]      res_pos, res_val;
  logic                        o_overrun;

  logic [SPC-1:0][SYM_W-1:0]   raw_beat, fixed_beat;
  assign raw_beat = mem[{rd_slot_q, o_b}];

  error_correction u_fix (
    .beat(o_b), .raw(raw_beat),
    .n_err(res_n), .err_pos(res_pos), .err_val(res_val),
    .corrected(fixed_beat)
  );

  assign slot_free = o_busy && (o_b == 6'd32);

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      o_busy <= 1'b0; o_b <= 6'd0; rd_slot_q <= {SW{1'b0}}; o_overrun <= 1'b0;
      res_n <= 4'd0; res_unc <= 1'b0; res_pos <= {(15*SYM_W){1'b0}}; res_val <= {(15*SYM_W){1'b0}};
      out_valid <= 1'b0; out_sop <= 1'b0; out_eop <= 1'b0; out_keep <= {SPC{1'b0}};
      out_data <= {(SPC*SYM_W){1'b0}}; out_uncorrectable <= 1'b0; out_n_err <= 4'd0;
    end else begin
      o_overrun <= 1'b0;
      out_valid <= 1'b0; out_sop <= 1'b0; out_eop <= 1'b0;

      if (err_valid) begin
        if (o_busy) o_overrun <= 1'b1;
        else begin
          o_busy <= 1'b1; o_b <= 6'd0;
          res_n <= n_err; res_unc <= uncorrectable; res_pos <= err_pos; res_val <= err_val;
        end
      end else if (o_busy) begin
        out_valid         <= 1'b1;
        out_sop           <= (o_b == 6'd0);
        out_eop           <= (o_b == 6'd32);
        out_keep          <= (o_b == 6'd32) ? 16'h0003 : 16'hFFFF;
        out_data          <= fixed_beat;
        out_uncorrectable <= res_unc;
        out_n_err         <= res_n;
        if (o_b == 6'd32) begin
          o_busy    <= 1'b0;
          rd_slot_q <= rd_slot_q + 1'b1;
        end else
          o_b <= o_b + 6'd1;
      end
    end
  end

  always_ff @(posedge clk or negedge rst_n)
    if (!rst_n) status_overrun <= 1'b0;
    else if (bm_overrun || cf_overrun || o_overrun) status_overrun <= 1'b1;

endmodule
