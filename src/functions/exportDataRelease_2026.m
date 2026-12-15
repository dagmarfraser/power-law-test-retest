function out = exportDataRelease_2026(options)
% exportDataRelease_2026 - Curated, de-identified copy of the current outputs for open release
%
% Copies the newest file of each output kind in data/processed (current run only: no
% superseded runs, archives, .mat or figures) into data_release/<timestamp>/, and:
%   - replaces every absolute session time (SessionDatetime, FirstSession, LastSession)
%     with days since that participant's first session (time of day is dropped)
%   - fails loudly if any released file still contains an absolute path, an email
%     address or a datetime-like value
%   - writes README.md (contents, caveats) and MANIFEST.md (bytes + MD5)
% Nothing is published by this function. Release only after the consent wording is
% confirmed and the CATI subscale order / M-EDL zeros are resolved.
%
% USAGE: out = exportDataRelease_2026();
%
% d.s.fraser@bham.ac.uk

arguments
    options.outDir string = ""
    options.proc string = ""          % processed folder of the cohort (default data/processed = cohort2026)
    options.label string = "power-law test-retest"
    options.idMap table = table()     % OriginalID, ReleaseID: recode ParticipantID in every file
    options.caveats string = "CATI subscale labels follow the published English et al. (2021) order and are not yet verified against the original scoring."
end
root = fileparts(fileparts(fileparts(mfilename('fullpath'))));
proc = fullfile(root, 'data', 'processed'); if options.proc ~= "", proc = char(options.proc); end
if options.outDir == "", options.outDir = fullfile(root, 'data_release', datestr(now, 'yyyymmdd_HHMMSS')); end
outDir = char(options.outDir);
assert(~isfolder(outDir), 'dataRelease:exists', '%s already exists.', outDir);
mkdir(outDir);

pats = {'trial_level_results_2*.csv', 'participant_summary_2*.csv', 'icc_results_2*.csv', ...
    'icc_type_symmetry_2*.csv', 'beta_vs_theory_2*.csv', 'questionnaires_CATI_MEDL_N*.csv', ...
    'participant_kinematics_questionnaires_N*.csv', 'cohort*_N45vsN48_*.csv', 'stability_*_N*_*.csv', ...
    'tostShift_N*.csv', 'corridor*_N*.csv', 'pipelineRobustness_N*.csv', 'exploratory_traitKinematics_N*.csv'};
d = vertcat(cellfun(@(p) dir(fullfile(proc, p)), pats, 'uni', 0)); d = vertcat(d{:});
stem = regexprep({d.name}, '_\d{8}_\d{6}\.csv$', '');
[us, ~, g] = unique(stem);
files = strings(numel(us), 1);
for i = 1:numel(us)
    k = find(g == i); [~, j] = max([d(k).datenum]); src = fullfile(d(k(j)).folder, d(k(j)).name);
    T = readtable(src, 'VariableNamingRule', 'preserve');
    T = toDayOffsets(T);
    if height(options.idMap) && ismember('ParticipantID', T.Properties.VariableNames)
        [ok, loc] = ismember(T.ParticipantID, options.idMap.OriginalID);
        assert(all(ok | isnan(T.ParticipantID)), 'dataRelease:unmapped', '%s: ParticipantID(s) %s missing from the ID map.', d(k(j)).name, mat2str(unique(T.ParticipantID(~ok))'));
        T.ParticipantID(ok) = options.idMap.ReleaseID(loc(ok));
    end
    files(i) = d(k(j)).name;
    writeTableVerified(T, fullfile(outDir, files(i)));
end
if isfile(fullfile(proc, 'icc_power_output.csv'))
    copyfile(fullfile(proc, 'icc_power_output.csv'), outDir); files(end+1) = "icc_power_output.csv";
else
    warning('dataRelease:noPower', 'No icc_power_output.csv in %s; not released.', proc);
end

%% Fail loudly on anything identifying left in the text
bad = strings(0, 1);
for f = files'
    t = fileread(fullfile(outDir, f));
    hit = regexp(t, '[A-Za-z]:\\|/Users/|Dropbox|[\w.+-]+@[\w-]+\.\w+|\d{1,2}-[A-Z][a-z]{2}-\d{4}|\d{4}-\d{2}-\d{2}[ T]\d', 'match', 'once');
    if ~isempty(hit), bad(end+1) = f + " (" + hit + ")"; end %#ok<AGROW>
end
assert(isempty(bad), 'dataRelease:identifying', 'Identifying text left in: %s', strjoin(bad, '; '));

%% README and MANIFEST
idText = "Participants are identified by study number only.";
if height(options.idMap), idText = "Participants are identified by a release number that is not linked to any recruitment ID."; end
L = ["# Derived outputs: " + options.label, "", ...
    "Derived outputs of the analysis code at https://github.com/dagmarfraser/power-law-test-retest, current run only. " + ...
    idText + " Session times are given as days since the participant's first session.", "", ...
    "Caveats: " + options.caveats, "", "## Files", ""];
L = [L, "- `" + files' + "`"];
writelines(L(:), fullfile(outDir, 'README.md'));
M = ["| File | Bytes | MD5 |"; "|---|---|---|"];
for f = [files; "README.md"]'
    s = dir(fullfile(outDir, f)); M(end+1) = sprintf('| `%s` | %d | %s |', f, s.bytes, md5file(fullfile(outDir, f))); %#ok<AGROW>
end
writelines(M, fullfile(outDir, 'MANIFEST.md'));
s = dir(fullfile(outDir, '*')); s = s(~[s.isdir]);
out = struct('outDir', outDir, 'files', files, 'MB', sum([s.bytes]) / 1e6);
fprintf('Data release staged: %d files, %.1f MB in %s (NOT published)\n', numel(s), out.MB, outDir);
end

function T = toDayOffsets(T)
% Absolute session times -> days since each participant's first session (or since the column's first value)
v = T.Properties.VariableNames; dc = v(varfun(@isdatetime, T, 'OutputFormat', 'uniform') | ismember(v, {'SessionDatetime', 'FirstSession', 'LastSession'}));
if isempty(dc), return; end
for c = dc
    x = T.(c{1}); if ~isdatetime(x), x = datetime(string(x), 'InputFormat', 'dd-MMM-yyyy HH:mm:ss', 'Locale', 'en_US'); end
    assert(~any(isnat(x) & ~ismissing(T.(c{1}))), 'dataRelease:dateParse', 'Could not parse dates in %s.', c{1});
    T.(c{1}) = x;
end
if ismember('ParticipantID', v)
    t0 = min(T{:, dc}, [], 2); [g, ~] = findgroups(T.ParticipantID); first = splitapply(@min, t0, g); first = first(g);
else
    first = repmat(min(T{:, dc}, [], 'all'), height(T), 1);
end
for c = dc
    T.(c{1}) = floor(days(dateshift(T.(c{1}), 'start', 'day') - dateshift(first, 'start', 'day')));
    T = renamevars(T, c{1}, "DaysFrom1st_" + c{1});
end
end

function h = md5file(f)
fid = fopen(f, 'r'); b = fread(fid, Inf, '*uint8'); fclose(fid);
md = java.security.MessageDigest.getInstance('MD5'); md.update(b);
h = lower(reshape(dec2hex(typecast(md.digest(), 'uint8'), 2)', 1, []));
end
