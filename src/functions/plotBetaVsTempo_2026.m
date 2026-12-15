function out = plotBetaVsTempo_2026(options)
% plotBetaVsTempo_2026 - Raw beta against tempo across the templated shapes (descriptive)
%
% Paper figure "beta against tempo". One point per participant and shape: the
% mean over the two visit means of beta and of tempo (Hz, log axis), built by
% buildVisitMatrices_2026 from the same run and tempo file that
% reportSEMReliability_2026 uses. Per shape: Spearman rho between participant
% mean beta and participant mean log tempo with a participant-resampled 95%
% percentile CI. Cursive has no tempo by design and is not plotted.
% Descriptive only (not registered).
%
% INPUTS (name-value): trialFile (default newest trial_level_results_2*.mat),
%   tempoFile (default trial_tempo_<same run tag>.mat), param ("Beta_SG6_IRLS"),
%   nBoot (5000), seed (20261203)
% Writes figures/betaVsTempo_N<n>_<ts>.png and data/processed/betaVsTempo_N<n>_<ts>.csv.
% FAILS LOUDLY if the tempo file is not from the same run or trials do not match.
% d.s.fraser@bham.ac.uk
arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.trialFile string = ""
    options.tempoFile string = ""
    options.param (1,1) string = "Beta_SG6_IRLS"
    options.nBoot (1,1) double {mustBeInteger, mustBePositive} = 5000
    options.seed (1,1) double = 20261203
end
Co = cohortConfig(options.cohort); root = Co.root;
proc = Co.proc; figDir = Co.fig;
trialFile = newestFile(options.trialFile, proc, 'trial_level_results_2*.mat');
runTag = char(regexp(trialFile, '\d{8}_\d{6}', 'match', 'once'));
if options.tempoFile == "", options.tempoFile = fullfile(proc, sprintf('trial_tempo_%s.mat', runTag)); end
tempoFile = char(options.tempoFile);
assert(isfile(tempoFile), 'plotBetaVsTempo:noTempo', 'No tempo file for run %s (%s). Run extractTrialTempo_2026 first.', runTag, tempoFile);
R = load(trialFile, 'allResults').allResults; Tt = load(tempoFile, 'T').T;
key = {'ParticipantID', 'Session', 'TrialNum'}; R = sortrows(R, key); Tt = sortrows(Tt, key);
assert(height(R) == height(Tt) && isequal(R{:, key}, Tt{:, key}) && isequal(R.ShapeType, Tt.ShapeType), ...
    'plotBetaVsTempo:mismatch', 'Tempo file %s does not match run %s trial-for-trial.', tempoFile, trialFile);
R.Tempo_Hz = Tt.Tempo_Hz; param = char(options.param);
names = ["phi=0.4", "phi=0.8", "Ellipse", "Square"]; col = lines(4); rows = cell(4, 1);
rng(options.seed, 'twister');   % generator pinned 2026-12-06: plain rng(seed) kept whatever type the session had
fig = figure('Visible', 'off', 'Position', [100 100 760 560]); ax = axes(fig); hold(ax, 'on');
for s = 1:4
    Rs = R(R.ShapeType == s, :);
    [ids, XB] = buildVisitMatrices_2026(Rs, param); [idsF, XF] = buildVisitMatrices_2026(Rs, 'Tempo_Hz');
    assert(isequal(ids, idsF), 'plotBetaVsTempo:ids', 'Shape %d: tempo participants differ from beta participants.', s);
    b = mean(XB{1}, 2); f = mean(XF{1}, 2); n = numel(ids);
    rho = corr(b, log(f), 'Type', 'Spearman'); boot = randi(n, n, options.nBoot);
    rb = arrayfun(@(j) corr(b(boot(:, j)), log(f(boot(:, j))), 'Type', 'Spearman'), 1:options.nBoot);
    scatter(ax, f, b, 28, col(s, :), 'filled', 'MarkerFaceAlpha', 0.7, 'DisplayName', sprintf('%s (rho %.2f)', names(s), rho));
    rows{s} = {s, names(s), n, median(f), mean(b), rho, prctile(rb, 2.5), prctile(rb, 97.5)};
end
set(ax, 'XScale', 'log'); xlabel(ax, 'Tempo (Hz), participant mean of visit means'); ylabel(ax, strrep(param, '_', '\_'));
legend(ax, 'Location', 'best'); title(ax, sprintf('Beta against tempo, n = %d per shape (descriptive)', n), 'FontWeight', 'normal');
S = cell2table(vertcat(rows{:}), 'VariableNames', {'ShapeType', 'ShapeName', 'n', 'TempoMedian_Hz', 'MeanBeta', 'Spearman_rho', 'rho_LB', 'rho_UB'});
ts = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
if ~exist(figDir, 'dir'), mkdir(figDir); end
png = fullfile(figDir, sprintf('betaVsTempo_N%d_%s.png', n, ts)); exportgraphics(fig, png, 'Resolution', 300); close(fig);
file = fullfile(proc, sprintf('betaVsTempo_N%d_%s.csv', n, ts)); writeTableVerified(S, file);
disp(S); fprintf('Sources: %s\n         %s\nWrote %s\n      %s\n', trialFile, tempoFile, png, file);
out = struct('table', S, 'file', file, 'png', png, 'trialFile', trialFile, 'tempoFile', tempoFile);
end
