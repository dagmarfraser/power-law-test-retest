function [linked, summary] = exportDemographics_2026(demoFile, P, outDir, options)
% exportDemographics_2026 - Public demographics WITHOUT linking them to participant IDs
%
% Reads the PRIVATE ID-linked sheet (one row per StudyID, typed from the paper forms;
% lives in data/, never released) and writes:
%   demographics_unlinked.csv - no ID, rows shuffled, coarse values only (age band,
%       sex, gender, hands, Y/N flags) plus included_in_analysis, so the analysed 48 can
%       be summarised apart from all 51. Fails loudly if any combination of released
%       values is shared by fewer than options.kMin people (re-identification risk).
%   demographics_summary.csv  - counts / age mean, SD, range for all and for analysed.
% Returns LINKED = ParticipantID + DrawingHand (the one field kept on the ID, for
% participants.tsv) and the summary table.
% Free text (conditions, medication names) is never read.
%
% d.s.fraser@bham.ac.uk

arguments
    demoFile (1,:) char
    P table
    outDir (1,:) char
    options.kMin (1,1) double = 3
    options.ageBand (1,1) double = 5
    options.seed (1,1) double = 20261213
end
D = readtable(demoFile, 'TextType', 'string');
need = {'StudyID', 'Age', 'SexAtBirth', 'Gender', 'DominantHand', 'DrawingHand', 'MotorCondition', 'Medication', 'NeuroCondition'};
miss = setdiff(need, D.Properties.VariableNames);
assert(isempty(miss), 'demo:columns', 'Demographics sheet lacks: %s', strjoin(miss, ', '));
D.StudyID = double(D.StudyID);
assert(numel(unique(D.StudyID)) == height(D), 'demo:dupID', 'Duplicate StudyID in %s', demoFile);
gone = setdiff(P.ParticipantID, D.StudyID);
assert(isempty(gone), 'demo:missingID', 'No demographics row for participant(s) %s', mat2str(gone'));
[~, loc] = ismember(P.ParticipantID, D.StudyID); D = D(loc, :);

lo = floor(D.Age / options.ageBand) * options.ageBand;
U = table(compose("%d-%d", lo, lo + options.ageBand - 1), D.SexAtBirth, D.Gender, D.DominantHand, D.DrawingHand, ...
    D.MotorCondition, D.Medication, D.NeuroCondition, P.IncludedInAnalysis, ...
    'VariableNames', {'age_band', 'sex_at_birth', 'gender', 'dominant_hand', 'drawing_hand', 'motor_condition', 'medication', 'neuro_condition', 'included_in_analysis'});
U.age_band(isnan(D.Age)) = "n/a";

[g, combos] = findgroups(U); n = accumarray(g, 1);
rare = combos(n < options.kMin, :);
if height(rare)
    disp(rare);
    error('demo:kAnon', ['%d combination(s) of released values are shared by fewer than %d people (listed above). ' ...
        'Coarsen further (e.g. wider ageBand, drop gender or a Y/N flag) before release.'], height(rare), options.kMin);
end
rng(options.seed); U = U(randperm(height(U)), :);
writetable(U, fullfile(outDir, 'demographics_unlinked.csv'));

grp = {'all', true(height(D), 1); 'analysed', P.IncludedInAnalysis};
summary = table();
for i = 1:2
    k = grp{i, 2};
    r = table(string(grp{i, 1}), nnz(k), mean(D.Age(k), 'omitnan'), std(D.Age(k), 'omitnan'), min(D.Age(k)), max(D.Age(k)), ...
        nnz(D.SexAtBirth(k) == "Female"), nnz(D.SexAtBirth(k) == "Male"), nnz(D.DominantHand(k) == "Left"), nnz(D.DrawingHand(k) == "Left"), ...
        'VariableNames', {'group', 'n', 'age_mean', 'age_sd', 'age_min', 'age_max', 'n_female_at_birth', 'n_male_at_birth', 'n_left_dominant', 'n_left_drawing'});
    summary = [summary; r]; %#ok<AGROW>
end
writetable(summary, fullfile(outDir, 'demographics_summary.csv'));
linked = table(P.ParticipantID, D.DrawingHand, 'VariableNames', {'ParticipantID', 'DrawingHand'});
fprintf('Demographics: unlinked file (%d rows, k >= %d) + summary -> %s\n', height(U), options.kMin, outDir);
end
