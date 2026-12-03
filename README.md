# Reed-Solomon RS(544,514) FEC IP Core with Scan-Based DFT

SystemVerilog implementation of the RS(544,514) forward error correction code used in the
Layer 1 PHY of high-speed Ethernet (IEEE 802.3), plus a scan insertion and ATPG flow for the encoder.

## Code parameters

| Parameter | Value |
|---|---|
| Field | GF(2^10), 10-bit symbols |
| Codeword | 544 symbols (514 data + 30 parity) |
| Correction capability | up to 15 symbol errors per codeword |
| Datapath width | 16 symbols (160 bits) per clock |

## Architecture

**Encoder** (`rs_encoder`)
- `encoder_controller`: beat counter and framing (33 data beats per codeword)
- `parity_generator`: parallel LFSR that processes 16 symbols per cycle

**Decoder** (`rs_decoder`)
- `syndrome_calculator`: 30 syndromes
- `bm_solver`: Berlekamp-Massey, error locator polynomial
- `chien_forney`: Chien search for error positions, Forney algorithm for error values
- `error_correction`: corrects the buffered codeword
- Codeword buffer that holds incoming codewords while the error values are computed

## Directory structure

```
rtl/    RTL source
tb/     self-checking testbenches
sim/    simulation scripts
dft/    scan insertion (Design Compiler) and ATPG (TetraMAX) scripts
dft/results/   DFT DRC, scan path and ATPG reports
```

## Simulation

```sh
cd sim
sh run_verilator.sh tb_rs_encoder
sh run_verilator.sh tb_rs_system    # encoder, channel errors, decoder
```
ModelSim: `vlog -sv -f rtl.f ../tb/tb_rs_system.sv ; vsim -c tb_rs_system -do "run -all; quit"`

Results (all PASS):

| Testbench | Result |
|---|---|
| `tb_rs_encoder` | 200 codewords, 0 mismatches |
| `tb_syndrome` | 40 codewords, 0 mismatches |
| `tb_bm_unit` | 400 trials (0 to 15 errors), 0 mismatches |
| `tb_chien_forney` | 80 trials: 71 corrected with matching positions and values, 9 flagged uncorrectable |
| `tb_rs_system` | 40 codewords: 34 fully corrected, 6 flagged uncorrectable, no overrun or overflow |

## DFT flow (encoder)

Library: Nangate 45 nm Open Cell Library.

1. **Scan insertion** with Synopsys DFT Compiler (`dft/dft_rs_encoder.tcl`):
   synthesis with scan flip-flops, test signal definition (scan clock, async reset, scan enable/in/out),
   pre- and post-DFT DRC, scan chain stitching, output of the scan netlist, STIL test protocol and SCANDEF.
2. **ATPG** with TetraMAX (`dft/atpg_rs_encoder.tcl`): stuck-at fault model, pattern generation and
   compaction, STIL pattern output.

### Results

| Item | Result |
|---|---|
| Scan flip-flops | 470 (all flip-flops in the design) |
| Scan chains | 1 chain, length 470 |
| DFT DRC violations | 0 |
| ATPG patterns (stuck-at) | 49 |
| Test cycles | 23,601 |
| Test coverage | 100.00% |
| Fault coverage | 99.6% (587 undetectable faults, mostly redundant logic in the GF multiplier network) |

![DFT DRC](docs/images/dft_drc.png)
![Scan path](docs/images/scan_path.png)
![ATPG summary](docs/images/atpg_summary.png)

Note: the lab library setup did not include Verilog simulation models for the Nangate cells, so
`dft/nangate_atpg_models.v` provides functional models of the cells used by the netlist for TetraMAX.

### Decoder test approach

The decoder's codeword buffer is about 82 kbit (8 slots x 64 beats x 160 bits). Implemented in
flip-flops it would add roughly 82k scan cells, so the planned approach is an SRAM macro tested with
MBIST, with scan used for the surrounding logic.

## Tools

Synopsys Design Compiler, DFT Compiler, TetraMAX, Verilator, ModelSim.
