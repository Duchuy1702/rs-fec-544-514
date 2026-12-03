module encoder_controller
  import rs_pkg::*;
(
  input  logic             clk,
  input  logic             rst_n,

  input  logic             in_valid,
  output logic             in_ready,

  output logic             acc_en,
  output logic             first_beat,
  output logic             last_beat,
  output logic [SPC-1:0]   sym_vld,
  output logic             tail
);

  logic [5:0] beat_cnt;

  assign in_ready   = ~tail;
  assign acc_en     = in_valid & in_ready;
  assign first_beat = (beat_cnt == 6'd0);
  assign last_beat  = (beat_cnt == DATA_BEATS-1);

  assign sym_vld = last_beat ? 16'h0003 : 16'hFFFF;

  always_ff @(posedge clk or negedge rst_n) begin
    if (!rst_n) begin
      beat_cnt <= 6'd0;
      tail     <= 1'b0;
    end else begin
      if (tail) begin
        tail <= 1'b0;
      end else if (acc_en) begin
        if (last_beat) begin
          beat_cnt <= 6'd0;
          tail     <= 1'b1;
        end else begin
          beat_cnt <= beat_cnt + 6'd1;
        end
      end
    end
  end

endmodule
