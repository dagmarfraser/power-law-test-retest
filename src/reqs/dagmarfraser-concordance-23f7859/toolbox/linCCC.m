function cccResults = linCCC(y1, y2, alpha, options)
%LINCCC Lin's Concordance Correlation Coefficient (CCC).
%
% Measures agreement between two continuous variables by evaluating
% deviation from the 45-degree line (perfect concordance). Combines
% precision (Pearson's r) and accuracy (bias correction factor Cb).
%
% SYNTAX:
%   cccResults = linCCC(y1, y2)
%   cccResults = linCCC(y1, y2, alpha)
%   cccResults = linCCC(y1, y2, alpha, CompareR=true)
%
% INPUTS:
%   y1    - First measurement vector (n x 1)
%   y2    - Second measurement vector (n x 1), same length as y1
%   alpha - Significance level for the confidence interval, in (0, 1)
%           exclusive. Default 0.05. Not the spectral exponent "alpha" of
%           our fractal-noise toolbox.
%   CompareR - Name-value, default false. If true, also computes CCC via
%           R's DescTools::CCC() (Signorell, 2025) on the same data for
%           independent cross-validation, returned in rInfo. See
%           R DEPENDENCY POLICY below.
%
% OUTPUTS:
%   cccResults : struct with fields
%     .ccc      - Concordance correlation coefficient (rho_c)
%     .r        - Pearson correlation coefficient (precision)
%     .Cb       - Bias correction factor (accuracy)
%     .cccCI    - Confidence interval of the CCC, [lower upper], worked out on
%                 the Z scale and returned as a CCC
%     .n        - Sample size (after NaN-pair removal)
%     .u        - Location shift (standardised mean difference)
%     .v        - Scale shift (SD ratio)
%     .Z        - Z-transformed CCC (for asymptotic inference)
%     .seZ      - Standard error of Z
%     .alpha    - Significance level used
%     .kooLi    - Koo & Li's (2016) band of the 95% confidence interval, such as
%                 "Good" or "Good to excellent"; <missing> at |CCC| = 1
%     .rInfo    - Struct, populated only when CompareR=true:
%         .available - logical, true only if R returned a finite result
%         .ccc       - R's computed CCC (NaN if unavailable)
%         .gap       - abs(cccResults.ccc - rInfo.ccc) (NaN if unavailable)
%         .cccCI     - R's confidence interval (NaN if unavailable)
%         .message   - string, empty on success; explains why
%                      available=false otherwise
%         When CompareR=false (default), rInfo has available=false and
%         message="CompareR not requested".
%
% ERRORS:
%   linCCC:UnequalLength, linCCC:InsufficientData (fewer than 3 pairs after
%   NaN removal), linCCC:NonFiniteInput (Inf), linCCC:ConstantInput.
%   At |CCC| = 1 the interval is NaN.
%
% INTERPRETATION (Koo & Li, 2016):
%   kooLi and the first printed label name the band of the 95% confidence
%   interval, whatever alpha you use. If the two ends lie in different bands, both
%   are named ("Good to excellent"):
%     above 0.90  : Excellent reliability
%     0.75 to 0.90: Good reliability
%     0.50 to 0.75: Moderate reliability
%     below 0.50  : Poor reliability
%   These bands were made for the intraclass correlation (ICC). They apply here
%   because, with the two raters or visits treated as fixed, the CCC equals the ICC
%   for absolute agreement of single measurements, ICC(A,1), in the population
%   (Carrasco & Jover, 2003). In a sample of n pairs the two differ slightly:
%   ICC(A,1) = CCC / (1 - (1 - CCC)/n). See the README.
%   They do not match the consistency form, ICC(3,1), which ignores a constant
%   offset. Koo & Li advise at least 30 varied subjects and 3 raters; the CCC has 2.
%   kooLiBand gives the band of an interval from elsewhere, such as a bootstrap.
%
% INTERPRETATION (McBride, 2005):
%   The second printed label is for the lower one-sided 95% confidence limit of the
%   CCC, as McBride proposed, not for the CCC itself:
%     above 0.99  : Almost perfect agreement
%     0.95 to 0.99: Substantial agreement
%     0.90 to 0.95: Moderate agreement
%     below 0.90  : Poor agreement
%   This limit is cccCI(1) from linCCC(y1, y2, 0.10), whatever alpha you use for
%   the interval. Up to v1.1.1 the label was for the CCC, which is more generous.
%   These bands are much stricter than Koo & Li's: decide which to report before
%   you see the result, and name it.
%
% FORMULA:
%   rho_c = 2*sigma_12 / (sigma_1^2 + sigma_2^2 + (mu_1 - mu_2)^2)
%         = rho * Cb
%   where Cb = 2 / (v + 1/v + u^2)
%         v  = sigma_1 / sigma_2  (scale shift)
%         u  = (mu_1 - mu_2) / sqrt(sigma_1 * sigma_2)  (location shift)
%
% R DEPENDENCY POLICY:
%   CompareR defaults to false, so the core computation needs no R. If R or
%   DescTools is missing, or the R call fails, linCCC does not error: it warns
%   (linCCC:NoR, linCCC:NoDescTools or linCCC:RFailed) and returns
%   rInfo.available=false with the reason in rInfo.message. Rscript is taken
%   from the environment variable CONCORDANCE_RSCRIPT if set, otherwise from
%   PATH, otherwise from the standard install folders (macOS and Linux).
%   CompareR is UNTESTED ON WINDOWS: there it warns
%   (linCCC:CompareRUntestedWindows) and attempts the call.
%
% WARNINGS:
%   linCCC:SmallSample when fewer than 20 pairs remain. The limit of 20 is our
%   own convention; validation/outputs/coverageCheck.txt shows how often the
%   interval covers the true value at small n.
%   McBride (2005) advises at least 25 pairs, and preferably 50.
%
% VALIDATION:
%   Point values and confidence bounds are tested against R DescTools::CCC()
%   0.99.60 (stored reference values, and live when R is present), against
%   closed forms and symmetry properties, and by a seeded coverage simulation.
%   validation/ holds the coverage and mutation checks. In simulation, under
%   bivariate normal data, the nominal 95% interval covers a little less than
%   95% at small n (validation/outputs/coverageCheck.txt); non-normal data
%   were not tested.
%   Releases up to v1.0.1 returned a wrong (far too wide) interval: their
%   validation compared the point value only.
%
% REFERENCES:
%   Lin LI-K (1989). A concordance correlation coefficient to evaluate
%   reproducibility. Biometrics 45(1):255-268. doi:10.2307/2532051
%   Lin LI-K (2000). A note on the concordance correlation coefficient.
%   Biometrics 56(1):324-325. doi:10.1111/j.0006-341X.2000.00324.x
%   [Letter, printed under "Corrections". Its item 3 corrects two
%   coefficients of the variance of Z]
%   McBride GB (2005). A proposal for strength-of-agreement criteria
%   for Lin's concordance correlation coefficient. NIWA Client Report
%   HAM2005-062.
%   Koo TK, Li MY (2016). A guideline of selecting and reporting intraclass
%   correlation coefficients for reliability research. Journal of Chiropractic
%   Medicine 15(2):155-163. doi:10.1016/j.jcm.2016.02.012
%   Carrasco JL, Jover L (2003). Estimating the generalized concordance
%   correlation coefficient through variance components. Biometrics
%   59(4):849-858. doi:10.1111/j.0006-341X.2003.00099.x
%   Bland JM, Altman DG (1986). Statistical methods for assessing
%   agreement between two methods of clinical measurement. Lancet
%   327:307-310. [Source of the test data; see also limitsOfAgreement]
%   Signorell A (2025). DescTools: Tools for Descriptive Statistics.
%   R package version 0.99.60.
%
% See also limitsOfAgreement, kooLiBand
%
% Toolbox: concordance

arguments
    y1 (:, 1) double
    y2 (:, 1) double
    alpha (1, 1) double {mustBeInRange(alpha, 0, 1, "exclusive")} = 0.05
    options.CompareR (1, 1) logical = false
end

if length(y1) ~= length(y2)
    error("linCCC:UnequalLength", "y1 and y2 must have the same length (got %d and %d).", ...
        length(y1), length(y2));
end

% Remove NaN pairs (pairwise deletion)
validIdx = ~isnan(y1) & ~isnan(y2);
y1 = y1(validIdx);
y2 = y2(validIdx);
n = length(y1);

if n < 3
    error("linCCC:InsufficientData", "Need at least 3 valid pairs, got %d.", n);
end

if any(isinf(y1)) || any(isinf(y2))
    error("linCCC:NonFiniteInput", ...
        "y1 and y2 must not contain Inf (NaN pairs are removed; Inf is not).");
end

% == is exact on purpose: a constant input repeats one unchanged value.
if all(y1 == y1(1)) || all(y2 == y2(1))
    error("linCCC:ConstantInput", ...
        "y1 and y2 must each vary: Pearson r and the interval are undefined for a constant input.");
end

if n < 20
    warning("linCCC:SmallSample", ...
        "Only %d pairs. The confidence interval rests on a large-sample variance; treat it as approximate.", n);
end

%% Compute sample statistics
mu1 = mean(y1);
mu2 = mean(y2);

% Population variances (1/n normalisation per Lin 1989)
var1 = var(y1, 1);
var2 = var(y2, 1);
sigma1 = sqrt(var1);
sigma2 = sqrt(var2);

sigma12 = sum((y1 - mu1) .* (y2 - mu2)) / n;

%% Concordance Correlation Coefficient (Lin 1989, p. 258)
numerator = 2 * sigma12;
denominator = var1 + var2 + (mu1 - mu2)^2;
ccc = numerator / denominator;

%% Decomposition into precision (r) and accuracy (Cb)
r = sigma12 / (sigma1 * sigma2);

% Location shift u and scale shift v, as defined in Lin (1989), p. 258
u = (mu1 - mu2) / sqrt(sigma1 * sigma2);
v = sigma1 / sigma2;

Cb = 2 / (v + 1 / v + u^2);

%% Confidence interval via Z-transformation
% Large-sample variance of Z = atanh(ccc) under bivariate normality (Lin
% 1989, eq. 2). The coefficients of the u^2 and u^4 terms are 2 and 1/2, as
% corrected by Lin (2000, item 3); the 1989 print has 4 and 2. McBride (2005,
% eq. A.9) and R's DescTools::CCC use the same. Written with Cb = ccc / r,
% so that ccc^2/r^2 = Cb^2 and nothing is divided by r (finite at r = 0).
if abs(ccc) < 1
    Z = atanh(ccc);
else
    Z = sign(ccc) * Inf;
end

% The cut-off of 1e-12 is our own convention for "|ccc| = 1 to rounding".
if 1 - abs(ccc) > 1e-12
    q = 1 - ccc^2;   % the factor (1 - rho_c^2) in Lin's eq. 2
    varZ = (1 / (n - 2)) * ( (1 - r^2) * Cb^2 / q ...
        + 2 * ccc^2 * Cb * (1 - ccc) * u^2 / q^2 ...
        - ccc^2 * Cb^2 * u^4 / (2 * q^2) );
    seZ = sqrt(varZ);
else
    seZ = NaN;   % no asymptotic interval at |ccc| = 1
end

zCrit = norminv(1 - alpha / 2);
cccCI = tanh(Z + zCrit * seZ * [-1 1]);

%% Package results
cccResults.ccc = ccc;
cccResults.r = r;
cccResults.Cb = Cb;
cccResults.cccCI = cccCI;
cccResults.n = n;
cccResults.u = u;
cccResults.v = v;
cccResults.Z = Z;
cccResults.seZ = seZ;
cccResults.alpha = alpha;
limits95 = tanh(Z + norminv(0.975) * seZ * [-1 1]);   % 95% whatever alpha is
cccResults.kooLi = kooLiBand(limits95);

if options.CompareR
    cccResults.rInfo = linCCCCompareR(y1, y2, alpha, ccc, cccCI);
else
    cccResults.rInfo = struct("available", false, "ccc", NaN, "gap", NaN, ...
        "cccCI", [NaN NaN], "message", "CompareR not requested");
end

%% Display if no output requested
if nargout == 0
    fprintf("\nLin's Concordance Correlation Coefficient\n");
    fprintf("=========================================\n");
    fprintf("CCC (rho_c)    = %.4f [%.4f, %.4f]\n", ccc, cccCI);
    fprintf("Precision (r)  = %.4f\n", r);
    fprintf("Accuracy (Cb)  = %.4f\n", Cb);
    fprintf("Location shift = %.4f\n", u);
    fprintf("Scale shift    = %.4f\n", v);
    fprintf("N              = %d\n", n);
    fprintf("\nInterpretation (Koo & Li 2016, bands for the ICC), 95%% interval [%.4f, %.4f]:\n", limits95);
    if ismissing(cccResults.kooLi)
        fprintf("  No label: there is no confidence interval at |CCC| = 1\n");
    else
        fprintf("  %s reliability\n", cccResults.kooLi);
    end
    oneSidedLimit = tanh(Z - norminv(0.95) * seZ);
    fprintf("\nInterpretation (McBride 2005), lower one-sided 95%% limit %.4f:\n", oneSidedLimit);
    if isnan(oneSidedLimit)
        fprintf("  No label: there is no confidence limit at |CCC| = 1\n");
    elseif oneSidedLimit > 0.99
        fprintf("  Almost perfect agreement\n");
    elseif oneSidedLimit > 0.95
        fprintf("  Substantial agreement\n");
    elseif oneSidedLimit > 0.90
        fprintf("  Moderate agreement\n");
    else
        fprintf("  Poor agreement\n");
    end
    clear cccResults
end

end

function rInfo = linCCCCompareR(y1, y2, alpha, cccMatlab, ciMatlab)
%LINCCCCOMPARER Optional R (DescTools::CCC) cross-validation panel.
%   Every failure warns and returns available=false, with a distinct
%   identifier: linCCC:NoR, linCCC:NoDescTools, linCCC:RFailed. Path search,
%   command quoting and the R source are in toolbox/+concordance/+internal.

concordance.internal.warnIfUntestedPlatform();
exe = concordance.internal.findRscript();
if exe == ""
    rInfo = unavailable("linCCC:NoR", "Rscript not found (CONCORDANCE_RSCRIPT, PATH or standard folders). " + ...
        "Install R from https://www.r-project.org");
    return
end

base = string(tempname);
dataFile = base + "_data.csv";
resultFile = base + "_result.csv";
scriptFile = base + "_ccc.R";
cleanup = onCleanup(@() deleteIfPresent([dataFile resultFile scriptFile]));

try
    writematrix([y1, y2], dataFile);
    writelines(concordance.internal.rscriptText(dataFile, resultFile, alpha), scriptFile);
    [status, output] = system(char(concordance.internal.rscriptCommand(exe, scriptFile)));
    if status == 3
        rInfo = unavailable("linCCC:NoDescTools", "R found but the DescTools package is " + ...
            "not installed. In R: install.packages('DescTools')");
        return
    elseif status ~= 0
        rInfo = unavailable("linCCC:RFailed", "R execution failed (status " + status + "): " + strtrim(string(output)));
        return
    elseif ~isfile(resultFile)
        rInfo = unavailable("linCCC:RFailed", "R ran but wrote no result file.");
        return
    end
    t = readtable(resultFile, "Delimiter", ",", "TreatAsMissing", "NA");
    values = [asNumber(t.ccc) asNumber(t.lo) asNumber(t.hi)];
catch err
    rInfo = unavailable("linCCC:RFailed", "R call failed: " + string(err.message));
    return
end

if ~isfinite(values(1))
    rInfo = unavailable("linCCC:RFailed", "R returned no finite CCC.");
    return
elseif any(isfinite(ciMatlab) & ~isfinite(values(2:3)))   % at |ccc| = 1 neither side has bounds
    rInfo = unavailable("linCCC:RFailed", "R returned no finite confidence bound where linCCC has one.");
    return
end

rInfo = struct("available", true, "ccc", values(1), "gap", abs(cccMatlab - values(1)), ...
    "cccCI", values(2:3), "message", "");
end

function rInfo = unavailable(id, message)
% Warns with the given identifier and returns an empty rInfo.
warning(id, "%s", "CompareR: " + message + " Returning rInfo.available=false.");
rInfo = struct("available", false, "ccc", NaN, "gap", NaN, ...
    "cccCI", [NaN NaN], "message", string(message));
end

function x = asNumber(x)
% read.csv writes NA for an undefined bound, which may be imported as text.
if ~isnumeric(x)
    x = str2double(string(x));
end
x = double(x(1));
end

function deleteIfPresent(files)
for f = files
    if isfile(f)
        delete(f);
    end
end
end
