function out = reportSEMReliability_2026(options)
% reportSEMReliability_2026 - Between-visit SEM, MDC95 and tempo reliability, per shape
%
% Adopts points 1-5 of the companion simulation project's SEM recommendations (2026-11-15):
%  1 SEM and MDC95 of beta in beta units beside ICC(A,1), with participant-
%    resampled 95% percentile CIs (semFromVisitMatrix_2026 gives the formulas)
%  2 MDC95 compared with mdcRef (default 0.03, the clinical group differences in
%    Cook et al. 2026 / Fourie et al. 2025): ratio and its CI
%  3 between-person SD beside SEM and ICC (low ICC from small spread vs large error)
%  4 tempo ICC(A,1)/SEM, and ICC/SEM of tempo-adjusted beta
%  5 V2-V1 shift in beta and in tempo, their correlation, and the shift left after
%    tempo adjustment
% Visit means via buildVisitMatrices_2026 (the runICC_2026 aggregation path).
%
% TEMPO ADJUSTMENT. b = pooled within participant x visit slope of trial beta on
% trial log(tempo) (deviations from each cell's mean), so b is not set by
% between-person differences. Adjusted visit mean = beta visit mean - b * (visit
% mean of log tempo); linear, so it equals adjusting every trial. b is
% re-estimated inside each bootstrap resample. Cursive has no tempo (NaN, by design).
%
% INPUTS (name-value): trialFile (default newest trial_level_results_2*.mat),
%   tempoFile (default trial_tempo_<same run tag>.mat), param ("Beta_SG6_IRLS"),
%   mdcRef (0.03), nBoot (5000), seed (20261115)
% OUTPUT out.table, out.file. Writes data/processed/semReliability_N<n>_<ts>.csv
% FAILS LOUDLY if the tempo file is not from the same run, trials do not match,
%   ICC_A differs from computeICC on the same matrix, or visits are not 2.
% d.s.fraser@bham.ac.uk

arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.trialFile string = ""
    options.tempoFile string = ""
    options.param (1,1) string = "Beta_SG6_IRLS"
    options.mdcRef (1,1) double {mustBePositive} = 0.03
    options.nBoot (1,1) double {mustBeInteger, mustBePositive} = 5000
    options.seed (1,1) double = 20261115
end
Co = cohortConfig(options.cohort); rootDir = Co.root;
procDir = Co.proc;
trialFile = pickFile(options.trialFile, procDir, 'trial_level_results_2*.mat');
runTag = char(regexp(trialFile, '\d{8}_\d{6}', 'match', 'once'));
if options.tempoFile == "", options.tempoFile = fullfile(procDir, sprintf('trial_tempo_%s.mat', runTag)); end
tempoFile = char(options.tempoFile);
assert(isfile(tempoFile), 'reportSEM:noTempo', 'No tempo file for run %s (%s). Run extractTrialTempo_2026 first.', runTag, tempoFile);
R = load(trialFile, 'allResults').allResults;
Tt = load(tempoFile, 'T').T;
key = {'ParticipantID', 'Session', 'TrialNum'};
R = sortrows(R, key); Tt = sortrows(Tt, key);
assert(height(R) == height(Tt) && isequal(R{:, key}, Tt{:, key}) && isequal(R.ShapeType, Tt.ShapeType), ...
    'reportSEM:mismatch', 'Tempo file %s does not match run %s trial-for-trial.', tempoFile, trialFile);
param = char(options.param);
R.Tempo_Hz = Tt.Tempo_Hz; R.LogTempo = log(Tt.Tempo_Hz);
R.BetaDev = cellDev(R, param); R.LogTempoDev = cellDev(R, 'LogTempo');

[ids, XB, sT] = buildVisitMatrices_2026(R, param);
assert(size(XB{1}, 2) == 2, 'reportSEM:needTwoVisits', 'Expected 2 visits, got %d.', size(XB{1}, 2));
n = numel(ids); rng(options.seed, 'threefry'); boot = randi(n, n, options.nBoot);   % generator pinned 2026-12-06: plain rng(seed) kept whatever type the session had
shapeNames = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"];
rows = cell(numel(sT), 1);
for s = 1:numel(sT)
    st = sT(s); xb = XB{s}; o = struct('ShapeType', st, 'ShapeName', shapeNames(st), 'n', n);
    o = addBoot(o, '', xb, boot, options.mdcRef);
    d = xb(:, 2) - xb(:, 1); o.BetaShift = mean(d); [o.BetaShift_LB, o.BetaShift_UB] = tci(d);
    if st == 5   % Cursive: no tempo by design
        o = nanTempo(o);
    else
        m = R.ShapeType == st;
        [idsF, XF] = buildVisitMatrices_2026(R(m, :), 'Tempo_Hz'); xf = XF{1};
        assert(isequal(idsF, ids), 'reportSEM:ids', 'Shape %d: tempo participants differ from beta participants.', st);
        [~, XL] = buildVisitMatrices_2026(R(m, :), 'LogTempo'); xl = XL{1};
        [sxy, sxx] = perParticipantSums(R(m, :), ids);
        o.TempoMedian_Hz = median(R.Tempo_Hz(m), 'omitnan');   % omitnan 2026-12-15: TempoTooShort trials are NaN (cohort2025 only)
        ft = semFromVisitMatrix_2026(xf); o.Tempo_ICC_A = ft.ICC_A; o.Tempo_ICC_A_LB = ft.ICC_A_LB; o.Tempo_ICC_A_UB = ft.ICC_A_UB; o.Tempo_SEM_A_Hz = ft.SEM_A;
        o.TempoSlope_b = sum(sxy) / sum(sxx);
        bb = arrayfun(@(j) sum(sxy(boot(:, j))) / sum(sxx(boot(:, j))), 1:options.nBoot);
        o.TempoSlope_b_LB = prctile(bb, 2.5); o.TempoSlope_b_UB = prctile(bb, 97.5);
        xa = xb - o.TempoSlope_b * xl;
        a = semFromVisitMatrix_2026(xa);
        o.Adj_ICC_A = a.ICC_A; o.Adj_SEM_A = a.SEM_A; o.Adj_MDC95_A = a.MDC95_A; o.Adj_SD_between = a.SD_between;
        adjB = nan(options.nBoot, 2);
        for j = 1:options.nBoot
            q = boot(:, j); bj = sum(sxy(q)) / sum(sxx(q)); aj = semFromVisitMatrix_2026(xb(q, :) - bj * xl(q, :));
            adjB(j, :) = [aj.ICC_A, aj.SEM_A];
        end
        o.Adj_ICC_A_LB = prctile(adjB(:, 1), 2.5); o.Adj_ICC_A_UB = prctile(adjB(:, 1), 97.5);
        o.Adj_SEM_A_LB = prctile(adjB(:, 2), 2.5); o.Adj_SEM_A_UB = prctile(adjB(:, 2), 97.5);
        o.SEMvarExplainedByTempo_pct = 100 * (1 - a.SEM_A^2 / o.SEM_A^2);
        dF = xf(:, 2) - xf(:, 1); dL = xl(:, 2) - xl(:, 1);
        o.TempoShift_Hz = mean(dF); [o.TempoShift_LB, o.TempoShift_UB] = tci(dF);
        o.TempoShift_pct = 100 * mean(dL);   % mean change in log tempo, as percent
        [rr, pr, rlo, rhi] = corrcoef(d, dL); o.r_dBeta_dLogTempo = rr(2); o.r_LB = rlo(2); o.r_UB = rhi(2); o.r_p = pr(2);
        o.BetaShiftFromTempo = o.TempoSlope_b * mean(dL);
        da = xa(:, 2) - xa(:, 1); o.AdjBetaShift = mean(da); [o.AdjBetaShift_LB, o.AdjBetaShift_UB] = tci(da);
    end
    rows{s} = struct2table(o);
end
vn = rows{1}.Properties.VariableNames;   % Cursive row's fields were added in another order
rows = cellfun(@(t) t(:, vn), rows, 'UniformOutput', false);
tbl = vertcat(rows{:});
fprintf('\nBetween-visit SEM (%s, n=%d, %d participant resamples). MDC95 vs %.3f:\n', param, n, options.nBoot, options.mdcRef);
disp(tbl(:, {'ShapeName', 'ICC_A', 'SD_between', 'SEM_A', 'MDC95_A', 'MDC95_A_LB', 'MDC95_A_UB', 'MDC95_over_ref'}));
disp(tbl(:, {'ShapeName', 'TempoMedian_Hz', 'Tempo_ICC_A', 'TempoSlope_b', 'Adj_ICC_A', 'Adj_SEM_A', 'SEMvarExplainedByTempo_pct'}));
disp(tbl(:, {'ShapeName', 'BetaShift', 'BetaShift_LB', 'BetaShift_UB', 'TempoShift_pct', 'r_dBeta_dLogTempo', 'BetaShiftFromTempo', 'AdjBetaShift'}));
file = fullfile(procDir, sprintf('semReliability_N%d_%s.csv', n, char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))));
writeTableVerified(tbl, file);
fprintf('Wrote %s\n  from %s\n  and  %s\n', file, trialFile, tempoFile);
out = struct('table', tbl, 'file', file, 'trialFile', trialFile, 'tempoFile', tempoFile);
end

