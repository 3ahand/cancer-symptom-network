# Public-readiness validation (2026-12-26)

This is a research reproducibility workflow, **not an exact replication claim**.

## Verified
- Original private checkout: main and locally tracked origin/main matched cd5d95f, two locally referenced commits and 33 tracked files. No raw-data file was found in the tracked tree or locally referenced history; basic secret-pattern scan found no matches. This is not a guarantee of absolute confidentiality or a review of unknown server refs.
- S1-S37 explicit selection prevents unintended numeric metadata from entering network estimation; invalid, missing, duplicate symptom columns, invalid/absent periods and nonbinary input are rejected before results are written. A prefiltered file without a period column is accepted only for a single period.
- R 4.4.1 base-R validation suite: **19 PASS**, no clinical data. R syntax verified.
- Citation YAML parsed; authors and published DOI verified against the official article. Article license is CC BY-NC-ND; rights for locally supplied supplementary files require confirmation before public redistribution.

## Not verified
- Full IsingFit / bootnet model and bootstrap execution: six dependencies were absent; attempted official CRAN binary installation but downloads timed out (network). No model estimates, performance, or reproducibility result is claimed.
- To run later: install the six packages described in README, run tests/test_validation.R, then tests/synthetic_smoke.R --boots 0, and a bounded synthetic bootstrap run. The latter is not a scientific inference.
- A complete dependency lockfile cannot be generated until the actual tested package environment is available. The analysis records package versions, seed and R session details when run.
- Public visibility and server-side refs/permissions: not changed or independently verified by this code work.

Do not upload patient-level data, clinical identifiers, institutional records or unapproved materials. No real patient records were used in validation.
