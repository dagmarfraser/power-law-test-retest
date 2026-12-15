function out = reportICCPrecision_2026(options)
% reportICCPrecision_2026 - Precision-based planning for between-visit ICC (Bonett 2002)
%
% Precision alternative to power-based N (Pek, Pitt & Wegener 2024, J Exp Psychol Gen
% 153:1139). Bonett (2002, Stat Med 21:1331) approximate N for a 95% CI of width w on an
% ICC with k ratings per subject:
%     n = 8 z^2 (1-rho)^2 (1+(k-1)rho)^2 / (k(k-1) w^2) + 1
% so for k = 2 the expected width at n is  w = 2 z (1 - rho^2) / sqrt(n - 1).
% Bonett derived it for consistency/one-way ICCs; applied here to ICC(A,1) as an
% approximation (ICC(A,1) and ICC(3,1) differ by <= 0.011 at N=48, Claims C10).
%
% Per shape, for planning rho = pilot ICC (N=61, analysis_2025) and = final ICC (N=48):
%   - expected CI width at the achieved N
%   - N needed for target widths (default 0.10, 0.15, 0.20)
% and the observed CI width at N=48 for comparison. Planning information, not a test.
% Writes data/processed/iccPrecision_N<n>_<ts>.csv.
%
% USAGE: out = reportICCPrecision_2026();
%        out = reportICCPrecision_2026('targetWidths', [0.1 0.2]);
%
% d.s.fraser@bham.ac.uk

arguments
    options.cohort (1,1) string = "cohort2026"   % cohortConfig: "cohort2026" (N=48) or "cohort2025" (2025 cohort)
    options.iccFile string = ""
    options.pilotFile string = ""
    options.param (1,1) string = "Beta_SG6_IRLS"
    options.targetWidths (1,:) double {mustBePositive} = [0.10 0.15 0.20]
    options.alpha (1,1) double = 0.05
end
Co = cohortConfig(options.cohort); root = Co.root;   % Analysis_2026
proc = Co.proc;
if options.iccFile == ""
    d = dir(fullfile(proc, 'icc_results_2*.csv')); [~, i] = max([d.datenum]);
    options.iccFile = string(fullfile(proc, d(i).name));
end
if options.pilotFile == ""
    options.pilotFile = string(fullfile(fileparts(root), 'analysis_2025', 'results', 'IRLS_ICC_PilotData.csv'));
end
assert(isfile(options.pilotFile), 'iccPrecision:pilot', 'Pilot ICC file not found: %s', options.pilotFile);

%% Final (N=48) between-visit ICC(A,1) for the chosen beta
F = readtable(options.iccFile, 'VariableNamingRule', 'preserve');
F = F(F.Parameter == options.param & F.ICCType == "absolute", :);
assert(height(F) == 5, 'iccPrecision:final', 'Expected 5 shapes for %s (absolute), found %d.', options.param, height(F));
F = sortrows(F, 'ShapeType');
nF = F.ICC_BetweenVisit_N;
assert(all(nF == nF(1)), 'iccPrecision:N', 'Between-visit N differs across shapes: %s', mat2str(nF'));

%% Pilot (N=61) between-visit ICC(A,1); shape names use the phi symbol, so match by order
P = readtable(options.pilotFile, 'VariableNamingRule', 'preserve');
pName = replace(string(P.ShapeName), char(966), 'phi');
names = ["phi=0.4", "phi=0.8", "Ellipse", "Square", "Cursive"];
[ok, iP] = ismember(names, pName);
assert(all(ok), 'iccPrecision:pilotShapes', 'Pilot shapes %s not matched.', strjoin(names(~ok), ', '));
assert(isequal(string(F.ShapeName)', names), 'iccPrecision:finalShapes', 'Final shape order differs from %s.', strjoin(names, ', '));
assert(all(contains(string(P.ICCmodel(iP)), 'A,1')), 'iccPrecision:pilotModel', 'Pilot file is not ICC(A,1).');

%% Bonett 2002, k = 2
k = 2; z = norminv(1 - options.alpha/2);
wAt  = @(rho, n) sqrt(8*z^2*(1-rho).^2.*(1+(k-1)*rho).^2 ./ (k*(k-1)*(n-1)));
nFor = @(rho, w) ceil(8*z^2*(1-rho).^2.*(1+(k-1)*rho).^2 ./ (k*(k-1)*w.^2) + 1);

rhoP = P.ICC_BetweenVisit(iP); rhoF = F.ICC_BetweenVisit; n = nF(1);
R = table((1:5)', names', round(rhoP, 4), round(rhoF, 4), repmat(n, 5, 1), ...
    round(wAt(rhoP, n), 4), round(wAt(rhoF, n), 4), round(F.ICC_BetweenVisit_UB - F.ICC_BetweenVisit_LB, 4), ...
    'VariableNames', {'ShapeType', 'ShapeName', 'ICC_pilot_N61', 'ICC_final', 'N', ...
    'ExpWidth_pilotRho', 'ExpWidth_finalRho', 'ObsWidth_final'});
for w = options.targetWidths
    tag = sprintf('%03d', round(100*w));
    R.(['Nfor_w' tag '_pilotRho']) = nFor(rhoP, w);
    R.(['Nfor_w' tag '_finalRho']) = nFor(rhoF, w);
end

%% Save and print
ts = datestr(now, 'yyyymmdd_HHMMSS');
f1 = fullfile(proc, sprintf('iccPrecision_N%d_%s.csv', n, ts));
writeTableVerified(R, f1);
fprintf('Bonett (2002) precision planning, %s ICC(A,1), k=2, %g%% CI. Final: %s\nPilot: %s\n', ...
    options.param, 100*(1-options.alpha), options.iccFile, options.pilotFile);
disp(R);
fprintf('Saved: %s\n', f1);
out = struct('table', R, 'files', {{f1}});
end
