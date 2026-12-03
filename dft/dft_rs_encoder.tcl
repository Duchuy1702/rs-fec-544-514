set LIB_DIR  "/home/hoangtrang/Desktop/icc_lab/logical_lib"
set LIB_DB   "NangateOpenCellLibrary_typical.db"

set_app_var search_path    ". ../rtl $LIB_DIR"
set_app_var target_library $LIB_DB
set_app_var link_library   "* $LIB_DB"
file mkdir reports out

analyze -format sverilog {rs_pkg.sv encoder_controller.sv parity_generator.sv rs_encoder.sv}
elaborate rs_encoder
current_design rs_encoder
link

create_port -direction in  test_se
create_port -direction in  test_si
create_port -direction out test_so

create_clock -period 10 [get_ports clk]
set_input_delay  2 -clock clk [remove_from_collection [all_inputs] [get_ports {clk test_se test_si}]]
set_output_delay 2 -clock clk [all_outputs]

set_fix_multiple_port_nets -all -buffer_constants
compile -scan
report_area                       > reports/1_area_scan_cells.rpt
report_reference -hierarchy       > reports/1_cells_used.rpt

set_dft_signal -view existing_dft -type ScanClock -port clk   -timing {45 55}
set_dft_signal -view existing_dft -type Reset     -port rst_n -active_state 0
set_dft_signal -view spec -type ScanEnable  -port test_se -active_state 1
set_dft_signal -view spec -type ScanDataIn  -port test_si
set_dft_signal -view spec -type ScanDataOut -port test_so

set_scan_configuration -style multiplexed_flip_flop -chain_count 1

create_test_protocol
dft_drc -verbose > reports/2_drc_pre.rpt
preview_dft      > reports/3_preview.rpt

insert_dft
dft_drc -coverage_estimate                     > reports/4_drc_post.rpt
report_scan_path -view existing_dft -chain all > reports/5_scan_path.rpt
report_area                                    > reports/6_area_after_dft.rpt
report_timing                                  > reports/7_timing_after_dft.rpt

change_names -rules verilog -hierarchy
write -format verilog -hierarchy -output out/rs_encoder_scan.v
write -format ddc     -hierarchy -output out/rs_encoder_scan.ddc
write_test_protocol   -output out/rs_encoder_scan.spf
write_scan_def        -output out/rs_encoder_scan.scandef
exit
