# DSP48E1 Mastery

High-throughput VHDL architectures leveraging AMD/Xilinx DSP48E1 primitives, time-division folding, and internal ALU logic for minimal FPGA fabric usage.

This repository demonstrates how silicon-level hardware design—using pre-adder symmetry, architectural folding, and dynamic ALU control—can slash LUT and DSP slice consumption while closing setup timing on Zynq-7000 silicon.

---

## Repository Structure

```text
dsp48e1-mastery/
├── 01_folded_fir/                 # 50-tap 5x time-division folded symmetric FIR engine
│   ├── constraints/               # Timing and physical placement constraints (.xdc)
│   ├── docs/                      # Architecture diagrams & timing/simulation snapshots
│   ├── hdl/                       # VHDL RTL sources (dsp_pkg, dsp_wrapper, fir_impl, range_detector)
│   ├── ipcores/                   # AMD/Xilinx IP core XCI definitions (clk_dsp, adc_fifo)
│   ├── sim/                       # Testbenches, golden ref vectors & verification scripts
│   ├── scripts/                   # Project, synthesis, implementation & bitstream build (fir_script.tcl, runme.bat)
│   └── README.md                  # Detailed Module 01 hardware specification
├── 02_divider/                    # Fixed-point sequential dividers & sweep verification
│   ├── docs/                      # Resource utilization snapshots & design notes
│   ├── m_files/                   # Octave/MATLAB reference models & test scripts
│   ├── rtl_src/                   # Fabric & DSP48E1 sequential divider RTL sources
│   ├── rtl_sim/                   # Full, sweep & DSP step VHDL testbenches
│   ├── scripts/                   # GHDL sweep script (run_ghdl_sim.bat) & Vivado report generator (report_generator.tcl)
│   └── README.md                  # Detailed Module 02 hardware & verification specification
└── LICENSE
```

---

## Target Modules & Features

### 1. Range Detector & Folded Symmetric FIR Engine (`01_folded_fir`)
* **Dual Clock Domain Processing:** Converts input ADC sampling rates to a high-speed 250 MHz DSP processing clock via an asynchronous CDC FIFO (`adc_fifo`).
* **5x Time-Division Folding:** Executes a 50-tap symmetric FIR filter using 5 DSP48E1 slices running at 250 MHz (5 cycles per input sample).
* **Timing Closure:** Closes timing on Zynq-7000 (`xc7z010clg400-1`) with zero violations (`+0.144 ns` WNS, `+0.105 ns` WHS), clocked from a single-ended 50 MHz input into the `clk_dsp` MMCM.
* **Scripted Build:** `scripts/fir_script.tcl` creates the Vivado project and runs synthesis, implementation and bitstream generation with default strategies, then exports timing and utilization reports and stops with an error if timing is not met.
* **Golden Reference Verification:** Validates RTL simulation outputs against `rtl_golden_ref_vector.vhd`.
* **Robust CDC & Reset Synchronization:** Incorporates `xpm_cdc_async_rst` for reset deassertion and `xpm_cdc_single` for output level classification flags.

### 2. Fixed-Point Sequential Divider (`02_divider`)
* **Fabric & DSP48E1 Sequential Dividers:** Includes parameterized restoring (`div_seq_restoring.vhd`) and non-restoring (`div_seq_nonrestoring.vhd`) dividers alongside DSP48E1-mapped architectures (`DSP_wrapper.vhd`, `dsp_nr_step.vhd`, `div_seq_dsp.vhd`) configured by numerator width (`wn`), divisor width (`wd`), and fractional bits (`frc`).
* **250 MHz Timing Closure & Resource Trade-Off:** At 250 MHz on `xc7z010`, `dsp_nr_step` closes setup timing (`+0.166 ns` WNS) while fabric `div_seq_nonrestoring` misses (`-0.319 ns` WNS), trading 1 `DSP48E1` slice and +14.3% FFs (384 vs. 336) for 26.2% fewer LUTs (267 vs. 362) at identical 1-cycle-per-bit throughput.
* **BIST, XPM CDC & Parameter-Sweep Verification:** Uses `xpm_cdc_pulse` for cross-domain handshaking and adds `total_div_g` / `div_by_0_g` generics for divide-by-zero injection. Verified across 18,648 GHDL + minimal UNISIM sweep tests (`tb_div_sweep.vhd`) and Vivado post-implementation functional BIST simulation, with automated report export via `scripts/report_generator.tcl`.

---

## Environment & Toolchain

* **Language:** VHDL, Octave / MATLAB
* **Synthesis & Simulation:** AMD Xilinx Vivado / GHDL / ModelSim / Riviera-PRO
* **Target Device:** Zynq-7000 FPGA Family (`xc7z010clg400-1`)

---

## License

This project is licensed under the [MIT License](LICENSE).
