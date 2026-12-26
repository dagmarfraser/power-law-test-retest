function combineSixPipelineTest(outTag, nShards, complete)
% combineSixPipelineTest - Join runSixPipelineTest shards, check completeness, print every reported number
if nargin < 3, complete = true; end
here = fileparts(mfilename('fullpath')); root = fileparts(here); addpath(fullfile(root, 'src', 'functions'), here); T = []; F = [];
rd = @(k, i) readtable(fullfile(here, "sixPipelines_" + k + "_" + outTag + "_shard" + i + ".csv"), 'TextType', 'string', 'VariableNamingRule', 'preserve');
for i = 1:nShards, T = [T; rd("trials", i)]; F = [F; rd("fits", i)]; end %#ok<AGROW>
T = sortrows(T, {'Cohort', 'SavedRow'}); F = sortrows(F, {'Cohort', 'SavedRow'});
P6 = ["SG6_IRLS" "SG6_LMLS" "SG6_Linear" "BW_IRLS" "BW_LMLS" "BW_Linear"]; nm = ["phi=0.4" "phi=0.8" "Ellipse" "Square" "Handwriting"];
stamp = dictionary(["cohort2025" "cohort2026"], ["20261215_071143" "20261215_065319"]); co = ["cohort2026" "cohort2025"];
if isfile(fullfile(here, "sixPipelines_" + outTag + ".log")), delete(fullfile(here, "sixPipelines_" + outTag + ".log")); end
diary(fullfile(here, "sixPipelines_" + outTag + ".log")); done = onCleanup(@() diary('off'));
fprintf('six pipelines, %s: %d trials, %d fitted, %s\n', outTag, height(T), height(F), string(datetime('now')));
for c = co
    n = numel(load(fullfile(cohortConfig(c).proc, "trial_level_results_" + stamp(c) + ".mat")).allResults.Visit);
    if complete, assert(isequal(sort(T.SavedRow(T.Cohort == c)), (1:n)'), 'six:missing', '%s: not every saved trial tested once', c); end
end
fprintf('\n== 1. Regression samples at 264 ppi, before -> after ==\n');
fprintf('Trials with a straight window %d (2026 %d, 2025 %d), %d samples\n', nnz(T.nStraight), nnz(T.nStraight & T.Cohort == co(1)), nnz(T.nStraight & T.Cohort == co(2)), sum(T.nStraight));
for f = ["SG" "BW"]
    fprintf('  %s: straight samples the cut-off had kept, now dropped %d in %d trials; samples the cut-off had removed, now added %d in %d trials; largest share of a trial dropped %.1f%%; fewest samples left in a changed trial %d\n', f, ...
        sum(T.(f + "dropped")), nnz(T.(f + "dropped")), sum(T.(f + "added")), nnz(T.(f + "added")), 100 * max(T.(f + "dropped") ./ T.(f + "before")), min(T.(f + "after")(T.(f + "dropped") > 0)));
end
fprintf('  BW: smallest curvature in a curved window %.3g /mm. Trials whose BW samples change between 264 ppi and 5.209: before %d, after %d\n', min(T.minCurvBWcurved), nnz(T.BWflipsBefore), nnz(T.BWflipsAfter));
chg = T.nStraight > 0 | T.BWdropped + T.BWadded + T.SGdropped + T.SGadded > 0;
fprintf('Trials with any sample changed or any straight window: %d; every other trial keeps identical samples in both filters\n', nnz(chg));
un = F.nStraight == 0; k0 = innerjoin(F(:, {'Cohort', 'SavedRow'}), T(:, {'Cohort', 'SavedRow', 'BWdropped', 'BWadded', 'SGdropped', 'SGadded'})); assert(isequal(k0.SavedRow, F.SavedRow));
same = un & k0.BWdropped + k0.BWadded + k0.SGdropped + k0.SGadded == 0;
fprintf('\n== 2. Existing code at 5.209 against the saved betas ==\n');
for p = P6, a = F.("before_5209_" + p); b = F.("saved_" + p); fprintf('  %-10s max |diff| %.3g, NaN in one only %d\n', p, max(abs(a - b)), nnz(isnan(a) ~= isnan(b))); end
fprintf('Fits stopped on a non-finite value: before %d, after %d (264 ppi); before %d, after %d (5.209)\n', nnz(F.beforeStopped_264), nnz(F.afterStopped_264), nnz(F.beforeStopped_5209), nnz(F.afterStopped_5209));
fprintf('\n== 3. Beta before and after at 264 ppi ==\n');
for p = P6
    a = F.("before_264_" + p); b = F.("after_264_" + p); e = abs(a - b); ch = ~same;
    fprintf('  %-10s %d trials with straight windows: max |dBeta| %.3g, median %.3g, > 0.001: %d, > 0.01: %d, > 0.1: %d, NaN in one only %d | %d unchanged-sample trials: max %.3g, NaN in one only %d\n', p, nnz(ch), max(e(ch)), median(e(ch), 'omitnan'), ...
        nnz(e(ch) > 0.001), nnz(e(ch) > 0.01), nnz(e(ch) > 0.1), nnz(isnan(a(ch)) ~= isnan(b(ch))), nnz(same), max(e(same)), nnz(isnan(a(same)) ~= isnan(b(same))));
end
fprintf('\n== 3b. Butterworth: where the changes are, 264 ppi ==\n');
g = innerjoin(F, T(:, {'Cohort', 'SavedRow', 'BWdropped', 'BWbefore', 'SGdropped'})); g = g(g.nStraight > 0, :);
fprintf('  trials with straight windows by shape:'); for h = 1:5, fprintf(' %s %d,', nm(h), nnz(g.ShapeType == h)); end
fprintf('\n');
for p = ["BW_IRLS" "BW_LMLS" "BW_Linear"]
    a = g.("before_264_" + p); b = g.("after_264_" + p); e = abs(a - b); x = g.BWdropped ./ g.BWbefore;
    fprintf('  %-10s NaN before only %d, NaN after only %d; Spearman of |dBeta| with share dropped %.2f; mean signed change %.4f; median by share dropped <1%%: %.3g, 1-3%%: %.3g, >3%%: %.3g (n %d, %d, %d)\n', p, nnz(isnan(a) & ~isnan(b)), nnz(isnan(b) & ~isnan(a)), ...
        corr(e, x, 'type', 'Spearman', 'rows', 'complete'), mean(b - a, 'omitnan'), median(e(x < .01), 'omitnan'), median(e(x >= .01 & x < .03), 'omitnan'), median(e(x >= .03), 'omitnan'), nnz(x < .01), nnz(x >= .01 & x < .03), nnz(x >= .03));
    [~, o] = maxk(e, 3); for q = o', fprintf('      %s row %d %s: %.4f -> %.4f, %d of %d samples dropped\n', g.Cohort(q), g.SavedRow(q), nm(g.ShapeType(q)), a(q), b(q), g.BWdropped(q), g.BWbefore(q)); end
end
fprintf('\n== 4. Beta at 5.209 against 264 ppi, all fitted trials: before | after ==\n');
for p = P6
    s = sprintf('  %-10s', p); for v = ["before" "after"], a = F.(v + "_264_" + p); b = F.(v + "_5209_" + p); s = [s sprintf(' | max %.3g, NaN flips %d', max(abs(a - b)), nnz(isnan(a) ~= isnan(b)))]; end %#ok<AGROW>
    fprintf('%s\n', s);
end
if ~complete, return; end
fprintf('\n== 5. Cohort mean beta and between-visit ICC(A,1): saved run -> straight windows dropped, 264 ppi ==\n');
fprintf('(fitted trials take the new beta; the rest keep the saved one, which their samples leave unchanged up to solver rounding: see section 4)\n'); big = 0;
for c = co
    A = load(fullfile(cohortConfig(c).proc, "trial_level_results_" + stamp(c) + ".mat")).allResults; B = A; f = F(F.Cohort == c, :);
    for p = P6, B.("Beta_" + p)(f.SavedRow) = f.("after_264_" + p); end
    for p = P6
        [~, X0, st] = buildVisitMatrices_2026(A, char("Beta_" + p)); [~, X1] = buildVisitMatrices_2026(B, char("Beta_" + p)); s = sprintf('  %s %-10s', c, p);
        for h = 1:numel(st)
            i0 = computeICC(X0{h}, 'absolute'); i1 = computeICC(X1{h}, 'absolute'); m = A.ShapeType == st(h);
            s = [s sprintf(' | %s %.4f->%.4f ICC %.3f->%.3f [%.3f,%.3f]->[%.3f,%.3f]', nm(st(h)), mean(A.("Beta_" + p)(m), 'omitnan'), mean(B.("Beta_" + p)(m), 'omitnan'), i0.icc, i1.icc, i0.lb, i0.ub, i1.lb, i1.ub)]; %#ok<AGROW>
        end
        fprintf('%s\n', s);
    end
end
end
