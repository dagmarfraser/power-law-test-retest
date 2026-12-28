# loadHandoverWithScores.R
# Shared loader for the R mixed-model scripts in src/R (adapted from Harvey Neal's
# HarveyR scripts, 17 Nov 2026). Finds the repo root, reads the trial data and the
# CATI/M-EDL scores, merges them by participant, and fails loudly on any mismatch.
#
# Cohort switch (2026-12-15, mirrors src/functions/cohortConfig.m): environment variable
# COHORT = "cohort2026" (default; N=48: newest data/processed/trial_level_results_*.csv + full-scores
# sheet, outputs in reports/R, names exactly as before; until 2026-12-26 it read the 9 Nov handover
# CSV) or "cohort2025" (2025 cohort, N=61: newest
# data/processed/cohort2025/trial_level_results_*.csv + questionnaires_CATI_MEDL_N61_*.csv,
# outputs in reports/cohort2025/R). The 2025 cohort has CATI and M-EDL TOTALS only (no subscales),
# so its person-level measures are CATI_Total and M_EDL_Total. Cohorts are never pooled.
# The *_N48.R script names are kept; output folders and files carry the cohort's tag (N48/N61).

SCORES_XLSX  <- file.path("data", "CATI and M-EDL scores anonymised_fullScores.xlsx")
PERSON_VARS  <- c("CATI_Total", "M_EDL_Total", "Social_Interactions", "Communication",
                  "Social_Camouflage", "Self_Regulatory_Behaviours",
                  "Cognitive_Inflexibility", "Sensory_Sensitivity")
SHAPES       <- c(phi04 = "phi=0.4", phi08 = "phi=0.8", ellipse = "Ellipse",
                  square = "Square", cursive = "Cursive")

COHORT <- Sys.getenv("COHORT", "cohort2026")
if (!COHORT %in% c("cohort2026", "cohort2025"))
  stop('Unknown COHORT "', COHORT, '": use cohort2026 (default) or cohort2025')
CO <- list(name = COHORT, tag = c(cohort2026 = "N48", cohort2025 = "N61")[[COHORT]],
           nExpected = c(cohort2026 = 48, cohort2025 = 61)[[COHORT]],
           rSub = c(cohort2026 = "R", cohort2025 = file.path("cohort2025", "R"))[[COHORT]])
message("Cohort: ", CO$name, " (", CO$tag, ")")

# Repo root = first folder at or above the working directory holding src/ and data/
findRepoRoot <- function(start = getwd()) {
  d <- normalizePath(start)
  repeat {
    if (dir.exists(file.path(d, "src")) && dir.exists(file.path(d, "data"))) return(d)
    up <- dirname(d)
    if (up == d) stop("Repo root not found above ", start,
                      " (need a folder holding src/ and data/). Run from the repo or src/.")
    d <- up
  }
}

# Newest file matching a pattern in a folder (fail loud if none)
newestIn <- function(dir, pattern) {
  f <- list.files(dir, pattern = pattern, full.names = TRUE)
  if (!length(f)) stop("No file matching ", pattern, " in ", dir)
  f[which.max(file.mtime(f))]
}

# Newest trial-level run of runAnalysis_2026 in a folder, with ShapeName added (fail loud on missing columns)
readTrials <- function(dir) {
  tf <- newestIn(dir, "^trial_level_results_\\d{8}_\\d{6}\\.csv$")
  d <- read.csv(tf)
  need <- c("ParticipantID", "Visit", "Session", "SessionInVisit", "TrialNum", "ShapeType", "Beta_SG6_IRLS", "MeanJerk_SG")
  miss <- setdiff(need, names(d))
  if (length(miss)) stop(basename(tf), " lacks columns: ", paste(miss, collapse = ", "))
  if (!all(d$ShapeType %in% 1:5)) stop("ShapeType outside 1-5 in ", basename(tf))
  if (!all(d$Session %in% 1:6)) stop("Session must be 1-6 overall in ", basename(tf))
  d$ShapeName <- unname(SHAPES)[d$ShapeType]          # 1 phi04, 2 phi08, 3 Ellipse, 4 Square, 5 Cursive
  attr(d, "file") <- basename(tf)
  d
}

