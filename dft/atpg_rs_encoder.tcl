set CELL_V "nangate_atpg_models.v"

set_messages -log logs/atpg_rs_encoder.log -replace

read_netlist $CELL_V -library
read_netlist out/rs_encoder_scan.v

run_build_model rs_encoder

run_drc out/rs_encoder_scan.spf

set_faults -model stuck
add_faults -all
run_atpg -auto_compression

report_summaries
report_faults -class UD
report_faults -class AU

write_patterns out/rs_encoder_sa.stil -format stil -replace
exit
