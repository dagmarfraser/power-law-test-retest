# Changelog

`concordance` follows semantic versioning.

## v2.0.2 -- 2026-12-23

- New `installRelease.m`, attached to the release beside the toolbox file. It lists the earlier versions it finds,
  asks before it replaces them, installs the new one and checks which copy MATLAB finds. Its tests are `release/testInstallRelease.m`; they need a separate MATLAB
  setup, described there, so `runtests("tests")` does not include them.
- Corrected: v2.0.1 said that with two versions installed MATLAB goes on using the old one. It may use either.
- Nothing in `toolbox/` has changed.

## v2.0.1 -- 2026-12-23

- The package now has the ID under which MATLAB File Exchange knows this toolbox. File Exchange refused v2.0.0 because the
  ID was a different one. Nothing in `toolbox/` has changed.
- **If you installed an earlier version from GitHub, uninstall it first** (Add-On Manager). MATLAB sees the new ID as
  another toolbox: it can keep both and go on using the old one.

## v2.0.0 -- 2026-12-23

- **Breaking: one field for the interval.** `linCCC` returns `cccCI = [lower upper]` in place of `LowerCI` and `UpperCI`,
  and `rInfo.cccCI` in place of `rInfo.LowerCI` and `rInfo.UpperCI`. The values are the same. In old code, write
  `cccCI(1)` for `LowerCI` and `cccCI(2)` for `UpperCI`. The names now match those of `limitsOfAgreement`.
- **Fixed:** `CompareR` could miss an installed R when MATLAB was opened from the macOS Dock, which does not pass on the
  shell's PATH. It now also looks in the standard install folders on macOS and Linux.
- **Fixed:** `CompareR` said nothing when R returned no confidence bound where `linCCC` has one. It now warns
  (`linCCC:RFailed`) and returns `rInfo.available = false`.
- **Changed label:** called with no output, `linCCC` prints the McBride (2005) band of the lower one-sided 95% confidence
  limit, as McBride proposed, and prints that limit. Up to v1.1.1 it printed the band of the CCC itself, which is more
  generous, so some data now get a lower band. At |CCC| = 1, where there is no limit, it says so instead of giving a label.
  The worked example follows.
- **New function `limitsOfAgreement`:** Bland and Altman's 95% limits of agreement, with confidence intervals for the bias
  and for each limit (the 1999 formula, and beside it the simpler 1986 one). Tested against the examples of their 1986
  and 1999 papers, against R `BlandAltmanLeh` 0.3.1, and by a coverage simulation (`validation/limitsCoverageCheck.m`).
- **New field `kooLi` and new function `kooLiBand`:** the band of Koo and Li (2016) for the 95% confidence interval, naming
  two bands if the interval spans them. `linCCC` also prints it, before McBride's. `kooLiBand` takes any interval, such as a
  bootstrap. Koo and Li do not say where the edges belong; the help gives our reading. The bands are for the intraclass
  correlation, of which the CCC is the absolute-agreement form (Carrasco and Jover, 2003). The relation ICC(A,1) = CCC / (1 - (1 - CCC)/n) is now also tested
  on 2,000 random data sets of 5 to 40 pairs.
- `linCCC` help: shorter, with the coverage numbers left to `validation/outputs/coverageCheck.txt`. The text of the
  `linCCC:SmallSample` warning no longer quotes them. `WhyValidatedAgainstR` now says that the second column of the PEFR
  data is the mini Wright meter.
- Removed the test against `linCCC_v001`, the internal function this toolbox grew from, with `CONCORDANCE_LEGACY_DIR` and
  `suiteLegacy.txt`. That file is not in the repository, so the test was always skipped for users. The closed-form tests and
  the stored DescTools values cover the same results: with it off, `mutationCheck` misses none of 35 deliberate errors.
