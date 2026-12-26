function T = compareReliabilityModels_2026(cohort)
%% Side-by-side: ICC(A,1), ICC(3,1) (Beta_SG6_IRLS, between visit), RM-ANCOVA CATI, Bayesian CATI.
% cohort (cohortConfig): "cohort2026" (default; an old root-folder argument also means cohort2026) or
% "cohort2025". Reads that cohort's newest icc_results and its R runs (reports/R for cohort2026,
% reports/cohort2025/R for the 2025 cohort, tagged N<n>); writes reliabilityModelCompare_<ts>.csv to the
% cohort's reports folder. Cohort switch added 2026-12-15.
if nargin < 1, cohort = "cohort2026"; end
Co = cohortConfig(cohort); tag = sprintf('N%d', cohortN(Co.name)); rd = fullfile(Co.reports, 'R');
iccF = dir(fullfile(Co.proc,'icc_results_*.csv')); assert(~isempty(iccF), 'compareRel:noICC', 'No icc_results in %s', Co.proc);
[~,i]=max([iccF.datenum]);
I = readtable(fullfile(iccF(i).folder,iccF(i).name));
I = I(strcmp(I.Parameter,'Beta_SG6_IRLS'),:);
A = dir(fullfile(rd,['regAncova_' tag '_*'])); assert(~isempty(A), 'compareRel:noAncova', 'No regAncova_%s run in %s', tag, rd);
[~,j]=max([A.datenum]);
S = readtable(fullfile(A(j).folder,A(j).name,'CATIslope_byShape.csv'));
S = S(strcmp(S.analysis,'primary_5shapes_rawBeta'),:);
B = dir(fullfile(rd,['bayesMixedModel_' tag '_*'])); assert(~isempty(B), 'compareRel:noBayes', 'No bayesMixedModel_%s run in %s', tag, rd);
[~,o]=sort([B.datenum]); B=B(o);
% later runs (re-fits of failed shapes) override earlier ones, shape by shape
Y = table();
for b=1:numel(B)
 f=fullfile(B(b).folder,B(b).name,['bayes_fixedEffects_' tag '.csv']); if ~isfile(f), continue; end
 y=readtable(f);
 y=y(strcmp(y.Model,'main')&strcmp(y.Term,'CATI_Total_c'),:);
 if ~isempty(Y), Y=Y(~ismember(Y.Shape,y.Shape),:); end
 Y=[Y;y];
end
shapes = {'phi=0.4','phi=0.8','Ellipse','Square','Cursive'}';
T = table(shapes,'VariableNames',{'Shape'});
for n=1:5, s=shapes{n};
 a=I(strcmp(I.ShapeName,s)&strcmp(I.ICCType,'absolute'),:); c=I(strcmp(I.ShapeName,s)&strcmp(I.ICCType,'consistency'),:);
 T.ICC_A1(n)=a.ICC_BetweenVisit; T.A1_LB(n)=a.ICC_BetweenVisit_LB; T.A1_UB(n)=a.ICC_BetweenVisit_UB;
 T.ICC_31(n)=c.ICC_BetweenVisit; T.C31_LB(n)=c.ICC_BetweenVisit_LB; T.C31_UB(n)=c.ICC_BetweenVisit_UB;
 r=S(strcmp(S.ShapeName,s),:); T.ANCOVA_slope(n)=r.slope; T.ANCOVA_lo(n)=r.lower_CL; T.ANCOVA_hi(n)=r.upper_CL;
 q=Y(strcmp(Y.Shape,s),:); assert(height(q)==1, 'compareRel:bayesShape', 'No Bayesian %s result for %s', tag, s);
 T.Bayes_slope(n)=q.Estimate; T.Bayes_lo(n)=q.CI_low; T.Bayes_hi(n)=q.CI_high; T.Bayes_Ppos(n)=q.P_positive;
end
out = fullfile(Co.reports,['reliabilityModelCompare_' datestr(now,'yyyymmdd_HHMMSS') '.csv']);
if ~isfolder(Co.reports), mkdir(Co.reports); end
writetable(T,out); fprintf('Wrote %s\n',out);
end
