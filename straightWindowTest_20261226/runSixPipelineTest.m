function runSixPipelineTest(outTag, shard, nShards, maxSessions)
% runSixPipelineTest - The exact code proposed for the pipeline (calculatePowerLaw_candidate.m: straight
% windows dropped from all SIX pipelines, no 1e-10 cut-offs) against the version before it (calculatePowerLaw_cutoff.m)
% (Dagmar, 26 Dec 2026: straight lines dropped "from all of the 6 pipelines for equality").
%   1 Every analysed trial of both cohorts: regression samples of both filters before and after, at 264 ppi and 5.209.
%   2 Every trial with a straight window or a changed sample, plus 150 random others per cohort:
%     all six betas from both versions at both scales.
% Sessions, visits and trials as in the saved 15 Dec runs (at 5.209). Writes sixPipelines_{trials,fits}_<outTag>_shard<i>.csv;
% combineSixPipelineTest(outTag, nShards) joins them and prints the summary.
% USAGE  runSixPipelineTest("run1", i, 3) for i = 1..3;  runSixPipelineTest("smoke", 1, 1, 3)
if nargin < 4, maxSessions = inf; end
here = fileparts(mfilename('fullpath')); root = fileparts(here); addpath(fullfile(root, 'src', 'functions'), here);
warning('off', 'all'); scales = [ipadPointsPerMm() 5.209]; sn = ["264" "5209"]; fs = 240; edgeClip = 50;
P6 = ["BW_Linear" "BW_LMLS" "BW_IRLS" "SG6_Linear" "SG6_LMLS" "SG6_IRLS"];
runs = struct('cohort', {"cohort2026", "cohort2025"}, 'stamp', {"20261215_065319", "20261215_071143"}); T = {}; F = {};
for r = runs
    C = cohortConfig(r.cohort); S = load(fullfile(C.proc, "trial_level_results_" + r.stamp + ".mat")); A = S.allResults; nHere = 0;
    rng(20261227, 'twister'); ctrl = false(height(A), 1); ctrl(randperm(height(A), 150)) = true;
    for P = S.participantInfo, for k = 1:numel(P.sessions)
        nHere = nHere + 1; if nHere > maxSessions || mod(nHere - 1, nShards) + 1 ~= shard, continue; end
        pid = str2double(P.ID(3:end));
        Q = readtable(fullfile(C.raw, P.ID, strrep(P.sessions(k).filename, ' tracingSection.csv', ' tracingSection-enhanced.csv')));
        for a = find(A.ParticipantID == pid & A.Session == k)'
            d = pencilSamplesOnly(Q(Q.response_index == A.TrialNum(a), :)); d = d(edgeClip+1:end-edgeClip, :);
            stroke = detectPenLifts(d.touch_index, d.time_seconds, fs); t = d.touch_index / fs; str = straightWindows(d.x, d.y, stroke, 20);
            m = cell(1, 2);
            for s = 1:2, m{s} = calculatePowerLaw_straightWindow(d.x / scales(s), d.y / scales(s), t, fs, stroke, str, "cutoff", false); end
            g = m{1}; cb = g.curvBW(g.validBoth & ~str);
            w = table(r.cohort, a, pid, A.Visit(a), k, A.TrialNum(a), A.ShapeType(a), nnz(g.validBoth & str), ...
                nnz(g.keptBW & str), nnz(g.keptBWstraight & ~g.keptBW), nnz(g.keptBW), nnz(g.keptBWstraight), nnz(m{1}.keptBW ~= m{2}.keptBW), nnz(m{1}.keptBWstraight ~= m{2}.keptBWstraight), ...
                nnz(g.keptSG & str), nnz(g.keptSGstraight & ~g.keptSG), nnz(g.keptSG), nnz(g.keptSGstraight), min([NaN; cb]), ctrl(a), ...
                'VariableNames', {'Cohort', 'SavedRow', 'ParticipantID', 'Visit', 'Session', 'TrialNum', 'ShapeType', 'nStraight', 'BWdropped', 'BWadded', 'BWbefore', 'BWafter', 'BWflipsBefore', 'BWflipsAfter', ...
                'SGdropped', 'SGadded', 'SGbefore', 'SGafter', 'minCurvBWcurved', 'Control'});
            w.Fitted = w.Control || w.nStraight > 0 || w.BWdropped + w.BWadded + w.SGdropped + w.SGadded + w.BWflipsBefore + w.BWflipsAfter > 0;
            T{end+1, 1} = w; if ~w.Fitted, continue; end %#ok<AGROW>
            v = w(:, {'Cohort', 'SavedRow', 'ShapeType', 'nStraight'});
            for s = 1:2
                X = {d.x / scales(s), d.y / scales(s), t, fs, stroke}; q = cell(1, 2); %#ok<NASGU>
                [~, q{1}] = evalc('fitOrNaN(@() calculatePowerLaw_cutoff(X{:}), P6)'); [~, q{2}] = evalc('fitOrNaN(@() calculatePowerLaw_candidate(X{:}, [d.x d.y]), P6)');
                if s == 1 && ~q{2}.Stopped, assert(q{2}.NumPoints_Regress_BW == w.BWafter && q{2}.NumPoints_Regress_SG6 == w.SGafter && q{2}.NumStraight == w.nStraight, 'six:count', 'Candidate and mask counts differ, row %d', a); end
                for j = 1:2, vb = ["before" "after"]; v.(vb(j) + "Stopped_" + sn(s)) = q{j}.Stopped; for p = P6, v.(vb(j) + "_" + sn(s) + "_" + p) = q{j}.("Beta_" + p); end, end
            end
            for p = P6, v.("saved_" + p) = A.("Beta_" + p)(a); end
            F{end+1, 1} = v; %#ok<AGROW>
        end
    end, end
    fprintf('%s shard %d done %s\n', r.cohort, shard, string(datetime('now')));
end
writetable(vertcat(T{:}), fullfile(here, "sixPipelines_trials_" + outTag + "_shard" + shard + ".csv")); writetable(vertcat(F{:}), fullfile(here, "sixPipelines_fits_" + outTag + "_shard" + shard + ".csv"));
end

function q = fitOrNaN(f, P6)
% The pipeline drops a trial whose fit stops on a non-finite value; here it is recorded as Stopped with NaN betas.
try
    q = f(); q.Stopped = false;
catch err
    if ~strcmp(err.identifier, 'stats:nlinfit:NonFiniteFunOutput'), rethrow(err); end
    q = struct('Stopped', true); for p = P6, q.("Beta_" + p) = NaN; end
end
end
