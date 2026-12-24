# Dataset-specific Verilog top modules

This directory contains the 32 ready-to-select top modules for the eight datasets
and four model sizes. Each top fixes the exact dimensions, precision, and ROM
initialization files used in the benchmark. Inference logic is shared in
[`bnn_benchmark_core.v`](../rtl/bnn_benchmark_core.v) and
[`bnn_tiled_layer.v`](../rtl/bnn_tiled_layer.v); there are no duplicated layer
implementations.

Each dataset directory contains:

| File | Hidden layers |
|---|---|
| `bnn_64_32.v` | 64, 32 |
| `bnn_128.v` | 128 |
| `bnn_256.v` | 256 |
| `bnn_256_128.v` | 256, 128 |

The module name is `bnn_<lowercase_dataset>_<model_size_with_underscores>`.
For example, `gas/bnn_64_32.v` defines `bnn_gas_64_32`, and
`MPJA_HAD/bnn_256_128.v` defines `bnn_mpja_had_256_128`.

## Use a configuration

Select **one** configuration as the top, together with both files in
`HARDWARE/rtl`. The corresponding packed weight and parameter memories are
included under `HARDWARE/parameters/<dataset>/<architecture>/tiles`.
These are the exact tiled versions of the original neuron-wise MEM exports;
the original MEM and COE files remain available unchanged.

The default ROM_DIR paths are relative to the tool working directory, which
must be HARDWARE. Alternatively override the top's ROM_DIR parameter with
the absolute path to its tiles directory. For example, in a Vivado Tcl console
(new non-project session):

```tcl
cd /path/to/BNN_FPGA_Benchmark/HARDWARE
read_verilog [list rtl/bnn_tiled_layer.v rtl/bnn_benchmark_core.v configurations/gas/bnn_64_32.v]
read_xdc constraints/bnn_clk.xdc
synth_design -top bnn_gas_64_32 -part xczu7ev-ffvc1156-2-e -mode out_of_context
```

For the original automated testbench, simulation, implementation and power
workflow, continue using the commands in the root README. That flow generates
a location-specific `bnn_configured_top` and testbench in the ignored
`HARDWARE/generated` directory; it does not require these alternate named tops.

## Regenerate

From repository root:

```bash
python HARDWARE/scripts/export_configurations.py
```

Only these configuration wrappers and derived tile ROMs are generated; the
exporter uses the same generator and parameters as the original benchmark.
The portable tops were checked against the original generated tops and ROMs
during packaging, but were not separately rerun in Vivado.
