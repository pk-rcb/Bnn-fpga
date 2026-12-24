# Original GAS 64–32 designs

The GAS dataset (19 numerical input features, 10 output classes) was the
first proof of concept. The 19 → 64 → 32 → 10 network was implemented first
as a combinational datapath and then as a layer-wise registered datapath.
These are historical, GAS-specific implementations, not the final tiled
accelerator in [../rtl](../rtl/).

| Version | Synthesizable top | Full dataset simulation top |
|---|---|---|
| V1_Combinational | dataset_evaluation_top | tb_dataset_evaluation_top |
| V2_Pipelined | dataset_evaluation_top_pipelined | tb_dataset_evaluation_top_pipelined |

Both target the original ZCU104 device (xczu7ev-ffvc1156-2-e), with the
original 100 MHz clock constraint. V2 retains both the original and
pipelined source modules, as in its Vivado archive. Only the selected top
and its instantiated modules are synthesized.

## Folder contents

Each version contains original, unmodified files extracted from the supplied
Vivado project archive:

- `rtl/`: FC layers, Argmax, parameter memory, controller, datapath, core
  top, dataset controller and dataset evaluation top.
- `tb/`: unit-level and end-to-end Verilog testbenches.
- `constraints/`: original clock XDC.
- `ip/`: eight Block Memory Generator XCI files for the six parameter
  memories and the two test-data memories.
- `parameters/`: eight original COE files and the archived golden prediction
  MEM for reference. This is derived test data, not the raw training CSVs.
- `project_template.xpr`: original Vivado project settings with machine-local
  project path and compiled-library directory replaced.
- `source_manifest.json`: original source paths and SHA-256 hashes.

[V2 reports](V2_Pipelined/reports/) preserves the original V2 synthesis,
implementation, timing, utilization, routing and DRC reports. No Vivado
runs, generated netlists, implementation checkpoints, caches, bitstreams,
Vitis software or raw CSV datasets are included.

## Recreate a project

Run from the repository root (Python 3 standard library only):

```bash
python HARDWARE/GAS_Reference/restore_project.py V1_Combinational
python HARDWARE/GAS_Reference/restore_project.py V2_Pipelined
```

The script creates a fresh ignored directory under `HARDWARE/GAS_Reference/build/`
with the original Vivado `.srcs` hierarchy and relocates the original project
settings. The existing exact XCI file references then resolve to the matching
COE files in the original relative paths. It refuses to overwrite an existing
build directory; use `--output` to choose a new location.

Open the printed `.xpr` in Vivado 2026.2 with Zynq UltraScale+ device support.
If needed, install the ZCU104 board files, regenerate the Block Memory
Generator IP output products and reset old synthesis/implementation runs.
Choose the corresponding full dataset simulation top above and run the
behavioral simulation. Review the testbench console output. For synthesis
and implementation, use the corresponding design top and original XDC.
These are internal timing experiments, not board-pin-constrained bitstreams.

The reconstructed project paths, original source hashes, ROM initializers
and IP configuration references were checked at packaging. Vivado was not
available for fresh simulation or implementation in this environment.
The included historical reports are the original evidence, not newly generated reports.

## Relationship to the final benchmark

- Same GAS 64–32 trained model and test vectors, different hardware organization.
- V1/V2 have explicit GAS-specific datapath, controller and layer modules.
- The final BNN benchmark uses generalized tiled computation with its own
  independent 32-configuration archived results.
- Do not mix historical V1/V2 timing/resource reports with the tiled
  accelerator results.
- The original GAS checkpoints are in
  [SOFTWARE/models/gas/64-32](../../SOFTWARE/models/gas/64-32/).