function o = addBoot(o, pfx, X, boot, ref)
r = semFromVisitMatrix_2026(X);
f = {'ICC_A', 'SEM_A', 'SEM_C', 'MDC95_A', 'MDC95_C', 'SD_between'};
B = nan(size(boot, 2), numel(f));
for j = 1:size(boot, 2)
    rb = semFromVisitMatrix_2026(X(boot(:, j), :));
    B(j, :) = cellfun(@(c) rb.(c), f);
end
o.([pfx 'Mean']) = r.Mean;
for i = 1:numel(f)
    o.([pfx f{i}]) = r.(f{i});
    if strcmp(f{i}, 'ICC_A')   % analytic CI, as in icc_results
        o.([pfx 'ICC_A_LB']) = r.ICC_A_LB; o.([pfx 'ICC_A_UB']) = r.ICC_A_UB;
    else
        o.([pfx f{i} '_LB']) = prctile(B(:, i), 2.5); o.([pfx f{i} '_UB']) = prctile(B(:, i), 97.5);
    end
end
o.([pfx 'SD_personMeans']) = r.SD_personMeans; o.([pfx 'SEM_legacy']) = r.SEM_legacy;
o.MDC95_ref = ref;
o.MDC95_over_ref = r.MDC95_A / ref;
o.MDC95_over_ref_LB = o.MDC95_A_LB / ref; o.MDC95_over_ref_UB = o.MDC95_A_UB / ref;
end

