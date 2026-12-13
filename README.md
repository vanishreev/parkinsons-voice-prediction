# Parkinson’s disease classification from voice features

A team project comparing **9 penalized linear classifiers** on repeated voice recordings, with participants kept together throughout splitting and cross-validation.

**Portfolio owner:** Vanishree Venkatachalapathy

- [Data preparation](03_code/prepdata.qmd) · [Exploratory analysis](03_code/eda.qmd) · [Modeling and evaluation](03_code/modeling.qmd)

## Problem and data

The project investigates how well voice features distinguish participants with Parkinson’s disease from healthy controls, how different penalties select features, and how the classification cut-off changes the two types of error.

The [UCI Parkinson’s Disease Classification dataset](https://doi.org/10.24432/C5MS4X) contains **756 recordings from 252 participants**, with 3 sustained-vowel recordings per person. The analysis distinguishes 752 voice features from participant ID, gender, and class. A training-only numerical-zero filter removes 35 features, leaving **717 predictors**.

The participant split contains **165 training participants** (123 with Parkinson’s disease and 42 controls) and **87 test participants** (65 with Parkinson’s disease and 22 controls). All 3 recordings from a participant stay together. Predictions from the recordings are averaged to obtain participant-level probabilities.

## Methods

- Five outer folds and five inner folds, with the outer division repeated 3 times. Splits are stratified by class and gender and grouped by participant.
- Feature standardization is estimated from the fitting recordings within the modeling splits.
- Comparison of ridge, lasso, adaptive lasso, group lasso, adaptive group lasso, elastic net, adaptive elastic net with a ridge start, adaptive elastic net with an elastic-net start, and linear SVM.
- Comparison of class weights with class-by-gender weights, and the minimum-error rule with the one-standard-error rule.
- Balanced error is the average of the error among controls and the error among participants with Parkinson’s disease. This prevents the larger Parkinson’s group from dominating the score.
- A separate cut-off analysis examines the trade-off between missing Parkinson’s cases and incorrectly flagging controls.

The final model is an **adaptive elastic net with a ridge start**, class-by-gender weights, and the minimum rule. It retains **63 of 717 features**, with **alpha = 0.75**, adaptive power **1**, penalty approximately **0.0186**, and a participant-level cut-off of **0.35**.

## Reported test results

These are the completed project's reported results; publishing the repository did not rerun the models.

| Measure | Result at cut-off 0.35 |
|---|---:|
| Test participants | 87 |
| Overall accuracy | 82.8% |
| Balanced accuracy | 71.9% |
| Balanced error | 28.1% |
| ROC AUC | 0.849 |
| Parkinson’s participants correctly classified | 61/65 |
| Controls correctly classified | 11/22 |
| Selected voice features | 63 |

At this cut-off, the model misses 4 of 65 participants with Parkinson’s disease but labels 11 of 22 controls as Parkinson’s disease. Reducing the cut-off from 0.50 to 0.35 reduces missed cases at the cost of more false positives. The leading models were close in cross-validation, making the choice of cut-off an important part of interpreting the result.

## Repository contents

```text
.
├── README.md
├── _quarto.yml
├── renv.lock
├── .Rprofile
├── .gitignore
├── .gitattributes
├── .renvignore
├── renv/activate.R
├── scripts/check-project.R
├── 02_data/README.md
└── 03_code/
    ├── prepdata.qmd
    ├── eda.qmd
    ├── modeling.qmd
    └── explore_pca.R
```

The local working folder also contains the original data, caches, drafts, notes, and saved R sessions. They have not been moved or deleted; Git ignores them. The older root-level `modeling.qmd` is excluded. The final modeling source is `03_code/modeling.qmd`.

## Reproduce the project

The dependency snapshot records **R 4.5.2** and the installed R package versions. Quarto **1.8.27** was available when the repository was prepared. A restore in a fresh environment has not been tested as part of publication.

1. Install [R](https://cran.r-project.org/) and [Quarto](https://quarto.org/docs/get-started/).
2. From the repository root, install `renv` if needed and restore the recorded packages:

   ```sh
   Rscript --vanilla -e 'install.packages("renv", repos = "https://cloud.r-project.org")'
   Rscript --vanilla -e 'renv::restore(prompt = FALSE)'
   ```

3. Download the original dataset and put `pd_speech_features.csv` in `02_data/raw/`. Keep its 2 header rows. See [data provenance and setup](02_data/README.md).
4. Check package availability, source syntax, and the input path without fitting models:

   ```sh
   Rscript scripts/check-project.R
   ```

5. Run the complete analysis in the documented order:

   ```sh
   quarto render
   ```

The project configuration renders preparation, EDA, then modeling. Each source runs from its own directory, preserving the existing relative paths. Preparation writes `02_data/processed/`; modeling writes `04_results/models/`; rendered documents go to `_rendered/`. These generated folders are excluded from Git.

Model searches can take substantial time. The modeling source reuses its saved RDS results when they exist; a clean clone generates those results from the source. Merely opening the repository or running the setup check does not fit or score a model. The final test evaluation runs only as part of deliberately rendering the modeling document.

`03_code/explore_pca.R` is an optional, training-only exploratory analysis. Run it from `03_code/` after preparation. It reports multiple component counts without inner-fold selection, so its best observed result should not be treated as equivalent to the main nested-CV comparisons.

## Limitations

Only 22 controls appear in the test split, making their error estimate imprecise. The cut-off was selected after examining the outer-CV trade-offs, so its development scores should be interpreted in that context. All recordings come from one clinic and one sustained-vowel task. These are research classification results; diagnostic or screening performance in clinical practice has not been established.

## Contributions and attribution

Both team members contributed equally and made the main decisions jointly. Vanishree led data auditing and preparation, participant-level splitting and folds, EDA, and the problem/data sections. The other team member led nested model comparison, cut-off analysis, final fitting and evaluation, and the methods/results sections. Both reviewed the code and edited the report.

Dataset: Sakar, C., Serbes, G., Gunduz, A., Nizam, H., and Sakar, B. (2018). *Parkinson’s Disease Classification*. UCI Machine Learning Repository. [DOI](https://doi.org/10.24432/C5MS4X). UCI lists the dataset under [CC BY 4.0](https://archive.ics.uci.edu/dataset/470/parkinson+s+disease+classification). No repository-wide software license has been selected.
