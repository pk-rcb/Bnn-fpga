# Design and Performance Evaluation of Binarized Neural Networks on FPGA

FPGA Station internship project, December 2026.

A parameterized Binarized Neural Network inference accelerator for eight datasets and four fully connected hidden-layer configurations: 64–32, 128, 256 and 256–128. The common RTL uses signed first-layer accumulation, binary weights and hidden activations, folded batch-normalization thresholds, XNOR/popcount in subsequent layers, and argmax classification.

## Repository structure

| Folder | Contents |
|---|---|
| [SOFTWARE](SOFTWARE/) | PyTorch training and dataset audit notebooks, conversion/verification and CPU benchmark scripts, saved checkpoints and trained parameters, dataset metadata and download instructions |
| [HARDWARE](HARDWARE/) | Common Verilog core, [32 named Verilog configurations](HARDWARE/configurations/), SystemVerilog testbench, XDC constraints, Vivado scripts, all 32 sets of COE/MEM files and golden vectors; [original GAS V1/V2](HARDWARE/GAS_Reference/) |
| [RESULTS](RESULTS/) | Consolidated benchmark results, supporting result CSVs for analysis, figures and selected original Vivado reports in one ZIP |
| [Internship report draft](Internship_Report_DRAFT.pdf) | Preliminary report; replace with the approved final PDF before submission |

The [original GAS V1 combinational and V2 pipelined prototypes](HARDWARE/GAS_Reference/) are preserved as source-only historical designs, including their original ROM IP definitions, constraints, testbenches and V2 reports. Their hardware results are separate from the final 32-configuration tiled benchmark. Exploratory V3 Zynq/Vitis work is excluded. The preserved GAS 64–32 integer baseline is included in HARDWARE/parameters/baseline. The main benchmark does not depend on the historical projects.

## Results

- 32 configurations, all independently verified by full RTL simulation.
- 292,144 model/test pairs; zero integer Python–RTL prediction mismatches.
- 5 class differences against the original archived PyTorch predictions (99.9983% pooled agreement).
- 32 routed configurations meeting internal timing at the 100 MHz target on xczu7ev-ffvc1156-2-e.
- 32 audited Vivado vectorless power estimates, medium confidence.

See [complete results](RESULTS/benchmark_complete.csv) for per-configuration software/RTL accuracy, CPU/core inference latency, LUTs, FFs, CLBs, BRAM tiles, DSPs, timing and estimated power.

![Accuracy comparison](RESULTS/figures/01_accuracy.png)
![Latency comparison](RESULTS/figures/02_latency.png)

Hardware latency is derived from verified RTL cycle counts at the implemented target clock, not measured on a physical board. CPU latency is a separately measured single-thread, batch-1 preprocessed inference benchmark on AMD EPYC 7B12. Power is post-route vectorless estimated on-chip power, not measured board power. Five power runs used the documented 1.01 rather than 1.0 start-probability numerator to satisfy Vivado's activity consistency rule. The script replays those cases.

## Datasets and training

| Dataset | Samples | Features | Classes |
|---|---:|---:|---:|
| GAS | 5,531 | 19 | 10 |
| bcdata | 569 | 30 | 2 |
| digits | 1,797 | 64 | 10 |
| sonar | 208 | 60 | 2 |
| statlog_heart | 270 | 13 | 2 |
| titanic | 891 | 7 | 2 |
| UCIHAR | 10,299 | 561 | 6 |
| MPJA_HAD | 345,600 | 34 | 6 |

