function compareRerun(cohort, oldTag, newTag)
% compareRerun - What moved between two dated runs of one cohort (26 Dec 2026 rerun: 264 ppi, straight windows left out)
% USAGE: compareRerun("cohort2026", '20261215', '20261226')     Writes to reports/rerun_<newTag>/: compareRerun_<cohort>.log, and all columns in compareRerun_<cohort>.csv
here = fileparts(mfilename('fullpath')); root = fileparts(fileparts(here)); addpath(here);
out = fullfile(root, 'reports', "rerun_" + newTag); if ~isfolder(out), mkdir(out); end
C = cohortConfig(cohort); P = C.proc; N = sprintf('N%d', cohortN(cohort)); R = fullfile(C.reports, 'R');
lg = fullfile(out, "compareRerun_" + cohort + ".log"); if isfile(lg), delete(lg); end
diary(lg); done = onCleanup(@() diary('off')); fprintf('%s: %s -> %s   (%s)\n', cohort, oldTag, newTag, string(datetime('now')));
nm = ["phi=0.4" "phi=0.8" "Ellipse" "Square" "Handwriting"]; P6 = ["SG6_IRLS" "SG6_LMLS" "SG6_Linear" "BW_IRLS" "BW_LMLS" "BW_Linear"];
%% 1. Trials
[A, fa] = rd(P, 'trial_level_results', oldTag); [B, fb] = rd(P, 'trial_level_results', newTag); key = {'ParticipantID', 'Session', 'TrialNum'}; A = sortrows(A, key); B = sortrows(B, key);
assert(isequal(A{:, key}, B{:, key}) && isequal(A.ShapeType, B.ShapeType), 'compareRerun:trials', 'Trials differ');
fprintf('\n== 1. Trials: %s -> %s ==\n%d trials, %d participants, same trials in both; %d trials with a straight window, %d samples left out\n', fa, fb, height(A), numel(unique(A.ParticipantID)), nnz(B.NumStraight), sum(B.NumStraight));
k = 5.209 / ipadPointsPerMm();
for v = ["PathLength_mm" "MedianVelocity_SG" "MeanAcceleration_SG" "MeanJerk_SG" "MeanJerk_BW"], q = B.(v) ./ A.(v); fprintf('  %-20s new/old %.6f to %.6f (expected %.6f)\n', v, min(q), max(q), k); end
st = B.NumStraight > 0;
for p = P6
    a = A.("Beta_" + p); b = B.("Beta_" + p); d = abs(a - b);
    fprintf('  %-10s |dBeta| max %.3g; without a straight window max %.3g; NaN %d -> %d; mean by shape', p, max(d), max(d(~st)), nnz(isnan(a)), nnz(isnan(b)));
    for s = 1:5, m = A.ShapeType == s; fprintf(' %.4f>%.4f', mean(a(m), 'omitnan'), mean(b(m), 'omitnan')); end, fprintf('\n');
end
%% 2. ICCs: between visits, within visit 1 and within visit 2
A = rd(P, 'icc_results', oldTag); B = rd(P, 'icc_results', newTag); assert(isequal(A(:, {'ShapeType', 'Parameter', 'ICCType'}), B(:, {'ShapeType', 'Parameter', 'ICCType'})), 'ICC rows differ');
fprintf('\n== 2. ICCs, largest |change| over shapes and both ICC types: value (interval bounds) ==\n');
kinds = ["BetweenVisit" "WithinVisit1" "WithinVisit2"]; cls = @(x) discretize(x, [-inf .5 .75 .9 inf]);
grp = ["Beta_" + P6, "VGF", "FitCorr", "kinematics and other"]; g = repmat(numel(grp), height(A), 1);
for i = 1:6, g(A.Parameter == "Beta_" + P6(i)) = i; end, g(startsWith(A.Parameter, "VGF")) = 7; g(startsWith(A.Parameter, "FitCorr")) = 8;
for i = 1:numel(grp)
    m = g == i; if ~any(m), continue; end, fprintf('  %-22s', grp(i));
    for t = kinds, e = @(sfx) max(abs(A.("ICC_" + t + sfx)(m) - B.("ICC_" + t + sfx)(m))); fprintf(' %s %.4f (%.4f, %.4f)', t, e(""), e("_LB"), e("_UB")); end, fprintf('\n');
