function out = reportReliabilityVsSessions_2026(options)
% reportReliabilityVsSessions_2026 - Between-visit ICC(A,1) against the number of sessions averaged per visit
%
% The headline ICC is for a visit mean of three sessions (about 10 trials per
% shape per session). This answers "what would a shorter protocol give": for
% k = 1, 2, 3 sessions per visit, the visit value is the mean of k session
% means (same aggregation as runICC_2026), using the same session positions at
% both visits. Every subset of k of the 3 session positions is evaluated;
% "first k" (sessions 1..k, what a shorter protocol would have recorded) is
% reported with its 95% CI, and the mean and range over subsets beside it.
% SEM_A from semFromVisitMatrix_2026. Descriptive, not registered.
%
% INPUTS (name-value): trialFile (default newest trial_level_results_2*.csv),
%   param ("Beta_SG6_IRLS")
% Writes data/processed/reliabilityVsSessions_N<n>_<ts>.csv (one row per shape x k)
%   and figures/reliabilityVsSessions_N<n>_<ts>.png.
% FAILS LOUDLY unless every participant has 2 visits x 3 sessions with a finite
% session mean for every shape.
% d.s.fraser@bham.ac.uk
arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.trialFile string = ""
    options.param (1,1) string = "Beta_SG6_IRLS"
end
Co = cohortConfig(options.cohort); root = Co.root;
proc = Co.proc; figDir = Co.fig;
trialFile = newestFile(options.trialFile, proc, 'trial_level_results_2*.csv');
T = readtable(trialFile, 'VariableNamingRule', 'preserve'); p = char(options.param);
assert(ismember(p, T.Properties.VariableNames), 'relVsSessions:noParam', 'Missing column %s', p);
S = aggregateToSessionMeans(T, {p});
ids = unique(S.ParticipantID); sT = unique(S.ShapeType)'; n = numel(ids); nK = 3;
assert(isequal(unique(S.Visit)', 1:2) && isequal(unique(S.SessionInVisit)', 1:nK), 'relVsSessions:design', 'Expected visits 1:2 and sessions-in-visit 1:3.');
names = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"]; rows = {};
for s = sT
    C = nan(n, 2, nK); nT = nan(n, 2, nK);                    % participant x visit x session-in-visit
    for i = 1:n
        for v = 1:2
            for j = 1:nK
                k = S.ParticipantID == ids(i) & S.ShapeType == s & S.Visit == v & S.SessionInVisit == j;
                assert(nnz(k) == 1 && ~isnan(S.(p)(k)), 'relVsSessions:missingCell', ...
                    'ID %d shape %d visit %d session %d: %d rows or NaN mean (need exactly 1 finite).', ids(i), s, v, j, nnz(k));
                C(i, v, j) = S.(p)(k); nT(i, v, j) = S.([p '_nValid'])(k);
            end
        end
    end
    for k = 1:nK
        sub = nchoosek(1:nK, k); icc = nan(size(sub, 1), 1);
        for q = 1:size(sub, 1), r = computeICC(mean(C(:, :, sub(q, :)), 3), 'absolute'); icc(q) = r.icc; end
        X = mean(C(:, :, 1:k), 3); r = computeICC(X, 'absolute'); e = semFromVisitMatrix_2026(X);
        rows(end+1, :) = {s, names(s), k, mean(sum(nT(:, :, 1:k), 3), 'all'), n, r.icc, r.lb, r.ub, e.SEM_A, ...
            size(sub, 1), mean(icc), min(icc), max(icc)}; %#ok<AGROW>
    end
end
R = cell2table(rows, 'VariableNames', {'ShapeType', 'ShapeName', 'kSessions', 'meanValidTrialsPerVisit', 'n', 'ICC_A_firstK', 'ICC_A_LB', 'ICC_A_UB', ...
    'SEM_A_firstK', 'nSubsets', 'ICC_A_subsetMean', 'ICC_A_subsetMin', 'ICC_A_subsetMax'});
ts = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
fig = figure('Visible', 'off', 'Position', [100 100 260*numel(sT) 300]); tl = tiledlayout(fig, 1, numel(sT), 'TileSpacing', 'compact', 'Padding', 'compact');
for s = sT
    q = R(R.ShapeType == s, :); ax = nexttile(tl); hold(ax, 'on');
    errorbar(ax, q.kSessions, q.ICC_A_firstK, q.ICC_A_firstK - q.ICC_A_LB, q.ICC_A_UB - q.ICC_A_firstK, 'ko-', 'MarkerFaceColor', 'k');
    plot(ax, q.kSessions, q.ICC_A_subsetMean, 's--', 'Color', [0.5 0.5 0.5]); yline(ax, 0.75, 'k:');
    xlim(ax, [0.5 nK + 0.5]); ylim(ax, [0 1]); xticks(ax, 1:nK); title(ax, names(s), 'FontWeight', 'normal'); xlabel(ax, 'sessions per visit');
    if s == sT(1), ylabel(ax, 'ICC(A,1) [95% CI]'); legend(ax, {'first k', 'mean over subsets'}, 'Location', 'southeast', 'Box', 'off'); end
end
fF = fullfile(figDir, sprintf('reliabilityVsSessions_N%d_%s.png', n, ts)); exportgraphics(fig, fF, 'Resolution', 300); close(fig);
fR = fullfile(proc, sprintf('reliabilityVsSessions_N%d_%s.csv', n, ts)); writeTableVerified(R, fR);
fprintf('ICC(A,1) of %s against sessions per visit, n = %d (%s)\n', p, n, trialFile); disp(R);
fprintf('Wrote %s\n      %s\n', fR, fF);
out = struct('table', R, 'files', {{fR, fF}});
end
