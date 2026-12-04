function manifest = runPaper_2026(options)
% runPaper_2026 - Hub: every analysis behind the paper, in order, with a manifest of what ran
%
% One entry point so that no reported number depends on remembering which
% script to run. Steps are grouped in stages; pick stages, or "all".
%
%   core         runN48_2026('stage','all'): trials, ICC, Zou N, N45 vs N48, TOST, corridor   (LONG)
%   downstream   refreshDownstream_2026: questionnaires, traits, stability, Cursive, pipeline grid, theory, figures
%   reliability  tempo (only if missing for this run), SEM/MDC95, MDC thresholds, Bonett precision, ICC against sessions per visit, key numbers
%   sensitivity  retest interval, session/device/iPadOS, leave-3-out on baseline_N45, non-completers
%   checks       Ellipse count reconciliation, spatial jumps, strokes per trial, sampling regularity (reads all raw files)
%   R            registered ANCOVA, mediation, mixed model, a-priori power (Rscript from the repo root)
%   bayes        Bayesian mixed model, then the variance supplement table and model comparison (VERY LONG)
%   cutoff       ICC against filter cutoff, all participants                               (LONG)
%   paper        new figures (visit agreement, beta vs tempo, design/flow), group-delta AUC, paper tables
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
% d.s.fraser@bham.ac.uk
arguments
    options.stages (1,:) string {mustBeMember(options.stages, ["core", "downstream", "reliability", "sensitivity", "checks", "R", "bayes", "cutoff", "paper", "all"])} = "paper"
    options.dryRun (1,1) logical = false
end
srcDir = fileparts(mfilename('fullpath')); root = fileparts(srcDir);
addpath(fullfile(srcDir, 'functions'));   % the hub lives in src/, the functions it calls in src/functions/
proc = fullfile(root, 'data', 'processed');
steps = { ...
    "core",        "runN48_2026 (all)",              @() runN48_2026('stage', 'all'); ...
    "downstream",  "refreshDownstream_2026",         @() refreshDownstream_2026(); ...
    "reliability", "extractTrialTempo_2026 (if missing)", @() tempoIfMissing(proc); ...
    "reliability", "reportSEMReliability_2026",      @() reportSEMReliability_2026(); ...
    "reliability", "compareMDCThresholds_2026",      @() compareMDCThresholds_2026(); ...
    "reliability", "reportICCPrecision_2026",        @() reportICCPrecision_2026(); ...
    "reliability", "reportReliabilityVsSessions_2026", @() reportReliabilityVsSessions_2026(); ...
    "reliability", "summariseKeyNumbers_2026",       @() summariseKeyNumbers_2026(); ...
    "sensitivity", "reportRetestInterval_2026",      @() reportRetestInterval_2026(); ...
    "sensitivity", "reportSessionDevice_2026",       @() reportSessionDevice_2026(); ...
    "sensitivity", "leaveKOutReference_2026 (k=3, baseline_N45)", @() leaveKOutReference_2026(); ...
    "sensitivity", "analyseOrphanRuns_2026",         @() analyseOrphanRuns_2026(); ...
    "checks",      "reconcileEllipseCounts_2026",    @() reconcileEllipseCounts_2026(); ...
    "checks",      "diagnoseSpatialJumps_2026",      @() diagnoseSpatialJumps_2026(); ...
    "checks",      "countStrokesPerTrial_2026",      @() countStrokesPerTrial_2026(); ...
    "checks",      "reportSamplingRegularity_2026",  @() reportSamplingRegularity_2026(); ...
    "R",           "src/R/powerCalcN48.R",           @() rscript(root, 'powerCalcN48.R'); ...
    "R",           "src/R/regAncova_N48.R",          @() rscript(root, 'regAncova_N48.R'); ...
    "R",           "src/R/mediation_N48.R",          @() rscript(root, 'mediation_N48.R'); ...
    "R",           "src/R/mixedModel_N48.R",         @() rscript(root, 'mixedModel_N48.R'); ...
    "bayes",       "src/R/bayesMixedModel_N48.R",    @() rscript(root, 'bayesMixedModel_N48.R'); ...
    "bayes",       "src/R/varianceSupplementTable_N48.R", @() rscript(root, 'varianceSupplementTable_N48.R'); ...
    "bayes",       "compareReliabilityModels_2026",  @() compareReliabilityModels_2026(root); ...
    "cutoff",      "iccVsCutoff_2026 (all participants)", @() iccVsCutoff_2026(); ...
    "paper",       "plotVisitAgreement_2026",        @() plotVisitAgreement_2026(); ...
    "paper",       "plotBetaVsTempo_2026",           @() plotBetaVsTempo_2026(); ...
    "paper",       "reportDesignAndFlow_2026",       @() reportDesignAndFlow_2026(); ...
    "paper",       "reportGroupDeltaAUC_2026",       @() reportGroupDeltaAUC_2026(); ...
    "paper",       "makePaperTables_2026",           @() makePaperTables_2026()};
sel = any(options.stages == "all") | ismember([steps{:, 1}]', options.stages);
steps = steps(sel, :); nS = size(steps, 1);
manifest = table([steps{:, 1}]', [steps{:, 2}]', repmat("not run", nS, 1), nan(nS, 1), strings(nS, 1), ...
    'VariableNames', {'Stage', 'Step', 'Status', 'Seconds', 'Message'});
if options.dryRun, disp(manifest(:, {'Stage', 'Step'})); return; end
writeTableVerified(table(1, 'VariableNames', {'probe'}), fullfile(tempdir, 'runPaper_probe.csv'));   % fail fast on a shadowed writetable
file = fullfile(proc, sprintf('runPaper_manifest_%s.csv', char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))));
for i = 1:nS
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
fprintf('All %d steps ok. Manifest: %s\n', nS, file);
end

function tempoIfMissing(proc)
% Tempo is keyed to the run: extract only when this run has no tempo file (it reads every raw session).
trialFile = newestFile("", proc, 'trial_level_results_2*.mat');
tag = char(regexp(trialFile, '\d{8}_\d{6}', 'match', 'once'));
if isfile(fullfile(proc, sprintf('trial_tempo_%s.mat', tag)))
    fprintf('trial_tempo_%s.mat exists: not re-extracted.\n', tag);
else
    extractTrialTempo_2026();
end
end

function rscript(root, name)
% Run one src/R script from the repo root; error on a missing Rscript or a non-zero exit.
[st, ~] = system('which Rscript 2>/dev/null || where Rscript 2>nul');
assert(st == 0, 'runPaper:noRscript', 'Rscript not found on PATH: the R stages cannot run on this machine.');
f = fullfile(root, 'src', 'R', name);
assert(isfile(f), 'runPaper:noRFile', 'Missing %s', f);
here = cd(root); back = onCleanup(@() cd(here));
[st, txt] = system(sprintf('Rscript "%s" 2>&1', f)); disp(txt);
assert(st == 0, 'runPaper:RFailed', '%s exited with status %d (output above).', name, st);
end
