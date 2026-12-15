function manifest = runPaper_2026(options)
% runPaper_2026 - Hub: every analysis behind the paper, in order, with a manifest of what ran
%
% One entry point so that no reported number depends on remembering which
% script to run. Steps are grouped in stages; pick stages, or "all".
%
%   core         runN48_2026('stage','all'): trials, ICC, Zou N, N45 vs N48, TOST, corridor   (LONG)
%   downstream   refreshDownstream_2026: questionnaires, traits, stability, Cursive, pipeline grid, theory, figures
%   reliability  tempo (only if missing for this run), SEM/MDC95, tempo-deviation control, MDC thresholds, Bonett precision, ICC against sessions per visit, key numbers
%   sensitivity  retest interval, session/device/iPadOS, leave-3-out on baseline_N45, non-completers
%   checks       Ellipse count reconciliation, spatial jumps, strokes per trial, sampling regularity (reads all raw files)
%   R            registered ANCOVA, mediation, mixed model, a-priori power (Rscript from the repo root)
%   bayes        Bayesian mixed model, then the variance supplement table and model comparison (VERY LONG)
%   cutoff       ICC against filter cutoff, all participants                               (LONG)
%   paper        new figures (visit agreement, beta vs tempo, design/flow), group-delta AUC, paper tables
%
% cohort (cohortConfig): "cohort2026" (default, N=48) or "cohort2025" (2025 cohort). Each step reads
% and writes only that cohort's folders. Steps that exist only for cohort2026 (N=45 baseline,
% non-completers, PreReg copy check, literature AUC, a-priori power calculation) are recorded as
% "not applicable" in the manifest for cohort2025, never silently dropped. The src/R scripts keep
% their _N48 names but run either cohort (COHORT env var); 2025-cohort R outputs go to reports/cohort2025/R.
%
% Default stages = "paper" (minutes). Stops on the FIRST error (no partial
% silent refresh) after writing the manifest, which records each step's status,
% duration and message: data/processed/runPaper_manifest_<ts>.csv.
% dryRun = true lists the steps without running anything.
%
% Lives in src/ (one level above src/functions, which holds only the functions it calls).
% Run the LONG stages in the MATLAB console (or parfeval), not through the MCP.
% USAGE: runPaper_2026();                                  % paper stage
%        runPaper_2026(stages=["reliability" "paper"]);
%        runPaper_2026(stages="all", dryRun=true);
%        runPaper_2026(stages="all", cohort="cohort2025");      % the 2025 cohort
% d.s.fraser@bham.ac.uk
arguments
    options.stages (1,:) string {mustBeMember(options.stages, ["core", "downstream", "reliability", "sensitivity", "checks", "R", "bayes", "cutoff", "paper", "all"])} = "paper"
    options.dryRun (1,1) logical = false
    options.cohort (1,1) string = "cohort2026"
