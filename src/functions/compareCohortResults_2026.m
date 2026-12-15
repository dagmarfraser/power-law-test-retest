function out = compareCohortResults_2026(options)
% compareCohortResults_2026 - Side-by-side headline numbers for two cohorts (default cohort2025 vs cohort2026)
%
% Reads each cohort's NEWEST outputs from its own folder (cohortConfig) and puts
% them side by side per shape. Nothing is recomputed here: every value is read
% from a file another pipeline function wrote, and the file names are logged.
% The cohorts are compared, never pooled. Shapes 1-4 share one protocol; shape 5
% ("Cursive") is a different item per cohort (cohortConfig.handwritingItem).
%
% Per shape and cohort: N, mean beta, ICC(A,1) [95% CI] and Koo & Li class on the
% LB, Zou N, SEM and MDC95 (absolute), MDC95 as % of mean, V2-V1 shift [95% CI]
% and TOST (+/-0.03), within-visit ICC V1/V2, and MeanJerk_SG ICC(A,1) [95% CI].
% Per cohort: trials, participants, retest interval median/IQR/range (days),
% and templated trials too short (< 2 s) for tempo.
%
% Writes data/processed/cohortCompare/cohortCompare_<a>_vs_<b>_<ts>.csv and a
% .txt log with the same numbers and the source files.
% USAGE: out = compareCohortResults_2026();
%        out = compareCohortResults_2026(cohorts=["cohort2025" "cohort2026"]);
% d.s.fraser@bham.ac.uk
arguments
    options.cohorts (1,2) string = ["cohort2025" "cohort2026"]
    options.param (1,1) string = "Beta_SG6_IRLS"
end
shapes = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"];
rows = {}; log = strings(0, 1); src = strings(0, 1);
for c = options.cohorts
    Co = cohortConfig(c);
    [n, trialMat] = cohortN(c); Nn = sprintf('N%d', n);
    rd = @(pat) readNewest(Co.proc, pat);
    [I, f1] = rd('icc_results_2*.csv'); I = I(I.ICCType == "absolute", :);
    [S, f2] = rd(['semReliability_' Nn '_*.csv']);
    [T, f3] = rd(['tostShift_' Nn '_*.csv']);
    [A, f4] = rd(['stability_agreement_' Nn '_*.csv']);
    [G, f5] = rd(['retestInterval_participants_' Nn '_*.csv']);
    P = readtable(fullfile(Co.proc, 'icc_power_output.csv'), 'TextType', 'string');
    [TR, f6] = rd('trial_level_results_2*.csv');
    tempoF = strrep(trialMat, 'trial_level_results_', 'trial_tempo_');
    TT = load(tempoF, 'T'); TT = TT.T;
    if ~ismember('TempoTooShort', TT.Properties.VariableNames)   % tempo files written before 2026-12-15 lack the flag
        TT.TempoTooShort = TT.TempoDefined & TT.NumSamplesTempo < 2*240;
    end
    src = [src; string(c) + ": " + strjoin([f1 f2 f3 f4 f5 f6 string(tempoF)], ', ')]; %#ok<AGROW>
    assert(numel(unique(TR.ParticipantID)) == n, 'compareCohortResults:N', '%s: trial file N differs from cohortN', c);
    gap = G.Interval_days;
    log(end+1) = sprintf('%s (%s): %d participants, %d trials; retest interval median %.1f d (IQR %.1f to %.1f, range %.1f to %.1f); templated trials < 2 s for tempo: %d; handwriting item: %s', ...
        c, Co.label, n, height(TR), median(gap), prctile(gap, 25), prctile(gap, 75), min(gap), max(gap), sum(TT.TempoTooShort), Co.handwritingItem); %#ok<AGROW>
    for s = 1:5
        b = I(I.ShapeName == shapes(s) & I.Parameter == options.param, :);
        j = I(I.ShapeName == shapes(s) & I.Parameter == "MeanJerk_SG", :);
        e = S(S.ShapeName == shapes(s), :); t = T(T.ShapeName == shapes(s), :);
        a = A(A.ShapeName == shapes(s), :); p = P(P.ShapeName == shapes(s), :);
        assert(all([height(b) height(j) height(e) height(t) height(a) height(p)] == 1), 'compareCohortResults:rows', '%s %s: missing or duplicate rows', c, shapes(s));
        rows{end+1} = table(string(c), s, shapes(s), n, e.Mean, b.ICC_BetweenVisit, b.ICC_BetweenVisit_LB, b.ICC_BetweenVisit_UB, ...
            kooLi(b.ICC_BetweenVisit_LB), p.N_required, e.SEM_A, e.MDC95_A, a.MDC95_pctOfMean, t.Shift, t.CI95_Lo, t.CI95_Hi, logical(t.Equivalent), ...
            a.ICC_withinV1, a.ICC_withinV2, j.ICC_BetweenVisit, j.ICC_BetweenVisit_LB, j.ICC_BetweenVisit_UB, ...
            'VariableNames', {'Cohort', 'ShapeType', 'ShapeName', 'N', 'MeanBeta', 'ICC_A1', 'ICC_LB', 'ICC_UB', 'KooLi_LB', 'ZouN', ...
            'SEM_A', 'MDC95_A', 'MDC95_pctMean', 'Shift_V2minusV1', 'Shift_LB', 'Shift_UB', 'TOST_equiv_0p03', ...
            'ICC_withinV1', 'ICC_withinV2', 'Jerk_ICC_A1', 'Jerk_LB', 'Jerk_UB'}); %#ok<AGROW>
    end
