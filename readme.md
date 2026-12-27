# 4×4 Weight-Stationary Systolic Array AI Accelerator (Verilog + C++ Co-Sim)

A simulation-only **4×4 weight-stationary systolic array** matrix-multiplication accelerator (`INT8 × INT8 → INT32`) modeled in **Verilog HDL**, verified against a golden reference via a cycle-accurate **C++ co-simulation scoreboard** (`104/104` tests passing), and paired with an interactive **3D Three.js web visualizer**.

---

## Why a Systolic Array? (Problem & Motivation)

On a conventional sequential CPU, multiplying two `4×4` matrices requires a triple nested loop (`N³ = 64` sequential multiply-accumulate operations) and repeatedly fetches weights and activations from memory. In modern AI accelerators (e.g., Google TPU MXU, Tensor Cores), **data movement dominates energy and latency** more than the arithmetic itself.

This project solves that bottleneck using a **weight-stationary systolic array**:
* Each weight is loaded **once** into its Processing Element (PE) and reused across every incoming activation row.
* Data moves locally between neighboring PEs on each clock edge (no global broadcast buses during compute).
* **16 PEs** execute in parallel, cutting compute latency from **64 sequential steps** down to **10 pipeline cycles** (`3N - 2`).

---

> **Live 3D Visualizer:** [Launch Interactive Simulation](https://neon-biscotti-b9c1d2.netlify.app/)
> Try the side-by-side sequential CPU vs. 3D systolic array simulator directly in your browser.

 ---

## Architecture & Microarchitecture

### 1. Processing Element (`rtl/pe_cell.v`)
Each of the 16 PEs in the `4×4` mesh performs one signed `INT8 × INT8 → INT32` multiply-accumulate (MAC) per clock cycle:
* **Stationary Weight Register (`w_reg`):** Latches signed `INT8` weight `W[r][c]` when `load_weight = 1`.
* **Horizontal Activation Pass-Through:** `a_out <= a_in` (forwards `INT8` activations left → right).
* **Vertical Partial-Sum Accumulation:** `psum_out <= psum_in + (a_in * w_reg)` (accumulates in `INT32` top → bottom to prevent overflow).

### 2. Top-Level Mesh (`rtl/systolic_array_4x4.v`)
Instantiates 16 `pe_cell` modules arranged in a `4×4` grid:
* Left boundary receives **skewed activations** (`A[i][r]` where `i = t - r`, staggered by 1 cycle per row).
* Top boundary initializes partial sums to `0`.
* Bottom boundary streams out final `INT32` results (`psum_out_0 .. psum_out_3`).

### 3. Dataflow & Timing
* **Fill latency:** `N - 1 = 3` cycles before the first valid result exits the bottom row.
* **Result capture:** Valid output for row `row_idx`, column `c` appears at cycle `t = row_idx + c + (N - 1)`.
* **Total compute cycles:** `3N - 2 = 10` cycles after weight load (testbench streams for `12` cycles to capture the full drain).

---

## Performance Comparison (`4×4` INT8 Matrix Multiply)

| Metric | Sequential CPU (Baseline) | 4×4 Systolic Array (This Project) |
| :--- | :---: | :---: |
| **Compute Complexity** | `N³` = `64` sequential steps | `3N - 2` = `10` pipeline cycles |
| **Parallelism** | `1` MAC / cycle | Up to `16` MACs / cycle |
| **Weight Reuse** | Re-fetched from memory repeatedly | Loaded once, held stationary in PE |
| **Precision** | `INT8 × INT8 → INT32` | `INT8 × INT8 → INT32` |
| **Cycle Reduction** | Baseline (`1×`) | **`6.4×` fewer cycles** |

---

## Verification Methodology & Results

To verify both functional correctness and cycle-accurate behavior without requiring an FPGA board, the design uses a two-layer verification flow:
1. **RTL Simulation (`Icarus Verilog` + `GTKWave`):** Drives reset, loads weights, streams skewed activations, prints outputs, and dumps `systolic_wave.vcd` for timing inspection.
2. **C++ Co-Simulation Scoreboard (`sw/cosim_runner.cpp`):** Compares a cycle-accurate software model of the RTL against a golden reference (`sw/golden_matmul.cpp`) across **104 test cases** (4 edge cases + 100 randomized signed `INT8` matrices), exporting traces to `web/results.json` and `web/results.js`.

**Result:** `104/104` tests **PASS** with zero mismatches.

### Terminal Outputs

| Verilog RTL Terminal Output | C++ Co-Sim Scoreboard |
| :---: | :---: |
| ![Verilog Terminal Output](docs/termi_verilog.png) | ![C++ Co-Sim Scoreboard](docs/termi_c.png) |

### GTKWave Timing Diagram

![GTKWave Timing Diagram](docs/gtkwave.png)

---

## How to Run

**Requirements:** `g++` (C++17), Icarus Verilog (`iverilog`, `vvp`) and GTKWave. Run all commands from the repository root.

```bash
# 1. C++ co-simulation scoreboard (also exports web/results.json and web/results.js)
g++ -std=c++17 sw/cosim_runner.cpp -o sw/cosim
./sw/cosim

# 2. Verilog RTL simulation
iverilog -o sim.out rtl/pe_cell.v rtl/systolic_array_4x4.v tb/tb_systolic_array.v
vvp sim.out

# 3. Waveform
gtkwave systolic_wave.vcd
```

On Windows PowerShell, build and run the scoreboard with `g++ -std=c++17 sw\cosim_runner.cpp -o sw\cosim.exe; .\sw\cosim.exe`.

Then open `web/index.html` in a browser. An internet connection is needed to load Three.js and the fonts.

---

## Web Visualizer Features

* **Matrix editor:** edit `A` and `W` (signed `INT8`), randomize them, pick a test vector, or switch between `2×2`, `3×3` and `4×4`.
* **Sequential CPU view:** play or step through each multiply-accumulate and count memory fetches.
* **3D systolic array:** play, step or scrub through cycles, orbit and zoom, and watch activations and partial sums move between PEs.
* **PE inspector:** select any PE to see its arithmetic and change its weight live.
* **Also included:** dataflow flowchart, algorithm breakdown, source code viewer and verification screenshots.

The simulated times shown in the visualizer (1 ms per step or cycle) are for illustration, not measured hardware performance.

---

## Repository Structure

```text
systolic-array-4x4-cosim/
├── docs/
│   ├── gtkwave.png              # GTKWave timing waveform screenshot
│   ├── termi_c.png              # C++ co-simulation scoreboard output (104/104 PASS)
│   └── termi_verilog.png        # Icarus Verilog simulation terminal output
├── rtl/
│   ├── pe_cell.v                # Single weight-stationary INT8xINT8->INT32 PE
│   └── systolic_array_4x4.v     # Top-level 4x4 PE mesh
├── sw/
│   ├── golden_matmul.cpp        # Golden reference matrix multiplier
│   └── cosim_runner.cpp         # Cycle-accurate C++ co-sim scoreboard & JSON exporter
├── tb/
│   └── tb_systolic_array.v      # Icarus Verilog testbench (dumps systolic_wave.vcd)
├── web/
│   ├── index.html               # Self-contained 3D Three.js visualizer
│   ├── results.js               # Exported co-sim trace for web UI
│   └── results.json             # Raw JSON co-sim results
└── README.md
```

---

## Applications

Systolic arrays perform the dense matrix multiplications at the heart of neural networks. Google's TPU is the best-known example, and the same idea suits edge CNN accelerators for vision workloads.

---

## Author

Built by **Anubhav**.
