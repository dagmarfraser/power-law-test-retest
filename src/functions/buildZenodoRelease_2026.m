function out = buildZenodoRelease_2026(options)
% buildZenodoRelease_2026 - Stage the full Zenodo release for ALL recruited participants
%
% data_release/zenodo_<timestamp>/
%   near_raw/      verbatim per-session iPad CSVs (exportNearRaw_2026)
%   motion_bids/   Motion-BIDS dataset (exportMotionBIDS_2026)
%   derived/       analysis outputs, N analysed only (exportDataRelease_2026)
%   demographics/  unlinked + summary (exportDemographics_2026), when the sheet exists
%   README.md, MANIFEST.md (bytes + MD5 of every file)
% Every analysis flows from the participants with complete visits; the others are
% released (flagged, with the reason) so readers can check they were not unusual.
%
% Fails loudly on: an analysed session that maps to a different visit/run than the
% analysis used; a participant with ConsentOnline = N (unless options.allowNoConsent,
% which withholds them and says so); a date, path or email left in any text file.
% Without a demographics sheet the README carries a NOT-FOR-PUBLICATION banner.
% Nothing is uploaded.
%
% USAGE: out = buildZenodoRelease_2026();                     % everything
%        out = buildZenodoRelease_2026(participants=[101 103 214]);  % quick test
%
% d.s.fraser@bham.ac.uk

arguments
    options.participants double = []
    options.demoFile string = ""
    options.outDir string = ""
    options.license string = "CC-BY-4.0"
    options.allowNoConsent (1,1) logical = false
end
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
rawDir = fullfile(root, 'data', 'raw', 'automatic'); proc = fullfile(root, 'data', 'processed');
if options.outDir == "", options.outDir = fullfile(root, 'data_release', "zenodo_" + string(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))); end
outDir = char(options.outDir); assert(~isfolder(outDir), 'zenodo:exists', '%s already exists.', outDir); mkdir(outDir);
if options.demoFile == ""
    d = dir(fullfile(root, 'data', 'demographics*.xlsx'));
    if ~isempty(d), [~, j] = max([d.datenum]); options.demoFile = fullfile(d(j).folder, d(j).name); end
end

A = readtable(newestFile("", proc, 'trial_level_results_2*.csv'), 'VariableNamingRule', 'preserve');
Q = readtable(newestFile("", proc, 'questionnaires_CATI_MEDL_N*.csv'), 'VariableNamingRule', 'preserve');
[S, P] = listRawSessions_2026(rawDir, A);
if ~isempty(options.participants)
    S = S(ismember(S.ParticipantID, options.participants), :); P = P(ismember(P.ParticipantID, options.participants), :);
    Q = Q(ismember(Q.ParticipantID, options.participants), :);
end
banner = strings(0, 1); withheld = [];

