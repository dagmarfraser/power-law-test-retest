function C = cohortConfig(cohort)
% cohortConfig - Single source of truth for each cohort's folders and cohort-specific settings
%
% Every pipeline function takes its paths from here instead of building
% data/raw or data/processed by hand, so one switch runs the whole pipeline
% on either cohort. Added 2026-12-15 (Dagmar: "deal with the hardcoded
% elements more elegantly ... with a switch").
%
%   cohort2026  (default) the MSc test-retest study, final N=48. Paths exactly as
%            before the switch existed, so every N=48 output stays where it was.
%   cohort2025  the 2025 cohort (analysis_2025, N=61 complete). Raw data are read
%            IN PLACE from ../analysis_2025/data2025/automatic (never copied);
%            every output goes to data/processed/cohort2025/ and figures/cohort2025/,
%            so the "newest file" look-ups of one cohort never see the other.
%
% Same rig and shape protocol in both (iPad16,5, 5.209 points/mm, shapes 1-4).
% The handwriting item (ShapeType 5, "Cursive") differs: see C.handwritingItem.
% Report the cohorts separately; never pool them.
%
% INPUT  cohort: "cohort2026" (default, also "" or missing), "cohort2025", or a
%        project root folder (old rootDir callers; cohort2026 layout under it).
% OUTPUT struct with fields
%   name, label, root, raw, proc, fig, reports, questionnaireFile,
%   questionnaireFormat ("subscales" | "totals"), handwritingItem,
%   excludedIDs (non-completers among the raw folders), sessionExclude
%   (table: ID, Session stem, Reason), isDefault.
%
% USAGE  C = cohortConfig();  C = cohortConfig("cohort2025");
% d.s.fraser@bham.ac.uk

if nargin < 1 || isempty(cohort), cohort = "cohort2026"; end
cohort = string(cohort);
if cohort == "", cohort = "cohort2026"; end   % a string "" is not isempty(); callers such as cohortN() pass it
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));   % src/functions -> src -> Analysis_2026

layoutRoot = root;
if isfolder(cohort)                       % backwards compatibility: callers that pass rootDir
    layoutRoot = char(cohort); cohort = "cohort2026";
end

noExclusions = table(strings(0, 1), strings(0, 1), strings(0, 1), 'VariableNames', {'ID', 'Session', 'Reason'});
switch cohort
    case "cohort2026"
        C.name = "cohort2026";
        C.label = "MSc 2026 test-retest (N=48 final)";
        C.root = layoutRoot;
        C.raw = fullfile(layoutRoot, 'data', 'raw', 'automatic');
        C.proc = fullfile(layoutRoot, 'data', 'processed');
        C.fig = fullfile(layoutRoot, 'figures');
        C.reports = fullfile(layoutRoot, 'reports');
        C.questionnaireFile = fullfile(layoutRoot, 'data', 'CATI and M-EDL scores anonymised.xlsx');
        C.questionnaireFormat = "subscales";
        C.handwritingItem = "the fixed phrase ""my name is jo"", written without a template (Claims C7, S16; Dagmar, 2026-12-15)";
        C.excludedIDs = [101 102 214];   % non-completers (claude.md section 2)
        C.sessionExclude = noExclusions;
        C.isDefault = true;
    case "cohort2025"
        C.name = "cohort2025";
        C.label = "2025 cohort (analysis_2025, N=61)";
        C.root = root;
        C.raw = fullfile(fileparts(root), 'analysis_2025', 'data2025', 'automatic');
        C.proc = fullfile(root, 'data', 'processed', 'cohort2025');
        C.fig = fullfile(root, 'figures', 'cohort2025');
        C.reports = fullfile(root, 'reports', 'cohort2025');
        % Totals only (ID, CATI Total, MEDL Total are the only columns read; the sheet's old betas are ignored).
        C.questionnaireFile = fullfile(fileparts(root), 'analysis_2025', 'Copy of Results - CATI, M-EDL & Betas.xlsx');
        C.questionnaireFormat = "totals";
        C.handwritingItem = "four joined cursive l's (llll), the same item every session (Dagmar, 2026-12-15)";
        % ID122728: one aborted session on 28 Nov 2025, then two complete visits on 3 and 6 Feb 2026.
        % The aborted session is not part of the N=61 (Dagmar, 2026-12-15).
        C.sessionExclude = table("ID122728", "betaTestv002 2025-11-28 112105", ...
            "aborted single session 28 Nov 2025; the two complete visits are 3 and 6 Feb 2026 (Dagmar, 2026-12-15)", ...
            'VariableNames', {'ID', 'Session', 'Reason'});
        C.excludedIDs = nonCompleters(C.raw, C.sessionExclude);
        C.isDefault = false;
    otherwise
        error('cohortConfig:unknown', 'Unknown cohort "%s": use "cohort2026" or "cohort2025".', cohort);
end
assert(isfolder(C.raw), 'cohortConfig:noRaw', 'Raw data folder for %s not found: %s', C.name, C.raw);
for d = {C.proc, C.fig}
    if ~isfolder(d{1}), mkdir(d{1}); end
end
end

function ids = nonCompleters(rawDir, sessionExclude)
% IDs whose raw folder has fewer than 6 usable sessions (after sessionExclude). Derived, not listed.
P = dir(fullfile(rawDir, 'ID*')); P = P([P.isdir]);
ids = zeros(1, 0);
for k = 1:numel(P)
    S = dir(fullfile(rawDir, P(k).name, 'betaTestv002 * tracingSection.csv'));
    stems = erase(string({S.name}), " tracingSection.csv");
    stems = setdiff(stems, sessionExclude.Session(sessionExclude.ID == P(k).name));
    if numel(stems) < 6, ids(end+1) = str2double(P(k).name(3:end)); end %#ok<AGROW>
end
end
