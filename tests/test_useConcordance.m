function tests = test_useConcordance
% TEST_USECONCORDANCE - The pinned concordance toolbox is the one MATLAB runs, and gives known values
%
% Run:  runtests('test_useConcordance')
tests = functiontests(localfunctions);
end

function setupOnce(testCase)
root = fileparts(fileparts(mfilename('fullpath')));
p = path; testCase.addTeardown(@() path(p));
addpath(fullfile(root, 'src', 'functions'));
testCase.TestData.pin = useConcordance();
end

function testPinnedCopyWins(testCase)
verifyEqual(testCase, testCase.TestData.pin.version, "2.0.2");
for f = ["linCCC", "limitsOfAgreement", "kooLiBand"]
    verifyTrue(testCase, startsWith(which(f), testCase.TestData.pin.folder), f);
end
end

function testAnotherCopyIsRefused(testCase)
% A file of the same name in the current folder beats the path, so it must be refused.
d = tempname; mkdir(d); here = cd(d); back = onCleanup(@() cleanUp(here, d));
writelines("function linCCC, end", "linCCC.m"); rehash
verifyError(testCase, @useConcordance, 'useConcordance:wrongCopy');
end

function testPeakFlowValues(testCase)
% Bland & Altman (1986) peak flow, Wright against mini Wright meter, n = 17.
% Interval from the concordance README (it matches R DescTools); limits from the 1986 paper's data.
wright = [494 395 516 434 476 557 413 442 650 433 417 656 267 478 178 423 427]';
mini   = [512 430 520 428 500 600 364 380 658 445 432 626 260 477 259 350 451]';
w = warning('off', 'linCCC:SmallSample'); back = onCleanup(@() warning(w));
c = linCCC(wright, mini);
verifyEqual(testCase, c.cccCI, [0.850 0.979], 'AbsTol', 5e-4);
verifyFalse(testCase, isfield(c, 'LowerCI'), 'v2 returns one field, cccCI');
A = limitsOfAgreement(wright, mini);
verifyEqual(testCase, [A.bias A.sd], [-2.1 38.8], 'AbsTol', 0.05);
end

function testMatchesOurCCCAndICC(testCase)
% At the two cohort sizes: same CCC as computeCCC, and the exact identity with ICC(A,1).
rng(20261223, 'twister');
for n = [48 61]
    x = randn(n, 1); y = 0.8*x + 0.4*randn(n, 1) + 0.2;
    c = linCCC(x, y); i = computeICC([x y], 'absolute');
    verifyEqual(testCase, c.ccc, computeCCC([x y]).ccc, 'AbsTol', 1e-12);
    verifyEqual(testCase, c.ccc / (1 - (1 - c.ccc)/n), i.icc, 'AbsTol', 1e-10);
end
end

function cleanUp(here, d)
cd(here); rmdir(d, 's'); rehash
end
