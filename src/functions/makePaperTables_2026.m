function out = makePaperTables_2026(options)
% makePaperTables_2026 - Assemble the paper's reliability tables from saved outputs (new here: CCC and limits of agreement)
%
% Joins the newest saved outputs so no table is put together by hand:
%   Table1_reliability  trials, mean beta, between-person SD, ICC(A,1) [CI], Koo & Li
%                       class (from the CI lower bound), SEM_A, MDC95, MDC95/ref,
%                       tempo-adjusted ICC      <- icc_results, semReliability, trial file
%   Table2_tempo        tempo ICC, slope, tempo-adjusted ICC/SEM, visit shifts <- semReliability
%   TableS1_agreement   Pearson, Spearman, ICC(3,1), ICC(A,1), Lin's CCC, shift,
%                       limits of agreement, TOST <- stability_agreement, tostShift, concordance toolbox
%   check_concordance   toolbox CCC and limits beside computeCCC and stability_agreement
%   sources             every input file used
% Computed here, on the buildVisitMatrices_2026 visit matrix, with the pinned
% concordance toolbox (useConcordance): Lin's CCC with its Z-transform interval
% (linCCC), and the limits of agreement of visit 2 minus visit 1 with their
% intervals (limitsOfAgreement, Bland & Altman 1999). Nothing else is new.
% CCC_LB/UB are not the ICC(A,1) bounds rescaled: Lin's interval takes the two
% visits as fixed, the ICC(A,1) one as a sample of visits, which is wider when
% the mean shifts between visits. The class in Table 1 stays with the ICC.
%
% INPUTS (name-value): param ("Beta_SG6_IRLS"), outDir (default reports/paper/tables_<ts>)
% FAILS LOUDLY if the inputs are not from the same run: ICC(A,1) in icc_results,
%   semReliability and stability_agreement, and the ICC recomputed from the
%   trial file, must agree to 1e-6 per shape; n must agree. The toolbox CCC must
%   match computeCCC and the exact ICC(A,1) identity to 1e-9, and its limits must
%   match stability_agreement to 1e-6.
% d.s.fraser@bham.ac.uk
arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.param (1,1) string = "Beta_SG6_IRLS"
    options.outDir string = ""
end
Co = cohortConfig(options.cohort); toolbox = useConcordance();
proc = Co.proc; param = char(options.param);
src.trial = newestFile("", proc, 'trial_level_results_2*.csv');
src.icc   = newestFile("", proc, 'icc_results_2*.csv');
src.sem   = newestFile("", proc, 'semReliability_N*.csv');
src.stab  = newestFile("", proc, 'stability_agreement_N*.csv');
src.tost  = newestFile("", proc, 'tostShift_N*.csv');
rd = @(f) readtable(f, 'VariableNamingRule', 'preserve');
T = rd(src.trial); I = rd(src.icc); S = rd(src.sem); A = rd(src.stab); O = rd(src.tost);
I = I(strcmp(string(I.Parameter), param) & strcmp(string(I.ICCType), 'absolute'), :);
[ids, X, sT] = buildVisitMatrices_2026(T, param); n = numel(ids);
names = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"]; cls = ["poor", "moderate", "good", "excellent"];
t1 = cell(numel(sT), 1); t2 = t1; t3 = t1; t4 = t1;
for k = 1:numel(sT)
    s = sT(k); i = one(I, s); m = one(S, s); a = one(A, s); o = one(O, s); icc = computeICC(X{k}, 'absolute');
    c = linCCC(X{k}(:, 1), X{k}(:, 2)); own = computeCCC(X{k});
    loa = limitsOfAgreement(X{k}(:, 2), X{k}(:, 1));   % first minus second argument: visit 2 - visit 1
    same = [i.ICC_BetweenVisit, m.ICC_A, a.ICC_absolute] - icc.icc;
    assert(all(abs(same) < 1e-6) && m.n == n && a.n == n && o.n == n, 'makePaperTables:differentRuns', ...
        'Shape %d: inputs are not from the same run (ICC differences %s, n %d/%d/%d/%d).', s, mat2str(same, 3), n, m.n, a.n, o.n);
    gap = [c.ccc - own.ccc, c.ccc / (1 - (1 - c.ccc) / n) - icc.icc];
    gapLoA = [loa.bias, loa.lowerLimit, loa.upperLimit] - [a.MeanShift, a.LoA_LB, a.LoA_UB];
    assert(c.n == n && loa.n == n && all(abs(gap) < 1e-9) && all(abs(gapLoA) < 1e-6), 'makePaperTables:concordance', ...
        'Shape %d: concordance v%s disagrees with our values (CCC %s, limits %s, n %d/%d/%d).', s, toolbox.version, mat2str(gap, 3), mat2str(gapLoA, 3), n, c.n, loa.n);
    q = T.ShapeType == s;
    t1{k} = {names(s), sum(q), sum(q & isfinite(T.(param))), m.Mean, m.SD_between, icc.icc, icc.lb, icc.ub, cls(discretize(icc.lb, [-Inf 0.5 0.75 0.9 Inf])), ...
        m.SEM_A, m.SEM_A_LB, m.SEM_A_UB, m.MDC95_A, m.MDC95_A_LB, m.MDC95_A_UB, m.MDC95_ref, m.MDC95_over_ref, m.MDC95_over_ref_LB, m.MDC95_over_ref_UB, m.Adj_ICC_A};
    t2{k} = {names(s), m.TempoMedian_Hz, m.Tempo_ICC_A, m.Tempo_ICC_A_LB, m.Tempo_ICC_A_UB, m.TempoSlope_b, m.TempoSlope_b_LB, m.TempoSlope_b_UB, ...
        m.Adj_ICC_A, m.Adj_ICC_A_LB, m.Adj_ICC_A_UB, m.Adj_SEM_A, m.Adj_SD_between, m.BetaShift, m.BetaShift_LB, m.BetaShift_UB, ...
        m.TempoShift_pct, m.r_dBeta_dLogTempo, m.BetaShiftFromTempo, m.AdjBetaShift, m.AdjBetaShift_LB, m.AdjBetaShift_UB};
    t3{k} = {names(s), n, a.Pearson, a.Spearman, a.ICC_consistency, a.ICC_cons_LB, a.ICC_cons_UB, icc.icc, icc.lb, icc.ub, c.ccc, c.cccCI(1), c.cccCI(2), icc.icc - c.ccc, ...
        a.MeanShift, a.MeanShift_LB, a.MeanShift_UB, loa.lowerLimit, loa.lowerLimitCI(1), loa.lowerLimitCI(2), loa.upperLimit, loa.upperLimitCI(1), loa.upperLimitCI(2), ...
        a.MDC95_pctOfMean, o.Margin, o.CI90_Lo, o.CI90_Hi, o.P_TOST, o.Equivalent};
    t4{k} = {names(s), n, c.ccc, own.ccc, c.cccCI(1), c.cccCI(2), own.lb, own.ub, max(abs(gapLoA))};
