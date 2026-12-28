function out = buildZenodoRelease_2026(options)
% buildZenodoRelease_2026 - Stage the Zenodo data release of one cohort (all recorded participants)
%
% data_release/zenodo_<cohort>_<timestamp>/
%   near_raw/      verbatim per-session iPad CSVs (exportNearRaw_2026)
%   motion_bids/   Motion-BIDS dataset (exportMotionBIDS_2026)
%   derived/       analysis outputs of the cohort's newest run (exportDataRelease_2026)
%   demographics/  unlinked + summary (exportDemographics_2026), only if a sheet exists
%   README.md, MANIFEST.md (bytes + MD5 of every file)
% Folders, exclusions and the handwriting item come from cohortConfig. Every analysis
% flows from the participants with complete visits; the others are released flagged
% (included_in_analysis = false, with the reason) so readers can check them.
%
% Participant IDs are recoded (default) to release numbers 1..N in random order; the key
% is kept PRIVATE in data/releaseKey_<cohort>.csv and reused by later builds, so labels
% stay stable across Zenodo versions. Sessions listed in cohortConfig.sessionExclude are
% withheld (count and reason in the README).
%
% Fails loudly on: an analysed session mapping to a different visit/run than the analysis;
% ConsentOnline = N in a demographics sheet (unless allowNoConsent); a date, path, email or
% original participant ID left in any text file. Consent must be documented either by a
% sheet with ConsentOnline or by options.consentStatement; otherwise the README carries a
% NOT-FOR-PUBLICATION banner. Nothing is uploaded.
%
% USAGE: out = buildZenodoRelease_2026(cohort="cohort2025", consentStatement="...");
%        out = buildZenodoRelease_2026(cohort="cohort2025", participants=[101890 112182]);  % test
%
% d.s.fraser@bham.ac.uk

arguments
    options.cohort string = "cohort2026"
    options.participants double = []          % ORIGINAL IDs, for a quick test build
    options.demoFile string = ""
    options.consentStatement string = ""      % how online-sharing consent was obtained, if no sheet
    options.recodeIDs (1,1) logical = true
    options.authors string = strings(0, 1)    % default: CITATION.cff
    options.proc string = ""                  % override the cohort's processed folder
    options.outDir string = ""
    options.license string = "CC-BY-4.0"
    options.allowNoConsent (1,1) logical = false
end
C = cohortConfig(options.cohort);
hw = strtrim(regexprep(C.handwritingItem, '\s*\([^)]*\d{4}[^)]*\)', ''));   % drop provenance notes, e.g. "(Dagmar, 2026-12-15)"
proc = C.proc; if options.proc ~= "", proc = char(options.proc); end
if options.outDir == "", options.outDir = fullfile(C.root, 'data_release', "zenodo_" + C.name + "_" + string(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))); end
outDir = char(options.outDir); assert(~isfolder(outDir), 'zenodo:exists', '%s already exists.', outDir); mkdir(outDir);
if options.demoFile == ""
    d = dir(fullfile(C.root, 'data', "demographics_" + C.name + "*.xlsx"));
    if C.isDefault, d = [d; dir(fullfile(C.root, 'data', 'demographics_2*.xlsx'))]; end   % Harvey's sheet name
    if ~isempty(d), [~, j] = max([d.datenum]); options.demoFile = fullfile(d(j).folder, d(j).name); end
end

A = readtable(newestFile("", proc, 'trial_level_results_2*.csv'), 'VariableNamingRule', 'preserve');
Q = readtable(newestFile("", proc, 'questionnaires_CATI_MEDL_N*.csv'), 'VariableNamingRule', 'preserve');
[S, P, W] = listRawSessions_2026(C.raw, A, C.sessionExclude);
assert(nnz(P.IncludedInAnalysis) == numel(unique(A.ParticipantID)), 'zenodo:included', ...
    'Raw folders give %d analysed participants, the trial table %d.', nnz(P.IncludedInAnalysis), numel(unique(A.ParticipantID)));
origIDs = P.ParticipantID;
banner = strings(0, 1); withheld = [];

