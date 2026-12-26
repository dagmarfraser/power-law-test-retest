function checkStrokeMinimum(codeDir)
% checkStrokeMinimum - betaAtCutoff at 10 Hz, order 2, two-pass, against the Beta_BW_* saved by the pipelines (newest run of each
% cohort), on EVERY trial with a pen stroke of 41 to 59 samples plus every 40th other trial. With the stroke minimum at 2*sgPad + 1
% the two should agree everywhere; with the old 3*sgPad they differ on the first group.
% USAGE: checkStrokeMinimum()  tests src/functions/betaAtCutoff.m;  checkStrokeMinimum(folder)  tests a copy of it in folder
here = fileparts(mfilename('fullpath')); addpath(fullfile(fileparts(here), 'src', 'functions')); if nargin, addpath(codeDir); end
fprintf('%s  testing %s\n', string(datetime('now')), which('betaAtCutoff')); warning('off', 'all'); k = ipadPointsPerMm();
for c = ["cohort2026" "cohort2025"]
    C = cohortConfig(c); [~, f] = cohortN(c); S = load(f); A = S.allResults; D = []; short = []; id = []; seen = 0; one = [];
    for p = S.participantInfo(:)'
        for s = unique(A.Session(A.ParticipantID == str2double(p.ID(3:end))))'
            Q = readtable(fullfile(C.raw, p.ID, strrep(p.sessions(s).filename, ' tracingSection.csv', ' tracingSection-enhanced.csv')));
            for a = find(A.ParticipantID == str2double(p.ID(3:end)) & A.Session == s)'
                d = pencilSamplesOnly(Q(Q.response_index == A.TrialNum(a), :)); d = d(51:end-50, :); seen = seen + 1;
                sid = detectPenLifts(d.touch_index, d.time_seconds, 240); n = groupcounts(sid); m = any(n >= 41 & n < 60); if ~m && mod(seen, 40), continue; end
                w = straightWindows(d.x, d.y, sid, 20); b = zeros(1, 3);
                for r = 3:5, [~, b(r-2)] = evalc('betaAtCutoff(d.x/k, d.y/k, sid, w, 10, 2, true, r, 240)'); end
                e = [A.Beta_BW_Linear(a) A.Beta_BW_LMLS(a) A.Beta_BW_IRLS(a)]; one(end+1) = any(isnan(b) ~= isnan(e)); D(end+1, :) = b - e; short(end+1) = m; id(end+1) = a; %#ok<AGROW>
            end
        end
    end
    fprintf('%s, against %s: %d trials read; %d trials where only one of the two is NaN\n', c, f, seen, sum(one));
    for g = [1 0]
        q = D(short == g, :); lab = ["every 40th other trial" "strokes of 41 to 59 samples"];
        fprintf('  %-28s %4d trials; largest |difference| Linear %.3g, LMLS %.3g, IRLS %.3g; above 1e-9 on %s trials; NaN %s\n', lab(g+1), size(q, 1), max(abs(q), [], 1), mat2str(sum(abs(q) > 1e-9, 1)), mat2str(sum(isnan(q), 1)));
    end
end
end