loadMsc2026 <- function(root) {
  d <- readTrials(file.path(root, "data", "processed")); tf <- attr(d, "file")
  d <- d[order(d$ParticipantID, d$Visit, d$SessionInVisit, d$ShapeType, d$TrialNum), ]   # row order of the handover CSV
  xl <- file.path(root, SCORES_XLSX)
  if (!file.exists(xl)) stop("Scores sheet not found: ", xl)
  # Row 1 holds group labels ("CATI Scores", "M-EDL Scores"); row 2 the column names
  s <- as.data.frame(readxl::read_excel(xl, skip = 1))
  names(s)[names(s) == "Particpant Number"] <- "ParticipantID"   # typo in the sheet
  miss <- setdiff(c("ParticipantID", PERSON_VARS), names(s))
  if (length(miss)) stop("Scores sheet lacks columns: ", paste(miss, collapse = ", "))
  s <- s[, c("ParticipantID", PERSON_VARS)]
  s[] <- lapply(s, as.numeric)
  if (anyNA(s)) stop("Scores sheet has empty or non-numeric cells")
  if (anyDuplicated(s$ParticipantID)) stop("Duplicate participant numbers in scores sheet")
  sub <- c("Social_Interactions", "Communication", "Social_Camouflage",
           "Self_Regulatory_Behaviours", "Cognitive_Inflexibility", "Sensory_Sensitivity")
  bad <- s$ParticipantID[rowSums(s[, sub]) != s$CATI_Total]
  if (length(bad)) stop("CATI subscales do not sum to CATI_Total for: ", paste(bad, collapse = ", "))

  idD <- sort(unique(d$ParticipantID)); idS <- sort(s$ParticipantID)
  if (!identical(as.numeric(idD), as.numeric(idS)))
    stop("Participant sets differ. Only in trials: ", paste(setdiff(idD, idS), collapse = ","),
         "; only in scores: ", paste(setdiff(idS, idD), collapse = ","))
  d <- merge(d, s, by = "ParticipantID", all.x = TRUE, sort = FALSE)

  d$ParticipantID <- factor(d$ParticipantID)
  d$Visit         <- factor(d$Visit)
  d$Session       <- factor(d$Session)   # 1-6 overall, so PID:Session is nested in visit
  message(sprintf("Loaded %d trials, %d participants from %s, scores from %s",
                  nrow(d), nlevels(d$ParticipantID), tf, basename(xl)))
  attr(d, "personVars") <- PERSON_VARS
  d
}

# 2025 cohort: trial-level output of runAnalysis_2026(cohort="cohort2025") + CATI/M-EDL totals
loadMsc2025 <- function(root) {
  pd <- file.path(root, "data", "processed", "cohort2025")
  qf <- newestIn(pd, "^questionnaires_CATI_MEDL_N61_\\d{8}_\\d{6}\\.csv$")
  d <- readTrials(pd); tf <- attr(d, "file")
  s <- read.csv(qf)
  names(s)[names(s) == "M_EDL"] <- "M_EDL_Total"
  pv <- c("CATI_Total", "M_EDL_Total")
  if (length(setdiff(c("ParticipantID", pv), names(s)))) stop(basename(qf), " lacks ParticipantID/CATI_Total/M_EDL")
  s <- s[, c("ParticipantID", pv)]
  if (anyNA(s)) stop("Missing questionnaire totals in ", basename(qf))
  if (anyDuplicated(s$ParticipantID)) stop("Duplicate participants in ", basename(qf))
  idD <- sort(unique(d$ParticipantID)); idS <- sort(s$ParticipantID)
  if (!identical(as.numeric(idD), as.numeric(idS)))
    stop("Participant sets differ. Only in trials: ", paste(setdiff(idD, idS), collapse = ","),
         "; only in scores: ", paste(setdiff(idS, idD), collapse = ","))
  d <- merge(d, s, by = "ParticipantID", all.x = TRUE, sort = FALSE)
  d$ParticipantID <- factor(d$ParticipantID)
  d$Visit         <- factor(d$Visit)
  d$Session       <- factor(d$Session)
  message(sprintf("Loaded %d trials, %d participants from %s; totals from %s (no CATI subscales in the 2025 cohort)",
                  nrow(d), nlevels(d$ParticipantID), tf, basename(qf)))
  attr(d, "personVars") <- pv
  d
}

# Entry point used by every script: the selected cohort's trials merged with its scores.
# Fails loud unless the participant count is the cohort's expected N.
loadHandoverWithScores <- function(root = findRepoRoot()) {
  d <- if (CO$name == "cohort2026") loadMsc2026(root) else loadMsc2025(root)
  if (nlevels(d$ParticipantID) != CO$nExpected)
    stop(sprintf("%s: %d participants, expected %d", CO$name, nlevels(d$ParticipantID), CO$nExpected))
  d
}

# The cohort's R output folder: reports/R (cohort2026) or reports/cohort2025/R (reports/ is git-ignored)
rOutRoot <- function(root) file.path(root, "reports", CO$rSub)

# Timestamped output folder <analysis>_<N48|N61>_<timestamp> in the cohort's R folder
makeOutDir <- function(root, analysis) {
  od <- file.path(rOutRoot(root), paste0(analysis, "_", CO$tag, "_", format(Sys.time(), "%Y%m%d_%H%M%S")))
  if (!dir.create(od, recursive = TRUE)) stop("Could not create ", od)
  od
}

# Write a CSV and confirm it landed (fail loud)
writeChecked <- function(x, f) {
  write.csv(x, f, row.names = FALSE)
  if (!file.exists(f) || file.size(f) == 0) stop("Write failed: ", f)
  message("Wrote ", f)
}

# One row per participant: mean beta plus the person-level scores
participantSummary <- function(dd, pv = PERSON_VARS) {
  dd |>
    dplyr::group_by(ParticipantID) |>
    dplyr::summarise(mean_Beta = mean(Beta_SG6_IRLS, na.rm = TRUE),
                     dplyr::across(dplyr::all_of(pv), dplyr::first),
                     .groups = "drop")
}

# Grand-mean-centre CATI on one value per person (not per trial)
centreCATI <- function(dd) {
  pc <- dd[!duplicated(dd$ParticipantID), "CATI_Total"]
  dd$CATI_Total_c <- dd$CATI_Total - mean(pc)
  dd
}
