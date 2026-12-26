# Module 02: Fixed-Point Divider & Pattern-Detect Rounding

Algorithm reference models, fabric and DSP48E1 sequential fixed-point divider RTL, multi-configuration and step-level testbenches, GHDL + minimal UNISIM simulation flow, BIST hardware verification harness, automated report generation script, and final-stage pattern-detection rounding integration.

---

## Architectural Overview

This module implements fixed-point sequential division across configurable bit widths:
* **Numerator Width (`wn`):** Bit width of the input dividend (`num_i`).
* **Divisor Width (`wd`):** Bit width of the input divisor (`den_i`), which also defines the remainder output width (`rem_o`).
* **Fractional Bits (`frc`):** Number of fractional bits scaled into the quotient output (`quot_o` has width `wn + frc`).

Key RTL components in `rtl_src/`:
* **Restoring Divider (`div_seq_restoring.vhd`):** Shifts `rem_v` with the next numerator bit (or `'0'` for fractional steps), subtracts `den_s` when `rem_v >= den_s` (shifting `'1'` into `quot_s`), or shifts `'0'` into `quot_s` otherwise.
* **Non-Restoring Divider (`div_seq_nonrestoring.vhd`):** Uses signed `rem_v` and `den_s` (`wd+1 downto 0`), dynamically subtracting `den_s` when `rem_v >= 0` or adding `den_s` when `rem_v < 0`, shifting `'0'` or `'1'` into `quot_s` based on the resulting sign, and performing a final remainder sign adjustment (`rem_v + den_s` when `rem_v < 0`) upon completion.
* **DSP48E1 Non-Restoring Step & Wrapper (`DSP_wrapper.vhd`, `dsp_nr_step.vhd`, `divider_pkg.vhd`, `div_seq_dsp.vhd`):** Maps non-restoring shift/add/subtract operations onto a `DSP48E1` primitive (`PREG = 1`, 48-bit `P`/`C` datapath supporting `wd <= 46`) with final-stage sign correction when the final remainder is negative. `num_msb_s` is registered inside `dsp_nr_step` to break the 4-LUT combinational path feeding the `CARRYIN` pin and close timing at 200 MHz while preserving 1-cycle-per-bit throughput.
* **BIST Verification Harness (`bist.vhd` & `xpm_pulse_wrapper`):** Uses `xpm_cdc_pulse` (replacing the earlier custom pulse extender) for clean cross-domain handshaking between `dsp_clk_s` and `sys_clk_s`, along with `total_div_g` and `div_by_0_g` generics and helper functions for deterministic divide-by-zero injection.

In the broader module roadmap, **pattern detection** (`PATTERNDETECT` / `PATTERNBDETECT`) is being integrated into the final rounding stage for fixed-point division outputs.

```text
[num_i (wn)] ──┐
               ├──▶ [Divider Core: Restoring / Non-Restoring / DSP48E1] ──▶ [Final Rounding / Pattern Detect] ──▶ [quot_o (wn+frc), rem_o (wd), rdy_o, err_o]
[den_i (wd)] ──┘                                                                  (Fixed-Point Rounding)
```

---

## Resource Utilization & 200 MHz Timing Closure (`xc7z010`)

Post-implementation benchmark results running the full BIST harness (`total_div_g = 1000`, `div_by_0_g = true`, 200 MHz target clock on `xc7z010`):

| Metric | Fabric (`div_seq_nonrestoring`) | DSP (`dsp_nr_step`, registered `num_msb_s`) | Delta (DSP vs. Fabric) |
| :--- | :---: | :---: | :---: |
| **WNS (200 MHz)** | +0.203 ns | +0.159 ns | -0.044 ns (essentially tied) |
| **LUTs** | 511 (2.90%) | 419 (2.38%) | -92 LUTs (-18.0%) |
| **FFs** | 795 (2.26%) | 843 (2.39%) | +48 FFs (+6.0%) |
| **DSP48E1** | 0 | 1 (1.25%) | +1 DSP |
| **Throughput** | 1 cycle / bit | 1 cycle / bit | Tied |

* **Architectural Takeaway:** Registering `num_msb_s` resolved the `CARRYIN` critical path, bringing `dsp_nr_step` to `+0.159 ns` WNS at 200 MHz. With both implementations comfortably in positive slack (only 44 ps apart, well within routing noise), `dsp_nr_step` is the preferred architecture on `xc7z010`—trading 1 `DSP48E1` slice and 48 FFs for 18% fewer LUTs at identical 1-cycle-per-bit cadence. *(Fabric remains the fallback if DSP slices are fully allocated to higher-priority datapaths such as folded FIR/matched filters.)*