- Files in `release/` and `validation/` have plain names, edited in place; git keeps earlier versions (tag `v1.1.1`
  holds the old ones). Scripts: `release/buildToolbox_v001.m`, `runSuite_v001.m`, `checkDocsRun_v001.m`,
  `checkReadmeQuickStart_v001.m`, `descToolsReference_v001.R` lose `_v001`; `coverageCheck_v002.m` and
  `mutationCheck_v002.m` become `coverageCheck.m` and `mutationCheck.m`, and their superseded `_v001` versions are
  removed. Outputs: `suite_v110.txt`, `suite_v110_legacy.txt`, `mutationCheck_v110.txt`,
  `coverageCheck_v002_worktree.txt`, `checkDocsRun_v110.txt`, `checkReadmeQuickStart_v110.txt`,
  `descToolsReference_v001.txt` become `suite.txt`, `suiteLegacy.txt`, `mutationCheck.txt`, `coverageCheck.txt`,
  `checkDocsRun.txt`, `checkReadmeQuickStart.txt`, `descToolsReference.txt`; the defect records become
  `coverageCheck_ce2f616.txt` and `mutationCheck_ce2f616.txt`; `testsAgainstUnfixed_v001.txt` and `_v002.txt` become
  `testsAgainstUnfixedInterval.txt` and `testsAgainstUnfixedWarnings.txt`. Removed as superseded: `suite_v002*.txt`,
  `suiteAfterFix*.txt`, `mutationCheck_v002.txt`, `*_v001_worktree.txt`, `checkDocsRun_v001.txt`.
  `release/installCheck.m` (used for v1.1.0, not committed then) and its output are now in the repository.
