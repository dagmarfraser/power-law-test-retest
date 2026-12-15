function out = reportDesignAndFlow_2026(options)
% reportDesignAndFlow_2026 - Participant flow, trial counts per shape, and an example-trace figure
%
% Paper Figure 1 material and the Methods counts, from the run itself:
%   flow    ID folders in data/raw/automatic (took part), participants in the
%           run (analysed), the difference (excluded), replacements (newIDRange)
%   design  per shape: trials analysed, trials with a finite param, sessions and
%           visits per participant, median trials per participant x visit
%   figure  one example trial per templated shape (exampleID, its first session,
%           first trial of each shape) on the analysis path, in mm
%           (pencilSamplesOnly, 50-sample edge clip, ipadPointsPerMm).
% Cursive is free handwriting, which may identify the writer: it is NOT drawn
% unless includeCursive = true (the panel says so instead).
%
% INPUTS (name-value): trialFile (default newest trial_level_results_2*.mat),
%   param ("Beta_SG6_IRLS"), exampleID (default: lowest ID in the run),
%   includeCursive (false), newIDRange ([400 499])
% Writes data/processed/participantFlow_<ts>.csv, designCounts_<ts>.csv and
%   figures/designExampleTraces_<ts>.png.
% FAILS LOUDLY if the example session file is missing or ambiguous, or an example trial is absent.
% d.s.fraser@bham.ac.uk
arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.trialFile string = ""
    options.param (1,1) string = "Beta_SG6_IRLS"
    options.exampleID double = []
    options.includeCursive (1,1) logical = false
    options.newIDRange (1,2) double = [400 499]
end
Co = cohortConfig(options.cohort); root = Co.root;
proc = Co.proc; figDir = Co.fig; rawDir = Co.raw;
trialFile = newestFile(options.trialFile, proc, 'trial_level_results_2*.mat');
R = load(trialFile, 'allResults').allResults; param = char(options.param);
names = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"];

% ---- flow
d = dir(fullfile(rawDir, 'ID*')); d = d([d.isdir]);
assert(~isempty(d), 'reportDesignAndFlow:noRaw', 'No ID folders in %s', rawDir);
tok = regexp({d.name}, '^ID(\d+)$', 'tokens', 'once'); tok = tok(~cellfun(@isempty, tok));
allIDs = sort(cellfun(@(c) str2double(c{1}), tok))';
runIDs = unique(R.ParticipantID);
assert(all(ismember(runIDs, allIDs)), 'reportDesignAndFlow:ids', 'Run contains IDs with no raw folder.');
excl = setdiff(allIDs, runIDs); repl = runIDs(runIDs >= options.newIDRange(1) & runIDs <= options.newIDRange(2));
idStr = @(v) string(strjoin(string(v(:)'), ' '));
F = table(["Took part (raw ID folders)"; "Analysed (in run)"; "Excluded (not in run)"; "Of analysed: replacements"], ...
    [numel(allIDs); numel(runIDs); numel(excl); numel(repl)], [""; ""; idStr(excl); idStr(repl)], 'VariableNames', {'Stage', 'N', 'IDs'});

% ---- design counts
pv = unique(R(:, {'ParticipantID', 'Visit', 'Session'}), 'rows');
sessPerP = groupcounts(pv, 'ParticipantID').GroupCount; visPerP = groupcounts(unique(pv(:, {'ParticipantID', 'Visit'}), 'rows'), 'ParticipantID').GroupCount;
rows = cell(numel(names), 1);
for s = 1:numel(names)
    k = R.ShapeType == s; g = groupcounts(R(k, :), {'ParticipantID', 'Visit'}).GroupCount;
    rows{s} = {s, names(s), sum(k), sum(k & isfinite(R.(param))), median(g), min(g), max(g)};
end
D = cell2table(vertcat(rows{:}), 'VariableNames', {'ShapeType', 'ShapeName', 'nTrials', 'nFinite', 'MedianTrialsPerVisit', 'MinTrialsPerVisit', 'MaxTrialsPerVisit'});
D.nParticipants = repmat(numel(runIDs), height(D), 1);
D.SessionsPerParticipant_min = repmat(min(sessPerP), height(D), 1); D.SessionsPerParticipant_max = repmat(max(sessPerP), height(D), 1);
D.VisitsPerParticipant_min = repmat(min(visPerP), height(D), 1); D.VisitsPerParticipant_max = repmat(max(visPerP), height(D), 1);

% ---- example traces
if isempty(options.exampleID), options.exampleID = min(runIDs); end
pid = options.exampleID; Rp = sortrows(R(R.ParticipantID == pid, :), {'Session', 'TrialNum'});
assert(~isempty(Rp), 'reportDesignAndFlow:example', 'ID%d is not in the run.', pid);
ses = Rp.Session(1); Rp = Rp(Rp.Session == ses, :);
stamp = char(datetime(datetime(Rp.SessionDatetime(1), 'InputFormat', 'dd-MMM-yyyy HH:mm:ss'), 'Format', 'yyyy-MM-dd HHmmss'));
f = dir(fullfile(rawDir, sprintf('ID%d', pid), ['* ' stamp ' tracingSection-enhanced.csv']));
assert(isscalar(f), 'reportDesignAndFlow:sessionFile', 'ID%d %s: %d enhanced files (need 1).', pid, stamp, numel(f));
traj = readtable(fullfile(f.folder, f.name)); ppm = ipadPointsPerMm(); edgeClip = 50;
fig = figure('Visible', 'off', 'Position', [100 100 1500 330]); tl = tiledlayout(fig, 1, numel(names), 'TileSpacing', 'compact', 'Padding', 'compact');
for s = 1:numel(names)
    ax = nexttile(tl, s);
    if s == 5 && ~options.includeCursive
        text(ax, 0.5, 0.5, {'Cursive', 'free handwriting', '(not shown)'}, 'HorizontalAlignment', 'center'); axis(ax, 'off'); continue
    end
    tn = Rp.TrialNum(find(Rp.ShapeType == s, 1));
    assert(~isempty(tn), 'reportDesignAndFlow:noTrial', 'ID%d session %d has no trial of shape %d.', pid, ses, s);
    tr = pencilSamplesOnly(traj(traj.response_index == tn, :)); tr = tr(edgeClip+1:end-edgeClip, :);
    assert(height(tr) > 0, 'reportDesignAndFlow:emptyTrial', 'ID%d trial %d has no samples after the edge clip.', pid, tn);
    plot(ax, tr.x / ppm, -tr.y / ppm, 'k-'); axis(ax, 'equal'); xlabel(ax, 'mm'); ylabel(ax, 'mm');   % UIKit y points down
    title(ax, names(s), 'FontWeight', 'normal');
end
title(tl, sprintf('Example trials, one participant, one session (%.3f points/mm)', ppm));
ts = char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'));
if ~exist(figDir, 'dir'), mkdir(figDir); end
png = fullfile(figDir, sprintf('designExampleTraces_%s.png', ts)); exportgraphics(fig, png, 'Resolution', 300); close(fig);
fF = fullfile(proc, sprintf('participantFlow_%s.csv', ts)); fD = fullfile(proc, sprintf('designCounts_%s.csv', ts));
writeTableVerified(F, fF); writeTableVerified(D, fD);
disp(F); disp(D); fprintf('Source: %s\nWrote %s\n      %s\n      %s\n', trialFile, fF, fD, png);
out = struct('flow', F, 'design', D, 'files', {{fF, fD}}, 'png', png, 'trialFile', trialFile);
end
