function out = compareEBRtoPublished_2026(options)
% compareEBRtoPublished_2026 - Do our three EBR functions give the same output as the published release?
%
% Our copies of differentiateKinematicsEBR, curvatureKinematicEBR and regressDataEBR differ in text from the
% ones released with Fraser et al. (2025), github.com/dagmarfraser/velocity-curvature-power-law-protocol.
% This runs both sets on the same recorded trials, with the settings of calculatePowerLaw, and reports the
% largest difference in every derivative and in all six betas and gains. The published regressDataEBR returns the
% exponent as a negative number and ours as a positive one, so its sign is flipped before comparing.
%
% out = compareEBRtoPublished_2026()                        60 random trials of each shape, N=48 cohort, release v1.0.1
% out = compareEBRtoPublished_2026('nPerShape', 20, 'seed', 2)
% protocolDir  an existing clone of the protocol repository with its tags; cloned to a temporary folder if empty
%
% Writes reports/vettedFunctions_<timestamp>/ : differences.csv, trials.csv, log.txt. Needs git.
arguments
    options.nPerShape (1,1) double = 60
    options.seed (1,1) double = 1
    options.release (1,1) string = "v1.0.1-release"
    options.alsoSameAs (1,1) string = "v1.0.0-release"
    options.cohort (1,1) string = "cohort2026"
    options.protocolDir (1,1) string = ""
end
here = fileparts(mfilename('fullpath')); root = fileparts(fileparts(here));
C = cohortConfig(options.cohort); fs = 240; shapes = ["phi=0.4" "phi=0.8" "Ellipse" "Square" "Cursive"];
outDir = fullfile(root, 'reports', ['vettedFunctions_' char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))]); mkdir(outDir);
diary(fullfile(outDir, 'log.txt')); stopDiary = onCleanup(@() diary('off'));