end
R = vertcat(rows{:});
log(end+1) = "";
for s = 1:5
    for c = options.cohorts
        r = R(R.Cohort == c & R.ShapeType == s, :);
        log(end+1) = sprintf('%-8s %-7s N=%d beta %.3f | ICC(A,1) %.3f [%.3f, %.3f] %s | Zou N %g | SEM %.4f MDC95 %.3f (%.0f%% of mean) | shift %+.4f [%+.4f, %+.4f] TOST %d | within V1/V2 %.2f/%.2f | jerk ICC %.3f [%.3f, %.3f]', ...
            r.ShapeName, c, r.N, r.MeanBeta, r.ICC_A1, r.ICC_LB, r.ICC_UB, r.KooLi_LB, r.ZouN, r.SEM_A, r.MDC95_A, r.MDC95_pctMean, ...
            r.Shift_V2minusV1, r.Shift_LB, r.Shift_UB, r.TOST_equiv_0p03, r.ICC_withinV1, r.ICC_withinV2, r.Jerk_ICC_A1, r.Jerk_LB, r.Jerk_UB); %#ok<AGROW>
    end
end
log = [log(:); ""; "Sources:"; src(:)];
outDir = fullfile(cohortConfig("cohort2026").proc, 'cohortCompare');
if ~isfolder(outDir), mkdir(outDir); end
ts = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
stem = fullfile(outDir, sprintf('cohortCompare_%s_vs_%s_%s', options.cohorts(1), options.cohorts(2), ts));
writeTableVerified(R, [stem '.csv']); writelines(log, [stem '.txt']);
fprintf('%s\n', log{:}); fprintf('Saved: %s.csv and .txt\n', stem);
out = struct('table', R, 'log', log, 'file', string([stem '.csv']));
end

function [T, name] = readNewest(folder, pattern)
d = dir(fullfile(folder, pattern));
assert(~isempty(d), 'compareCohortResults:notFound', 'No %s in %s', pattern, folder);
[~, i] = max([d.datenum]); name = string(d(i).name);
T = readtable(fullfile(folder, d(i).name), 'VariableNamingRule', 'preserve', 'TextType', 'string');
end

function c = kooLi(lb)
names = ["poor", "moderate", "good", "excellent"];
c = names(discretize(lb, [-Inf 0.5 0.75 0.9 Inf]));
end
