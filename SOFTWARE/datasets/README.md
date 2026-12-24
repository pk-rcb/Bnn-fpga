# Datasets (Google Drive)

**Dataset download:** [Download the eight source datasets from Google Drive](https://drive.google.com/drive/folders/126yEYNmUm800uCLty8qTvcnNgqz-000g?usp=sharing).

Download the eight original CSV files into this folder. Expected names, dimensions and SHA-256 checksums are in [dataset_metadata.csv](dataset_metadata.csv). Each CSV contains numeric feature columns 0 through features-1 followed by label. The raw CSVs are intentionally not tracked; the notebooks use them for training only. The saved models and golden vectors are sufficient for verification of the hardware benchmark without raw data. Confirm permission to redistribute the derived vectors before publishing this repository.

Where identically named public datasets differ from the internship CSVs, use the exact version referenced in the metadata. The dataset audit notebook checks shape, labels and missing values. The unified training notebook documents the split and preprocessing protocol.