%% Release numbers (key stays private, reused across builds)
map = table(origIDs, origIDs, 'VariableNames', {'OriginalID', 'ReleaseID'});
if options.recodeIDs
    keyFile = fullfile(C.root, 'data', "releaseKey_" + C.name + ".csv");
    if isfile(keyFile)
        map = readtable(keyFile);
        miss = setdiff(origIDs, map.OriginalID);
        assert(isempty(miss), 'zenodo:keyStale', '%s lacks participant(s) %s; extend it deliberately, never silently.', keyFile, mat2str(miss'));
    else
        rng('shuffle'); map = table(origIDs, randperm(numel(origIDs))', 'VariableNames', {'OriginalID', 'ReleaseID'});
        writetable(map, keyFile);
        fprintf('New PRIVATE release key written: %s (never publish it)\n', keyFile);
    end
end
recode = @(x) map.ReleaseID(arrayfun(@(v) find(map.OriginalID == v, 1), x));

if ~isempty(options.participants)
    keep = @(T) T(ismember(T.ParticipantID, options.participants), :);
    S = keep(S); P = keep(P); Q = keep(Q); W = keep(W);
    banner(end+1) = sprintf("**TEST BUILD: %d participants only.**", height(P));
end

%% Consent and demographics
linked = table();
if options.demoFile ~= ""
    D = readtable(options.demoFile, 'TextType', 'string');
    assert(ismember('ConsentOnline', D.Properties.VariableNames), 'zenodo:noConsentCol', ...
        'Demographics sheet %s has no ConsentOnline column.', options.demoFile);
    withheld = intersect(double(D.StudyID(upper(D.ConsentOnline) ~= "Y")), P.ParticipantID);
    assert(isempty(withheld) || options.allowNoConsent, 'zenodo:noConsent', ...
        'No online-sharing consent for %s. Re-run with allowNoConsent=true to withhold them.', mat2str(withheld'));
    gone = @(T) T(~ismember(T.ParticipantID, withheld), :);
    S = gone(S); P = gone(P); Q = gone(Q); W = gone(W);
    mkdir(fullfile(outDir, 'demographics'));
    linked = exportDemographics_2026(char(options.demoFile), P, fullfile(outDir, 'demographics'));
    consentText = "Online-sharing consent was checked per participant from the consent forms.";
    demoText = "- `demographics/`: an unlinked (no ID, shuffled, coarsened) table with an `included_in_analysis` flag, and a summary table. Only drawing hand is kept on the participant number.";
elseif options.consentStatement ~= ""
    consentText = options.consentStatement;
    demoText = "- No demographics are released: none were recorded in digital form for this cohort.";
else
    banner(end+1) = "**NOT FOR PUBLICATION: online-sharing consent is undocumented (no demographics sheet, no consent statement).**";
    consentText = "Consent: UNDOCUMENTED."; demoText = "- No demographics are released.";
end
if ~isempty(withheld), banner(end+1) = sprintf("%d participant(s) withheld for lack of online-sharing consent.", numel(withheld)); end

%% Apply release numbers to everything that leaves this function
S.ParticipantID = recode(S.ParticipantID); P.ParticipantID = recode(P.ParticipantID);
Q.ParticipantID = recode(Q.ParticipantID); W.ParticipantID = recode(W.ParticipantID);
if height(linked), linked.ParticipantID = recode(linked.ParticipantID); end
[S, P] = deal(sortrows(S, {'ParticipantID', 'Visit', 'Run'}), sortrows(P, 'ParticipantID'));

c = fileread(fullfile(C.root, 'CITATION.cff'));
if isempty(options.authors)
    fam = regexp(c, 'family-names:\s*(.+?)\s*\n', 'tokens'); giv = regexp(c, 'given-names:\s*(.+?)\s*\n', 'tokens');
    assert(~isempty(fam) && numel(fam) == numel(giv), 'zenodo:authors', 'Could not read authors from CITATION.cff.');
    options.authors = string(cellfun(@(g, f) [g{1} ' ' f{1}], giv, fam, 'uni', 0));
end
nMedl0 = nnz(Q.M_EDL == 0);
caveats = sprintf('%d of %d M-EDL totals are exactly 0.', nMedl0, height(Q));
if C.questionnaireFormat == "subscales", caveats = caveats + " CATI subscale labels follow the published English et al. (2021) order."; end

exportNearRaw_2026(S, P, C.raw, fullfile(outDir, 'near_raw'));
exportMotionBIDS_2026(S, P, Q, C.raw, fullfile(outDir, 'motion_bids'), license=options.license, authors=options.authors, ...
    demographics=linked, handwritingItem=hw, label=C.label);
exportDataRelease_2026(outDir=fullfile(outDir, 'derived'), proc=proc, label=C.label, idMap=map, caveats=caveats);

%% README + MANIFEST
nA = nnz(P.IncludedInAnalysis);
wText = "No sessions withheld.";
if height(W), wText = sprintf("%d session(s) withheld (listed in cohortConfig.sessionExclude, e.g. an aborted session; not part of the analysed sample).", height(W)); end
L = ["# Speed-curvature power law, " + C.label + ": data release", "", banner, "", ...
    sprintf("%d participants recorded; %d with complete data (3 sessions at each of 2 visits) are analysed. ", height(P), nA) + ...
    "The rest are released for checking and are flagged `included_in_analysis = false` with the reason in every participant table.", "", ...
    "Participants carry release numbers (sub-001 ...) that are not linked to any recruitment ID. Real dates are removed: sessions carry days since the participant's first session. " + wText, "", ...
    consentText, "", ...
    "Shapes: phi = 0.4, phi = 0.8, Ellipse, Square, and a handwriting item: " + hw + ".", "", ...
    "- `near_raw/`: the iPad files as recorded (one samples and one trials CSV per session; x, y in UIKit points, " + sprintf('%.4f', ipadPointsPerMm()) + " points/mm (264 ppi, 2 pixels per point); Apple Pencil pressure, tilt and rotation kept). `sessions.csv` maps sessions to visit/run.", ...
    "- `motion_bids/`: the same samples as a Motion-BIDS dataset (BIDS 1.10): positions in mm, a run clock, pressure, tilt, rotation, touch type; events per trial; questionnaires in `phenotype/`.", ...
    "- `derived/`: the analysis outputs (analysed participants only), produced by https://github.com/dagmarfraser/power-law-test-retest. Samples whose whole 41-sample window is exactly straight in the recorded points have zero curvature and are left out of all six power-law fits; `NumStraight` in the trial-level table counts them. They are kept in `near_raw/` and `motion_bids/`.", ...
    demoText, ""];
writelines(L(:), fullfile(outDir, 'README.md'));
f = dir(fullfile(outDir, '**', '*.*')); f = f(~[f.isdir]);
M = ["| File | Bytes | MD5 |"; "|---|---|---|"];
for i = 1:numel(f)
    p = fullfile(f(i).folder, f(i).name);
    M(end+1) = sprintf('| `%s` | %d | %s |', strrep(erase(p, [outDir filesep]), '\', '/'), f(i).bytes, md5(p)); %#ok<AGROW>
end
writelines(M, fullfile(outDir, 'MANIFEST.md'));
%% Identifier scan: every text file (large per-sample streams by their first lines)
f = dir(fullfile(outDir, '**', '*.*')); f = f(~[f.isdir]); bad = strings(0, 1);
re = '[A-Za-z]:\\|/Users/|Dropbox|[\w.+-]+@[\w-]+\.\w+|\d{1,2}[- ][A-Z][a-z]{2,8}[- ]\d{4}|[A-Z][a-z]{2,8} \d{1,2},? \d{4}|\d{4}-\d{2}-\d{2}|USER:|DATE:';
if options.recodeIDs && min(origIDs) >= 10000          % long recruitment IDs: must not appear anywhere
    re = [re '|(?<![\d.])(' char(strjoin(string(origIDs), '|')) ')(?![\d.])'];
end
for i = 1:numel(f)
    p = fullfile(f(i).folder, f(i).name);
    if ~isempty(regexp(f(i).name, '\d{4}-\d{2}-\d{2}|ID\d', 'once')), bad(end+1, 1) = string(p); continue; end %#ok<AGROW>
    if endsWith(f(i).name, {'_samples.csv', '_motion.tsv'})
        fid = fopen(p); t = [fgetl(fid) newline fgetl(fid)]; fclose(fid);
    elseif endsWith(f(i).name, {'.csv', '.tsv', '.json', '.md'}) || f(i).name == "README", t = fileread(p);
    else, continue
    end
    h = regexp(t, re, 'match', 'once'); if ~isempty(h), bad(end+1, 1) = string(p) + " (" + h + ")"; end %#ok<AGROW>
end
assert(isempty(bad), 'zenodo:identifying', 'Identifying text left in:\n%s', strjoin(bad, newline));

out = struct('outDir', outDir, 'cohort', C.name, 'nParticipants', height(P), 'nAnalysed', nA, 'nSessions', height(S), ...
    'nWithheldSessions', height(W), 'GB', sum([f.bytes]) / 1e9, 'withheld', withheld);
fprintf('Zenodo release (%s) staged, NOT uploaded: %d participants (%d analysed), %d sessions, %.2f GB in %s\n', ...
    C.name, out.nParticipants, nA, out.nSessions, out.GB, outDir);
end

function h = md5(f)
fid = fopen(f, 'r'); b = fread(fid, Inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end
