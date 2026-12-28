function tests = test_calculatePowerLaw_straightWindows
% test_calculatePowerLaw_straightWindows - Exactly straight windows are left out of all six fits
% (Dagmar, 26 Dec 2026), and beta then does not depend on the mm scale.
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
addpath(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'src', 'functions'));
% Two laps of an ellipse on the half-point grid, joined by a slanted line 60 samples long.
fs = 240; th = linspace(0, 2*pi, 3*fs)'; r2 = @(v) round(v * 2) / 2;
ex = r2(500 + 300*cos(th)); ey = r2(500 + 150*sin(th)); k = (1:60)';
X = [ex; ex(end) + 1.5*k; ex + 90]; Y = [ey; ey(end) + 0.5*k; ey + 30];
testCase.TestData = struct('X', X, 'Y', Y, 't', (1:numel(X))'/fs, 'fs', fs);
end

function test_straightWindowsMatchBruteForce(testCase)
% rank of the centred window: 0 (still) or 1 (straight) against 2 (bent)
d = testCase.TestData; n = numel(d.X); half = 20; e = false(n, 1);
for i = half+1 : n-half
    w = 2 * [d.X(i-half:i+half) - d.X(i-half), d.Y(i-half:i+half) - d.Y(i-half)];   % whole numbers, so exact
    [~, j] = max(sum(abs(w), 2)); e(i) = all(w(:,1) * w(j,2) == w(:,2) * w(j,1));
end
s = straightWindows(d.X, d.Y, ones(n, 1), half);
verifyEqual(testCase, s, e); verifyGreaterThanOrEqual(testCase, nnz(s), 20);
end

function test_windowsNeverCrossALift(testCase)
x = (1:60)'; verifyEqual(testCase, nnz(straightWindows(x, x, ones(60, 1), 20)), 20);
verifyEqual(testCase, nnz(straightWindows(x, x, [ones(30, 1); 2*ones(30, 1)], 20)), 0);
end

function test_sameSamplesDroppedFromBothFilters(testCase)
d = testCase.TestData; r = calculatePowerLaw(d.X/5, d.Y/5, d.t, d.fs, [], [d.X d.Y]);
verifyEqual(testCase, r.NumStraight, nnz(straightWindows(d.X, d.Y, ones(numel(d.X), 1), 20)));
verifyEqual(testCase, r.NumPoints_Regress_BW, r.NumPoints - r.NumStraight);
verifyEqual(testCase, r.NumPoints_Regress_SG6, r.NumPoints - r.NumStraight);
end

function test_betaDoesNotDependOnScale(testCase)
d = testCase.TestData; a = calculatePowerLaw(d.X/5.19685, d.Y/5.19685, d.t, d.fs, [], [d.X d.Y]);
b = calculatePowerLaw(d.X/9.73, d.Y/9.73, d.t, d.fs, [], [d.X d.Y]);
for p = ["BW_Linear" "BW_LMLS" "BW_IRLS" "SG6_Linear" "SG6_LMLS" "SG6_IRLS"]
    verifyEqual(testCase, b.("Beta_" + p), a.("Beta_" + p), 'AbsTol', 1e-4, p);
end
end

function test_recordedPointsAreRequired(testCase)
d = testCase.TestData;
verifyError(testCase, @() calculatePowerLaw(d.X/5, d.Y/5, d.t, d.fs), 'calculatePowerLaw:recorded');
verifyError(testCase, @() calculatePowerLaw(d.X/5, d.Y/5, d.t, d.fs, [], [d.X(2:end) d.Y(2:end)]), 'calculatePowerLaw:recorded');
end