- `validation/coverageCheck.m` follows the seed practice: each case and sample size draws from its own substream
  (threefry4x64_20, numbered from the cell's identity), three master seeds are run (20261130, 1729, 271828) and a
  manifest is saved. Coverage of the nominal 95% interval, quoted in the README and `WhyValidatedAgainstR`, moves from
  91.3 to 95.3% to 91.0 to 95.4% (the other two masters: 91.1 to 95.4%, 90.8 to 95.4%). `linCCC` is unchanged.
- Sources checked, no change to any computed value. The two variance coefficients that differ from the 1989 print are
  Lin's (2000, item 3) correction, checked in the letter itself. The limit of 20 pairs for
  `linCCC:SmallSample` is labelled as our own convention, based on `validation/coverageCheck.m`; the warning text no
  longer credits it to Lin (1989). DescTools is cited as Signorell (2025) throughout.
- README: define the ICC and the SEM before using them, and spell out every acronym on first use (PEFR, SD, ANOVA, ANCOVA); relate the SEM to the minimal detectable change (MDC = 1.96 × √2 × SEM), with a test.

## v1.1.1 -- 2026-12-08

- README: credit prior MATLAB code on File Exchange (f_CCC by Matthew; ICC by Salarian). Documentation only.
- README: how ICC(3,1) (consistency) differs from the CCC, and how the ICC form decides whether visit bias is inside the SEM. Also how these follow from the repeated-measures ANOVA and relate to between-group ANOVA, ANCOVA and mixed models. New test `tests/testICCRelation.m` checks every statement (exact ones on PEFR, approximate ones by seeded simulation, the mixed model with `fitlme` when available). Documentation and tests only.

## v1.1.0 -- 2026-11-30

- **Fixed: the confidence interval of `linCCC` was wrong in v1.0.0 and
  v1.0.1.** The variance of the Z-transformed CCC was mis-transcribed
  (missing divisors, one wrong sign, a stray `+ 2`), so intervals were far
  too wide: in simulation a nominal 95% interval covered 99.6 to 100%. It now
  follows Lin (1989) eq. 2 with the coefficients used by R `DescTools::CCC`.
  `LowerCI`, `UpperCI` and `seZ` change; recompute any reported interval.
  **Point estimates (`ccc`, `r`, `Cb`, `u`, `v`) are unchanged.**
- **Changed:** constant input now errors (`linCCC:ConstantInput`) and `Inf`
  now errors (`linCCC:NonFiniteInput`); previously both returned misleading
  output without a warning. The interval is `NaN` at |CCC| = 1.
- `CompareR` also returns R's bounds (`rInfo.LowerCI`, `rInfo.UpperCI`).
- **Fixed:** `rInfo.available` could be true after a failed R call. Every
  failure now warns (`linCCC:NoR`, `linCCC:NoDescTools`, `linCCC:RFailed`) and
  returns `available = false`.
- **Changed:** `CompareR` finds Rscript from `CONCORDANCE_RSCRIPT` or PATH,
  quotes paths for each platform and uses unique temporary files.
  **`CompareR` is untested on Windows**; there it now warns
  (`linCCC:CompareRUntestedWindows`) and attempts the call.
- **Added:** warning `linCCC:SmallSample` below 20 pairs (Lin 1989).
- Documentation states what is validated and that intervals up to v1.0.1 were
  wrong. README rewritten.
- Numbered 1.1.0, not a patch: intervals, input handling and warnings all
  change.
- **Tests:** bounds checked against stored DescTools values (no R needed) and
  live R; seeded coverage simulation; symmetry, closed forms, decomposition,
  degenerate inputs. The comparison with `linCCC_v001` is limited to point
  values (it shares the old interval). Check scripts and outputs are in
  `validation/`.

## v1.0.1 -- 2026-07-27

- **Fixed:** `tests/testLinCCC.m` had a hardcoded personal absolute path
  (`LegacyFunctionsDir`, pointing at a specific machine's Dropbox
  folder) for its optional source-equivalence check against the
  original `linCCC_v001.m`. This should never have shipped publicly --
  it exposed a personal folder structure/username for no functional
  benefit, and was already stale relative to the machine it was written
  on (the test had accordingly been silently filtering on every machine
  in every session since v1.0.0, never actually verified). Replaced with
  an opt-in `CONCORDANCE_LEGACY_DIR` environment variable: unset (the
  default for everyone, including now-current project machines) filters
  cleanly with the same clear message as before; set to a real path, the
  test now genuinely runs and has been confirmed passing (10/10, bit-
  identical match to `linCCC_v001.m` across all 11 output fields) for
  the first time since extraction.
- **Docs converted to plain-text Live Code (`.m`) format.** `doc/GettingStarted`,
  `doc/WhyValidatedAgainstR`, and `examples/AgreementAnalysisWorkedExample`
  moved from binary `.mlx` to the R2025a+ plain-text Live Code (`.m`)
  format, for real git diffability. No change to `linCCC.m` itself or
  its behaviour -- documentation format only. `MinimumMatlabRelease`
  bumped to `R2025a` accordingly (this format did not exist before).
  Old `.mlx` originals removed; `.m` versions are now the only shipped
  docs.

## v1.0.0 -- 2026-07-02

First release. One function, delivered from `PowerLawSimulationPreReg`
session 52:

- `linCCC.m` -- extracted from `linCCC_v001.m`, `_vNNN` suffix dropped.
  Core computation (CCC, Pearson r, Cb bias correction, Z-transform
  confidence interval) unchanged from source and verified bit-identical,
  including against the canonical Bland-Altman (1986) PEFR dataset.

New in this extraction, not present in the source:

- **`CompareR` opt-in feature.** Cross-validates against R's
  `DescTools::CCC()` live, on request, gated behind an availability check
  (same design pattern as `fractalnoise`'s `estimateIRASA` /
  `CompareFieldTrip`). Requesting it without R + DescTools installed does
  not error -- warns visibly and returns a clearly-flagged unavailable
  result. Both branches (available and degraded-mode) were genuinely
  verified during development: the success path by confirming exact
  agreement with R (gap=0.000000 across all 7 validation cases), and the
  degraded-mode path by actually stripping the `PATH` environment
  variable to simulate R's absence and confirming the real function
  still behaves correctly, not just inferred from reading the code.
  The R-calling logic (adapted from `computeCCC_R.m`) is inlined as a
  local function within `linCCC.m` itself, not calling an external file
  outside the toolbox's own tree -- applying `fractalnoise`'s
  self-containment lesson proactively rather than discovering the same
  bug class reactively.
- **A caught-and-fixed regression.** MATLAB's `arguments` block cannot
  express a cross-parameter validation (y1 and y2 must be the same
  length), so initially removing the source's explicit manual check for
  this left it falling through to a confusing generic MATLAB
  broadcasting error instead of a clear message. Restored the explicit
  check.
- **A disclosed validation improvement.** `alpha` (significance level)
  now requires `mustBeInRange(alpha, 0, 1, "exclusive")` -- the source
  let `alpha=0` or `alpha=1` through silently, producing `Inf`
  confidence bounds rather than a clear error.
- **Naming decision:** kept `alpha` as the parameter name (matches Lin
  1989's own notation and standard statistical terminology), with an
  explicit docstring note disambiguating it from the unrelated spectral-
  exponent "alpha" used throughout the separate `fractalnoise` toolbox.

Plus `doc/GettingStarted.mlx`, `doc/WhyValidatedAgainstR.mlx` (the R
cross-validation story, reproducible live via `CompareR`),
`examples/AgreementAnalysisWorkedExample.mlx` (a realistic method-
comparison scenario distinguishing good agreement, systematic bias, and
proportional/scale bias -- deliberately new content, not reusing the
PEFR dataset already covered in the validation doc), and a 10-test suite.

See `docs/README_MakingToolboxes_v002.md` (in the parent
`PowerLawSimulationPreReg` project) for the general lessons this
extraction drew on, from building `fractalnoise` first.
