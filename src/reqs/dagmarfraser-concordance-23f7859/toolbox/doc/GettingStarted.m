%[text] # Getting Started with `concordance`
%[text] Agreement between two continuous measurements: Lin's Concordance Correlation Coefficient (CCC) with `linCCC`, and Bland and Altman's limits of agreement with `limitsOfAgreement`.
%[text] ## Installation
%[text] Add the toolbox folder to your path:
%[text] ```matlabCodeExample
%[text] addpath('/path/to/concordance/toolbox');
%[text] ```
%[text] ## The basic call
rng(1);
methodA = randn(30, 1) * 10 + 100;
methodB = methodA + randn(30, 1) * 3;  % a second measurement method, close but not identical

result = linCCC(methodA, methodB);
fprintf("CCC = %.4f\n", result.ccc);
%%
%[text] ## Interpreting the output
%[text] `linCCC` returns a struct with everything you need to report and interpret the result:
disp(result)
%%
%[text] - `ccc` -- the concordance correlation coefficient itself, in \[-1, 1\]. This is the number you usually want.
%[text] - `r` -- Pearson correlation (precision: are the two variables  **linearly related**, regardless of whether they agree in absolute terms).
%[text] - `Cb` -- bias correction factor (accuracy: do the two variables fall on the 45-degree identity line, or just some other straight line).  `ccc = r * Cb`.
%[text] - `cccCI` -- 95% confidence interval on `ccc`, `[lower upper]` (or whatever level you specify via the third input argument).
%[text] - `u`, `v` -- location shift and scale shift, the two components that make up `Cb`. Useful for diagnosing **why** Cb is low, not just that it is.
%[text] - `n` -- sample size actually used (after NaN-pair removal). \
%[text] ## Interpreting the value (Koo and Li, 2016)
%[text] Koo and Li's bands are for the intraclass correlation. The CCC is one form of it, the absolute-agreement ICC(A,1), so they can be used here too. They are for the 95% confidence interval, which can span two bands:
%[text] - above 0.90: excellent reliability
%[text] - 0.75 to 0.90: good reliability
%[text] - 0.50 to 0.75: moderate reliability
%[text] - below 0.50: poor reliability \
%[text] The field `kooLi` holds the band. `kooLiBand` gives it for an interval of your own, such as a bootstrap:
kooLiBand([0.81 0.93])
%[text] ## Interpreting the value (McBride, 2005)
%[text] McBride's bands are for the lower one-sided 95% confidence limit of the CCC, not for the CCC itself:
%[text] - above 0.99: almost perfect agreement
%[text] - 0.95 to 0.99: substantial agreement
%[text] - 0.90 to 0.95: moderate agreement
%[text] - below 0.90: poor agreement \
%[text] That limit is `cccCI(1)` from `linCCC(methodA, methodB, 0.10)`.
%[text] These are much stricter than Koo and Li's. Decide which you will report before you see the result, and name it.
%[text] Calling with no output argument prints both labels:
linCCC(methodA, methodB);
%%
%[text] ## Why CCC, not just Pearson r
%[text] Pearson r only measures whether two variables move together linearly -- it's blind to systematic offsets or scale differences. Two measurement methods can correlate at r=0.99 while one consistently reads 20% higher than the other; Pearson won't flag this, but CCC will, because CCC specifically penalises deviation from the 45-degree identity line, not just linear association.
biasedMethod = methodA * 1.3 + 15;  % same shape, offset and scaled
resultBiased = linCCC(methodA, biasedMethod);
fprintf("Pearson r = %.4f (looks great)\n", resultBiased.r);
fprintf("CCC       = %.4f (correctly flags the disagreement)\n", resultBiased.ccc);
fprintf("Cb        = %.4f (the accuracy penalty driving that gap)\n", resultBiased.Cb);
%%
%[text] ## How far apart are the two methods? Limits of agreement
%[text] The CCC has no units. Bland and Altman's limits of agreement do: about 95% of the differences between the two methods are expected to lie between them.
agreement = limitsOfAgreement(methodA, methodB);
limitsOfAgreement(methodA, methodB);
%[text] Plot the differences against the averages. The limits assume that the bias and the spread are the same over the whole range, and that each pair comes from a different person or item.
scatter(agreement.average, agreement.difference, "filled")
yline([agreement.lowerLimit agreement.bias agreement.upperLimit], "-", ["lower limit" "bias" "upper limit"])
xlabel("Average of the two methods")
ylabel("Method A - method B")
%%
%[text] ## Optional: cross-validate against R
%[text] If you have R and the DescTools package installed, `CompareR=true` computes the same CCC via R's `DescTools::CCC()` for an independent second opinion on any specific dataset you're checking:
resultChecked = linCCC(methodA, methodB, 0.05, CompareR=true);
if resultChecked.rInfo.available
    fprintf("MATLAB: %.4f, R: %.4f, gap: %.6f\n", ...
        resultChecked.ccc, resultChecked.rInfo.ccc, resultChecked.rInfo.gap);
else
    fprintf("R comparison unavailable: %s\n", resultChecked.rInfo.message);
end
%%
%[text] See `doc/WhyValidatedAgainstR.m` for the full validation story behind this feature -- point values on 7 cases, including a canonical published dataset, and the confidence interval, which versions up to v1.0.1 got wrong.
%[text] ## Where to go next
%[text] - `doc/WhyValidatedAgainstR.m` -- the R cross-validation story
%[text] - `examples/AgreementAnalysisWorkedExample.m` -- a full method- comparison worked example
%[text] - `tests/` -- the test suite doubles as executable documentation of expected behaviour \

%[appendix]{"version":"1.0"}
%---
%[metadata:view]
%   data: {"layout":"onright"}
%---
