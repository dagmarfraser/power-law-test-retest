function checkLowCutoffRounding
% checkLowCutoffRounding - is beta at a low Butterworth cutoff more than rounding error? Each trial is fitted at 264 ppi and at 5.209
% points/mm. Scale cannot change beta, so any difference comes from rounding in the filter. Order 4, Linear regression (the default of
% sweepFilterCutoff_2026), one-pass and two-pass, on every 15th trial of 12 participants of the 2026 cohort.
here = fileparts(mfilename('fullpath')); addpath(fullfile(fileparts(here), 'src', 'functions')); warning('off', 'all');
fc = [0.07 0.25 0.5 0.7 1 1.5 2.5 10]; C = cohortConfig("cohort2026"); [~, f] = cohortN("cohort2026"); S = load(f); A = S.allResults; k = [ipadPointsPerMm() 5.209]; B = nan(0, numel(fc), 2, 2); n = 0;
for p = S.participantInfo(1:4:end)
    for s = unique(A.Session(A.ParticipantID == str2double(p.ID(3:end))))'
        Q = readtable(fullfile(C.raw, p.ID, strrep(p.sessions(s).filename, ' tracingSection.csv', ' tracingSection-enhanced.csv')));
        a = find(A.ParticipantID == str2double(p.ID(3:end)) & A.Session == s);
        for t = A.TrialNum(a(1:15:end))'
            d = pencilSamplesOnly(Q(Q.response_index == t, :)); d = d(51:end-50, :); sid = detectPenLifts(d.touch_index, d.time_seconds, 240); w = straightWindows(d.x, d.y, sid, 20); n = n + 1;
            for i = 1:numel(fc), for z = 1:2, for q = 1:2, [~, B(n, i, z, q)] = evalc('betaAtCutoff(d.x/k(q), d.y/k(q), sid, w, fc(i), 4, z == 2, 3, 240)'); end, end, end
        end
    end
end
fprintf('%s: %d trials\n', string(datetime('now')), n); lab = ["one pass" "two passes"];
for z = 1:2, for i = 1:numel(fc), e = abs(B(:, i, z, 1) - B(:, i, z, 2)); fprintf('  %-10s %5.2f Hz: |difference in beta| median %.2g, 95th percentile %.2g, max %.2g; above 0.001 on %d trials; NaN %d\n', lab(z), fc(i), median(e, 'omitnan'), prctile(e, 95), max(e), nnz(e > .001), nnz(isnan(e))); end, end
end