end
for t = kinds
    c0 = cls(A.("ICC_" + t + "_LB")); c1 = cls(B.("ICC_" + t + "_LB"));
    for i = find(c0 ~= c1 & ~(isnan(c0) & isnan(c1)))', fprintf('  Koo and Li class (lower bound) changed: %s %s %s %s: %.4f -> %.4f\n', t, A.ShapeName(i), A.Parameter(i), A.ICCType(i), A.("ICC_" + t + "_LB")(i), B.("ICC_" + t + "_LB")(i)); end
end
%% 3. Bootstrap intervals (pipelineRobustness: ICC difference from the primary pipeline)
A = rd(P, "pipelineRobustness_" + N, oldTag); B = rd(P, "pipelineRobustness_" + N, newTag); fprintf('\n== 3. Pipelines against SG6_IRLS: intervals excluding 0, old or new ==\n');
for i = find(A.dCI_excludes0 | B.dCI_excludes0)', fprintf('  %s %s: %+.4f [%.4f, %.4f] -> %+.4f [%.4f, %.4f]  excludes 0: %d -> %d\n', A.ShapeName(i), A.Pipeline(i), A.dICC_vs_primary(i), A.dICC_LB(i), A.dICC_UB(i), B.dICC_vs_primary(i), B.dICC_LB(i), B.dICC_UB(i), A.dCI_excludes0(i), B.dCI_excludes0(i)); end
fprintf('  number excluding 0: %d -> %d of %d; class changes %d; largest move of an interval bound %.4f\n', sum(A.dCI_excludes0), sum(B.dCI_excludes0), nnz(~A.IsPrimary), nnz(A.KooLiClass ~= B.KooLiClass), max(abs([A.dICC_LB - B.dICC_LB; A.dICC_UB - B.dICC_UB])));
%% 4. Every dated table of both runs, column by column
fprintf('\n== 4. All result tables: largest change in each (columns in mm units only change by the scale; tables with no change above 1e-6 are counted) ==\n'); rows = {};
F = dir(fullfile(P, "*_" + oldTag + "_*.csv")); pre = unique(regexprep(string({F.name}), "_" + oldTag + "_\d{6}", "|")); quiet = 0;
for q = pre
    z = split(q, "|"); if startsWith(q, ["trial_level" "runDiff" "runPaper" "iccVsCutoff" "trial_tempo" "designCounts"]), continue; end
    fa = newest(dir(fullfile(P, z(1) + "_" + oldTag + "_*" + z(2)))); fb = newest(dir(fullfile(P, z(1) + "_" + newTag + "_*" + z(2)))); if fb == "", fprintf('  %-45s NO NEW FILE\n', z(1)); continue; end
    quiet = quiet + tableDiff(fullfile(P, fa), fullfile(P, fb), z(1));
end
%% 5. R models
fprintf('\n== 5. R outputs ==\n');
for a = ["regAncova" "mediation" "mixedModel" "bayesMixedModel"]
    da = dir(fullfile(R, a + "_" + N + "_*")); da = da([da.isdir]); if a == "bayesMixedModel", oldD = bayesDirs(da, newTag, false); newD = bayesDirs(da, newTag, true); else, oldD = pickD(da, oldTag); newD = pickD(da, newTag); end
    if isempty(newD), fprintf('  %s: no new run\n', a); continue; end
    f = unique(string({dir(fullfile(R, newD(1), '*.csv')).name}));
    for x = f, [u, un] = gather(R, oldD, x); [v, vn] = gather(R, newD, x); if isempty(u) || isempty(v), fprintf('  %s %s: missing\n', a, x); continue; end
        quiet = quiet + tableDiff(u, v, a + "/" + extractBefore(x, ".csv") + " (" + strjoin(un, "+") + " -> " + strjoin(vn, "+") + ")"); end
