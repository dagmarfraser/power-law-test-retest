function out = reportTempoDeviationControl_2026(options)
% reportTempoDeviationControl_2026 - Beta reliability adjusted only for each person's visit-to-visit tempo change
%
% reportSEMReliability_2026 adjusts beta for ALL of log tempo (Ellipse ICC(A,1)
% 0.79 -> 0.51). That removes two things at once: (i) stable between-person
% differences in tempo, which may be part of the trait, and (ii) a person's
% visit-to-visit change in tempo, which is a state nuisance. This script splits
% visit-mean log tempo L(i,v) into person mean M(i) plus visit deviation
% D(i,v) = L(i,v) - M(i) and adjusts beta for D only:
%   full       beta - b*L          (as reportSEMReliability_2026; cross-checked)
%   deviation  beta - b*D          (primary: same b, so only the adjusted part differs)
%   devVisit   beta - bV*D         (bV = within-person visit-level slope of beta
%                                   deviation on tempo deviation, through 0)
% b = pooled within participant x visit slope of trial beta on trial log tempo,
% identical to reportSEMReliability_2026. b and bV are re-estimated inside every
% participant resample. ICC(A,1), SEM_A, MDC95_A and between-person SD come from
% semFromVisitMatrix_2026. Cursive has no tempo (excluded, by design).
%
% INPUTS (name-value): trialFile (default newest trial_level_results_2*.mat),
%   tempoFile (default trial_tempo_<same run tag>.mat), param ("Beta_SG6_IRLS"),
%   nBoot (5000), seed (20261115)
% OUTPUT out.table, out.file. Writes data/processed/tempoDeviationControl_N<n>_<ts>.csv
% FAILS LOUDLY if the tempo file is not from the same run, visits are not 2,
%   or the full adjustment does not reproduce the newest semReliability CSV of this run.
% d.s.fraser@bham.ac.uk
arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.trialFile string = ""
    options.tempoFile string = ""
    options.param (1,1) string = "Beta_SG6_IRLS"
    options.nBoot (1,1) double {mustBeInteger, mustBePositive} = 5000
    options.seed (1,1) double = 20261115
end
Co = cohortConfig(options.cohort); rootDir = Co.root;
proc = Co.proc;
trialFile = char(newestFile(options.trialFile, proc, 'trial_level_results_2*.mat'));
runTag = char(regexp(trialFile, '\d{8}_\d{6}', 'match', 'once'));
if options.tempoFile == "", options.tempoFile = fullfile(proc, sprintf('trial_tempo_%s.mat', runTag)); end
tempoFile = char(options.tempoFile);
assert(isfile(tempoFile), 'tempoDev:noTempo', 'No tempo file for run %s (%s). Run extractTrialTempo_2026 first.', runTag, tempoFile);
R = load(trialFile, 'allResults').allResults; Tt = load(tempoFile, 'T').T;
key = {'ParticipantID', 'Session', 'TrialNum'};
R = sortrows(R, key); Tt = sortrows(Tt, key);
assert(height(R) == height(Tt) && isequal(R{:, key}, Tt{:, key}) && isequal(R.ShapeType, Tt.ShapeType), ...
    'tempoDev:mismatch', 'Tempo file %s does not match run %s trial-for-trial.', tempoFile, trialFile);
