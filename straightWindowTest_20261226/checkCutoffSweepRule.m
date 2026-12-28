function checkCutoffSweepRule
% checkCutoffSweepRule - betaAtCutoff (straight-window rule, 26 Dec 2026) at the pipeline's own Butterworth settings (10 Hz,
% order 2, zero lag) against Beta_BW_* from calculatePowerLaw, on every 15th trial with a straight window (all shapes, both
% cohorts). The two are separate implementations, so agreement shows both drop the same samples. betaAtCutoff skips strokes
% under 60 samples and calculatePowerLaw those under 41, so trials holding a stroke of 41 to 59 samples are left out and counted.
here = fileparts(mfilename('fullpath')); addpath(fullfile(fileparts(here), 'src', 'functions'), here); warning('off', 'all'); F = [];
for i = 1:3, F = [F; readtable(fullfile(here, "sixPipelines_fits_run1_shard" + i + ".csv"), 'TextType', 'string', 'VariableNamingRule', 'preserve')]; end %#ok<AGROW>
F = F(F.nStraight > 0, :); F = F(1:15:end, :); st = dictionary(["cohort2025" "cohort2026"], ["20261215_071143" "20261215_065319"]); D = []; skipped = 0;
for c = ["cohort2026" "cohort2025"]
    C = cohortConfig(c); S = load(fullfile(C.proc, "trial_level_results_" + st(c) + ".mat")); A = S.allResults; f = F(F.Cohort == c, :);
    for a = f.SavedRow'
        P = S.participantInfo(arrayfun(@(p) str2double(p.ID(3:end)) == A.ParticipantID(a), S.participantInfo));
        Q = readtable(fullfile(C.raw, P.ID, strrep(P.sessions(A.Session(a)).filename, ' tracingSection.csv', ' tracingSection-enhanced.csv')));
        d = pencilSamplesOnly(Q(Q.response_index == A.TrialNum(a), :)); d = d(51:end-50, :); k = ipadPointsPerMm();
        s = detectPenLifts(d.touch_index, d.time_seconds, 240); n = groupcounts(s); if any(n >= 41 & n < 60), skipped = skipped + 1; continue; end
        [~, r] = evalc('calculatePowerLaw(d.x/k, d.y/k, d.touch_index/240, 240, s, [d.x d.y])'); w = straightWindows(d.x, d.y, s, 20); b = zeros(1, 3);
        for m = 3:5, [~, b(m-2)] = evalc('betaAtCutoff(d.x/k, d.y/k, s, w, 10, 2, true, m, 240)'); end
        D(end+1, :) = b - [r.Beta_BW_Linear r.Beta_BW_LMLS r.Beta_BW_IRLS]; %#ok<AGROW>
    end
end
fprintf('%s: %d trials (%d skipped), largest |difference| Linear %.3g, LMLS %.3g, IRLS %.3g; NaN in one or both %s\n', string(datetime('now')), size(D, 1), skipped, max(abs(D)), mat2str(sum(isnan(D))));
end
