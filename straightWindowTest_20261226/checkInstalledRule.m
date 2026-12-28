function checkInstalledRule
% checkInstalledRule - The pipeline's own calculatePowerLaw.m (rule installed 26 Dec 2026) against the "after" betas of
% runSixPipelineTest run1: every 12th fitted trial, plus the five largest BW_IRLS changes. Expects exactly the same betas.
here = fileparts(mfilename('fullpath')); addpath(fullfile(fileparts(here), 'src', 'functions'), here); warning('off', 'all');
P6 = ["BW_Linear" "BW_LMLS" "BW_IRLS" "SG6_Linear" "SG6_LMLS" "SG6_IRLS"]; F = [];
for i = 1:3, F = [F; readtable(fullfile(here, "sixPipelines_fits_run1_shard" + i + ".csv"), 'TextType', 'string', 'VariableNamingRule', 'preserve')]; end %#ok<AGROW>
[~, o] = maxk(abs(F.after_264_BW_IRLS - F.before_264_BW_IRLS), 5); F = F(union(1:12:height(F), o), :); worst = 0; nanFlips = 0;
for c = ["cohort2026" "cohort2025"]
    C = cohortConfig(c); st = dictionary(["cohort2025" "cohort2026"], ["20261215_071143" "20261215_065319"]);
    S = load(fullfile(C.proc, "trial_level_results_" + st(c) + ".mat")); A = S.allResults; f = F(F.Cohort == c, :);
    for i = 1:height(f)
        a = f.SavedRow(i); P = S.participantInfo(arrayfun(@(p) str2double(p.ID(3:end)) == A.ParticipantID(a), S.participantInfo));
        Q = readtable(fullfile(C.raw, P.ID, strrep(P.sessions(A.Session(a)).filename, ' tracingSection.csv', ' tracingSection-enhanced.csv')));
        d = pencilSamplesOnly(Q(Q.response_index == A.TrialNum(a), :)); d = d(51:end-50, :); k = ipadPointsPerMm();
        [~, r] = evalc('calculatePowerLaw(d.x/k, d.y/k, d.touch_index/240, 240, detectPenLifts(d.touch_index, d.time_seconds, 240), [d.x d.y])');
        for p = P6, u = r.("Beta_" + p); v = f.("after_264_" + p)(i); nanFlips = nanFlips + (isnan(u) ~= isnan(v)); worst = max([worst abs(u - v)]); end
    end
end
fprintf('%s: %d trials x 6 pipelines, largest difference %.3g, NaN in one only %d\n', string(datetime('now')), height(F), worst, nanFlips);
end
