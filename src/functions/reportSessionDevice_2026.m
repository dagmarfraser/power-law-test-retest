function out = reportSessionDevice_2026(options)
% reportSessionDevice_2026 - audit visit dates and iPad/OS per visit; ICC with and without device/OS changers
%
% Checks that the Visit 1 to Visit 2 gaps are real (not a parsing or pairing artefact) and
% whether an iPad or iPadOS change between visits affects beta reliability.
%   1. For each participant's first session of each visit (from the trial-level file), reads the
%      session .txt header in data/raw/automatic/ID<n>/: DATE, SYSTEM (iPadOS) and DEVICE.
%      Fails loudly if the header DATE differs from the trial-level SessionDatetime.
%   2. Optionally, for the IDs in emlIDs, reads each .eml in data/raw/eml/ and reports the send
%      date (first RFC 2822 Date:) against the recording date (first "Date: yyyy-MM-dd" line).
%      Off by default for all IDs: every .eml is ~15 MB and cloud-only on Dropbox.
%   3. Per shape, ICC(A,1) on visit means: all; excluding V1 18.2 -> V2 26.5 (osGroup); excluding
%      anyone whose OS or device string changed; the percentile of that last ICC among random
%      exclusions of the same size; rank-sum of V2-V1 and |V2-V1| (osGroup vs no change).
% Post hoc sensitivity analysis, not pre-registered. The first session stands for its visit.
% Writes data/processed/sessionDevice_participants_N<n>_<ts>.csv,
%        data/processed/sessionDevice_icc_N<n>_<ts>.csv and, with emlIDs, sessionDevice_eml_<ts>.csv.
%
% USAGE: out = reportSessionDevice_2026();
%        out = reportSessionDevice_2026('emlIDs', [203 204 212]);
%
% d.s.fraser@bham.ac.uk

arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.trialFile string = ""
    options.param (1,1) string = "Beta_SG6_IRLS"
    options.fromOS (1,1) string = "18.2"
    options.toOS (1,1) string = "26.5"
    options.emlIDs (1,:) double = []
    options.nPerm (1,1) double = 2000
    options.seed (1,1) double = 1
end
Co = cohortConfig(options.cohort); root = Co.root;
proc = Co.proc; raw = fileparts(Co.raw);
if options.trialFile == ""
    d = dir(fullfile(proc, 'trial_level_results_2*.csv')); [~, i] = max([d.datenum]);
    options.trialFile = string(fullfile(proc, d(i).name));
end
T = readtable(options.trialFile, 'VariableNamingRule', 'preserve');
if ~isdatetime(T.SessionDatetime)
    T.SessionDatetime = datetime(string(T.SessionDatetime), 'InputFormat', 'dd-MMM-yyyy HH:mm:ss', 'Locale', 'en_US');
end
assert(~any(isnat(T.SessionDatetime)), 'sessionDevice:dates', 'Unparsed SessionDatetime values.');
[ids, X, sT] = buildVisitMatrices_2026(T, char(options.param)); ids = ids(:); n = numel(ids);

%% 1. Header of the first session of each visit
P = table(ids, NaT(n,1), NaT(n,1), nan(n,1), strings(n,1), strings(n,1), strings(n,1), strings(n,1), ...
    'VariableNames', {'ParticipantID', 'V1_start', 'V2_start', 'Interval_days', 'V1_iPadOS', 'V2_iPadOS', 'V1_device', 'V2_device'});
for p = 1:n
    for v = 1:2
        t0 = min(T.SessionDatetime(T.ParticipantID == ids(p) & T.Visit == v));
        f = fullfile(raw, 'automatic', sprintf('ID%d', ids(p)), "betaTestv002 " + string(t0, 'yyyy-MM-dd HHmmss') + ".txt");
        h = readHeader(f);
        assert(h.date == t0, 'sessionDevice:headerDate', 'ID%d V%d: header DATE %s ~= trial-level %s (%s)', ids(p), v, h.date, t0, f);
        P.(sprintf('V%d_start', v))(p) = t0; P.(sprintf('V%d_iPadOS', v))(p) = h.os; P.(sprintf('V%d_device', v))(p) = h.device;
    end
