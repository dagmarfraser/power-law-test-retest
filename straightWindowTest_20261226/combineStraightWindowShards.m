function combineStraightWindowShards(outTag, nShards)
% combineStraightWindowShards - Join the shard CSVs of runStraightWindowTest, check nothing is missing, print the summary
% Writes straightWindow_{trials,fits}_<outTag>.csv and straightWindow_<outTag>.log
here = fileparts(mfilename('fullpath')); addpath(here); T = []; F = [];
rd = @(k, i) readtable(fullfile(here, "straightWindow_" + k + "_" + outTag + "_shard" + i + ".csv"), 'TextType', 'string', 'VariableNamingRule', 'preserve');
for i = 1:nShards, T = [T; rd("trials", i)]; F = [F; rd("fits", i)]; end %#ok<AGROW>
T = sortrows(T, {'Cohort', 'SavedRow'}, {'descend', 'ascend'}); F = sortrows(F, {'Method', 'Cohort', 'ParticipantID', 'Session', 'TrialNum'});
for c = ["cohort2026" "cohort2025"; "14388" "18294"]
    r = T.SavedRow(T.Cohort == c(1)); assert(isequal(sort(r), (1:str2double(c(2)))'), 'combine:missing', '%s: %d trials, expected %s, each once', c(1), numel(r), c(2));
end
assert(height(F) == 3 * nnz(T.Fitted), 'combine:fits', 'Fitted trials and fit rows disagree');
writetable(T, fullfile(here, "straightWindow_trials_" + outTag + ".csv")); writetable(F, fullfile(here, "straightWindow_fits_" + outTag + ".csv"));
diary(fullfile(here, "straightWindow_" + outTag + ".log")); done = onCleanup(@() diary('off'));
fprintf('straightWindow %s: %d shards joined, %s\n', outTag, nShards, string(datetime('now')));
summariseStraightWindowTest(T, F);
end