end
T1 = cell2table(vertcat(t1{:}), 'VariableNames', {'Shape', 'nTrials', 'nFinite', 'MeanBeta', 'SD_between', 'ICC_A1', 'ICC_A1_LB', 'ICC_A1_UB', 'Class_fromLB', ...
    'SEM_A', 'SEM_A_LB', 'SEM_A_UB', 'MDC95', 'MDC95_LB', 'MDC95_UB', 'MDC95_ref', 'MDC95_over_ref', 'MDC95_over_ref_LB', 'MDC95_over_ref_UB', 'TempoAdj_ICC_A1'});
T2 = cell2table(vertcat(t2{:}), 'VariableNames', {'Shape', 'TempoMedian_Hz', 'Tempo_ICC_A1', 'Tempo_ICC_LB', 'Tempo_ICC_UB', 'TempoSlope_b', 'TempoSlope_b_LB', 'TempoSlope_b_UB', ...
    'TempoAdj_ICC_A1', 'TempoAdj_ICC_LB', 'TempoAdj_ICC_UB', 'TempoAdj_SEM_A', 'TempoAdj_SD_between', 'BetaShift', 'BetaShift_LB', 'BetaShift_UB', ...
    'TempoShift_pct', 'r_dBeta_dLogTempo', 'BetaShiftFromTempo', 'TempoAdj_BetaShift', 'TempoAdj_BetaShift_LB', 'TempoAdj_BetaShift_UB'});
T3 = cell2table(vertcat(t3{:}), 'VariableNames', {'Shape', 'n', 'Pearson', 'Spearman', 'ICC_31', 'ICC_31_LB', 'ICC_31_UB', 'ICC_A1', 'ICC_A1_LB', 'ICC_A1_UB', 'CCC', 'CCC_LB', 'CCC_UB', 'ICC_A1_minus_CCC', ...
    'MeanShift', 'MeanShift_LB', 'MeanShift_UB', 'LoA_Lo', 'LoA_Lo_LB', 'LoA_Lo_UB', 'LoA_Hi', 'LoA_Hi_LB', 'LoA_Hi_UB', 'MDC95_pctOfMean', 'TOST_margin', 'TOST_CI90_Lo', 'TOST_CI90_Hi', 'TOST_p', 'TOST_equivalent'});
T4 = cell2table(vertcat(t4{:}), 'VariableNames', {'Shape', 'n', 'CCC_toolbox', 'CCC_computeCCC', 'CCC_LB_toolbox', 'CCC_UB_toolbox', 'CCC_LB_fromICC', 'CCC_UB_fromICC', 'LoA_maxAbsDiff'});
ts = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
if options.outDir == "", options.outDir = fullfile(Co.reports, 'paper', ['tables_' ts]); end
outDir = char(options.outDir); if ~exist(outDir, 'dir'), mkdir(outDir); end
fn = fieldnames(src); Src = table(string(fn), string(cellfun(@(f) src.(f), fn, 'UniformOutput', false)), 'VariableNames', {'Input', 'File'});
Src(end+1, :) = {"concordance toolbox", "v" + toolbox.version + " (" + toolbox.commit + "), src/reqs"};
files = fullfile(outDir, {'Table1_reliability.csv', 'Table2_tempo.csv', 'TableS1_agreement.csv', 'sources.csv', 'check_concordance.csv'});
writeTableVerified(T1, files{1}); writeTableVerified(T2, files{2}); writeTableVerified(T3, files{3}); writeTableVerified(Src, files{4}); writeTableVerified(T4, files{5});
disp(T1(:, {'Shape', 'nTrials', 'ICC_A1', 'ICC_A1_LB', 'ICC_A1_UB', 'Class_fromLB', 'SEM_A', 'MDC95', 'MDC95_over_ref'}));
disp(T3(:, {'Shape', 'ICC_31', 'ICC_A1', 'CCC', 'CCC_LB', 'CCC_UB', 'MeanShift', 'LoA_Lo', 'LoA_Hi', 'TOST_p'})); disp(T4);
fprintf('n = %d, %s. Wrote 5 files to %s\n', n, param, outDir);
out = struct('Table1', T1, 'Table2', T2, 'TableS1', T3, 'check', T4, 'sources', Src, 'outDir', outDir);
end
function r = one(tbl, s)
r = tbl(tbl.ShapeType == s, :);
assert(height(r) == 1, 'makePaperTables:row', 'Need exactly one row for shape %d, got %d.', s, height(r));
end
