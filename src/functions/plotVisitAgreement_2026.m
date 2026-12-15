function out = plotVisitAgreement_2026(options)
% plotVisitAgreement_2026 - Visit 1 against visit 2 per shape: identity scatter and Bland-Altman
%
% Paper figure "between-visit agreement". Visit means via buildVisitMatrices_2026
% (the runICC_2026 aggregation path). Top row: visit 2 against visit 1 with the
% identity line and ICC(A,1) [95% CI] (computeICC). Bottom row: Bland-Altman,
% difference (V2 - V1) against the mean, with bias, its 95% CI (t) and 95%
% limits of agreement (bias +/- 1.96 SD of the differences).
%
% INPUTS (name-value): trialFile (default newest trial_level_results_2*.csv),
%   param ("Beta_SG6_IRLS")
% Writes figures/visitAgreement_N<n>_<ts>.png and
%   data/processed/visitAgreement_N<n>_<ts>.csv (one row per shape).
% FAILS LOUDLY if a participant x visit x shape cell is missing or visits are not 2.
% d.s.fraser@bham.ac.uk
arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.trialFile string = ""
    options.param (1,1) string = "Beta_SG6_IRLS"
end
Co = cohortConfig(options.cohort); root = Co.root;
proc = Co.proc; figDir = Co.fig;
trialFile = newestFile(options.trialFile, proc, 'trial_level_results_2*.csv');
T = readtable(trialFile, 'VariableNamingRule', 'preserve');
[ids, X, sT] = buildVisitMatrices_2026(T, char(options.param));
n = numel(ids); nS = numel(sT);
assert(size(X{1}, 2) == 2, 'plotVisitAgreement:needTwoVisits', 'Expected 2 visits, got %d.', size(X{1}, 2));
names = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"];
tc = tinv(0.975, n - 1); rows = cell(nS, 1);
fig = figure('Visible', 'off', 'Position', [100 100 300*nS 640]);
tl = tiledlayout(fig, 2, nS, 'TileSpacing', 'compact', 'Padding', 'compact');
for s = 1:nS
    x = X{s}; d = x(:, 2) - x(:, 1); m = mean(x, 2);
    icc = computeICC(x, 'absolute'); bias = mean(d); sd = std(d); se = sd / sqrt(n);
    loa = bias + [-1.96 1.96] * sd; lim = [min(x(:)) max(x(:))] + [-1 1] * 0.05 * range(x(:));
    ax = nexttile(tl, s); hold(ax, 'on');
    plot(ax, lim, lim, 'k--'); scatter(ax, x(:, 1), x(:, 2), 18, 'filled', 'MarkerFaceAlpha', 0.6);
    axis(ax, 'square'); xlim(ax, lim); ylim(ax, lim); xlabel(ax, 'Visit 1'); ylabel(ax, 'Visit 2');
    title(ax, sprintf('%s\nICC(A,1) %.2f [%.2f, %.2f]', names(sT(s)), icc.icc, icc.lb, icc.ub), 'FontWeight', 'normal');
    ax = nexttile(tl, nS + s); hold(ax, 'on');
    scatter(ax, m, d, 18, 'filled', 'MarkerFaceAlpha', 0.6);
    yline(ax, 0, 'k:'); yline(ax, bias, 'k-'); yline(ax, loa(1), 'k--'); yline(ax, loa(2), 'k--');
    xlabel(ax, 'Mean of visits'); ylabel(ax, 'Visit 2 - visit 1');
    title(ax, sprintf('bias %+.3f, LoA [%.3f, %.3f]', bias, loa(1), loa(2)), 'FontWeight', 'normal');
    rows{s} = {sT(s), names(sT(s)), n, icc.icc, icc.lb, icc.ub, bias, bias - tc*se, bias + tc*se, sd, loa(1), loa(2), sum(d < loa(1) | d > loa(2))};
end
title(tl, sprintf('%s, visit means, n = %d', strrep(options.param, '_', '\_'), n));
S = cell2table(vertcat(rows{:}), 'VariableNames', {'ShapeType', 'ShapeName', 'n', 'ICC_A', 'ICC_A_LB', 'ICC_A_UB', ...
    'Bias', 'Bias_LB', 'Bias_UB', 'SD_diff', 'LoA_Lo', 'LoA_Hi', 'nOutsideLoA'});
ts = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
if ~exist(figDir, 'dir'), mkdir(figDir); end
png = fullfile(figDir, sprintf('visitAgreement_N%d_%s.png', n, ts)); exportgraphics(fig, png, 'Resolution', 300); close(fig);
file = fullfile(proc, sprintf('visitAgreement_N%d_%s.csv', n, ts)); writeTableVerified(S, file);
disp(S); fprintf('Source: %s\nWrote %s\n      %s\n', trialFile, png, file);
out = struct('table', S, 'file', file, 'png', png, 'trialFile', trialFile);
end
