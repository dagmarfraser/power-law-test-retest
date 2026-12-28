function summariseStraightWindowTest(T, F)
% summariseStraightWindowTest - Print every number reported from runStraightWindowTest (or its CSVs)
% USAGE  summariseStraightWindowTest(readtable(trialsCsv, 'TextType', 'string'), readtable(fitsCsv, 'TextType', 'string', 'VariableNamingRule', 'preserve'))
nm = ["phi=0.4" "phi=0.8" "Ellipse" "Square" "Handwriting"];
sc = ["264ppi" "5.209" "9.73" "points"]; me = ["IRLS" "LMLS" "Linear"];
fprintf('\n== 1. Samples (all %d analysed trials, %d SG6 samples) ==\n', height(T), sum(T.nValid));
o = T(T.nOffGrid > 0, :);
fprintf('Trials with positions off the whole-pixel grid (kept, straightness still tested on the recorded values): %d\n', height(o));
for i = 1:height(o), fprintf('  %s row %d, ID%d V%d S%d trial %d %s: %d off-grid samples, %d straight, samples change under rule: %d\n', o.Cohort(i), o.SavedRow(i), o.ParticipantID(i), o.Visit(i), o.Session(i), o.TrialNum(i), nm(o.ShapeType(i)), o.nOffGrid(i), o.nStraight(i), o.RuleChangesSamples(i)); end
fprintf('Trials with any exactly straight window: %d (%d samples)\n', nnz(T.nStraight), sum(T.nStraight));
fprintf('  of which the 1e-10 cut-off keeps at least one at 264 ppi: %d trials (%d samples)\n', nnz(T.nStraightKeptByCutoff), sum(T.nStraightKeptByCutoff));
fprintf('Trials whose regression samples change under the rule at 264 ppi: %d (cohort2026 %d, cohort2025 %d)\n', nnz(T.RuleChangesSamples), nnz(T.RuleChangesSamples & T.Cohort == "cohort2026"), nnz(T.RuleChangesSamples & T.Cohort == "cohort2025"));
for s = 1:5, fprintf('  %-12s %d\n', nm(s), nnz(T.RuleChangesSamples & T.ShapeType == s)); end
fprintf('Samples the rule adds back (curved window, curvature at or below 1e-10): %d in %d trials\n', sum(T.nAddedByRule), nnz(T.nAddedByRule));
fprintf('Curved-window samples at or below 1e-10 /mm at 264 ppi: %d in %d trials\n', sum(T.nCurvedBelowCutoff), nnz(T.nCurvedBelowCutoff));
fprintf('Largest curvature inside a straight window (pure rounding): %.3g /mm; smallest in a curved window: %.3g /mm; smallest curved-window speed: %.3g mm/s\n', max(T.maxCurvStraight), min(T.minCurvCurved), min(T.minVelCurved));
fprintf('Trials whose samples change with scale: cut-off %d, straight rule %d\n', nnz(T.nScaleFlipsCutoff), nnz(T.nScaleFlipsStraight));

fprintf('\n== 2. Driver check: cut-off rule at 5.209 against the saved 15 Dec runs ==\n');
for m = me
    f = F(F.Method == m, :); a = f.("cutoff_5.209"); b = f.("savedRun_5.209");
    fprintf('  %-6s %d trials, max |diff| %.3g, NaN in one only %d\n', m, height(f), max(abs(a - b)), nnz(isnan(a) ~= isnan(b)));
end
fprintf('\n== 3. Beta with and without the rule at 264 ppi ==\n');
for g = [true false]
    f0 = F(F.RuleChangesSamples == g, :);
    if g, lab = 'AFFECTED trials (samples change)'; else, lab = 'UNAFFECTED fitted trials (same samples)'; end
    fprintf('%s\n', lab);
    for m = me
        f = f0(f0.Method == m, :); a = f.("cutoff_264ppi"); b = f.("straight_264ppi"); e = abs(a - b);
        fprintf('  %-6s n %d, max |dBeta| %.3g, median %.3g, > 0.01: %d, > 0.05: %d; NaN cut-off %d, NaN rule %d, NaN in one only %d\n', m, height(f), max(e), median(e, 'omitnan'), nnz(e > 0.01), nnz(e > 0.05), nnz(isnan(a)), nnz(isnan(b)), nnz(isnan(a) ~= isnan(b)));
    end
end
fprintf('\n== 4. Does beta depend on the mm scale? Largest |beta(scale) - beta(264 ppi)| over all fitted trials ==\n');
for rl = ["cutoff" "straight"], for m = me
    f = F(F.Method == m, :);
    fprintf('  %-8s %-6s fits stopped on a non-finite value (264ppi, 5.209, 9.73, points): %s\n', rl, m, strjoin(string(arrayfun(@(q) nnz(f.("stopped_" + rl + "_" + q)), sc)), ', '));
    a = f.(rl + "_264ppi"); s = sprintf('  %-8s %-6s', rl, m);
    for q = sc(2:4), b = f.(rl + "_" + q); s = [s sprintf(' | %s: %.3g (NaN flips %d)', q, max(abs(a - b)), nnz(isnan(a) ~= isnan(b)))]; end %#ok<AGROW>
    fprintf('%s\n', s);
end, end
fprintf('\n== 5. Ten largest changes per method (affected trials, 264 ppi) ==\n');
for m = me
    f = F(F.Method == m & F.RuleChangesSamples, :); f.d = f.("straight_264ppi") - f.("cutoff_264ppi"); [~, o] = sort(abs(f.d), 'descend', 'MissingPlacement', 'last'); f = f(o(1:min(10, end)), :);
    fprintf('%s\n', m);
    for i = 1:height(f), fprintf('  %s ID%d V%d S%d trial %d %s: %.4f -> %.4f (%+.4f)\n', f.Cohort(i), f.ParticipantID(i), f.Visit(i), f.Session(i), f.TrialNum(i), nm(f.ShapeType(i)), f.("cutoff_264ppi")(i), f.("straight_264ppi")(i), f.d(i)); end
end
end
