function f = newestFile(explicit, folder, pattern)
% newestFile - Full path of the newest file matching pattern in folder, or the explicit file if given
%
% Shared by the paper scripts so "which input was used" is resolved one way.
% FAILS LOUDLY if nothing matches or the explicit file does not exist.
%
% USAGE: f = newestFile("", procDir, 'icc_results_2*.csv');
% d.s.fraser@bham.ac.uk
if strlength(string(explicit)) > 0
    f = char(explicit);
    assert(isfile(f) || isfolder(f), 'newestFile:notFound', 'Not found: %s', f);
    return
end
d = dir(fullfile(folder, pattern));
assert(~isempty(d), 'newestFile:noMatch', 'No %s in %s', pattern, folder);
[~, k] = max([d.datenum]); f = fullfile(d(k).folder, d(k).name);
end
