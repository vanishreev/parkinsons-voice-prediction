# Data provenance and local setup

The project uses the [UCI Parkinson’s Disease Classification dataset](https://archive.ics.uci.edu/dataset/470/parkinson+s+disease+classification), DOI [10.24432/C5MS4X](https://doi.org/10.24432/C5MS4X), by Sakar, Serbes, Gunduz, Nizam, and Sakar (2018). UCI lists it under CC BY 4.0. Dataset attribution is retained here; raw and processed records are not included in this repository.

1. Download the original dataset archive from UCI and extract `pd_speech_features.csv`.
2. Put the CSV in `02_data/raw/`, creating that directory if needed.
3. Keep the original 2 header rows: feature-family labels followed by column names. The preparation code expects this layout; an API export with a different header structure is not a direct substitute.
4. Render `03_code/prepdata.qmd` first. It creates the training/test recordings, feature dictionary, and shared folds under `02_data/processed/`.

The supplied raw CSV has SHA-256:

```text
9495d1100beaa24005ea951d4b6588186091de4c21cc45009b027f38f699b8ab
```

The analysis expects 756 recordings, 755 source columns, 252 participants, and 752 voice features. Participant ID, gender, and class are separate from the voice-feature count. The fixed split and folds use the seeds documented in `03_code/prepdata.qmd`.

`02_data/raw/` and `02_data/processed/` are ignored by Git and stay local. No raw or processed record files are uploaded by the project setup.
