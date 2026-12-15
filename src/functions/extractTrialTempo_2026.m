function out = extractTrialTempo_2026(options)
% extractTrialTempo_2026 - Per-trial tempo (Hz) for every trial of a saved runAnalysis_2026 run
%
% Tempo = estimateTempoF0 (the companion simulation project's orbital-frequency estimator) on
% exactly the samples runAnalysis_2026 analyses: Pencil only
% (pencilSamplesOnly), 50-sample edge clip, t = touch_index/240.
% Cursive (ShapeType 5) is an untemplated handwritten phrase with no repeating orbit, so its tempo is
% NaN BY DESIGN (column TempoDefined = false), never estimated.
%
% Rows are keyed to the run (ParticipantID, Session, TrialNum); the session
% file is found from the run's SessionDatetime, so visits are the run's own.
%
% INPUTS (name-value): trialFile (default newest data/processed/trial_level_results_2*.mat),
%   useParfor (true)
% OUTPUT out.table, out.file. Writes data/processed/trial_tempo_<runTag>.csv/.mat
%   (runTag = timestamp of the trial file, so the pairing is explicit).
% FAILS LOUDLY if a run trial cannot be found in the raw data, a session file
%   is missing or ambiguous, or a templated-shape tempo is not finite.
% Exception (added 2026-12-15, first met in the 2025 cohort): a templated trial with
%   fewer than 2 s of analysed samples cannot resolve a 0.1-5 Hz orbit (estimateTempoF0),
%   so its tempo is NaN with TempoTooShort = true. Counted per shape, printed and warned;
%   never silent. No cohort2026 (N=48) trial is that short, so its output is unchanged.
%
% d.s.fraser@bham.ac.uk

arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.trialFile string = ""
    options.useParfor logical = true
end
Co = cohortConfig(options.cohort); rootDir = Co.root;
procDir = Co.proc;
rawDir  = Co.raw;
if options.trialFile == ""
    d = dir(fullfile(procDir, 'trial_level_results_2*.mat'));
    assert(~isempty(d), 'extractTrialTempo:noFile', 'No trial_level_results_2*.mat in %s', procDir);
    [~, k] = max([d.datenum]); trialFile = fullfile(d(k).folder, d(k).name);
else
    trialFile = char(options.trialFile);
end
assert(isfile(trialFile), 'extractTrialTempo:noFile', 'File not found: %s', trialFile);
runTag = char(regexp(trialFile, '\d{8}_\d{6}', 'match', 'once'));
assert(~isempty(runTag), 'extractTrialTempo:noTag', 'No timestamp in %s', trialFile);
S = load(trialFile, 'allResults'); R = S.allResults;
fprintf('extractTrialTempo_2026: %d trials from %s\n', height(R), trialFile);

keys = unique(R(:, {'ParticipantID', 'Session', 'SessionDatetime'}), 'rows');
nK = height(keys); parts = cell(nK, 1);
if options.useParfor
    parfor k = 1:nK, parts{k} = tempoForSession(keys(k, :), R, rawDir); end
else
    for k = 1:nK, parts{k} = tempoForSession(keys(k, :), R, rawDir); end
end
T = vertcat(parts{:});
assert(height(T) == height(R), 'extractTrialTempo:count', '%d tempo rows for %d run trials.', height(T), height(R));
short = T.TempoTooShort;
if any(short)
    warning('extractTrialTempo:tooShort', '%d templated trial(s) under 2 s of samples: tempo NaN (TempoTooShort).', sum(short));
    for s = 1:4, fprintf('  TempoTooShort shape %d: %d trials\n', s, sum(short & T.ShapeType == s)); end
end
bad = T.TempoDefined & ~short & ~isfinite(T.Tempo_Hz);
assert(~any(bad), 'extractTrialTempo:nonFinite', '%d templated-shape trials have non-finite tempo.', sum(bad));
atEdge = T.TempoDefined & (T.Tempo_Hz < 0.12 | T.Tempo_Hz > 4.9);
if any(atEdge), warning('extractTrialTempo:bandEdge', '%d trials have tempo at the 0.1-5 Hz search-band edge: inspect.', sum(atEdge)); end
for s = 1:4
    m = T.ShapeType == s;
    fprintf('  Shape %d: %d trials, tempo median %.3f Hz (IQR %.3f-%.3f)\n', s, sum(m), median(T.Tempo_Hz(m), 'omitnan'), prctile(T.Tempo_Hz(m), 25), prctile(T.Tempo_Hz(m), 75));
end
file = fullfile(procDir, sprintf('trial_tempo_%s.csv', runTag));
writeTableVerified(T, file);
save(strrep(file, '.csv', '.mat'), 'T', 'trialFile');
fprintf('Wrote %s (+ .mat)\n', file);
out = struct('table', T, 'file', file, 'trialFile', trialFile);
end

function T = tempoForSession(key, R, rawDir)
pID = key.ParticipantID; dt = datetime(key.SessionDatetime, 'InputFormat', 'dd-MMM-yyyy HH:mm:ss');
stamp = char(datetime(dt, 'Format', 'yyyy-MM-dd HHmmss'));
pDir = fullfile(rawDir, sprintf('ID%d', pID));
f = dir(fullfile(pDir, ['* ' stamp ' tracingSection-enhanced.csv']));
assert(isscalar(f), 'extractTrialTempo:sessionFile', 'ID%d %s: %d enhanced files (need 1).', pID, stamp, numel(f));
traj = readtable(fullfile(f.folder, f.name));
rows = R(R.ParticipantID == pID & R.Session == key.Session, {'ParticipantID', 'Visit', 'Session', 'TrialNum', 'ShapeType'});
n = height(rows); tempo = nan(n, 1); nSamp = nan(n, 1);
fs = 240; edgeClip = 50;
for i = 1:n
    tr = traj(traj.response_index == rows.TrialNum(i), :);
    assert(height(tr) > 0, 'extractTrialTempo:noTrial', 'ID%d %s trial %d not in raw data.', pID, stamp, rows.TrialNum(i));
    tr = pencilSamplesOnly(tr);
    tr = tr(edgeClip+1:end-edgeClip, :);
    nSamp(i) = height(tr);
    if rows.ShapeType(i) ~= 5 && height(tr) >= 2*fs
        tempo(i) = estimateTempoF0(tr.x, tr.y, fs);
    end
end
tooShort = rows.ShapeType ~= 5 & nSamp < 2*fs;
T = [rows, table(tempo, rows.ShapeType ~= 5, nSamp, tooShort, 'VariableNames', {'Tempo_Hz', 'TempoDefined', 'NumSamplesTempo', 'TempoTooShort'})];
end
