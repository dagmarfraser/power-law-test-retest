function runStraightWindowTest(outTag, maxSessions, shard, nShards)
% runStraightWindowTest - Does dropping exactly straight SG windows, in place of the 1e-10 curvature
% cut-off, change beta, and does it make beta independent of the mm scale? (Dagmar, 26 Dec 2026)
%
% Works on a COPY of calculatePowerLaw (calculatePowerLaw_straightWindow.m); reads src/functions for the
% vetted and shared functions and changes nothing there. Same sessions, visits and trial steps as
% runAnalysis_2026 (participantInfo and the trial list come from the 15 Dec runs, which were at 5.209).
%   1 Every analysed trial of both cohorts: the SG6 regression samples under both rules at four scales.
%   2 Trials whose samples differ between the rules, or between scales under either rule, plus a seeded
%     random sample of the other trials, are fitted (Linear, LMLS, IRLS) under both rules, all scales.
%   3 Driver check: "cutoff" at 5.209 must reproduce the saved 15 Dec betas.
% Writes straightWindow_{trials,fits}_<outTag>.csv and .log beside this file.
% USAGE  runStraightWindowTest("smoke", 3)                       % first 3 sessions per cohort
%        runStraightWindowTest("run1", inf, i, 3) for i = 1..3   % every session, split over 3 processes;
%        then combineStraightWindowShards("run1", 3) prints the summary over all of them
if nargin < 2, maxSessions = inf; end
if nargin < 3, shard = 1; nShards = 1; end
if nShards > 1, outTag = outTag + "_shard" + shard; end
here = fileparts(mfilename('fullpath')); root = fileparts(here);
addpath(fullfile(root, 'src', 'functions'), here);
diary(fullfile(here, "straightWindow_" + outTag + ".log")); done = onCleanup(@() diary('off'));
warning('off', 'all');   % the fits' own convergence test uses lastwarn, which still works with display off
scales = [ipadPointsPerMm() 5.209 9.73 1]; scaleName = ["264ppi" "5.209" "9.73" "points"];
rules = ["cutoff" "straight"]; methods = ["Linear" "LMLS" "IRLS"];
fs = 240; edgeClip = 50; half = 20; nControl = 150;
fprintf('MATLAB %s, %s, scales (points/mm): %s\n', version, string(datetime('now')), strjoin(compose('%.6f', scales), ', '));
runs = struct('cohort', {"cohort2026", "cohort2025"}, 'stamp', {"20261215_065319", "20261215_071143"});
T = cell(0, 1); F = cell(0, 1); nSess = 0;
for r = runs
    C = cohortConfig(r.cohort); S = load(fullfile(C.proc, "trial_level_results_" + r.stamp + ".mat"));
    A = S.allResults; rng(20261226, 'twister'); ctrl = false(height(A), 1); ctrl(randperm(height(A), nControl)) = true;
    fprintf('%s: %d saved trials in trial_level_results_%s.mat\n', r.cohort, height(A), r.stamp); nHere = 0;
    for P = S.participantInfo
        pid = str2double(P.ID(3:end));
        for k = 1:numel(P.sessions)
            if nHere >= maxSessions, break; end
            nHere = nHere + 1; if mod(nHere - 1, nShards) + 1 ~= shard, continue; end
            nSess = nSess + 1;
            Q = readtable(fullfile(C.raw, P.ID, strrep(P.sessions(k).filename, ' tracingSection.csv', ' tracingSection-enhanced.csv')));
            rows = find(A.ParticipantID == pid & A.Session == k)';
            for a = rows
                d = pencilSamplesOnly(Q(Q.response_index == A.TrialNum(a), :)); d = d(edgeClip+1:end-edgeClip, :);
                stroke = detectPenLifts(d.touch_index, d.time_seconds, fs); t = d.touch_index / fs;
                str = straightWindows(2 * d.x, 2 * d.y, stroke, half);
                kept = false(height(d), 2, 4);         % sample x rule x scale
                for s = 4:-1:1                         % 264 ppi last, so g holds its values
                    g = calculatePowerLaw_straightWindow(d.x / scales(s), d.y / scales(s), t, fs, stroke, str, "cutoff", false);
                    kept(:, 1, s) = g.keptSG; kept(:, 2, s) = g.keptSGstraight;
                end
                use = g.validBoth & ~isnan(g.curvSG); ns = use & ~str;      % samples both filters reach
                dif = @(p, q) nnz(p ~= q);
                w = table(r.cohort, pid, A.Visit(a), k, A.TrialNum(a), A.ShapeType(a), nnz(use), nnz(use & str), nnz(kept(:, 1, 1)), nnz(kept(:, 2, 1)), ...
                    nnz(kept(:, 1, 1) & str), nnz(~kept(:, 1, 1) & kept(:, 2, 1)), nnz(ns & ~(g.curvSG > 1e-10)), nnz(2 * d.x ~= round(2 * d.x) | 2 * d.y ~= round(2 * d.y)), ...
                    max([0; dif(kept(:, 1, 1), kept(:, 1, 2)); dif(kept(:, 1, 1), kept(:, 1, 3)); dif(kept(:, 1, 1), kept(:, 1, 4))]), ...
                    max([0; dif(kept(:, 2, 1), kept(:, 2, 2)); dif(kept(:, 2, 1), kept(:, 2, 3)); dif(kept(:, 2, 1), kept(:, 2, 4))]), ...
                    max([NaN; g.curvSG(use & str)]), min([NaN; g.curvSG(ns)]), min([NaN; g.velSG(ns)]), ctrl(a), a, ...
                    'VariableNames', {'Cohort', 'ParticipantID', 'Visit', 'Session', 'TrialNum', 'ShapeType', 'nValid', 'nStraight', 'nKeptCutoff', 'nKeptStraight', ...
                    'nStraightKeptByCutoff', 'nAddedByRule', 'nCurvedBelowCutoff', 'nOffGrid', 'nScaleFlipsCutoff', 'nScaleFlipsStraight', ...
                    'maxCurvStraight', 'minCurvCurved', 'minVelCurved', 'Control', 'SavedRow'});
                w.RuleChangesSamples = any(kept(:, 1, 1) ~= kept(:, 2, 1));
                w.Fitted = w.Control || w.RuleChangesSamples || w.nScaleFlipsCutoff > 0 || w.nScaleFlipsStraight > 0;
                T{end+1, 1} = w; %#ok<AGROW>
                if ~w.Fitted, continue; end
                B = nan(2, 4, 3); E = false(2, 4, 3);     % beta; fit stopped on a non-finite model value
                for s = 1:4, for u = 1:2
                    [~, q] = evalc('calculatePowerLaw_straightWindow(d.x / scales(s), d.y / scales(s), t, fs, stroke, str, rules(u), true)');
                    for m = 1:3
                        B(u, s, m) = q.("Beta_SG6_" + methods(m)); en = "FitStopped_" + methods(m); E(u, s, m) = isfield(q, en) && q.(en);
                    end
                end, end
                for m = 1:3
                    v = array2table([B(1, :, m) B(2, :, m) A.("Beta_SG6_" + methods(m))(a)], 'VariableNames', [rules(1) + "_" + scaleName, rules(2) + "_" + scaleName, "savedRun_5.209"]);
                    F{end+1, 1} = [w(:, {'Cohort', 'ParticipantID', 'Visit', 'Session', 'TrialNum', 'ShapeType', 'RuleChangesSamples', 'nScaleFlipsCutoff', 'nScaleFlipsStraight'}), table(methods(m), 'VariableNames', {'Method'}), v, array2table([E(1, :, m) E(2, :, m)], 'VariableNames', ["stopped_cutoff_" + scaleName, "stopped_straight_" + scaleName])]; %#ok<AGROW>
                end
            end
        end
    end
    fprintf('  %d sessions read in all so far (this process), %s\n', nSess, string(datetime('now')));
end
T = vertcat(T{:}); F = vertcat(F{:});
writetable(T, fullfile(here, "straightWindow_trials_" + outTag + ".csv")); writetable(F, fullfile(here, "straightWindow_fits_" + outTag + ".csv"));
if nShards == 1, summariseStraightWindowTest(T, F); end
end
