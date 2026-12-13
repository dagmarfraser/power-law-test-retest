function tests = test_exportDemographics_2026
% Privacy rules of the public demographics files, on a synthetic sheet
tests = functiontests(localfunctions);
end

function setup(tc)
tc.TestData.dir = tempname; mkdir(tc.TestData.dir);
n = 12; id = (101:100 + n)';
D = table(id, [21;22;23;24;21;22;23;24;31;32;33;34], repmat("Female", n, 1), repmat("Cis female", n, 1), ...
    repmat("Right", n, 1), repmat("Right", n, 1), repmat("N", n, 1), repmat("N", n, 1), repmat("N", n, 1), repmat("Y", n, 1), ...
    'VariableNames', {'StudyID', 'Age', 'SexAtBirth', 'Gender', 'DominantHand', 'DrawingHand', 'MotorCondition', 'Medication', 'NeuroCondition', 'ConsentOnline'});
tc.TestData.D = D;
tc.TestData.P = table(id, [false(4, 1); true(8, 1)], 'VariableNames', {'ParticipantID', 'IncludedInAnalysis'});
end

function teardown(tc)
rmdir(tc.TestData.dir, 's');
end

function testUnlinkedHasNoIdAndKeepsFlag(tc)
f = fullfile(tc.TestData.dir, 'demographics_test.xlsx'); writetable(tc.TestData.D, f);
[linked, summary] = exportDemographics_2026(f, tc.TestData.P, tc.TestData.dir, ageBand=10);
U = readtable(fullfile(tc.TestData.dir, 'demographics_unlinked.csv'), 'TextType', 'string');
tc.verifyFalse(any(contains(lower(U.Properties.VariableNames), 'id')));
tc.verifyEqual(nnz(U.included_in_analysis), 8);
tc.verifyEqual(summary.n', [12 8]);
tc.verifyEqual(linked.Properties.VariableNames, {'ParticipantID', 'DrawingHand'});
end

function testRareCombinationRefused(tc)
D = tc.TestData.D; D.DominantHand(12) = "Left";   % one left-hander: unique combination
f = fullfile(tc.TestData.dir, 'demographics_test.xlsx'); writetable(D, f);
tc.verifyError(@() exportDemographics_2026(f, tc.TestData.P, tc.TestData.dir, ageBand=10), 'demo:kAnon');
end

function testMissingParticipantRefused(tc)
D = tc.TestData.D(1:end-1, :);
f = fullfile(tc.TestData.dir, 'demographics_test.xlsx'); writetable(D, f);
tc.verifyError(@() exportDemographics_2026(f, tc.TestData.P, tc.TestData.dir), 'demo:missingID');
end