Raw CSVs are not included. **[Download the datasets from Google Drive](https://drive.google.com/drive/folders/126yEYNmUm800uCLty8qTvcnNgqz-000g?usp=sharing)** and follow the [dataset setup instructions](SOFTWARE/datasets/README.md). Saved train protocol metadata, checkpoints and numerical parameters are in SOFTWARE/models; raw inputs for retraining must be obtained separately. The archived GAS 64–32 model is not retrained as part of this benchmark; both original training and verified checkpoints are now included in [SOFTWARE/models/gas/64-32](SOFTWARE/models/gas/64-32/), alongside the frozen integer parameters and golden vectors in HARDWARE. Data provenance and permission to share derived test/validation arrays must be confirmed before public release.

The [training notebook](SOFTWARE/bnn_training.ipynb) fits normalization and learns binary weights (straight-through estimator), using Adam, a 100-epoch maximum and early stopping; GAS retains the legacy training-pool preprocessing, while other datasets fit on actual training subsets. Row-level HAR splits cannot establish subject-independent performance. Configure the project root if running notebooks in Colab. The original metadata records exact source hashes, versions and model-specific metrics.

## Reproduce the benchmark

### Setup

With Python 3.10+:
```bash
python -m pip install numpy
```

To run training notebooks, CPU benchmark and figures, also install:
```bash
python -m pip install -r SOFTWARE/requirements.txt
```

### 1. Verify/rebuild saved integer exports (no retraining required)

Run from repository root:
```bash
python SOFTWARE/verify_integer_export.py HARDWARE/parameters
python SOFTWARE/convert_bnn_integer.py --training SOFTWARE/models --output reproduced/parameters --baseline-coe HARDWARE/parameters/baseline/GAS_BNN_COE.zip --baseline-golden HARDWARE/parameters/baseline/GAS_golden_test_vectors.npz
```

Rebuilding requires a new/empty output directory. Original exports are untouched. The integer verifier compares packed files and NPZ data and spot-checks signed integer math.

### 2. Generate and simulate RTL

Load Vivado 2026.2 settings in the shell, e.g. on Windows:
```bat
call "C:\AMDDesignTools\2026.2\Vivado\settings64.bat"
```

Then from project root:
```bash
cd HARDWARE
python scripts/generate_cases.py --samples 8
python scripts/check_generated_cases.py
python scripts/run_all.py sim --dataset gas --architecture 64-32
python scripts/generate_cases.py --samples 0
python scripts/run_all.py sim
```

The first pilot uses 8 samples and checks 89 cycles. The automated flow generates location-specific wrappers in the ignored `HARDWARE/generated` directory. For direct reuse, the repository also includes all 32 individually named, portable Verilog tops in [HARDWARE/configurations](HARDWARE/configurations/) with their corresponding packed tile ROMs in `HARDWARE/parameters/<dataset>/<architecture>/tiles`. Regenerate these portable sources from the repository root with `python HARDWARE/scripts/export_configurations.py`. See the configuration README for manual use. Full MPJA_HAD simulation may take substantial time. The software tiling check is separate from HDL simulation.

### 3. Implementation and power

Still inside HARDWARE:
```bash
python scripts/run_all.py impl
python scripts/collect_results.py
python scripts/run_power_all.py
```

New reports are under HARDWARE/reports and HARDWARE/power_reports. Review route status and setup/hold/pulse slack, and compare utilization between implementation and power runs. Use --skip-completed only with unchanged settings when resuming.

### 4. CPU benchmark

From repository root:
```bash
python SOFTWARE/benchmark_cpu.py --training-root SOFTWARE/models --dataset gas --architecture 128 --output reproduced/cpu_pilot.csv
```

To remeasure GAS 64–32 using the original supplied checkpoint:

```bash
python SOFTWARE/benchmark_cpu.py --training-root SOFTWARE/models --dataset gas --architecture 64-32 --gas-checkpoint SOFTWARE/models/gas/64-32/GAS_BNN_verified.pth --output reproduced/cpu_gas.csv
```

For all cases, use `--dataset all --architecture all` with the same checkpoint. The archived complete CPU timing results are already available in RESULTS.

### 5. Archived result reproduction

From project root:
```bash
python RESULTS/build_analysis.py RESULTS/benchmark_hardware_results.csv HARDWARE/parameters/quantization_results.csv RESULTS/Vivado_Reports.zip reproduced/analysis
python RESULTS/merge_metrics.py
```

The selected original implementation/power reports are bundled in [Vivado_Reports.zip](RESULTS/Vivado_Reports.zip); analysis scripts read them directly. They include full RTL passes, routed timing/utilization, DRC, routing status, power reports and power-run assumptions. Fresh runs write separately and cannot silently reuse archived PASS markers. The consolidated output is reproduced/benchmark_complete.csv.

## Package check

After relocating to these three folders, verification again passed 32 configurations, 292,144 prediction memory records and 592 file/array checks. All 448 rebuilt MEM/COE files matched the archives byte-for-byte; software tiling matched 256 reference records across 32 configurations. Both result analysis tables matched their original values. Vivado itself was not rerun in the packaging environment; archived original Vivado reports provide the hardware evidence. The restored historical source and ROM dependencies were checked separately; see GAS_Reference. Both recovered checkpoint state dictionaries were identical and reproduced all 1,107 archived GAS predictions in a NumPy forward-pass check.

## Before submitting

Replace the draft PDF with the final report; verify that reviewers can access the linked Google Drive folder; confirm dataset sharing rights and assigned FPGA Station project folder name. Use the official [FPGA Station](https://github.com/koushikkalyani/FPGA-station) contribution guide to fork, add the project under Project-depot, commit and open a PR.
