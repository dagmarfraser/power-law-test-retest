function v = useConcordance()
% useConcordance - Put the pinned concordance toolbox first on the path, and fail if any other copy wins
%
% Lin's CCC and the Bland-Altman limits come from concordance v2.0.2 (commit
% 23f7859, https://github.com/dagmarfraser/concordance), kept unedited in
% src/reqs/. Call this before linCCC, limitsOfAgreement or kooLiBand, in every
% function that uses them. An installed add-on of another version is ignored
% for the session, not removed.
%
% Why pinned: v2.0.0 renamed the interval (cccCI replaces LowerCI and UpperCI),
% and versions up to 1.0.1 returned wrong intervals.
% To move to another version: add its folder, change the three lines below, and
% rerun tests/test_useConcordance.m.
%
% OUTPUT v: struct with version, commit, folder (for provenance files)
% d.s.fraser@bham.ac.uk
v.version = "2.0.2";
v.commit  = "23f7859";
v.folder  = string(fullfile(fileparts(fileparts(mfilename('fullpath'))), 'reqs', 'dagmarfraser-concordance-23f7859', 'toolbox'));
assert(isfolder(v.folder), 'useConcordance:missing', 'Pinned concordance v%s not found: %s', v.version, v.folder);
addpath(v.folder);
for f = ["linCCC", "limitsOfAgreement", "kooLiBand"]
    found = string(which(f));
    assert(found == fullfile(v.folder, f + ".m"), 'useConcordance:wrongCopy', ...
        'MATLAB finds %s at "%s", not the pinned concordance v%s in %s.', f, found, v.version, v.folder);
end
end
