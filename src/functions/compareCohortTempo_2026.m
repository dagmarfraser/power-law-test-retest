function out = compareCohortTempo_2026(options)
% compareCohortTempo_2026 - Is the between-cohort beta difference (and the 2025 cohort's practice effect) tempo?
%
% EXPLORATORY sensitivity analysis between two cohorts (default cohort2025 vs cohort2026),
% asked by Dagmar 2026-12-15 after compareCohortResults_2026 showed the 2025 cohort with higher
% mean beta and a V2 > V1 shift on the curved shapes. Cohorts are compared, not pooled:
% each cohort's own reliability numbers stay in its own files. Templated shapes 1-4 only
% (Cursive has no tempo by design, and its item differs between cohorts).
%
% Per shape:
%  A  Cohort difference in participant mean beta (mean of the two visit means), and in
%     tempo (mean of participant log tempo, reported as % faster).
%  B  Within-person route: b = pooled within participant x visit slope of trial beta on
%     trial log(tempo) (the reportSEMReliability_2026 estimator, per cohort). Beta
%     difference expected from tempo = b x (log tempo difference); the rest is "left over".
%     b used = mean of the two cohorts' b; each cohort's b is also reported.
%  C  Between-person route: participant mean beta ~ 1 + C2025 + logTempo (OLS); cohort
%     coefficient unadjusted vs adjusted, and the C2025 x logTempo interaction (parallel
%     slopes check).
%  D  Within-cohort practice effect: V2-V1 beta shift, tempo shift, shift from tempo
%     (own b) and shift left over (reproduces reportSEMReliability_2026's AdjBetaShift).
% CIs: 95% percentile, participants resampled WITHIN each cohort (nBoot, threefry seed),
% b re-estimated in each resample. Trials with NaN tempo (TempoTooShort, < 2 s) drop out
% of the tempo means and the slope, never filled.
%
% Writes data/processed/cohortCompare/cohortTempo_<a>_vs_<b>_<ts>.csv and .txt.
% USAGE: out = compareCohortTempo_2026();
% d.s.fraser@bham.ac.uk
arguments
    options.cohorts (1,2) string = ["cohort2025" "cohort2026"]
    options.param (1,1) string = "Beta_SG6_IRLS"
    options.nBoot (1,1) double {mustBeInteger, mustBePositive} = 5000
    options.seed (1,1) double = 20261215
end
shapeNames = ["phi=0.4", "phi=0.8", "Ellipse", "Square"];
param = char(options.param);
rng(options.seed, 'threefry');
D = struct(); src = strings(0, 1);
for k = 1:2
    c = options.cohorts(k); Co = cohortConfig(c);
    [~, trialMat] = cohortN(c);
    tempoMat = strrep(trialMat, 'trial_level_results_', 'trial_tempo_');
    assert(isfile(tempoMat), 'compareCohortTempo:noTempo', '%s: no tempo file %s', c, tempoMat);
    R = load(trialMat, 'allResults').allResults; Tt = load(tempoMat, 'T').T;
    key = {'ParticipantID', 'Session', 'TrialNum'};
    R = sortrows(R, key); Tt = sortrows(Tt, key);
    assert(height(R) == height(Tt) && isequal(R{:, key}, Tt{:, key}) && isequal(R.ShapeType, Tt.ShapeType), ...
        'compareCohortTempo:mismatch', '%s: tempo file does not match the trial file trial-for-trial.', c);
    R.LogTempo = log(Tt.Tempo_Hz);
    R.BetaDev = cellDev(R, param); R.LogTempoDev = cellDev(R, 'LogTempo');
    src(end+1) = sprintf('%s (%s): %s + %s', c, Co.label, trialMat, tempoMat); %#ok<AGROW>
    for s = 1:4
        m = R.ShapeType == s;
        [ids, XB] = buildVisitMatrices_2026(R(m, :), param);
        [idsL, XL] = buildVisitMatrices_2026(R(m, :), 'LogTempo');
        assert(isequal(ids, idsL) && size(XB{1}, 2) == 2, 'compareCohortTempo:ids', '%s shape %d: beta/tempo participants or visits differ.', c, s);
        [sxy, sxx] = perParticipantSums(R(m, :), ids);
        D(k, s).xb = XB{1}; D(k, s).xl = XL{1}; D(k, s).sxy = sxy; D(k, s).sxx = sxx;
    end
end
n = [size(D(1, 1).xb, 1), size(D(2, 1).xb, 1)];
bootIdx = {randi(n(1), n(1), options.nBoot), randi(n(2), n(2), options.nBoot)};

rows = cell(4, 1); txt = strings(0, 1);
txt(end+1) = sprintf('compareCohortTempo_2026 (EXPLORATORY): %s (n=%d) minus %s (n=%d), %s, %d participant resamples within cohort, seed %d', ...
    options.cohorts(1), n(1), options.cohorts(2), n(2), param, options.nBoot, options.seed);
for s = 1:4
    est = statsFor(D(:, s), {1:n(1), 1:n(2)}');
    B = nan(options.nBoot, numel(est));
    for j = 1:options.nBoot
        B(j, :) = statsFor(D(:, s), {bootIdx{1}(:, j), bootIdx{2}(:, j)}');
    end
    lo = prctile(B, 2.5); hi = prctile(B, 97.5);
    o = struct('ShapeType', s, 'ShapeName', shapeNames(s), 'nA', n(1), 'nB', n(2));
    for q = 1:numel(est)
        o.(statNames(q)) = est(q); o.(statNames(q) + "_LB") = lo(q); o.(statNames(q) + "_UB") = hi(q);
    end
    rows{s} = struct2table(o);
    g = @(nm) [o.(nm), o.(nm + "_LB"), o.(nm + "_UB")];
    f = @(v) sprintf('%+.4f [%+.4f, %+.4f]', v);
    txt(end+1) = ""; %#ok<AGROW>
    txt(end+1) = sprintf('%s', shapeNames(s)); %#ok<AGROW>
    txt(end+1) = sprintf('  A  mean beta %.4f vs %.4f; difference %s; tempo %+.1f%% [%+.1f, %+.1f] (2025 cohort faster if +)', ...
        o.MeanBetaA, o.MeanBetaB, f(g("dBeta")), 100*(exp(g("dLogTempo")) - 1)); %#ok<AGROW>
    txt(end+1) = sprintf('  B  within-person slope b: %s %.4f [%.4f, %.4f], %s %.4f [%.4f, %.4f]; expected from tempo %s; left over %s (%.0f%% of the difference explained)', ...
        options.cohorts(1), g("bA"), options.cohorts(2), g("bB"), f(g("dBetaFromTempo")), f(g("dBetaLeftOver")), 100*o.dBetaFromTempo/o.dBeta); %#ok<AGROW>
    txt(end+1) = sprintf('  C  between-person OLS: cohort effect unadjusted %s, adjusted for log tempo %s; slope on log tempo %s; cohort x log tempo %s', ...
        f(g("ols_Cohort_unadj")), f(g("ols_Cohort_adj")), f(g("ols_LogTempo")), f(g("ols_Interaction"))); %#ok<AGROW>
    txt(end+1) = sprintf('  D  V2-V1 %s: beta %s, tempo %+.1f%%, from tempo %s, left over %s (%.0f%% of the shift explained by tempo)', ...
        options.cohorts(1), f(g("shiftA")), 100*o.shiftLogTempoA, f(g("shiftFromTempoA")), f(g("shiftLeftOverA")), 100*o.shiftFromTempoA/o.shiftA); %#ok<AGROW>
    txt(end+1) = sprintf('     V2-V1 %s: beta %s, tempo %+.1f%%, from tempo %s, left over %s (%.0f%% of the shift explained by tempo)', ...
        options.cohorts(2), f(g("shiftB")), 100*o.shiftLogTempoB, f(g("shiftFromTempoB")), f(g("shiftLeftOverB")), 100*o.shiftFromTempoB/o.shiftB); %#ok<AGROW>
end
T = vertcat(rows{:});
T.pctDiffExplainedByTempo = 100 * T.dBetaFromTempo ./ T.dBeta;
T.pctShiftExplainedByTempoA = 100 * T.shiftFromTempoA ./ T.shiftA; T.pctShiftExplainedByTempoB = 100 * T.shiftFromTempoB ./ T.shiftB;
rng01 = @(v) sprintf('%+.4f to %+.4f', min(v), max(v));
xs = @(nm) sum(T.(nm + "_LB") > 0 | T.(nm + "_UB") < 0);
txt(end+1) = ""; txt(end+1) = "Summary across shapes 1-4 (ranges of the per-shape values above):";
txt(end+1) = sprintf('  tempo difference %+.1f%% to %+.1f%%; tempo CIs excluding 0: %d of 4', 100*(exp(min(T.dLogTempo))-1), 100*(exp(max(T.dLogTempo))-1), xs("dLogTempo"));
txt(end+1) = sprintf('  mean beta difference %s; CIs excluding 0: %d of 4', rng01(T.dBeta), xs("dBeta"));
txt(end+1) = sprintf('  cohort effect adjusted for log tempo %s; CIs excluding 0: %d of 4; cohort x log tempo CIs excluding 0: %d of 4', rng01(T.ols_Cohort_adj), xs("ols_Cohort_adj"), xs("ols_Interaction"));
txt(end+1) = sprintf('  V2-V1 tempo change: %s %+.1f%% to %+.1f%%, %s %+.1f%% to %+.1f%%', options.cohorts(1), 100*min(T.shiftLogTempoA), 100*max(T.shiftLogTempoA), options.cohorts(2), 100*min(T.shiftLogTempoB), 100*max(T.shiftLogTempoB));
txt(end+1) = sprintf('  V2-V1 shift left over after tempo, CIs excluding 0: %s %d of 4, %s %d of 4', options.cohorts(1), xs("shiftLeftOverA"), options.cohorts(2), xs("shiftLeftOverB"));
txt = [txt(:); ""; "Sources:"; src(:)];
outDir = fullfile(cohortConfig("cohort2026").proc, 'cohortCompare');
if ~isfolder(outDir), mkdir(outDir); end
stem = fullfile(outDir, sprintf('cohortTempo_%s_vs_%s_%s', options.cohorts(1), options.cohorts(2), char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))));
writeTableVerified(T, [stem '.csv']); writelines(txt, [stem '.txt']);
fprintf("%s\n", txt{:}); fprintf('Saved: %s.csv and .txt\n', stem);
out = struct('table', T, 'log', txt, 'file', string([stem '.csv']));
end

function v = statsFor(Ds, idx)
% Ds(1) = cohort A, Ds(2) = cohort B; idx{k} = participant rows (resample) for cohort k
b = zeros(2, 1); mb = cell(2, 1); ml = cell(2, 1); sh = zeros(2, 1); shl = zeros(2, 1);
for k = 1:2
    q = idx{k}; d = Ds(k);
    b(k) = sum(d.sxy(q)) / sum(d.sxx(q));
    mb{k} = mean(d.xb(q, :), 2); ml{k} = mean(d.xl(q, :), 2);
    sh(k) = mean(d.xb(q, 2) - d.xb(q, 1)); shl(k) = mean(d.xl(q, 2) - d.xl(q, 1));
end
dBeta = mean(mb{1}) - mean(mb{2}); dL = mean(ml{1}) - mean(ml{2});
bBar = mean(b); fromT = bBar * dL;
y = [mb{1}; mb{2}]; c2025 = [ones(numel(mb{1}), 1); zeros(numel(mb{2}), 1)]; lt = [ml{1}; ml{2}] - mean([ml{1}; ml{2}]);
c1 = [ones(size(y)) c2025] \ y; c2 = [ones(size(y)) c2025 lt] \ y; c3 = [ones(size(y)) c2025 lt c2025.*lt] \ y;
v = [mean(mb{1}), mean(mb{2}), dBeta, dL, b(1), b(2), fromT, dBeta - fromT, c1(2), c2(2), c2(3), c3(4), ...
     sh(1), shl(1), b(1)*shl(1), sh(1) - b(1)*shl(1), sh(2), shl(2), b(2)*shl(2), sh(2) - b(2)*shl(2)];
end

function nm = statNames(q)
names = ["MeanBetaA", "MeanBetaB", "dBeta", "dLogTempo", "bA", "bB", "dBetaFromTempo", "dBetaLeftOver", ...
    "ols_Cohort_unadj", "ols_Cohort_adj", "ols_LogTempo", "ols_Interaction", ...
    "shiftA", "shiftLogTempoA", "shiftFromTempoA", "shiftLeftOverA", "shiftB", "shiftLogTempoB", "shiftFromTempoB", "shiftLeftOverB"];
nm = names(q);
end

function dev = cellDev(R, col)
% deviation of each trial from its participant x visit x shape cell mean (as reportSEMReliability_2026)
[g, ~] = findgroups(R.ParticipantID, R.Visit, R.ShapeType);
mu = accumarray(g, R.(col), [], @(v) mean(v, 'omitnan'));
dev = R.(col) - mu(g);
end

function [sxy, sxx] = perParticipantSums(Rs, ids)
sxy = nan(numel(ids), 1); sxx = sxy;
for p = 1:numel(ids)
    m = Rs.ParticipantID == ids(p) & isfinite(Rs.BetaDev) & isfinite(Rs.LogTempoDev);
    sxy(p) = sum(Rs.BetaDev(m) .* Rs.LogTempoDev(m)); sxx(p) = sum(Rs.LogTempoDev(m).^2);
end
end
