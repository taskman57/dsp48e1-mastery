# Module 01: Folded Symmetric FIR Filter

Hardware architecture, clock domain management, and pipeline specifications for the DSP48E1-accelerated range detection processing engine.

---

## Architectural Overview

The top-level entity (`range_detector`) processes 16-bit ADC amplitude samples across two distinct clock domains. Input stream data arriving from the system clock domain is buffered into an asynchronous FIFO (`adc_fifo`) and processed inside a high-speed 250 MHz DSP clock domain (`clk_dsp`).

The FIR processing core utilizes a **5x time-division folding architecture**, executing a full **50-tap filter using 5 DSP48E1 slices** running at 250 MHz (5 cycles per input sample).

```text
[clk_i 50 MHz] ──▶ [clk_dsp] ──▶ dsp_clk_s (250 MHz) ─┐
 (single-ended)                                       ▼
[ADC Stream] ──▶ [adc_fifo] ──▶ [fir_impl] ──▶ [Threshold] ──▶ [xpm_cdc_single] ──▶ [Level Out]
 (Sys Clk)         (CDC)       (5x Folded DSP)                  (CDC)
```

---

## Hardware Specifications & Resource Utilization

### System Parameters

| Parameter / Module | Setting / Value | Description |
| :--- | :--- | :--- |
| **Top-Level Entity** | `range_detector` | Top integration wrapper with CDC and threshold detection |
| **Testbench Top** | `tb_range_detector` | Single-ended 50 MHz clock and noisy stimulus generator |
| **Target Device** | `xc7z010clg400-1` | AMD/Xilinx Zynq-7000 |
| **Input Clock** | 50 MHz, single-ended | `clk_i` on pin U18 (LVCMOS18) into the `clk_dsp` MMCM |
| **Target Primitive** | `DSP48E1` | AMD/Xilinx 7-Series DSP Slices |
| **Filter Length** | 50 Taps | 25 symmetric pairs processed across 5 folded DSP slices |
| **Clock Frequency** | 250 MHz | DSP domain operational frequency |
| **Timing Closure** | Passed | WNS `+0.144 ns`, WHS `+0.105 ns`, all constraints met |
| **Clock IP Core** | `clk_dsp` (`.xci`) | Generates high-speed 250 MHz DSP processing clock |
| **FIFO IP Core** | `adc_fifo` (`.xci`) | Dual-clock asynchronous FIFO for clock domain crossing |
| **Verification Package** | `rtl_golden_ref_vector.vhd` | Simulation vectors for output validation |

### Post-Implementation Resource Utilization (`xc7z010clg400-1`)

| Resource | Utilization | Available | Utilization % |
| :--- | :--- | :--- | :--- |
| **LUT** | 408 | 17,600 | 2.32% |
| **LUTRAM** | 33 | 6,000 | 0.55% |
| **FF** | 924 | 35,200 | 2.63% |
| **BRAM** | 0.50 | 60 | 0.83% |
| **DSP** | **5** | **80** | **6.25%** |
| **IO** | 24 | 100 | 24.00% |
| **BUFG** | 3 | 32 | 9.38% |
| **MMCM** | 1 | 2 | 50.00% |

The screenshot below is from the earlier `xc7z020clg400-1` build with a differential clock input.

![Final Resource Usage](docs/Final_resource_usage.png)

---

## Waveform Verification

![FIR Filter Waveform Verification](docs/fir_filter_waveform_verification.png)

---

## Directory Structure

```text
01_folded_fir/
├── constraints/
│   └── range_detector.xdc                   # Pin assignments & I/O standards for xc7z010clg400-1
├── docs/
│   ├── Final_resource_usage.png             # Post-implementation resource utilization table
│   └── fir_filter_waveform_verification.png # Vivado behavioral simulation waveform capture
├── hdl/
│   ├── dsp_pkg.vhd                          # Design constants, types, coefficients, and conv_round()
│   ├── dsp_wrapper.vhd                      # DSP48E1 wrapper (AREG/BREG/PREG pipeline control)
│   ├── fir_impl.vhd                         # 5x time-division folded 5-DSP slice cascade engine
│   └── range_detector.vhd                   # Top-level CDC wrapper, IP instances, and thresholding
├── ipcores/
│   ├── clk_dsp/                             # Clocking wizard IP XCI for 250 MHz DSP clock generation
│   └── adc_fifo/                            # Asynchronous CDC FIFO IP XCI
├── sim/
│   ├── rtl_golden_ref_vector.vhd            # Golden reference test vector package for simulation
│   └── tb_range_detector.vhd                # Simulation environment with single-ended clock stimulus
├── scripts/
│   ├── fir_script.tcl                       # Project, synthesis, implementation & bitstream build script
│   └── runme.bat                            # One-click Windows build launcher
└── README.md                                # Hardware specification reference
```

---

## Build & Simulation Instructions

1. Run `scripts/runme.bat` (or `vivado -mode batch -source scripts/fir_script.tcl`) to build the design for `xc7z010clg400-1`.
2. The script imports the `.xci` IP cores, VHDL sources, and constraints from `constraints/`, creates `project/folded_fir_proj.xpr`, and then runs synthesis, implementation and bitstream generation with the Vivado default strategies.
3. After implementation it writes timing and utilization reports to `project/reports/` and stops with an error if WNS or WHS is negative. The bitstream is in `project/folded_fir_proj.runs/impl_1/`.
4. To create the project without building it, pass `proj_only`: `vivado -mode batch -source scripts/fir_script.tcl -tclargs proj_only`.
5. Run simulation on `tb_range_detector` to verify ADC sample processing through `adc_fifo` into the 5x folded FIR core against `rtl_golden_ref_vector`.
