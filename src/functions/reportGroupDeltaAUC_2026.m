function out = reportGroupDeltaAUC_2026()
% reportGroupDeltaAUC_2026 - Published group differences (Cohen's d) as ROC-AUC, with a CI
%
% Script behind the "a group difference is not classification" framing
% (Karvelis et al. 2026). For each literature row below:
%   AUC = Phi(d / sqrt(2))                      equal-variance normal model
%   SE(d) = sqrt((n1+n2)/(n1*n2) + d^2/(2*(n1+n2)))   large-sample (Hedges & Olkin 1985)
%   95% CI of d = d +/- 1.96*SE, mapped through the same (monotone) transform
% The d and n values are READ FROM THE PAPERS and typed here; edit the table,
% not the output. Arithmetic only: no new data.
%
% Writes data/processed/groupDeltaAUC_<ts>.csv.
% d.s.fraser@bham.ac.uk
L = cell2table({ ...
    "Fourie et al. 2025", "children 4-8 y", "tracing", 0.46, 24, 33; ...
    "Fourie et al. 2025", "children 4-8 y", "drawing", 0.67, 24, 33}, ...
    'VariableNames', {'Study', 'AgeBand', 'Task', 'd', 'n1', 'n2'});
assert(all(L.n1 > 1 & L.n2 > 1) && all(isfinite(L.d)), 'reportGroupDeltaAUC:input', 'Bad literature row.');
auc = @(d) normcdf(d / sqrt(2));
L.SE_d = sqrt((L.n1 + L.n2) ./ (L.n1 .* L.n2) + L.d.^2 ./ (2 * (L.n1 + L.n2)));
L.d_LB = L.d - 1.96 * L.SE_d; L.d_UB = L.d + 1.96 * L.SE_d;
L.AUC = auc(L.d); L.AUC_LB = auc(L.d_LB); L.AUC_UB = auc(L.d_UB);
L.Overlap_OVL = 2 * normcdf(-abs(L.d) / 2);   % overlapping coefficient of the two normals
proc = fullfile(fileparts(fileparts(fileparts(mfilename('fullpath')))), 'data', 'processed');
file = fullfile(proc, sprintf('groupDeltaAUC_%s.csv', char(datetime('now', 'Format', 'yyyyMMdd_HHmmss'))));
writeTableVerified(L, file); disp(L); fprintf('Wrote %s\n', file);
out = struct('table', L, 'file', file);
end