function o = nanTempo(o)
c = {'TempoMedian_Hz', 'Tempo_ICC_A', 'Tempo_ICC_A_LB', 'Tempo_ICC_A_UB', 'Tempo_SEM_A_Hz', 'TempoSlope_b', 'TempoSlope_b_LB', 'TempoSlope_b_UB', ...
    'Adj_ICC_A', 'Adj_SEM_A', 'Adj_MDC95_A', 'Adj_SD_between', 'Adj_ICC_A_LB', 'Adj_ICC_A_UB', 'Adj_SEM_A_LB', 'Adj_SEM_A_UB', ...
    'SEMvarExplainedByTempo_pct', 'TempoShift_Hz', 'TempoShift_LB', 'TempoShift_UB', 'TempoShift_pct', 'r_dBeta_dLogTempo', 'r_LB', 'r_UB', 'r_p', ...
    'BetaShiftFromTempo', 'AdjBetaShift', 'AdjBetaShift_LB', 'AdjBetaShift_UB'};
for i = 1:numel(c), o.(c{i}) = NaN; end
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

function [lo, hi] = tci(d)
h = tinv(0.975, numel(d) - 1) * std(d) / sqrt(numel(d)); lo = mean(d) - h; hi = mean(d) + h;
end

function f = pickFile(f, procDir, pat)
if f == ""
    d = dir(fullfile(procDir, pat)); assert(~isempty(d), 'reportSEM:noFile', 'No %s in %s', pat, procDir);
    [~, k] = max([d.datenum]); f = fullfile(d(k).folder, d(k).name);
end
f = char(f); assert(isfile(f), 'reportSEM:noFile', 'File not found: %s', f);
end