end
fprintf('Tables with no numeric change above 1e-6 and no text change: %d\n', quiet);
W = vertcat(rows{:}); writetable(W, fullfile(out, "compareRerun_" + cohort + ".csv")); fprintf('Every changed column: compareRerun_%s.csv (%d rows)\n', cohort, height(W));

    function same = tableDiff(a, b, name)
        if ~istable(a), a = rt(a); b = rt(b); end
        if height(a) ~= height(b), fprintf('  %-45s ROWS %d -> %d\n', name, height(a), height(b)); same = 0; return; end
        worst = 0; wc = ""; txt = strings(0); same = 1;
        for vn = intersect(string(a.Properties.VariableNames), string(b.Properties.VariableNames), 'stable')
            x = a.(vn); y = b.(vn);
            if (isnumeric(x) || islogical(x)) && (isnumeric(y) || islogical(y))
                x = double(x); y = double(y); d = abs(x - y); fl = isnan(x) ~= isnan(y); d(isnan(d)) = 0; [md, i] = max(d); if isempty(md), continue; end
                if md > 1e-6 || any(fl)
                    rel = max(d ./ max(abs(x), 1e-12)); rows{end+1, 1} = table(name, vn, md, rel, x(i), y(i), i, nnz(d > 1e-6), nnz(fl), 'VariableNames', {'Table', 'Column', 'MaxAbsChange', 'MaxRelChange', 'OldAtMax', 'NewAtMax', 'RowNumber', 'nChanged', 'nNaNflips'});
                    same = 0; mm = rel < .0095 && ~contains(vn, ["ICC" "LB" "UB" "eta" "P_" "p"]); if ~mm && md > worst, worst = md; wc = sprintf('%s %.4g -> %.4g (row %d)', vn, x(i), y(i), i); end
                end
            elseif ~contains(vn, ["File" "Source" "file"])
                x = string(x); y = string(y); x(ismissing(x)) = "(empty)"; y(ismissing(y)) = "(empty)";
                ch = find(string(x) ~= string(y)); if isempty(ch), continue; end, txt(end+1) = sprintf('%s: %d cells, e.g. %s -> %s', vn, numel(ch), string(x(ch(1))), string(y(ch(1)))); same = 0;
            end
        end
        if ~same, fprintf('  %-45s %s %s\n', name, wc, strjoin(txt, '; ')); end
    end
end

function [T, f] = rd(P, stem, tag), f = newest(dir(fullfile(P, stem + "_" + tag + "_*.csv"))); assert(f ~= "", 'no %s %s', stem, tag); T = rt(fullfile(P, f)); end
function T = rt(f), T = readtable(f, 'TextType', 'string', 'VariableNamingRule', 'preserve'); end
function f = newest(d), if isempty(d), f = ""; else, [~, k] = max([d.datenum]); f = string(d(k).name); end, end
function n = pickD(d, tag), d = d(contains({d.name}, tag)); n = newest(d); if n == "", n = strings(0); end, end
function n = bayesDirs(d, newTag, new)
% complete runs only, newest first; the four Bayesian tables hold one run's shapes, so runs are joined by shape
n = strings(0); for i = 1:numel(d), if isfile(fullfile(d(i).folder, d(i).name, regexprep(d(i).name, 'bayesMixedModel_(N\d+)_.*', 'bayes_diagnostics_$1.csv'))) && contains(d(i).name, newTag) == new, n(end+1) = d(i).name; end, end %#ok<AGROW>
n = flip(sort(n));
end
function [T, used] = gather(R, D, x)
T = table(); used = strings(0);
for q = D, f = fullfile(R, q, x); if ~isfile(f), continue; end, t = rt(f); if ismember('Shape', t.Properties.VariableNames) && ~isempty(T), t = t(~ismember(t.Shape, T.Shape), :); elseif ~isempty(T), continue; end
    if isempty(t), continue; end, T = [T; t]; used(end+1) = regexp(q, '\d{8}_\d{6}$', 'match', 'once'); end %#ok<AGROW>
if ismember('Shape', T.Properties.VariableNames), [~, o] = sort(T.Shape); T = T(o, :); end
end
