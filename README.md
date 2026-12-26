# Longitudinal Symptom Networks in Cancer

Reproducibility materials for the study of symptom networks across six time periods before death. The repository contains the article PDF, supplied supplementary materials and figures, and a configurable R workflow.

## Article

**Full citation:** Mostajeran, S., Nasirzadeh, E., & Mohammadian, A. (2025). Longitudinal symptom network patterns in cancer patients during the end of life. *Scientific Reports, 15*, 45199. [https://doi.org/10.1038/s41598-025-29627-6](https://doi.org/10.1038/s41598-025-29627-6).

Please cite the published article when reusing the methods, figures, or findings. See [`CITATION.cff`](CITATION.cff) for machine-readable citation metadata.

## Repository contents

- [`R_Code.R`](R_Code.R): configurable analysis script. The original source covered Period 1 and contained machine-specific paths and unfinished object references. It has been refactored to run one or more periods from a user-supplied CSV or Excel file.
- [`Longitudinal symptom network.pdf`](Longitudinal%20symptom%20network.pdf): article PDF.
- [`Supplementary Methods.docx`](Supplementary%20Methods.docx), [`supplementary tables.docx`](supplementary%20tables.docx), and [`Supplementary Figures.docx`](Supplementary%20Figures.docx): supplied supplementary materials.
- [`Pictures/`](Pictures/): supplied period-specific network, centrality, and bootstrap figures for periods 1–6.

## Data availability and privacy

Patient-level data are not included. The analysis script expects a prepared dataset supplied by the user. The study describes 37 binary symptoms (coded S1–S37) and six time periods. The published supplementary methods describe visit aggregation and preprocessing; consult the article and supplements before preparing data. Do not upload patient-level or otherwise restricted data to this repository.

## Input format

Provide either a CSV or Excel workbook (`.xlsx` / `.xls`). Each row must represent one patient-period observation and each symptom column must contain binary `0`/`1` values. If a column named `period` is present, the script filters rows to the requested period. Numeric columns are treated as symptoms, so remove numeric identifiers and other numeric metadata before running. Missing symptom values must be resolved using a documented preprocessing policy before analysis.

The original supplementary methods report that missing symptom entries were replaced with zero in the study. This script deliberately stops on missing values so users make that preprocessing decision explicitly and document it.

## Requirements

R (4.1 or later recommended) and the packages `IsingFit`, `bootnet`, `qgraph`, `igraph`, `readxl`, and `RColorBrewer`.

Install packages in R:

```r
install.packages(c("IsingFit", "bootnet", "qgraph", "igraph", "readxl", "RColorBrewer"))
```

## Run

Run all six periods from a data file containing a `period` column:

```sh
Rscript R_Code.R --input path/to/prepared_data.csv --output results --periods T1,T2,T3,T4,T5,T6 --boots 1000 --cores 4
```

Run one period from a file already filtered to that period:

```sh
Rscript R_Code.R --input path/to/period1.xlsx --sheet R_data --output results --periods T1 --boots 1000 --cores 4
```

For a quick smoke run, set `--boots 20`. The output directory contains period-specific adjacency matrices, centrality and community tables, network, centrality, and community plots, edge-bootstrap tables, and centrality stability results. Bootstrap analyses can be computationally intensive; choose `--cores` according to the machine and R environment.

## Scope and reproducibility notes

The figures and supplementary materials supplied with this repository document results for all six periods. The submitted source script only contained a partial Period 1 workflow. This refactored script generalizes network estimation and bootstrap analysis to periods T1–T6; its outputs may differ from the published results if preprocessing, package versions, settings, or data differ. The script does not reconstruct the original patient-level dataset or claim exact reproduction of every figure in the article. Use the published article and supplementary materials as the authoritative description of the study.

## Attribution and reuse

If you use this repository, cite the article above. The article and its published materials are licensed under Creative Commons Attribution-NonCommercial-NoDerivatives 4.0 International. The article PDF, supplied figures, and supplementary files are included unchanged for non-commercial research access; credit the authors and link to the [license](https://creativecommons.org/licenses/by-nc-nd/4.0/). The R script in this repository has been refactored from the supplied source. No patient-level data are distributed here. Reuse must comply with the article's license and applicable data, privacy, and institutional restrictions.

## Questions

For questions about the published study, contact the corresponding author listed in the article. For code issues, open a GitHub issue with a minimal reproducible example and no sensitive data.
