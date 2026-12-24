# Original GAS 64–32 checkpoints

- `best_gas_bnn_epoch33.pt`: preserved original training checkpoint (epoch 33).
- `GAS_BNN_verified.pth`: preserved verified model checkpoint, used by the CPU benchmark.
- `metrics.json`, `predictions.npz`: original archived benchmark metrics and predictions.

Both supplied checkpoint model state dictionaries have the same 14 tensors.
A NumPy reconstruction of the binarized forward pass from each checkpoint,
using the saved preprocessed full test set, produced 1,077 correct of 1,107
(97.28997%) and zero differences from archived reference predictions.
This check did not run PyTorch itself (not installed in the packaging
environment). Original integer parameters and golden vectors remain under
`HARDWARE/parameters/gas/64-32`. Do not retrain or replace the frozen baseline
when reproducing the reported comparison.
