#!/bin/sh
TB=${1:-tb_rs_system}
rm -rf obj_$TB
verilator --binary --timing -Wno-fatal -Wno-WIDTH -Wno-CASEINCOMPLETE -Wno-UNOPTFLAT -Wno-LATCH -Wno-MULTIDRIVEN \
  --top-module $TB -Mdir obj_$TB $(sed 's#^#./#' rtl.f) ../tb/$TB.sv && ./obj_$TB/V$TB