### Previous Baseline Snapshots (`wn = 5, wd = 3, frc = 3`)

#### Fabric Non-Restoring Implementation
![Fabric Non-Restoring Resource Usage (`wn=5, wd=3, frc=3`)](docs/resource_fab_seq_nr_wn5_wd3_frc3.png)

#### DSP48E1 Non-Restoring Implementation
![DSP48E1 Non-Restoring Resource Usage (`wn=5, wd=3, frc=3`)](docs/resource_dsp__nr_wn5_wd3_frc3.png)

---

## Directory Structure

```text
02_divider/
├── docs/
│   ├── resource_dsp__nr_wn5_wd3_frc3.png     # DSP48E1 non-restoring resource utilization snapshot
│   └── resource_fab_seq_nr_wn5_wd3_frc3.png  # Fabric non-restoring resource utilization snapshot
├── m_files/
│   ├── div_restoring.m                      # Restoring division reference script
│   ├── div_nonrestoring.m                   # Non-restoring division reference script
│   └── div_tester.m                         # Algorithm testing and verification script
├── rtl_src/
│   ├── div_seq_dsp.vhd                      # DSP-based sequential divider RTL
│   ├── div_seq_nonrestoring.vhd             # Parameterized sequential non-restoring divider
│   ├── div_seq_restoring.vhd                # Parameterized sequential restoring divider
│   ├── divider_pkg.vhd                      # DSP48E1 control constants, rounding & helper functions
│   ├── dsp_nr_step.vhd                      # DSP48E1-based sequential non-restoring divider
│   └── DSP_wrapper.vhd                      # Xilinx DSP48E1 primitive wrapper
├── rtl_sim/
│   ├── tb_div_seq_full.vhd                  # 6-stage monolithic testbench (configurable DUT_G)
│   ├── tb_div_sweep.vhd                     # Multi-configuration (wn, wd, frc) sweep testbench
│   └── tb_dsp_nr_step.vhd                   # Directed testbench for dsp_nr_step
├── scripts/
│   ├── report_generator.tcl                 # Vivado Tcl script for exporting timing & utilization reports
│   └── run_ghdl_sim.bat                     # Automated Windows GHDL + UNISIM compilation & sweep script
└── README.md                                # Module 02 hardware, GHDL simulation, and verification specification
```

---

## Verification & Testbenches

### 1. Six-Stage Verification (`rtl_sim/tb_div_seq_full.vhd`)
Selects the DUT via `DUT_G` (`0` for `div_seq_restoring`, `1` for `div_seq_nonrestoring`, and `2` for `dsp_nr_step`) and evaluates six stages for a given `(wn, wd, frc)` configuration:
1. **Reference-Model Verification:** Checks quotient and scaled remainder against `floor(n * 2^frc / d)` and `(n * 2^frc) mod d`.
2. **Mini Scoreboard:** Verifies fractional, repeating-binary, power-of-two, and near-unity ratios.
3. **Corner Cases:** Covers zero dividend, unit divisor, equal operands, dividend smaller than divisor, and wide (>32-bit) hex vectors via `num_u` and `den_u`.
4. **Robustness:** Tests boundary operands (`MAX_NUM_C`, `MAX_DEN_C`) and mid-transaction synchronous reset (`rst_i`).
5. **Divide-by-Zero:** Confirms `err_o` assertion on zero divisor and recovery on subsequent valid divisions.
6. **Randomized Reference Model:** Runs `NUM_TESTS_G` pseudo-random operand pairs per configuration.

### 2. Multi-Configuration Sweep (`rtl_sim/tb_div_sweep.vhd`)
Runs `tb_div_seq_full` across all 18 `(wn, wd, frc)` configurations in `CFGS_C` (`wd <= 46` for single-slice 48-bit `DSP48E1` datapaths) with configurable `NUM_TESTS_G` (default `1000`, producing `1,036` tests per configuration = 18,648 total tests) and `VERBOSE_G`. All 18 configurations passed for `dsp_nr_step` (`DUT_G = 2`) in GHDL + minimal UNISIM simulation.