end
srcDir = fileparts(mfilename('fullpath')); root = fileparts(srcDir);
addpath(fullfile(srcDir, 'functions'));   % the hub lives in src/, the functions it calls in src/functions/
Co = cohortConfig(options.cohort); co = Co.name; proc = Co.proc;
rEnv = ['COHORT=' char(co)];   % src/R scripts read the cohort from this variable (loadHandoverWithScores.R)
fprintf('runPaper_2026: cohort %s (%s)\n', Co.name, Co.label);
steps = { ...   % stage, step, call, cohorts it applies to ("both" or "cohort2026" only)
    "core", "core: runN48_2026 (all) for cohort2026; analysis, ICC, Zou N, TOST, corridor for cohort2025", @() coreStage(co), "both"; ...
    "downstream", "refreshDownstream_2026", @() refreshDownstream_2026(co), "both"; ...
    "reliability", "extractTrialTempo_2026 (if missing)", @() tempoIfMissing(proc, co), "both"; ...
    "reliability", "reportSEMReliability_2026", @() reportSEMReliability_2026('cohort', co), "both"; ...
    "reliability", "reportTempoDeviationControl_2026", @() reportTempoDeviationControl_2026('cohort', co), "both"; ...
    "reliability", "compareMDCThresholds_2026", @() compareMDCThresholds_2026([], co), "both"; ...
    "reliability", "reportICCPrecision_2026", @() reportICCPrecision_2026(), "cohort2026"; ...
    "reliability", "reportReliabilityVsSessions_2026", @() reportReliabilityVsSessions_2026('cohort', co), "both"; ...
    "reliability", "summariseKeyNumbers_2026", @() summariseKeyNumbers_2026("", co), "both"; ...
    "sensitivity", "reportRetestInterval_2026", @() reportRetestInterval_2026('cohort', co), "both"; ...
    "sensitivity", "reportSessionDevice_2026", @() reportSessionDevice_2026('cohort', co), "cohort2026"; ...   % audits the iPadOS 18.2 -> 26.5 change seen only in N=48
    "sensitivity", "leaveKOutReference_2026 (k=3, baseline_N45)", @() leaveKOutReference_2026(), "cohort2026"; ...
    "sensitivity", "analyseOrphanRuns_2026", @() analyseOrphanRuns_2026(), "cohort2026"; ...
    "checks", "reconcileEllipseCounts_2026", @() reconcileEllipseCounts_2026(), "cohort2026"; ...
    "checks", "diagnoseSpatialJumps_2026", @() diagnoseSpatialJumps_2026('cohort', co), "both"; ...
    "checks", "countStrokesPerTrial_2026", @() countStrokesPerTrial_2026('cohort', co), "both"; ...
    "checks", "reportSamplingRegularity_2026", @() reportSamplingRegularity_2026('cohort', co), "both"; ...
    "R", "src/R/powerCalcN48.R", @() rscript(root, 'powerCalcN48.R'), "cohort2026"; ...
    "R", "src/R/regAncova_N48.R", @() rscript(root, 'regAncova_N48.R', '', rEnv), "both"; ...
    "R", "src/R/mediation_N48.R", @() rscript(root, 'mediation_N48.R', '', rEnv), "both"; ...
    "R", "src/R/mixedModel_N48.R", @() rscript(root, 'mixedModel_N48.R', '', rEnv), "both"; ...
    "bayes", "src/R/bayesMixedModel_N48.R (phi=0.4, phi=0.8, Ellipse; 2000 iter)", @() rscript(root, 'bayesMixedModel_N48.R', 'phi04 phi08 ellipse', rEnv), "both"; ...
    "bayes", "src/R/bayesMixedModel_N48.R (Square, Cursive; 6000 iter, treedepth 12)", @() rscript(root, 'bayesMixedModel_N48.R', 'square cursive', [rEnv ' BRMS_ITER=6000 BRMS_WARMUP=2000 BRMS_TREEDEPTH=12']), "both"; ...
    "bayes", "src/R/varianceSupplementTable_N48.R (newest run per shape)", @() rscript(root, 'varianceSupplementTable_N48.R', supplementArgs(root, Co)), "both"; ...
    "bayes", "compareReliabilityModels_2026", @() compareReliabilityModels_2026(co), "both"; ...
    "cutoff", "iccVsCutoff_2026 (all participants)", @() iccVsCutoff_2026('cohort', co), "both"; ...
    "paper", "plotVisitAgreement_2026", @() plotVisitAgreement_2026('cohort', co), "both"; ...
    "paper", "plotBetaVsTempo_2026", @() plotBetaVsTempo_2026('cohort', co), "both"; ...
    "paper", "reportDesignAndFlow_2026", @() reportDesignAndFlow_2026('cohort', co), "both"; ...
    "paper", "reportGroupDeltaAUC_2026", @() reportGroupDeltaAUC_2026(), "cohort2026"; ...
    "paper", "makePaperTables_2026", @() makePaperTables_2026('cohort', co), "both"};
sel = any(options.stages == "all") | ismember([steps{:, 1}]', options.stages);
steps = steps(sel, :); nS = size(steps, 1);
applies = [steps{:, 4}]' == "both" | [steps{:, 4}]' == co;
manifest = table(repmat(string(co), nS, 1), [steps{:, 1}]', [steps{:, 2}]', repmat("not run", nS, 1), nan(nS, 1), strings(nS, 1), ...
    'VariableNames', {'Cohort', 'Stage', 'Step', 'Status', 'Seconds', 'Message'});
manifest.Status(~applies) = "not applicable";
manifest.Message(~applies) = "step exists only for " + [steps{~applies, 4}]';
if options.dryRun, disp(manifest(:, {'Cohort', 'Stage', 'Step', 'Status'})); return; end
writeTableVerified(table(1, 'VariableNames', {'probe'}), fullfile(tempdir, 'runPaper_probe.csv'));   % fail fast on a shadowed writetable
file = fullfile(proc, sprintf('runPaper_manifest_%s.csv', char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))));
for i = 1:nS
    if ~applies(i), fprintf('\n===== [%d/%d] %s: %s: not applicable to %s =====\n', i, nS, steps{i, 1}, steps{i, 2}, co); continue; end
    fprintf('\n===== [%d/%d] %s: %s =====\n', i, nS, steps{i, 1}, steps{i, 2}); t0 = tic;
    try
        steps{i, 3}(); manifest.Status(i) = "ok";
    catch err
        manifest.Status(i) = "ERROR"; manifest.Message(i) = string(err.identifier) + ": " + string(strrep(err.message, newline, ' '));
        manifest.Seconds(i) = toc(t0); writeTableVerified(manifest, file);
        fprintf(2, 'runPaper_2026 STOPPED at step %d (%s). Manifest: %s\n', i, steps{i, 2}, file);
        rethrow(err);
    end
    manifest.Seconds(i) = toc(t0); close all force