end
P.Interval_days = round(days(P.V2_start - P.V1_start), 2);
assert(all(P.Interval_days > 0), 'sessionDevice:order', 'Visit 2 does not follow Visit 1 for IDs %s.', mat2str(ids(P.Interval_days <= 0)'));
P.OSGroup = P.V1_iPadOS == options.fromOS & P.V2_iPadOS == options.toOS;
P.AnyChange = P.V1_iPadOS ~= P.V2_iPadOS | P.V1_device ~= P.V2_device;

%% 2. Optional .eml send date vs recording date
E = table();
for id = options.emlIDs
    e = dir(fullfile(raw, 'eml', sprintf('*%d*.eml', id)));
    for j = 1:numel(e)
        [sent, rec] = readEmlDates(fullfile(e(j).folder, e(j).name));
        E = [E; table(id, string(e(j).name), sent, rec, round(hours(sent - rec), 2), ...
            'VariableNames', {'ParticipantID', 'File', 'Sent_UTC', 'Recorded_local', 'Lag_hours'})]; %#ok<AGROW>
    end
end

%% 3. ICC with and without changers
names = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"]; rng(options.seed, 'twister');   % generator pinned 2026-12-06: plain rng(seed) kept whatever type the session had
os = P.OSGroup; any_ = P.AnyChange; k = sum(any_); rows = {};
for s = 1:numel(sT)
    x = X{s}; dl = x(:,2) - x(:,1);
    a = computeICC(x, 'absolute'); b = computeICC(x(~os,:), 'absolute'); c = computeICC(x(~any_,:), 'absolute');
    r = nan(options.nPerm, 1);
    for j = 1:options.nPerm
        q = true(n,1); q(randperm(n, k)) = false; rr = computeICC(x(q,:), 'absolute'); r(j) = rr.icc;
    end
    rows{end+1} = table(sT(s), names(sT(s)), a.icc, a.lb, a.ub, b.icc, b.lb, b.ub, c.icc, c.lb, c.ub, mean(r <= c.icc), ...
        median(dl(os)), median(dl(~any_)), ranksum(dl(os), dl(~any_)), median(abs(dl(os))), median(abs(dl(~any_))), ranksum(abs(dl(os)), abs(dl(~any_))), ...
        'VariableNames', {'ShapeType', 'ShapeName', 'ICC_all', 'LB_all', 'UB_all', 'ICC_exclOSGroup', 'LB_exclOSGroup', 'UB_exclOSGroup', ...
        'ICC_exclAnyChange', 'LB_exclAnyChange', 'UB_exclAnyChange', 'Pctile_exclAnyChange_vsRandom', ...
        'MedianChange_OSGroup', 'MedianChange_NoChange', 'p_change', 'MedianAbsChange_OSGroup', 'MedianAbsChange_NoChange', 'p_absChange'}); %#ok<AGROW>
end
R = vertcat(rows{:});

%% Save and print
ts = datestr(now, 'yyyymmdd_HHMMSS');
files = {fullfile(proc, sprintf('sessionDevice_participants_N%d_%s.csv', n, ts)), fullfile(proc, sprintf('sessionDevice_icc_N%d_%s.csv', n, ts))};
writeTableVerified(P, files{1}); writeTableVerified(R, files{2});
if ~isempty(E), files{3} = fullfile(proc, sprintf('sessionDevice_eml_%s.csv', ts)); writeTableVerified(E, files{3}); disp(E); end
g = P.Interval_days;
fprintf('%s, %s, N=%d: interval median %.1f d, IQR %.1f-%.1f, range %.1f-%.1f; >14 d: IDs %s\n', options.param, options.trialFile, n, ...
    median(g), prctile(g, 25), prctile(g, 75), min(g), max(g), mat2str(ids(g > 14)'));
fprintf('OS %s -> %s: IDs %s. Any OS/device change: IDs %s\n', options.fromOS, options.toOS, mat2str(ids(os)'), mat2str(ids(any_)'));
disp(P(any_, :)); disp(R);
fprintf('Saved: %s\n', files{:});
out = struct('participants', P, 'icc', R, 'eml', E, 'files', {files});
end

function h = readHeader(f)
% DATE, SYSTEM and DEVICE from the top of a StimuliApp session .txt
fid = fopen(f, 'r'); assert(fid > 0, 'sessionDevice:open', 'Cannot open %s', f);
c = onCleanup(@() fclose(fid)); h = struct('date', NaT, 'os', "", 'device', "");
for i = 1:40
    l = fgetl(fid); if ~ischar(l), break; end
    if startsWith(l, 'DATE: '), h.date = datetime(l(7:end), 'InputFormat', 'yyyy-MM-dd HH:mm:ss'); end
    if startsWith(l, 'SYSTEM: '), h.os = string(regexp(l, 'version: (\S+)', 'tokens', 'once')); end
    if startsWith(l, 'DEVICE: '), h.device = strtrim(string(l(9:end))); end
end
assert(~isnat(h.date) && h.os ~= "" && h.device ~= "", 'sessionDevice:header', 'Incomplete header in %s', f);
end

function [sent, rec] = readEmlDates(f)
% First RFC 2822 "Date:" (send, UTC) and first "Date: yyyy-MM-dd HH:mm:ss" line (recording, iPad local)
fid = fopen(f, 'r'); assert(fid > 0, 'sessionDevice:open', 'Cannot open %s', f);
c = onCleanup(@() fclose(fid)); sent = NaT; rec = NaT;
for i = 1:2000
    l = fgetl(fid); if ~ischar(l) || (~isnat(sent) && ~isnat(rec)), break; end
    m = regexp(l, '^Date: \w{3}, (\d{1,2} \w{3} \d{4} \d\d:\d\d:\d\d) ([+-]\d{4})', 'tokens', 'once');
    if isnat(sent) && ~isempty(m)
        sent = datetime(m{1}, 'InputFormat', 'd MMM yyyy HH:mm:ss', 'Locale', 'en_US') - hours(str2double(m{2}) / 100);
    end
    m = regexp(l, '^Date: (\d{4}-\d\d-\d\d \d\d:\d\d:\d\d)', 'tokens', 'once');
    if isnat(rec) && ~isempty(m), rec = datetime(m{1}, 'InputFormat', 'yyyy-MM-dd HH:mm:ss'); end
end
assert(~isnat(sent) && ~isnat(rec), 'sessionDevice:eml', 'Send or recording date not found in %s', f);
end
