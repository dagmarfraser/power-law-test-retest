# power-law-test-retest

MATLAB code (with supplementary R models) for a test-retest reliability study of the velocity-curvature power law (the exponent beta, Lacquaniti et al. 1983) measured from Apple Pencil drawing on an iPad. It takes the raw session files from the iPad app to trial-level beta and kinematics, between-visit reliability (ICC), and the sensitivity, stability and robustness analyses reported in the paper.

The method follows Fraser, Di Luca & Cook (2025), *Exp Brain Res* 243:107. The functions `differentiateKinematicsEBR.m`, `regressDataEBR.m` and `curvatureKinematicEBR.m` come from that paper's [protocol repository](https://github.com/dagmarfraser/velocity-curvature-power-law-protocol). With the settings used here they give the same output as its v1.0.1 release (`compareEBRtoPublished_2026.m`), except that beta is returned as a positive number.

## Study design

- 51 adults took part and 48 completed both visits. The 3 non-completers were replaced, and their partial data are analysed only descriptively (`analyseOrphanRuns_2026`).
- There were 2 visits about a week apart, each with 3 sessions of about 50 trials (10 repetitions x 5 shapes).
- The 5 shapes were 4 traced templates indexed by angular frequency phi (Huh & Sejnowski 2015): phi=0.4, phi=0.8, an ellipse (phi=2) and a square (phi=4), plus cursive handwriting of a fixed phrase written without a template.
- Data were recorded with an Apple Pencil on a 13" M4 iPad Pro at 240 Hz.
- A second, independent cohort, the 2025 cohort (61 completers; same four templated shapes, iPad and instructions, a different experimenter; handwriting item four joined cursive l's), runs through the same pipeline with `cohort="cohort2025"`. The two cohorts are reported side by side and never pooled (`docs/AnalysisPipeline.md`, "Two cohorts").

## Analysis in brief

- **Primary pipeline:** Savitzky-Golay differentiation (SG6), then a robust non-linear fit (IRLS) of v = k·C^(-beta) to untransformed speed and curvature. Five comparator pipelines ({Butterworth, SG6} x {Linear, LMLS, IRLS}) run alongside it. Samples whose whole 41-sample window is exactly straight in the recorded points have zero curvature, so they are left out of all six fits (`straightWindows.m`).
- **Reliability:** ICC(A,1), absolute agreement, on visit means. ICC(3,1) is reported as a secondary measure. Reliability is classified from the 95% CI lower bound (Koo & Li 2016), never from the point estimate. The required N comes from Zou (2012), computed in R with `ICC.Sample.Size`. `src/R/powerCalcN48.R` reproduces the a-priori calculation behind N=48 (ANCOVA, f = 0.5, power .80) and the Zou N per shape from the 2025 cohort.
- **Measurement error and tempo:** between-visit SEM and MDC95 in beta units with participant-resampled CIs, per-trial tempo, and tempo-adjusted reliability (`reportSEMReliability_2026`, `extractTrialTempo_2026`). A second control adjusts beta only for each person's visit-to-visit change in tempo, keeping stable between-person tempo differences (`reportTempoDeviationControl_2026`). ICC(A,1) is the reliability measure throughout. Lin's CCC is given beside it in one supplementary table, to show the link: for two visits each determines the other. It comes from the [concordance toolbox](https://github.com/dagmarfraser/concordance) v2.0.2, checked against `computeCCC`.
- **Planning information:** Zou N and the expected CI width (Bonett 2002, `reportICCPrecision_2026`) are reported per shape for future studies, not as a test of this study's size.
- **Benchmarks:** mean and peak velocity, acceleration and jerk, all from the same SG path.
- **Data handling** (see `docs/AnalysisPipeline.md`):
  - Raw x,y are UIKit points, converted to mm at 264 pixels per inch and 2 pixels per point (264/2/25.4 = 5.197 points per mm, `ipadPointsPerMm.m`).
  - Only Apple Pencil samples are kept (`touch_type == 2`, `pencilSamplesOnly.m`).
  - Pen lifts are found from the timestamp residual (`detectPenLifts.m`).
  - The first and last 50 samples of each trial are clipped, and the SG boundary samples at each pen lift are masked, so nothing is differentiated across a lift.
- **Sensitivity analysis:** the original 45 completers are compared with the final 48, both on the same pipeline. The pre-specified plan is in `docs/SensitivityPlan_N48.md`.

## Requirements

- MATLAB (developed and run on R2025a to R2026a, on macOS and Windows), with the Signal Processing Toolbox and the Statistics and Machine Learning Toolbox. The Parallel Computing Toolbox is optional and is used for the per-participant loop.
- The [concordance toolbox](https://github.com/dagmarfraser/concordance) v2.0.2 (MIT licence) is included in `src/reqs/`; nothing to install. `useConcordance` puts that copy first on the path and stops if MATLAB finds another version.
- R, with `ICC.Sample.Size`, for the Zou sample-size step, and with `lme4`, `lmerTest`, `brms`, `emmeans`, `lavaan`, `dplyr`, `tidyr`, `ggplot2` and `readxl` for the supplementary and registered analyses in `src/R` (brms uses `cmdstanr` if CmdStan is installed, otherwise `rstan`). `test_computeICC_matchesR` also needs `psych` and `irr`.
- Python 3, standard library only, for the optional email-ingestion scripts.

## Layout

```
src/runPaper_2026.m   hub: runs every analysis behind the paper, in stages
src/functions/   analysis code (MATLAB), Zou step (R + shell), email ingestion (Python)
src/reqs/        concordance toolbox v2.0.2 (commit 23f7859), unedited
src/R/           supplementary variance decomposition (lme4, brms), the registered ANCOVA and mediation, and the power calculation
tests/           matlab.unittest tests; old_*.m are legacy ICC references used by one test
docs/            Claims.md (register of current claims), AnalysisPipeline.md (methods and decision log), SensitivityPlan_N48.md, DesignNotes.md
data/            not in the repository (see Data)
```

## Running

Put the participant folders under `data/raw/automatic/ID<nnn>/`, with each session's `* tracingSection.csv` and `* tracingSection-enhanced.csv` files as the iPad app exports them. Then, from the project root:

```matlab
addpath(genpath('src'))
runN48_2026('stage', 'preflight')   % read-only readiness check
runN48_2026('stage', 'all')         % runAnalysis_2026 -> runICC_2026 -> Zou N -> N=45 vs N=48 comparison
refreshDownstream_2026()            % stability, robustness, trait correlations, figures
summariseKeyNumbers_2026()          % the headline numbers, written to data/processed/keyNumbers_*.txt
```

The same steps, and every other analysis behind the paper, can be run from one hub, `src/runPaper_2026.m`. It runs in stages, stops on the first error and writes a manifest of what ran (`data/processed/runPaper_manifest_*.csv`):

```matlab
cd src
runPaper_2026(stages="all", dryRun=true)             % list every step, run nothing
runPaper_2026()                                      % "paper" stage: figures and tables (minutes)
runPaper_2026(stages=["reliability" "sensitivity"])  % SEM/MDC95, precision, retest interval, device, leave-3-out
runPaper_2026(stages=["core" "downstream" "reliability" "sensitivity" "checks" "cutoff" "paper"], cohort="cohort2025")   % the 2025 cohort
compareCohortResults_2026(); compareCohortTempo_2026()  % the two cohorts side by side, and the tempo sensitivity analysis
```

Each cohort's folders and exclusions are set in `src/functions/cohortConfig.m`; the default cohort is `cohort2026`. Steps that apply only to the main study are recorded as "not applicable" in the 2025 cohort's manifest.

The stages are `core` (the `runN48_2026` run, long), `downstream`, `reliability`, `sensitivity`, `checks` (reads every raw file), `R`, `bayes`, `cutoff` and `paper`. On an M4 Mac the whole hub takes about 30 minutes (the `cutoff` stage about 10; `bayes` reuses cached brms fits, and a first fit takes longer). After a run, `compareRunOutputs_2026(<start time>)` lists every number that changed against the previous outputs (`data/processed/runOutputDiff_*.csv`). The `paper` stage writes the visit-agreement and beta-against-tempo figures, the participant flow and trial counts, and the paper's tables (`makePaperTables_2026`, to `reports/paper/`).

All outputs are timestamped files in `data/processed/`, `figures/` and `reports/`. Every number quoted in the docs comes from one of these scripts, not from console work.

The supplementary variance decomposition (R) reads the newest `trial_level_results_*.csv` from `data/processed/` and the questionnaire full-scores sheet from `data/`, neither of which is in the repository, and writes to `reports/R/<timestamp>/`. Run from the repository root with relative script paths: R mangles spaces in the script path, so a folder name with a space breaks scripts that locate themselves.

```
Rscript src/R/mixedModel_N48.R                 # lme4 / lmerTest
Rscript src/R/bayesMixedModel_N48.R phi04 phi08 ellipse      # brms, default sampler settings
BRMS_ITER=6000 BRMS_WARMUP=2000 BRMS_TREEDEPTH=12 Rscript src/R/bayesMixedModel_N48.R square cursive   # these two need the longer run to converge
Rscript src/R/varianceSupplementTable_N48.R <lmerRunDir> <shape>=<bayesRunDir> ...
Rscript src/R/regAncova_N48.R                  # registered repeated-measures ANCOVA (mixed-model form)
Rscript src/R/mediation_N48.R                  # registered mediation CATI -> beta -> jerk (lavaan)
Rscript src/R/powerCalcN48.R                   # N=48 a-priori power calculation and 2025-cohort ICC planning N
```

Tests: `runtests('tests')`. Run them with warnings enabled, because some tests check for warnings. The R cross-validation tests are skipped if `Rscript` is not found.

## Data

The participant data are not in this repository. They will be released separately with a DOI, subject to the participants' consent terms. The link will be added here.

## Citation and licence

See `CITATION.cff`. Each tagged release is archived on Zenodo with its own DOI, which will be added here after the first release. The code is released under the MIT licence (`LICENSE`).