end
writeTableVerified(manifest, file); disp(manifest(:, {'Stage', 'Step', 'Status', 'Seconds'}));
fprintf('All %d applicable steps ok (%d not applicable to %s). Manifest: %s\n', sum(applies), sum(~applies), co, file);
end

function tempoIfMissing(proc, co)
% Tempo is keyed to the run: extract only when this run has no tempo file (it reads every raw session).
trialFile = newestFile("", proc, 'trial_level_results_2*.mat');
tag = char(regexp(trialFile, '\d{8}_\d{6}', 'match', 'once'));
if isfile(fullfile(proc, sprintf('trial_tempo_%s.mat', tag)))
    fprintf('trial_tempo_%s.mat exists: not re-extracted.\n', tag);
else
    extractTrialTempo_2026('cohort', co);
end
end

function coreStage(co)
% cohort2026: the unchanged N=48 runner (preflight, pipeline, N=45 vs N=48, TOST, corridor).
% Other cohorts: the same pipeline functions without the N=48-only preflight and comparison.
if co == "cohort2026"
    runN48_2026('stage', 'all');
    return
end
[~, ps] = runAnalysis_2026('cohort', co, 'verbose', true, 'useParfor', true);
fprintf('%s: %d participants processed\n', co, height(ps));
icc = runICC_2026('cohort', co);
exportICCForPowerAnalysis(icc, 'cohort', co);
powerAnalysisICC_R('cohort', co);
reportShiftTOST_2026('cohort', co);
plotCorridorOfStability_2026('cohort', co);
end

function a = supplementArgs(root, Co)
% <lmerRunDir> <shape>=<bayesRunDir> ...: newest mixedModel run and, per shape, the newest Bayesian
% run whose diagnostics hold that shape (Square and Cursive come from the long run). The R script
% itself fails loud if a shape's main model did not converge. Runs are the cohort's own
% (reports/R + N48, or reports/cohort2025/R + N61); paths are passed relative to the repo root.
tag = sprintf('N%d', cohortN(Co.name)); rd = fullfile(Co.reports, 'R');
rel = string(strrep(extractAfter(rd, strlength(root) + 1), '\', '/'));
M = dir(fullfile(rd, ['mixedModel_' tag '_2*'])); assert(~isempty(M), 'runPaper:noLmer', 'No mixedModel_%s run in %s', tag, rd);
[~, k] = max([M.datenum]); a = rel + "/" + M(k).name;
B = dir(fullfile(rd, ['bayesMixedModel_' tag '_2*'])); [~, o] = sort([B.datenum], 'descend'); B = B(o);
for s = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"]
    hit = "";
    for b = 1:numel(B)
        f = fullfile(rd, B(b).name, ['bayes_diagnostics_' tag '.csv']);
        if isfile(f) && any(readtable(f, 'TextType', 'string').Shape == s), hit = string(B(b).name); break; end
    end
    assert(hit ~= "", 'runPaper:noBayes', 'No Bayesian %s run holds shape %s', tag, s);
    a = a + " " + s + "=" + rel + "/" + hit;
end
a = char(a);
end

function rscript(root, name, args, env)
% Run one src/R script from the repo root; error on a missing Rscript or a non-zero exit.
% args: text appended to the command line; env: VAR=value pairs set for this call only.
if nargin < 3, args = ''; end
if nargin < 4, env = ''; end
[st, ~] = system('which Rscript 2>/dev/null || where Rscript 2>nul');
assert(st == 0, 'runPaper:noRscript', 'Rscript not found on PATH: the R stages cannot run on this machine.');
f = fullfile(root, 'src', 'R', name);
assert(isfile(f), 'runPaper:noRFile', 'Missing %s', f);
here = cd(root); back = onCleanup(@() cd(here));
% Relative path: R turns spaces in --file= into "~+~", which breaks scripts that locate themselves ("MSc Analysis").
[st, txt] = system(strtrim(sprintf('%s Rscript "src/R/%s" %s 2>&1', env, name, args))); disp(txt);
assert(st == 0, 'runPaper:RFailed', '%s exited with status %d (output above).', name, st);
end
