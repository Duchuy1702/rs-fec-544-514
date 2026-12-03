module error_correction
  import rs_pkg::*;
(
  input  logic [5:0]                  beat,
  input  logic [SPC-1:0][SYM_W-1:0]   raw,
  input  logic [3:0]                  n_err,
  input  logic [14:0][SYM_W-1:0]      err_pos,
  input  logic [14:0][SYM_W-1:0]      err_val,
  output logic [SPC-1:0][SYM_W-1:0]   corrected
);
  always_comb begin
    for (int k = 0; k < SPC; k++) begin
      corrected[k] = raw[k];
      for (int j = 0; j < 15; j++)
        if (j < n_err && err_pos[j] == {beat, k[3:0]})
          corrected[k] = corrected[k] ^ err_val[j];
    end
  end
endmodule
