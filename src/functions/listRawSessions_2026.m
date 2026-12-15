function [S, P, W] = listRawSessions_2026(rawDir, analysed, sessionExclude)
% listRawSessions_2026 - One row per recorded iPad session for EVERY participant folder
%
% Visits are assigned exactly as in runAnalysis_2026 (sessions sorted by the time
% in the file name; a gap > 90 min starts a new visit; run = order within visit).
% A session is UsedInAnalysis when its (ParticipantID, SessionDatetime) appears in
% the analysed trial table; for those sessions Visit and Run MUST equal the analysis'
% Visit and SessionInVisit, else this fails loudly (the release must not relabel data).
%
% INPUTS
%   rawDir   - data/raw/automatic (folders ID101, ID102, ...)
%   analysed - table with ParticipantID, SessionDatetime, Visit, SessionInVisit
%              (e.g. trial_level_results_*.csv); empty table = nothing analysed
%   sessionExclude - OPTIONAL table ID, Session (file stem), Reason (cohortConfig):
%              sessions removed BEFORE visit numbering, exactly as runAnalysis_2026 does
% OUTPUTS
%   S - sessions: ParticipantID, Visit, Run, DaysFromFirst, UsedInAnalysis, Device,
%       OS, App, Base (PRIVATE: file stem with the real date; never write it out),
%       SessionDatetime (PRIVATE), Folder (raw folder name, e.g. ID101; PRIVATE)
%   P - participants: ParticipantID, NSessions, NVisits, IncludedInAnalysis, ExclusionReason
%   W - withheld sessions: ParticipantID, Reason (the stem holds a real date, so it is not kept)
%
% d.s.fraser@bham.ac.uk

arguments
    rawDir (1,:) char
    analysed table
    sessionExclude table = table(strings(0, 1), strings(0, 1), strings(0, 1), 'VariableNames', {'ID', 'Session', 'Reason'})
end
d = dir(fullfile(rawDir, 'ID*')); d = d([d.isdir]);
assert(~isempty(d), 'rawSessions:none', 'No ID* folders in %s', rawDir);
C = cell(numel(d), 1); W = table(zeros(0, 1), strings(0, 1), 'VariableNames', {'ParticipantID', 'Reason'});
for i = 1:numel(d)
    pid = str2double(erase(d(i).name, 'ID'));
    f = dir(fullfile(rawDir, d(i).name, '* tracingSection.csv'));
    base = string(regexprep({f.name}', ' tracingSection\.csv$', ''));
    tok = regexp(base, '\d{4}-\d{2}-\d{2} \d{6}$', 'match', 'once');
    assert(all(strlength(tok) > 0), 'rawSessions:name', 'Unparsed session file name in %s', d(i).name);
    ex = sessionExclude(sessionExclude.ID == string(d(i).name), :);
    drop = ismember(base, ex.Session);
    assert(nnz(drop) == height(ex), 'rawSessions:exclude', '%s: %d excluded session(s) listed, %d found.', d(i).name, height(ex), nnz(drop));
    W = [W; table(repmat(pid, height(ex), 1), ex.Reason, 'VariableNames', {'ParticipantID', 'Reason'})]; %#ok<AGROW>
    base = base(~drop); tok = tok(~drop);
    dt = datetime(tok, 'InputFormat', 'yyyy-MM-dd HHmmss');
    [dt, o] = sort(dt); base = base(o);
    visit = cumsum([true; minutes(diff(dt)) > 90]);
    run = zeros(size(visit));
    for v = unique(visit)', k = visit == v; run(k) = 1:nnz(k); end
    dFirst = floor(days(dateshift(dt, 'start', 'day') - dateshift(dt(1), 'start', 'day')));
    [dev, os, app] = deal(strings(numel(dt), 1));
    for s = 1:numel(dt), [dev(s), os(s), app(s)] = readHeader(fullfile(rawDir, d(i).name, base(s) + ".txt")); end
    C{i} = table(repmat(pid, numel(dt), 1), visit, run, dFirst, false(numel(dt), 1), dev, os, app, base, dt, repmat(string(d(i).name), numel(dt), 1), ...
        'VariableNames', {'ParticipantID', 'Visit', 'Run', 'DaysFromFirst', 'UsedInAnalysis', 'Device', 'OS', 'App', 'Base', 'SessionDatetime', 'Folder'});
end
S = vertcat(C{:});

%% Match to the analysed sessions (fail loudly on any relabelling)
if height(analysed)
    A = unique(analysed(:, {'ParticipantID', 'SessionDatetime', 'Visit', 'SessionInVisit'}), 'rows');
    adt = A.SessionDatetime;
    if ~isdatetime(adt), adt = datetime(string(adt), 'InputFormat', 'dd-MMM-yyyy HH:mm:ss', 'Locale', 'en_US'); end
    assert(~any(isnat(adt)), 'rawSessions:dateParse', 'Could not parse analysed SessionDatetime.');
    for j = 1:height(A)
        k = find(S.ParticipantID == A.ParticipantID(j) & S.SessionDatetime == adt(j));
        assert(isscalar(k), 'rawSessions:missing', 'Analysed session ID%d %s not found once in raw.', A.ParticipantID(j), adt(j));
        assert(S.Visit(k) == A.Visit(j) && S.Run(k) == A.SessionInVisit(j), 'rawSessions:relabel', ...
            'ID%d session %d: raw visit/run %d/%d but analysis used %d/%d.', A.ParticipantID(j), k, S.Visit(k), S.Run(k), A.Visit(j), A.SessionInVisit(j));
        S.UsedInAnalysis(k) = true;
    end
end

%% Participant table
[g, ids] = findgroups(S.ParticipantID);
P = table(ids, splitapply(@numel, S.Visit, g), splitapply(@max, S.Visit, g), splitapply(@any, S.UsedInAnalysis, g), ...
    'VariableNames', {'ParticipantID', 'NSessions', 'NVisits', 'IncludedInAnalysis'});
P.ExclusionReason = repmat("", height(P), 1);
x = ~P.IncludedInAnalysis;
P.ExclusionReason(x) = compose("incomplete: %d session(s) over %d visit(s); analysis requires 3 sessions at each of 2 visits", P.NSessions(x), P.NVisits(x));
end

function [dev, os, app] = readHeader(f)
% DEVICE / SYSTEM / VERSION lines of the StimuliApp .txt header (USER and DATE are ignored)
dev = "n/a"; os = "n/a"; app = "n/a";
if ~isfile(f), warning('rawSessions:noTxt', 'No header file %s', f); return; end
fid = fopen(f, 'r'); c = onCleanup(@() fclose(fid));
for k = 1:40
    l = fgetl(fid); if ~ischar(l), break; end
    if startsWith(l, 'DEVICE:'), dev = strtrim(regexprep(l, '^DEVICE:\s*(unknown:)?', '')); end
    if startsWith(l, 'SYSTEM:'), os = strtrim(erase(l, 'SYSTEM:')); end
    if startsWith(l, 'VERSION:'), app = strtrim(erase(l, 'VERSION:')); end
end
dev = string(dev); os = string(os); app = string(app);
end
