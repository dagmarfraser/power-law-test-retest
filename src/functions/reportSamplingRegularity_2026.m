function out = reportSamplingRegularity_2026(options)
% reportSamplingRegularity_2026 - Is the Pencil stream a regular 240 Hz? Evidence per shape, whole corpus
%
% Backs the statements "240 Hz throughout" and "uniform clock built from the
% sample counter". The app logs time_seconds to 1 ms, coarser than the 4.1667 ms
% sample period, so single intervals cannot show 240 Hz: they read 4 ms or 5 ms.
% The rate is inferred from how the rounding error accumulates and corrects:
% a regular 240 Hz stream stamped to 1 ms gives five 4 ms steps for every 5 ms
% step (83.3% / 16.7%) and a stamp-against-counter slope of 1/240 s.
%
% For every trial of the included participants, on the samples runAnalysis_2026
% analyses (pencilSamplesOnly, 50-sample edge clip, trials <= 200 samples
% skipped), within each pen-down stroke (detectPenLifts):
%   interval counts   diff(time_seconds) rounded to ms: 4, 5, 0 (duplicate), negative, other
%   impliedHz         1 / slope of time_seconds on touch_index, strokes >= minSamples
%   residSD_ms, residMax_ms   spread of r = time_seconds - touch_index/240 about its stroke median
%
% INPUTS (name-value): excludeIDs ([101 102 214]), minSamples (240)
% Writes data/processed/samplingRegularity_trials_<ts>.csv and samplingRegularity_summary_<ts>.csv.
% Reads every -enhanced.csv: long, run in the console or via parfeval.
% FAILS LOUDLY if no raw files are found or a trial has no shape in its metadata.
% d.s.fraser@bham.ac.uk
arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.excludeIDs double = NaN   % NaN = the cohort's non-completers from cohortConfig (cohort2026: 101 102 214)
    options.minSamples (1,1) double {mustBePositive} = 240
end
Co = cohortConfig(options.cohort); root = Co.root;
rawDir = Co.raw;
f = dir(fullfile(rawDir, 'ID*', '*tracingSection-enhanced.csv'));
assert(~isempty(f), 'samplingRegularity:noData', 'No -enhanced.csv files under %s', rawDir);
if isscalar(options.excludeIDs) && isnan(options.excludeIDs), options.excludeIDs = Co.excludedIDs; end   % the cohort's non-completers
f = f(~ismember(string({f.name}), Co.sessionExclude.Session + " tracingSection-enhanced.csv"));   % cohort session exclusions
fs = 240; edgeClip = 50; names = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"];
vn = {'ParticipantID', 'File', 'TrialNum', 'Shape', 'nIntervals', 'n4ms', 'n5ms', 'n0ms', 'nNegative', 'nOther', 'impliedHz', 'residSD_ms', 'residMax_ms'};
parts = cell(numel(f), 1);
for i = 1:numel(f)
    pid = str2double(regexp(f(i).folder, 'ID(\d+)$', 'tokens', 'once'));
    if ismember(pid, options.excludeIDs), continue; end
    T = readtable(fullfile(f(i).folder, f(i).name));
    M = readtable(fullfile(f(i).folder, strrep(f(i).name, ' tracingSection-enhanced.csv', ' tracingSection.csv')));
    tr = reshape(unique(T.response_index(T.response_index > 0 & T.response_index <= 50)), [], 1);
    r = cell(numel(tr), numel(vn)); nR = 0;
    for t = tr'
        m = M(M.trial == t, :);
        assert(height(m) == 1, 'samplingRegularity:meta', 'ID%d %s trial %d: %d metadata rows (need 1).', pid, f(i).name, t, height(m));
        X = pencilSamplesOnly(T(T.response_index == t, :));
        if height(X) <= 2*edgeClip + 100, continue; end      % runAnalysis_2026 skips these trials too
        X = X(edgeClip+1:end-edgeClip, :);
        strokeId = detectPenLifts(X.touch_index, X.time_seconds, fs);
        dt = []; res = []; hz = nan; longest = 0;
        for s = unique(strokeId)'
            k = strokeId == s; ti = X.touch_index(k); ts = X.time_seconds(k);
            dt = [dt; round(1000 * diff(ts))]; %#ok<AGROW>
            rr = 1000 * (ts - ti / fs); res = [res; rr - median(rr)]; %#ok<AGROW>
            if nnz(k) >= options.minSamples && nnz(k) > longest      % rate from the longest stroke
                p = polyfit(ti, ts, 1); hz = 1 / p(1); longest = nnz(k);
            end
        end
        nR = nR + 1;
        r(nR, :) = {pid, string(f(i).name), t, names(m.tracingScene_object1_imageNumber), numel(dt), sum(dt == 4), sum(dt == 5), ...
            sum(dt == 0), sum(dt < 0), sum(dt > 0 & dt ~= 4 & dt ~= 5), hz, std(res), max(abs(res))};
    end
    parts{i} = cell2table(r(1:nR, :), 'VariableNames', vn);
end
J = vertcat(parts{:});
assert(~isempty(J), 'samplingRegularity:empty', 'No trials read.');
grp = [names, "All"]; rows = cell(numel(grp), 1);
for s = 1:numel(grp)
    k = grp(s) == "All" | J.Shape == grp(s); n = sum(J.nIntervals(k)); hz = J.impliedHz(k); hz = hz(~isnan(hz));
    rows{s} = {grp(s), sum(k), n, 100 * sum(J.n4ms(k)) / n, 100 * sum(J.n5ms(k)) / n, 100 * sum(J.n0ms(k)) / n, ...
        100 * sum(J.nNegative(k)) / n, 100 * sum(J.nOther(k)) / n, (4 * sum(J.n4ms(k)) + 5 * sum(J.n5ms(k))) / (sum(J.n4ms(k)) + sum(J.n5ms(k))), ...
        numel(hz), median(hz), min(hz), max(hz), median(J.residSD_ms(k)), max(J.residMax_ms(k))};
end
S = cell2table(vertcat(rows{:}), 'VariableNames', {'Shape', 'nTrials', 'nIntervals', 'pct4ms', 'pct5ms', 'pct0ms', 'pctNegative', 'pctOther', ...
    'meanOf4and5_ms', 'nTrialsWithHz', 'impliedHz_median', 'impliedHz_min', 'impliedHz_max', 'residSD_ms_median', 'residMax_ms_max'});
proc = Co.proc; ts = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
fJ = fullfile(proc, sprintf('samplingRegularity_trials_%s.csv', ts)); fS = fullfile(proc, sprintf('samplingRegularity_summary_%s.csv', ts));
writeTableVerified(J, fJ); writeTableVerified(S, fS);
fprintf('Sampling regularity within strokes, %d participants (expected for 240 Hz at 1 ms stamps: 83.33%% 4 ms, 16.67%% 5 ms, mean 4.1667 ms)\n', numel(unique(J.ParticipantID)));
disp(S); fprintf('Wrote %s\n      %s\n', fJ, fS);
out = struct('trials', J, 'summary', S, 'files', {{fJ, fS}});
end
