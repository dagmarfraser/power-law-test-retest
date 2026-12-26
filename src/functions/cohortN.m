function [n, trialFile] = cohortN(cohort)
% cohortN - Participant count of a cohort's newest run, derived from the data (never hard-coded)
%
% Reads participantSummary from the newest trial_level_results_2*.mat in the
% cohort's processed folder (cohortConfig) and returns its height. Use it to
% build N<n> file patterns, e.g. sprintf('semReliability_N%d_*.csv', cohortN(c)).
% Added 2026-12-15 with the cohort switch.
% d.s.fraser@bham.ac.uk
if nargin < 1, cohort = "cohort2026"; end
Co = cohortConfig(cohort);
d = dir(fullfile(Co.proc, 'trial_level_results_2*.mat'));
assert(~isempty(d), 'cohortN:noRun', 'No trial_level_results_2*.mat in %s', Co.proc);
[~, i] = max([d.datenum]); trialFile = fullfile(d(i).folder, d(i).name);
S = load(trialFile, 'participantSummary');
n = height(S.participantSummary);
assert(n > 0, 'cohortN:empty', 'participantSummary is empty in %s', trialFile);
end