%% Published functions, taken from the release tag
repo = options.protocolDir; fns = ["differentiateKinematicsEBR" "curvatureKinematicEBR" "regressDataEBR"];
if repo == "", repo = string(tempname); sh("git clone -q --filter=blob:none --no-checkout https://github.com/dagmarfraser/velocity-curvature-power-law-protocol """ + repo + """"); end
pub = string(tempname); own = string(tempname); mkdir(pub); mkdir(own);
fprintf('Published release %s, commit %s', options.release, sh("git -C """ + repo + """ rev-parse " + options.release + "^{commit}"));
for f = fns
    src = ":PowerLawToolChainSubmit/src/functions/" + f + ".m"; g = "git --no-pager -C """ + repo + """ show ";
    sh(g + options.release + src + " > """ + fullfile(pub, f + ".m") + """");
    same = strcmp(sh(g + options.release + src), sh(g + options.alsoSameAs + src));
    copyfile(fullfile(here, f + ".m"), own);
    fprintf('  %s: file identical in %s: %d; ours is the same text: %d\n', f, options.alsoSameAs, same, ...
        strcmp(fileread(fullfile(pub, f + ".m")), fileread(fullfile(own, f + ".m"))));
end

%% Random trials, prepared as in runAnalysis_2026
[T, info] = newestTrials(C.proc); T = T(isfinite(T.ShapeType), :); rng(options.seed); pick = [];
for s = 1:5, i = find(T.ShapeType == s); pick = [pick; i(randperm(numel(i), options.nPerShape))]; end %#ok<AGROW>
T = sortrows(T(pick, {'ParticipantID', 'Session', 'TrialNum', 'ShapeType', 'Beta_SG6_IRLS'}), {'ParticipantID', 'Session', 'TrialNum'});
n = height(T); D = cell(n, 1); lastFile = "";
for j = 1:n
    q = info(strcmp({info.ID}, sprintf('ID%d', T.ParticipantID(j)))).sessions(T.Session(j)).filename;
    f = string(fullfile(C.raw, sprintf('ID%d', T.ParticipantID(j)), strrep(q, '.csv', '-enhanced.csv')));
    if f ~= lastFile, E = readtable(f); lastFile = f; end
    d = pencilSamplesOnly(E(E.response_index == T.TrialNum(j), :)); d = d(51:end-50, :);
    D{j} = struct('p', [d.x d.y], 'stroke', detectPenLifts(d.touch_index, d.time_seconds, fs));
end

%% Same trials through both sets
R = cell(n, 2); dirs = [own pub]; sgn = [1 -1]; warnState = warning('off', 'all'); restoreWarn = onCleanup(@() warning(warnState));
for w = 1:2
    addpath(dirs(w)); clear(fns{:});
    for f = fns, assert(startsWith(string(which(f)), dirs(w)), 'compareEBR:path', 'Wrong copy of %s on the path.', f); end
    for j = 1:n, [~, R{j, w}] = evalc('oneTrial(D{j}, fs, sgn(w))'); end   % evalc: the fits print a line when they do not converge
    rmpath(dirs(w)); clear(fns{:});
end
clear restoreWarn

%% Differences
names = ["x" "vx" "ax" "jx" "y" "vy" "ay" "jy"]; pipes = ["BW_Linear" "BW_LMLS" "BW_IRLS" "SG6_Linear" "SG6_LMLS" "SG6_IRLS"];
Q = table('Size', [0 5], 'VariableTypes', ["string" "double" "double" "double" "double"], ...
    'VariableNames', ["Quantity" "LargestDifference" "LargestRelativeDifference" "NaNinBoth" "NaNinOneOnly"]);
get = @(fld, w) cell2mat(cellfun(@(r) r.(fld), R(:, w), 'uni', 0));
for spec = {"BW", names; "SG6", names; "Beta", pipes; "VGF", pipes}'
    a = get(spec{1}, 1); b = get(spec{1}, 2);
    for c = 1:size(a, 2)
        u = abs(a(:, c) - b(:, c)); na = isnan(a(:, c)); nb = isnan(b(:, c));
        Q(end+1, :) = {spec{1} + "_" + spec{2}(c), max(u), max(u) / max(abs(b(:, c))), nnz(na & nb), nnz(xor(na, nb))}; %#ok<AGROW>
    end
end
T.Shape = shapes(T.ShapeType)'; own6 = get("Beta", 1); T.Beta_SG6_IRLS_here = own6(:, 6);
writetable(Q, fullfile(outDir, 'differences.csv')); writetable(T, fullfile(outDir, 'trials.csv'));
fprintf('%d trials (%d of each shape), %d participants, seed %d, MATLAB %s\n', n, options.nPerShape, numel(unique(T.ParticipantID)), options.seed, version);
disp(Q);
fprintf('Check of the set-up: largest difference between our Beta_SG6_IRLS here and the saved run: %.2g\n', max(abs(T.Beta_SG6_IRLS - T.Beta_SG6_IRLS_here)));
b = startsWith(Q.Quantity, ["Beta" "VGF"]);
fprintf('Betas and gains: largest difference %g, not-a-number in one set only %d. Derivatives: largest relative difference %.2g.\nSaved in %s\n', ...
    max(Q.LargestDifference(b)), sum(Q.NaNinOneOnly), max(Q.LargestRelativeDifference(~b)), outDir);
out = struct('differences', Q, 'trials', T, 'outDir', outDir);
end

function r = oneTrial(d, fs, sgn)
% Settings of calculatePowerLaw: per stroke, BW order 2, 10 Hz, zero lag; SG order 4, 17 samples at 100 Hz
half = 20; p = d.p / ipadPointsPerMm(); n = size(p, 1); r.BW = nan(n, 8); r.SG6 = nan(n, 8);
for s = unique(d.stroke, 'stable')'
    i = find(d.stroke == s); if numel(i) < 2*half + 1, continue; end
    [bx, by] = differentiateKinematicsEBR(p(i,1), p(i,2), 2, [2 10 1], fs); r.BW(i, :) = [bx by];
    [sx, sy] = differentiateKinematicsEBR(p(i,1), p(i,2), 6, [4 17], fs);  r.SG6(i, :) = [sx sy];
    e = i([1:half, end-half+1:end]); r.BW(e, :) = NaN; r.SG6(e, :) = NaN;
end
straight = straightWindows(d.p(:,1), d.p(:,2), d.stroke, half); r.Beta = nan(1, 6); r.VGF = nan(1, 6); k = 0;
for f = ["BW" "SG6"]
    q = r.(f); v = hypot(q(:,2), q(:,6)); c = curvatureKinematicEBR(q(:,2), q(:,6), q(:,3), q(:,7));
    ok = v > 0 & c > 0 & ~straight;
    for m = 3:5
        k = k + 1; if nnz(ok) < 50, continue; end
        [b, r.VGF(k)] = regressDataEBR(v(ok), c(ok), m, [1, sgn/3], 0, 0); r.Beta(k) = sgn * b;
    end
end
end

function [T, info] = newestTrials(proc)
d = dir(fullfile(proc, 'trial_level_results_2*.mat')); assert(~isempty(d), 'compareEBR:noTrials', 'No trial-level results in %s.', proc);
[~, i] = max([d.datenum]); L = load(fullfile(proc, d(i).name), 'allResults', 'participantInfo'); T = L.allResults; info = L.participantInfo;
fprintf('Trials drawn from %s\n', d(i).name);
end

function t = sh(cmd)
[s, t] = system(cmd); assert(s == 0, 'compareEBR:git', '%s', t);
end
