function out = countStrokesPerTrial_2026(options)
% countStrokesPerTrial_2026 - Pen-down strokes per trial on the analysis path, per shape
%
% Answers the open check "how many Ellipse trials have more than one stroke in
% this run" (the companion importer's audit found time_seconds gaps over 20 ms).
% For every trial of the included participants, on exactly the samples
% runAnalysis_2026 analyses (pencilSamplesOnly, 50-sample edge clip, trials of
% <= 200 samples skipped), it records
%   nStrokes     strokes from detectPenLifts (the rule this run uses)
%   nGapOverMs   steps of time_seconds larger than gapMs (the companion rule, default 20 ms)
% and summarises by shape.
%
% INPUTS (name-value): excludeIDs ([101 102 214]), gapMs (20)
% Writes data/processed/strokesPerTrial_<ts>.csv and strokesSummary_<ts>.csv.
% Reads every -enhanced.csv: long, run in the console or via parfeval.
% FAILS LOUDLY if no raw files are found or a trial has no shape in its metadata.
% d.s.fraser@bham.ac.uk
arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.excludeIDs double = NaN   % NaN = the cohort's non-completers from cohortConfig (cohort2026: 101 102 214)
    options.gapMs (1,1) double {mustBePositive} = 20
end
Co = cohortConfig(options.cohort); root = Co.root;
rawDir = Co.raw;
f = dir(fullfile(rawDir, 'ID*', '*tracingSection-enhanced.csv'));
assert(~isempty(f), 'countStrokes:noData', 'No -enhanced.csv files under %s', rawDir);
if isscalar(options.excludeIDs) && isnan(options.excludeIDs), options.excludeIDs = Co.excludedIDs; end   % the cohort's non-completers
f = f(~ismember(string({f.name}), Co.sessionExclude.Session + " tracingSection-enhanced.csv"));   % cohort session exclusions
fs = 240; edgeClip = 50; names = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"];
parts = cell(numel(f), 1);
for i = 1:numel(f)
    pid = str2double(regexp(f(i).folder, 'ID(\d+)$', 'tokens', 'once'));
    if ismember(pid, options.excludeIDs), continue; end
    T = readtable(fullfile(f(i).folder, f(i).name));
    M = readtable(fullfile(f(i).folder, strrep(f(i).name, ' tracingSection-enhanced.csv', ' tracingSection.csv')));
    tr = reshape(unique(T.response_index(T.response_index > 0 & T.response_index <= 50)), [], 1);
    r = table('Size', [0 6], 'VariableTypes', {'double', 'string', 'double', 'string', 'double', 'double'}, ...
        'VariableNames', {'ParticipantID', 'File', 'TrialNum', 'Shape', 'nStrokes', 'nGapOverMs'});
    for t = tr'
        m = M(M.trial == t, :);
        assert(height(m) == 1, 'countStrokes:meta', 'ID%d %s trial %d: %d metadata rows (need 1).', pid, f(i).name, t, height(m));
        X = pencilSamplesOnly(T(T.response_index == t, :));
        if height(X) <= 2*edgeClip + 100, continue; end      % runAnalysis_2026 skips these trials too
        X = X(edgeClip+1:end-edgeClip, :);
        strokeId = detectPenLifts(X.touch_index, X.time_seconds, fs);
        r(end+1, :) = {pid, string(f(i).name), t, names(m.tracingScene_object1_imageNumber), ...
            numel(unique(strokeId(strokeId > 0))), sum(diff(X.time_seconds) > options.gapMs / 1000)}; %#ok<AGROW>
    end
    parts{i} = r;
end
J = vertcat(parts{:});
assert(~isempty(J), 'countStrokes:empty', 'No trials counted.');
rows = cell(numel(names), 1);
for s = 1:numel(names)
    k = J.Shape == names(s);
    rows{s} = {names(s), sum(k), sum(J.nStrokes(k) > 1), 100 * mean(J.nStrokes(k) > 1), max(J.nStrokes(k)), sum(J.nGapOverMs(k) > 0)};
end
S = cell2table(vertcat(rows{:}), 'VariableNames', {'Shape', 'nTrials', 'nMultiStroke', 'pctMultiStroke', 'maxStrokes', 'nTrialsWithGapOverMs'});
proc = Co.proc; ts = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
fJ = fullfile(proc, sprintf('strokesPerTrial_%s.csv', ts)); fS = fullfile(proc, sprintf('strokesSummary_%s.csv', ts));
writeTableVerified(J, fJ); writeTableVerified(S, fS);
fprintf('Strokes per trial (detectPenLifts) and time_seconds gaps > %g ms, %d participants\n', options.gapMs, numel(unique(J.ParticipantID)));
disp(S); fprintf('Wrote %s\n      %s\n', fJ, fS);
out = struct('trials', J, 'summary', S, 'files', {{fJ, fS}});
end
