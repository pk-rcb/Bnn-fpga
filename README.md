# Design and Performance Evaluation of Binarized Neural Networks on FPGA

**FPGA Station Internship · December 2026**

This project investigates how Binarized Neural Networks (BNNs) can be mapped onto FPGA hardware and how different network sizes affect classification accuracy, inference latency, resource utilization and power. Starting with a GAS-specific combinational accelerator, the design evolved into a layer-wise pipelined implementation and finally a parameterized, tiled accelerator benchmarked across **eight datasets and four fully connected architectures (32 configurations)**.

The project connects PyTorch training, fixed-point conversion, Verilog design, functional verification, Vivado implementation and comparative performance analysis. The reported hardware results are obtained from RTL simulation and post-route Vivado analysis, not physical board measurements.

**Start here:** [Repository structure](#repository-structure) · [Design evolution](#design-evolution) · [Reproduction guide](#reproduction-guide) · [Results](#results)

## Design evolution

| Stage | Design | Purpose and outcome |
| --- | --- | --- |
| 1. Software reference | GAS BNN, 19 → 64 → 32 → 10 | Train the network, verify binary weights and activations, and export a frozen integer reference. |
| 2. V1 — Combinational | GAS-specific parallel FC datapath | Establish correct layer computations, Argmax, parameter loading and end-to-end classification. |
| 3. V2 — Pipelined | Register the outputs of successive FC layers | Break the long combinational network path into stages; one sample is in flight at a time. |
| 4. Generalized accelerator | Parameterized, tiled and partially parallel BNN | Reuse arithmetic across neuron groups and feature tiles instead of fully unrolling larger networks. |
| 5. Batch benchmarking | Independent Vivado runs for 32 configurations | Automate simulation, synthesis, placement and routing, power estimation and report collection. |

The original [V1 combinational](HARDWARE/GAS_Reference/V1_Combinational/) and [V2 pipelined](HARDWARE/GAS_Reference/V2_Pipelined/) designs preserve the separate FC, datapath, controller, Argmax and parameter-memory modules, testbenches, COE files and ROM IP definitions. The original [V2 reports](HARDWARE/GAS_Reference/V2_Pipelined/reports/) are retained as development evidence. Their timing and resource figures must not be mixed with those of the final tiled accelerator.

### Final inference architecture

```text
CSV dataset → preprocessing → BNN training → integer parameter export
                                                   │
                   ┌───────────────────────────────┘
                   ▼
     16-bit fixed-point input
                   │
                   ▼
     FC1: signed add/subtract → threshold → binary activation
                   │
                   ▼
     Optional FC2: XNOR/popcount → threshold → binary activation
                   │
                   ▼
     Output FC: binary dot product + fixed-point bias
                   │
                   ▼
     Argmax → predicted class
```

- Binary weights and hidden activations are represented by −1 and +1; batch normalization and sign activation are folded into integer threshold comparisons.
- The first layer accepts 16-bit numerical features, whereas subsequent layers use binary activations.
- The architecture uses eight parallel neuron-processing lanes and tiles of 16 numerical or 32 binary input features. Registered ROM access, balanced adder trees and accumulation reuse hardware across tiles.
- [bnn_benchmark_core.v](HARDWARE/rtl/bnn_benchmark_core.v) implements network control, layer connections and Argmax; [bnn_tiled_layer.v](HARDWARE/rtl/bnn_tiled_layer.v) implements the shared layer datapath, local FSM and ROMs.
- Each of the 32 [configuration tops](HARDWARE/configurations/) fixes its own network dimensions, precision and trained ROM data. Batch benchmarking runs these designs separately; it does not instantiate 32 networks on a single device.

## Datasets and models

All eight datasets are evaluated using the fully connected hidden-layer sizes **64–32, 128, 256 and 256–128**. Input and output dimensions are dataset-specific.

| Dataset | Samples | Features | Classes |
| --- | ---: | ---: | ---: |
| bcdata | 569 | 30 | 2 |
| digits | 1,797 | 64 | 10 |
| gas | 5,531 | 19 | 10 |
| MPJA_HAD | 345,600 | 34 | 6 |
| sonar | 208 | 60 | 2 |
| statlog_heart | 270 | 13 | 2 |
| titanic | 891 | 7 | 2 |
| ucihar | 10,299 | 561 | 6 |

**[Download datasets from Google Drive](https://drive.google.com/drive/folders/126yEYNmUm800uCLty8qTvcnNgqz-000g?usp=sharing).** Raw CSVs are not committed. See [dataset setup](SOFTWARE/datasets/README.md) for names and checksums.

The training protocol uses Adam (learning rate 0.001), a 100-epoch maximum, early stopping (patience 15), seed 42, a 20% test split and validation on 15% of the remaining training pool. Batch size is 64, or 1024 for MPJA_HAD. The original GAS 64–32 checkpoint (best epoch 33) is preserved, not retrained; it retains its legacy split/preprocessing protocol. See the [training notebook](SOFTWARE/bnn_training.ipynb) and per-model metadata for the exact settings.

## Repository structure

```text
BNN_FPGA_Benchmark/
├── SOFTWARE/
│   ├── datasets/               # Dataset download instructions and metadata
│   ├── models/                 # Trained checkpoints, predictions and metrics
│   ├── dataset_audit.ipynb
│   ├── bnn_training.ipynb
│   ├── convert_bnn_integer.py
│   ├── verify_integer_export.py
│   ├── benchmark_cpu.py
│   └── requirements.txt
├── HARDWARE/
│   ├── rtl/                    # Shared tiled layer and network core
│   ├── configurations/         # Four individual Verilog tops per dataset
│   ├── parameters/             # COE/MEM, tile ROMs and golden references
│   ├── tb/                     # Self-checking SystemVerilog testbench
│   ├── constraints/            # 100 MHz clock constraint
│   ├── scripts/                # Python/Tcl batch experiment automation
│   └── GAS_Reference/
│       ├── V1_Combinational/
│       ├── V2_Pipelined/
│       └── restore_project.py
├── RESULTS/                    # Tables, plots and original Vivado reports
├── Internship_Report_DRAFT.pdf
├── README.md
└── .gitignore
```

**Key entry points:** [trained models](SOFTWARE/models/) · [original GAS checkpoints](SOFTWARE/models/gas/64-32/) · [integer parameters and golden data](HARDWARE/parameters/) · [self-checking testbench](HARDWARE/tb/tb_bnn_benchmark.sv) · [batch scripts](HARDWARE/scripts/) · [historical GAS designs](HARDWARE/GAS_Reference/) · [original Vivado evidence](RESULTS/Vivado_Reports.zip)

## Reproduction guide

### 1. Environment

- Python 3.10 or later, NumPy, PyTorch, scikit-learn and Jupyter.
- Vivado 2026.2 with Zynq UltraScale+ device support; target **xczu7ev-ffvc1156-2-e (ZCU104)** and 100 MHz clock.
- A physical FPGA is not required for simulation or out-of-context implementation.

Run commands from the repository root unless stated otherwise:

```bash
python -m pip install -r SOFTWARE/requirements.txt
```

On Windows, load the Vivado environment in Command Prompt (adjust the installation path if necessary):

```bat
call "C:\AMDDesignTools\2026.2\Vivado\settings64.bat"
```

### 2. Software training (optional)

To verify the archived benchmark, skip retraining: the trusted checkpoints and exported parameters are already included.

To recreate training, download the CSVs into `SOFTWARE/datasets/` and run the audit notebook followed by the training notebook. Set `BNN_PROJECT_ROOT` to the repository path when running outside the root or SOFTWARE folder. In the training configuration cell, set `RUN_DATASETS = ALL_DATASETS.copy()` to train all cases. The notebook imports the original GAS 64–32 baseline and writes new outputs under `reproduced/training_v1/`.

### 3. Integer parameter conversion and verification

Verify the supplied integer exports:

```bash
python SOFTWARE/verify_integer_export.py HARDWARE/parameters
```

Rebuild the hardware-compatible export from the archived models, without overwriting the delivered memories:

```bash
python SOFTWARE/convert_bnn_integer.py --training SOFTWARE/models --output reproduced/parameters --baseline-coe HARDWARE/parameters/baseline/GAS_BNN_COE.zip --baseline-golden HARDWARE/parameters/baseline/GAS_golden_test_vectors.npz
```

Use a new/empty output directory. To convert newly trained models, point `--training` at `reproduced/training_v1` instead.

### 4. Recreate the initial GAS designs (V1/V2)

```bash
python HARDWARE/GAS_Reference/restore_project.py V1_Combinational
python HARDWARE/GAS_Reference/restore_project.py V2_Pipelined
```

Open the printed `.xpr` paths in Vivado. Recreate ROM IP output products and reset/re-run as required. The corresponding full-test simulation tops are `tb_dataset_evaluation_top` and `tb_dataset_evaluation_top_pipelined`; their design tops are `dataset_evaluation_top` and `dataset_evaluation_top_pipelined`. See the [historical design instructions](HARDWARE/GAS_Reference/README.md).

### 5. Generate and verify the final accelerator

Start with an eight-sample GAS 64–32 smoke test:

```bash
cd HARDWARE
python scripts/generate_cases.py --samples 8
python scripts/check_generated_cases.py
python scripts/run_all.py sim --dataset gas --architecture 64-32
```

The expected latency for this configuration is **89 clock cycles**. Then generate full test cases and automate all 32 runs:

```bash
python scripts/generate_cases.py --samples 0
python scripts/run_all.py sim
```

The testbench checks the hidden layers, output logits, predicted class, handshake and cycle latency against the integer Python references. Full MPJA_HAD simulation may take substantial time. The generated wrappers and build folders are ignored by Git; the portable named tops are separately included for manual inspection and use.

### 6. Batch implementation and power

Still in `HARDWARE/`:

```bash
python scripts/run_all.py impl
python scripts/collect_results.py
python scripts/run_power_all.py
```

These commands run synthesis, placement and routing, extract timing and resource utilization, and generate post-route vectorless power estimates. Fresh outputs appear under `reports/`, `power_reports/` and `logs/`. Inspect timing closure and routing status rather than treating the completion of implementation alone as a pass. Resume with `--skip-completed` on the batch run commands only when configurations and settings have not changed.

### 7. CPU latency and archived result analysis

Return to the repository root. Measure batch-1, single-thread CPU inference (all 32 cases):

```bash
python SOFTWARE/benchmark_cpu.py --training-root SOFTWARE/models --gas-checkpoint SOFTWARE/models/gas/64-32/GAS_BNN_verified.pth --output reproduced/cpu_latency.csv
```

To independently rebuild the **archived** tables and graphs:

```bash
python RESULTS/build_analysis.py RESULTS/benchmark_hardware_results.csv HARDWARE/parameters/quantization_results.csv RESULTS/Vivado_Reports.zip reproduced/analysis
python RESULTS/merge_metrics.py
```

Analysis writes to `reproduced/` and checks the archived source reports. It does not silently mix fresh runs with the archived experiment. CPU timing on another computer may differ; compare the execution methods as well as latency values.

## Results

| Benchmark metric | Result |
| --- | ---: |
| Fully simulated configurations | 32/32 |
| Total model/test pairs evaluated | 292,144 |
| Integer Python–RTL prediction agreement | 100% (zero mismatches) |
| Original PyTorch–RTL prediction agreement | 99.9983% (5 differences) |
| Routed configurations meeting 100 MHz internal timing | 32/32 |
| RTL core latency at 100 MHz | 0.76–14.87 µs |
| Post-route LUT utilization | 1,720–8,103 LUTs |
| Estimated total on-chip power | 0.603–0.789 W |

The GAS example illustrates how model size changes accuracy and hardware cost within the final tiled architecture:

| Hidden layers | Software / RTL accuracy (%) | Core cycles | Core latency (µs) | LUTs | BRAM tiles | Est. power (W) |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| 64–32 | 97.29 / 97.29 | 89 | 0.89 | 5,154 | 4.5 | 0.622 |
| 128 | 98.10 / 98.10 | 117 | 1.17 | 4,712 | 3.0 | 0.665 |
| 256 | 99.19 / 99.19 | 221 | 2.21 | 4,848 | 5.0 | 0.677 |
| 256–128 | 99.64 / 99.64 | 407 | 4.07 | 5,344 | 7.0 | 0.697 |

![Test accuracy across datasets](RESULTS/figures/01_accuracy.png)

![Inference latency at 100 MHz](RESULTS/figures/02_latency.png)

**[View the full 32-configuration comparison](RESULTS/benchmark_complete.csv)** — includes software and RTL accuracy, CPU and core latency, LUTs, CLBs, FFs, BRAM, DSPs, timing slack and estimated power. Additional [resource](RESULTS/figures/03_resources.png), [accuracy–latency](RESULTS/figures/04_accuracy_latency.png) and [timing](RESULTS/figures/05_timing.png) figures are available.

### Interpretation and scope

- Integer Python–RTL agreement is distinct from ground-truth accuracy and from the original PyTorch agreement. Quantization caused five prediction differences across all configurations.
- Hardware latency is verified RTL cycles divided by the 100 MHz target clock, not measured board or end-to-end transfer latency. CPU latency is separately measured on AMD EPYC 7B12 using preprocessed batch-1 inference.
- Power is a post-route vectorless **estimate**, with medium confidence, not board-measured consumption. Five cases used the documented adjusted start-probability assumption; see [power audit](RESULTS/power_audit.csv).
- The HAR splits are row-level, not subject-independent tests. Raw CSVs are linked externally; verify dataset permissions before redistributing derived vectors.
- The historical project restoration and additional portable Verilog wrappers were checked for source/parameter consistency; original Vivado reports, not new packaging-time Vivado runs, provide the hardware evidence.

## Conclusion

The project demonstrates a complete and reproducible path from trained BNN models to verified FPGA inference. The initial GAS experiments establish the foundation, while the parameterized tiled design makes systematic accuracy, latency, area and power comparisons across diverse datasets and model sizes practical. The complete benchmark, including the original hardware evidence and trained parameters, is preserved for independent evaluation.

---

*Developed as part of the FPGA Station internship. The accompanying internship report documents the methodology, architecture and results in greater detail.*