### 3. DSP Non-Restoring Step Testbench (`rtl_sim/tb_dsp_nr_step.vhd`)
Exercises `dsp_nr_step` across directed `(dividend, divisor)` stimulus vectors and monitors `quot_o`, `rem_o`, `busy_o`, `rdy_o`, and `err_o`.

### 4. Vivado Post-Implementation Verification Note (UG900)
Per AMD/Xilinx **UG900 (*Vivado Design Suite User Guide: Logic Simulation*)**, post-synthesis and post-implementation **timing simulations** (SDF back-annotation) are supported for **Verilog only**—there is no support for VHDL timing simulation. Accordingly, sign-off for this module combines:
1. **GHDL + minimal UNISIM** bit-exact sweeps (`18,648` tests).
2. **Vivado Post-Implementation Functional simulation** (UNISIM netlist without SDF) confirming `bist_done_o` and `bist_pass_o` with `total_div_g = 1000` and `div_by_0_g = true`.
3. **Vivado Static Timing Analysis (STA)** confirming positive WNS/WHS at 200 MHz (automated via `scripts/report_generator.tcl`).

---

## Compilation & Simulation (GHDL)

To simulate `dsp_nr_step` alongside the fabric dividers in GHDL without compiling the entire Xilinx `UNISIM` library, analyze only the three minimal `UNISIM` files required by `DSP_wrapper.vhd` (`unisim_VPKG.vhd`, `unisim_vcomp.vhd`, and `primitive\DSP48E1.vhd`) into a local `ghdl_unisim` directory.

You can run the automated batch script `scripts\run_ghdl_sim.bat` (which prompts for your Vivado installation directory and handles everything automatically) or execute the steps manually from `02_divider/`:

### 1. One-Time Minimal `UNISIM` Library Build
Replace `<VIVADO_DIR>` with your Vivado installation path (e.g., `D:\Xilinx\Vivado\2023.1`):
```cmd
mkdir ghdl_unisim
ghdl -a --std=08 -frelaxed --work=unisim --workdir=ghdl_unisim "<VIVADO_DIR>\data\vhdl\src\unisims\unisim_VPKG.vhd"
ghdl -a --std=08 -frelaxed --work=unisim --workdir=ghdl_unisim "<VIVADO_DIR>\data\vhdl\src\unisims\unisim_vcomp.vhd"
ghdl -a --std=08 -frelaxed -fsynopsys --work=unisim --workdir=ghdl_unisim "<VIVADO_DIR>\data\vhdl\src\unisims\primitive\DSP48E1.vhd"
```
*(Flags: `-frelaxed` allows legacy VITAL constructs in `unisim_VPKG.vhd`, `-fsynopsys` enables `STD_LOGIC_SIGNED`/`STD_LOGIC_ARITH` in `DSP48E1.vhd`, and `-Wno-hide` can be added to silence declaration-hiding warnings.)*

### 2. Analyze Design and Testbench Files
```cmd
ghdl -a --std=08 -frelaxed -fsynopsys -Wno-hide -Pghdl_unisim rtl_src\divider_pkg.vhd rtl_src\DSP_wrapper.vhd rtl_src\dsp_nr_step.vhd rtl_src\div_seq_restoring.vhd rtl_src\div_seq_nonrestoring.vhd rtl_sim\tb_div_seq_full.vhd rtl_sim\tb_div_sweep.vhd
```

### 3. Elaborate the Sweep Testbench
```cmd
ghdl -e --std=08 -frelaxed -fsynopsys -Wno-hide -Pghdl_unisim tb_div_sweep
```

### 4. Run Simulation and Dump Waveforms
```cmd
ghdl -r --std=08 -frelaxed -fsynopsys -Pghdl_unisim tb_div_sweep --ieee-asserts=disable --wave=dsp_nr_sweep.ghw --stop-time=30000us
```
*(Use `--ieee-asserts=disable` to suppress `@0ms` startup metavalue warnings, and open `dsp_nr_sweep.ghw` in GTKWave to inspect waveforms.)*

---

## Roadmap & Active Development

* **Final-Stage Pattern Detection & Rounding:** Integrate `PATTERNDETECT` / `PATTERNBDETECT` into the final rounding stage of the fixed-point divider pipeline.
* **Article & Hardware Publication:** Document the `CARRYIN` staging fix, XPM CDC migration, and 200 MHz `xc7z010` benchmark trade-offs alongside `div_seq_dsp.vhd`.