param = char(options.param);
R.LogTempo = log(Tt.Tempo_Hz);
R.BetaDev = cellDev(R, param); R.LogTempoDev = cellDev(R, 'LogTempo');
[ids, XB, sT] = buildVisitMatrices_2026(R, param);
assert(size(XB{1}, 2) == 2, 'tempoDev:needTwoVisits', 'Expected 2 visits, got %d.', size(XB{1}, 2));
n = numel(ids); rng(options.seed, 'threefry'); boot = randi(n, n, options.nBoot);   % generator pinned 2026-12-06: plain rng(seed) kept whatever type the session had
shapeNames = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"];
sT = sT(sT ~= 5); rows = cell(numel(sT), 1);
for s = 1:numel(sT)
    st = sT(s); m = R.ShapeType == st; xb = XB{s};
    [idsL, XL] = buildVisitMatrices_2026(R(m, :), 'LogTempo'); xl = XL{1};
    assert(isequal(idsL, ids), 'tempoDev:ids', 'Shape %d: tempo participants differ from beta participants.', st);
    xd = xl - mean(xl, 2);                         % visit deviation from person mean
    [sxy, sxx] = perParticipantSums(R(m, :), ids);
    adj = @(q) variants(xb(q, :), xl(q, :), xd(q, :), sum(sxy(q)) / sum(sxx(q)));
    [V, b, bV] = adj((1:n)');
    o = struct('ShapeType', st, 'ShapeName', shapeNames(st), 'n', n, 'b_trial', b, 'b_visit', bV, ...
        'SD_logTempo_personMean', std(mean(xl, 2)), 'SD_dLogTempo_V2minusV1', std(xl(:, 2) - xl(:, 1)));
    B = nan(options.nBoot, 3, 2);
    for j = 1:options.nBoot
        Vj = adj(boot(:, j)); B(j, :, :) = reshape([[Vj.ICC_A]; [Vj.SEM_A]]', 1, 3, 2);
    end
    lab = ["None", "Full", "Dev", "DevVisit"];
    r0 = semFromVisitMatrix_2026(xb); V = [r0, V];
    for k = 1:4
        p = lab(k) + "_";
        o.(p + "ICC_A") = V(k).ICC_A; o.(p + "SEM_A") = V(k).SEM_A; o.(p + "MDC95_A") = V(k).MDC95_A; o.(p + "SD_between") = V(k).SD_between;
        if k == 1   % unadjusted: analytic ICC CI as in icc_results
            o.(p + "ICC_A_LB") = V(k).ICC_A_LB; o.(p + "ICC_A_UB") = V(k).ICC_A_UB;
        else        % adjusted: participant resamples, slope re-estimated
            o.(p + "ICC_A_LB") = prctile(B(:, k-1, 1), 2.5); o.(p + "ICC_A_UB") = prctile(B(:, k-1, 1), 97.5);
            o.(p + "SEM_A_LB") = prctile(B(:, k-1, 2), 2.5); o.(p + "SEM_A_UB") = prctile(B(:, k-1, 2), 97.5);
        end
    end
    rows{s} = struct2table(o);
end
tbl = vertcat(rows{:});
checkAgainstSEM(tbl, proc, runTag);
fprintf('\nTempo-deviation control (%s, n=%d, %d participant resamples):\n', param, n, options.nBoot);
disp(tbl(:, {'ShapeName', 'None_ICC_A', 'Full_ICC_A', 'Dev_ICC_A', 'Dev_ICC_A_LB', 'Dev_ICC_A_UB', 'DevVisit_ICC_A'}));
disp(tbl(:, {'ShapeName', 'None_SEM_A', 'Full_SEM_A', 'Dev_SEM_A', 'DevVisit_SEM_A', 'None_SD_between', 'Full_SD_between', 'Dev_SD_between', 'b_trial', 'b_visit'}));
file = fullfile(proc, sprintf('tempoDeviationControl_N%d_%s.csv', n, char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))));
writeTableVerified(tbl, file);
fprintf('Wrote %s\n  from %s\n  and  %s\n', file, trialFile, tempoFile);
out = struct('table', tbl, 'file', file, 'trialFile', trialFile, 'tempoFile', tempoFile);
end

function [V, b, bV] = variants(xb, xl, xd, b)
% full, deviation (same b), deviation with the visit-level within-person slope
dB = xb - mean(xb, 2); bV = sum(dB .* xd, 'all') / sum(xd.^2, 'all');
V = [semFromVisitMatrix_2026(xb - b * xl), semFromVisitMatrix_2026(xb - b * xd), semFromVisitMatrix_2026(xb - bV * xd)];
end

function checkAgainstSEM(tbl, proc, runTag)
% The full adjustment must reproduce reportSEMReliability_2026 for this run (same b, same visit means).
d = dir(fullfile(proc, 'semReliability_N*.csv'));
assert(~isempty(d), 'tempoDev:noSEM', 'No semReliability CSV: run reportSEMReliability_2026 first.');
d = d([d.datenum] >= datenum(runTag, 'yyyymmdd_HHMMSS'));
assert(~isempty(d), 'tempoDev:staleSEM', 'No semReliability CSV newer than run %s: run reportSEMReliability_2026 first.', runTag);
[~, k] = max([d.datenum]); S = readtable(fullfile(d(k).folder, d(k).name));
[~, ia, ib] = intersect(tbl.ShapeType, S.ShapeType);
dd = max(abs([tbl.Full_ICC_A(ia) - S.Adj_ICC_A(ib); tbl.Full_SEM_A(ia) - S.Adj_SEM_A(ib); tbl.b_trial(ia) - S.TempoSlope_b(ib)]));
assert(dd < 1e-9, 'tempoDev:semMismatch', 'Full adjustment differs from %s by %.3g.', d(k).name, dd);
fprintf('Full adjustment reproduces %s (max abs diff %.1g).\n', d(k).name, dd);
end

function dev = cellDev(R, col)
[~, ~, g] = unique(R(:, {'ParticipantID', 'Visit', 'ShapeType'}), 'rows');
mu = accumarray(g, R.(col), [], @(v) mean(v, 'omitnan'));
dev = R.(col) - mu(g);
end

function [sxy, sxx] = perParticipantSums(Rs, ids)
sxy = nan(numel(ids), 1); sxx = sxy;
for p = 1:numel(ids)
    m = Rs.ParticipantID == ids(p) & isfinite(Rs.BetaDev) & isfinite(Rs.LogTempoDev);
    sxy(p) = sum(Rs.BetaDev(m) .* Rs.LogTempoDev(m)); sxx(p) = sum(Rs.LogTempoDev(m).^2);
end
end
