function tests = test_semFromVisitMatrix_2026
% Unit tests for semFromVisitMatrix_2026 and estimateTempoF0 (run from Analysis_2026/tests)
addpath(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'src', 'functions'));
tests = functiontests(localfunctions);
end

function testSEMcEqualsSDdiffOverRoot2(tc)
rng(1); X = 0.3 + 0.03*randn(40,1) + 0.02*randn(40,2);
r = semFromVisitMatrix_2026(X);
verifyEqual(tc, r.SEM_C, std(X(:,2)-X(:,1))/sqrt(2), 'AbsTol', 1e-12);
end

function testShiftRaisesSEMaOnly(tc)
rng(2); X = 0.3 + 0.03*randn(40,1) + 0.02*randn(40,2);
r0 = semFromVisitMatrix_2026(X); r1 = semFromVisitMatrix_2026(X + [0 0.05]);
verifyEqual(tc, r1.SEM_C, r0.SEM_C, 'AbsTol', 1e-12);
verifyGreaterThan(tc, r1.SEM_A, r0.SEM_A);
verifyEqual(tc, r1.MDC95_A, 1.96*sqrt(2)*r1.SEM_A, 'AbsTol', 1e-12);
end

function testICCMatchesComputeICC(tc)
rng(3); X = rand(30,2);
r = semFromVisitMatrix_2026(X); c = computeICC(X, 'absolute');
verifyEqual(tc, r.ICC_A, c.icc, 'AbsTol', 1e-12);
end

function testTempoRecoversEllipseFrequency(tc)
fs = 240; t = (0:1/fs:8)'; f = 0.8;
x = 100*cos(2*pi*f*t); y = 60*sin(2*pi*f*t);
verifyEqual(tc, estimateTempoF0(x, y, fs), f, 'AbsTol', 0.02);
end

function testTempoTooShortFails(tc)
verifyError(tc, @() estimateTempoF0(rand(100,1), rand(100,1), 240), 'estimateTempoF0:tooShort');
end