%% Consent and demographics (private sheet -> unlinked public files)
linked = table();
if options.demoFile ~= ""
    D = readtable(options.demoFile, 'TextType', 'string');
    assert(ismember('ConsentOnline', D.Properties.VariableNames), 'zenodo:noConsentCol', ...
        'Demographics sheet %s has no ConsentOnline column.', options.demoFile);
    withheld = double(D.StudyID(upper(D.ConsentOnline) ~= "Y"));
    withheld = intersect(withheld, P.ParticipantID);
    assert(isempty(withheld) || options.allowNoConsent, 'zenodo:noConsent', ...
        'No online-sharing consent for %s. Re-run with allowNoConsent=true to withhold them.', mat2str(withheld'));
    S = S(~ismember(S.ParticipantID, withheld), :); P = P(~ismember(P.ParticipantID, withheld), :); Q = Q(~ismember(Q.ParticipantID, withheld), :);
    mkdir(fullfile(outDir, 'demographics'));
    linked = exportDemographics_2026(char(options.demoFile), P, fullfile(outDir, 'demographics'));
else
    banner(end+1) = "**NOT FOR PUBLICATION: no demographics sheet, so per-participant online-sharing consent is unchecked and demographics are missing.**";
end
if ~isempty(withheld), banner(end+1) = sprintf("%d participant(s) withheld for lack of online-sharing consent.", numel(withheld)); end
if ~isempty(options.participants), banner(end+1) = "**TEST BUILD: participants " + strjoin(string(options.participants), ", ") + " only.**"; end

exportNearRaw_2026(S, P, rawDir, fullfile(outDir, 'near_raw'));
c = fileread(fullfile(root, 'CITATION.cff'));
fam = regexp(c, 'family-names:\s*(.+?)\s*\n', 'tokens'); giv = regexp(c, 'given-names:\s*(.+?)\s*\n', 'tokens');
assert(~isempty(fam) && numel(fam) == numel(giv), 'zenodo:authors', 'Could not read authors from CITATION.cff.');
authors = string(cellfun(@(g, f) [g{1} ' ' f{1}], giv, fam, 'uni', 0));
exportMotionBIDS_2026(S, P, Q, rawDir, fullfile(outDir, 'motion_bids'), license=options.license, authors=authors, demographics=linked);
exportDataRelease_2026(outDir=fullfile(outDir, 'derived'));

%% Identifier scan: every text file except the large per-sample streams (scanned by header)
f = dir(fullfile(outDir, '**', '*.*')); f = f(~[f.isdir]); bad = strings(0, 1);
re = '[A-Za-z]:\\|/Users/|Dropbox|[\w.+-]+@[\w-]+\.\w+|\d{1,2}-[A-Z][a-z]{2}-\d{4}|\d{4}-\d{2}-\d{2}|USER:|DATE:';
for i = 1:numel(f)
    p = fullfile(f(i).folder, f(i).name);
    if ~isempty(regexp(f(i).name, '\d{4}-\d{2}-\d{2}', 'once')), bad(end+1) = string(p); continue; end %#ok<AGROW>
    if endsWith(f(i).name, {'_samples.csv', '_motion.tsv'})
        fid = fopen(p); t = [fgetl(fid) newline fgetl(fid)]; fclose(fid);
    elseif endsWith(f(i).name, {'.csv', '.tsv', '.json', '.md'}), t = fileread(p);
    else, continue
    end
    h = regexp(t, re, 'match', 'once'); if ~isempty(h), bad(end+1) = string(p) + " (" + h + ")"; end %#ok<AGROW>
end
assert(isempty(bad), 'zenodo:identifying', 'Identifying text left in:\n%s', strjoin(bad, newline));

%% README + MANIFEST
nA = nnz(P.IncludedInAnalysis);
L = ["# Velocity-curvature power law test-retest: data release", "", banner, "", ...
    sprintf("%d participants recorded; %d with complete data (3 sessions at each of 2 visits) are analysed. ", height(P), nA) + ...
    "The rest are released for checking and are flagged `included_in_analysis = false` with the reason in every participant table.", "", ...
    "Participants are identified by study number only. Real dates are removed: sessions carry days since the participant's first session.", "", ...
    "- `near_raw/`: the iPad files as recorded (one samples and one trials CSV per session; x, y in UIKit points, 5.209 points/mm; pressure, tilt and rotation of the Apple Pencil kept). `sessions.csv` maps sessions to visit/run.", ...
    "- `motion_bids/`: the same samples as a Motion-BIDS dataset (BIDS 1.10): positions in mm, a run clock, pressure, tilt, rotation, touch type; events per trial; CATI and M-EDL in `phenotype/`.", ...
    "- `derived/`: the analysis outputs (analysed participants only), produced by https://github.com/dagmarfraser/power-law-test-retest.", ...
    "- `demographics/`: an unlinked (no ID, shuffled, coarsened) table with an `included_in_analysis` flag, and a summary table. Only drawing hand is kept on the ID.", ""];
writelines(L(:), fullfile(outDir, 'README.md'));
f = dir(fullfile(outDir, '**', '*.*')); f = f(~[f.isdir]);
M = ["| File | Bytes | MD5 |"; "|---|---|---|"];
for i = 1:numel(f)
    p = fullfile(f(i).folder, f(i).name);
    M(end+1) = sprintf('| `%s` | %d | %s |', strrep(erase(p, [outDir filesep]), '\', '/'), f(i).bytes, md5(p)); %#ok<AGROW>
end
writelines(M, fullfile(outDir, 'MANIFEST.md'));
out = struct('outDir', outDir, 'nParticipants', height(P), 'nAnalysed', nA, 'nSessions', height(S), 'GB', sum([f.bytes]) / 1e9, 'withheld', withheld);
fprintf('Zenodo release staged (NOT uploaded): %d participants (%d analysed), %d sessions, %.2f GB in %s\n', ...
    out.nParticipants, nA, out.nSessions, out.GB, outDir);
end

function h = md5(f)
fid = fopen(f, 'r'); b = fread(fid, Inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end
