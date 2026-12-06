function out = compareRunOutputs_2026(since, options)
% compareRunOutputs_2026 - Which reported numbers changed after a hub run?
%
% For every family of timestamped CSVs in data/processed (name minus the
% _<yyyyMMdd_HHmmss> tag), pairs the newest file written at/after `since` with
% the newest file written before it, aligns rows (on key columns present in
% both: ShapeType, Parameter, ICCType, ParticipantID, Stage, Step, Shape...)
% or by row order when no key exists, and records, per shared numeric column,
% the max absolute difference and the old/new values at that row.
% Columns only in one file and families with no older file are listed, not dropped.
%
% INPUTS  since    datetime (or text) the run started
%         tol      name-value, differences <= tol count as unchanged (default 1e-9)
% OUTPUT  out.table, out.file -> data/processed/runOutputDiff_<ts>.csv
% d.s.fraser@bham.ac.uk
arguments
    since
    options.tol (1,1) double = 1e-9
end
since = datetime(since);
proc = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), 'data', 'processed');
d = dir(fullfile(proc, '*.csv'));
tag = regexp({d.name}, '_(\d{8}_\d{6})\.csv$', 'tokens', 'once');
keep = ~cellfun(@isempty, tag); d = d(keep); tag = [tag{keep}];
t = datetime(tag, 'InputFormat', 'yyyyMMdd_HHmmss');
fam = regexprep({d.name}, '_\d{8}_\d{6}\.csv$', '');
rows = {};
for f = unique(fam(t >= since))
    i = strcmp(fam, f{1});
    iNew = find(i & t >= since); [~, k] = max(t(iNew)); iNew = iNew(k);
    iOld = find(i & t < since);
    if isempty(iOld), rows(end+1, :) = {f{1}, d(iNew).name, "", "(new family)", NaN, NaN, NaN, ""}; continue; end %#ok<AGROW>
    [~, k] = max(t(iOld)); iOld = iOld(k);
    A = readtable(fullfile(proc, d(iOld).name), 'VariableNamingRule', 'preserve');
    B = readtable(fullfile(proc, d(iNew).name), 'VariableNamingRule', 'preserve');
    rows = [rows; diffTables(f{1}, d(iOld).name, d(iNew).name, A, B, options.tol)]; %#ok<AGROW>
end
tbl = cell2table(rows, 'VariableNames', {'Family', 'OldFile', 'NewFile', 'Column', 'MaxAbsDiff', 'OldValue', 'NewValue', 'RowKey'});
tbl.Changed = tbl.MaxAbsDiff > options.tol | isnan(tbl.MaxAbsDiff);
file = fullfile(proc, sprintf('runOutputDiff_%s.csv', char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))));
writeTableVerified(tbl, file);
c = tbl(tbl.Changed, :);
fprintf('%d families compared since %s; %d column(s) changed or unmatched:\n', numel(unique(tbl.Family)), since, height(c));
disp(c(:, {'Family', 'Column', 'MaxAbsDiff', 'OldValue', 'NewValue', 'RowKey'}));
fprintf('Wrote %s\n', file);
out = struct('table', tbl, 'file', file);
end

function rows = diffTables(fam, oldN, newN, A, B, tol)
keys = intersect({'ShapeType', 'Shape', 'ShapeName', 'Parameter', 'ICCType', 'ParticipantID', 'Session', 'Visit', 'Stage', 'Step', 'Group', 'Outcome', 'Term', 'Model', 'Metric'}, ...
    intersect(A.Properties.VariableNames, B.Properties.VariableNames), 'stable');
if ~isempty(keys) && height(unique(A(:, keys))) == height(A) && height(unique(B(:, keys))) == height(B)
    [~, ia, ib] = intersect(A(:, keys), B(:, keys)); how = "keyed on " + strjoin(keys, '+');
    if numel(ia) ~= height(A) || numel(ib) ~= height(B), how = how + sprintf(" (rows old %d new %d matched %d)", height(A), height(B), numel(ia)); end
else
    m = min(height(A), height(B)); ia = (1:m)'; ib = ia; how = "by row order";
    if height(A) ~= height(B), how = how + sprintf(" (rows old %d new %d)", height(A), height(B)); end
end
rows = {};
cols = intersect(A.Properties.VariableNames, B.Properties.VariableNames, 'stable');
for c = cols
    a = A.(c{1})(ia); b = B.(c{1})(ib);
    if ~(isnumeric(a) && isnumeric(b)) || ismember(c{1}, keys), continue; end
    dlt = abs(double(a) - double(b)); dlt(isnan(a) & isnan(b)) = 0; dlt(xor(isnan(a), isnan(b))) = Inf;
    [mx, r] = max(dlt);
    if isempty(mx), continue; end
    if mx > tol
        rk = how; if ~isempty(keys) && startsWith(how, "keyed"), rk = rk + ": " + strjoin(string(table2cell(A(ia(r), keys))), '/'); end
        rows(end+1, :) = {fam, oldN, newN, c{1}, mx, double(a(r)), double(b(r)), rk}; %#ok<AGROW>
    end
end
for c = setxor(A.Properties.VariableNames, B.Properties.VariableNames)
    rows(end+1, :) = {fam, oldN, newN, c{1} + " (only in " + string(ifelse(ismember(c{1}, A.Properties.VariableNames), 'old', 'new')) + ")", NaN, NaN, NaN, ""}; %#ok<AGROW>
end
if isempty(rows), rows = {fam, oldN, newN, "(all shared numeric columns equal)", 0, NaN, NaN, how}; end
end

function v = ifelse(c, a, b)
if c, v = a; else, v = b; end
end
