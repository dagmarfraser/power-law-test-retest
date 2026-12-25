function agreement = limitsOfAgreement(y1, y2, alpha)
%LIMITSOFAGREEMENT Bland and Altman's 95% limits of agreement.
%
% How far apart two measurements of the same thing are likely to be, in the
% units of the measurement. About 95% of the differences y1 - y2 are expected
% to lie between the two limits.
%
% SYNTAX:
%   agreement = limitsOfAgreement(y1, y2)
%   agreement = limitsOfAgreement(y1, y2, alpha)
%   limitsOfAgreement(y1, y2)          % no output: prints a summary
%
% INPUTS:
%   y1, y2 - The two measurements (n x 1 each), one pair per person or item
%   alpha  - Significance level of the confidence intervals, in (0, 1)
%            exclusive. Default 0.05. It does not change the limits, which are
%            always 95% limits.
%
% OUTPUTS:
%   agreement : struct with fields
%     .bias         - Mean of the differences, y1 - y2
%     .sd           - Standard deviation of the differences (n - 1)
%     .lowerLimit   - bias - 1.96 * sd
%     .upperLimit   - bias + 1.96 * sd
%     .biasCI       - Confidence interval of the bias, [lower upper]
%     .lowerLimitCI - Confidence interval of the lower limit, [lower upper]
%     .upperLimitCI - Confidence interval of the upper limit, [lower upper]
%     .seBias       - Standard error of the bias
%     .seLimit      - Standard error of each limit
%     .lowerLimitCI1986, .upperLimitCI1986, .seLimit1986
%                   - The same three from the simpler 1986 formula (see FORMULA)
%     .n            - Pairs used, after removing pairs with NaN
%     .alpha        - Significance level used
%     .difference   - The differences, y1 - y2 (n x 1)
%     .average      - The mean of each pair, (y1 + y2) / 2 (n x 1)
%
% ERRORS:
%   limitsOfAgreement:UnequalLength, limitsOfAgreement:InsufficientData (fewer
%   than 3 pairs after NaN removal), limitsOfAgreement:NonFiniteInput (Inf).
%
% INTERPRETATION:
%   There is no scale of good and poor. Decide beforehand how large a difference
%   would matter for your purpose, then see whether the limits lie within it
%   (Bland & Altman, 1986).
%
% ASSUMPTIONS:
%   1. Each pair is independent of the others: one pair per person. With several
%      pairs per person the limits can be too narrow. Bland & Altman (2007) give
%      the methods for that case; this function does not do them.
%   2. The bias and the spread are the same over the whole range. Look at
%      difference plotted against average. If the spread grows with the average,
%      take logs of y1 and y2 first; exp() of the limits then gives limits for
%      the ratio y1 / y2 (Bland & Altman, 1999, section 3.1).
%   3. The differences are roughly normal. The measurements need not be.
%
% FORMULA:
%   limits       = bias -/+ 1.96 * sd
%   var(bias)    = sd^2 / n
%   var(limit)   = sd^2 * (1/n + 1.96^2 / (2 * (n - 1)))
%   interval     = estimate -/+ t * standard error, t on n - 1 degrees of freedom
%   These are from Bland & Altman (1999, sections 2 and 2.2). Their 1986 paper
%   rounds 1.96 to 2 in its examples and takes var(limit) as about 3 * sd^2 / n.
%   The fields ending in 1986 use that variance, still with 1.96 for the limits, as
%   the R package BlandAltmanLeh does. The two differ little: the 1986 intervals are
%   narrower up to 25 pairs (by 6% at 5 pairs, 2% at 10) and very slightly wider
%   above that. Report one, and say which.
%
% VALIDATION:
%   Tested against the worked examples of the 1986 paper (peak flow, 17 people)
%   and the 1999 paper (blood pressure, 85 people), and against R BlandAltmanLeh
%   0.3.1 (everything but the 1999 intervals of the limits). The intervals are
%   approximate at small n: validation/outputs/limitsCoverageCheck.txt shows how
%   often they cover the true values.
%
% REFERENCES:
%   Bland JM, Altman DG (1986). Statistical methods for assessing agreement
%   between two methods of clinical measurement. Lancet 327:307-310.
%   Bland JM, Altman DG (1999). Measuring agreement in method comparison studies.
%   Statistical Methods in Medical Research 8(2):135-160.
%   doi:10.1177/096228029900800204
%   Bland JM, Altman DG (2007). Agreement between methods of measurement with
%   multiple observations per individual. Journal of Biopharmaceutical
%   Statistics 17(4):571-582. doi:10.1080/10543400701329422
%
% See also linCCC
%
% Toolbox: concordance

arguments
    y1 (:, 1) double
    y2 (:, 1) double
    alpha (1, 1) double {mustBeInRange(alpha, 0, 1, "exclusive")} = 0.05
end

if length(y1) ~= length(y2)
    error("limitsOfAgreement:UnequalLength", "y1 and y2 must have the same length (got %d and %d).", ...
        length(y1), length(y2));
end

% Remove pairs with a NaN
hasBoth = ~isnan(y1) & ~isnan(y2);
y1 = y1(hasBoth);
y2 = y2(hasBoth);
n = length(y1);

if n < 3
    error("limitsOfAgreement:InsufficientData", "Need at least 3 valid pairs, got %d.", n);
end
if any(isinf(y1)) || any(isinf(y2))
    error("limitsOfAgreement:NonFiniteInput", ...
        "y1 and y2 must not contain Inf (NaN pairs are removed; Inf is not).");
end

%% Bias and limits
difference = y1 - y2;
bias = mean(difference);
sd = std(difference);
lowerLimit = bias - 1.96 * sd;
upperLimit = bias + 1.96 * sd;

%% Standard errors and confidence intervals (Bland & Altman, 1999, section 2.2)
seBias = sd / sqrt(n);
seLimit = sd * sqrt(1 / n + 1.96^2 / (2 * (n - 1)));
seLimit1986 = sd * sqrt(3 / n);   % the simpler formula of Bland & Altman (1986)
t = tinv(1 - alpha / 2, n - 1);

%% Package results
agreement.bias = bias;
agreement.sd = sd;
agreement.lowerLimit = lowerLimit;
agreement.upperLimit = upperLimit;
agreement.biasCI = bias + t * seBias * [-1 1];
agreement.lowerLimitCI = lowerLimit + t * seLimit * [-1 1];
agreement.upperLimitCI = upperLimit + t * seLimit * [-1 1];
agreement.seBias = seBias;
agreement.seLimit = seLimit;
agreement.lowerLimitCI1986 = lowerLimit + t * seLimit1986 * [-1 1];
agreement.upperLimitCI1986 = upperLimit + t * seLimit1986 * [-1 1];
agreement.seLimit1986 = seLimit1986;
agreement.n = n;
agreement.alpha = alpha;
agreement.difference = difference;
agreement.average = (y1 + y2) / 2;

%% Display if no output requested
if nargout == 0
    fprintf("\nBland and Altman 95%% limits of agreement (y1 - y2)\n");
    fprintf("==================================================\n");
    fprintf("                 Estimate   %g%% confidence interval\n", 100 * (1 - alpha));
    fprintf("Bias           %10.4g   [%.4g, %.4g]\n", bias, agreement.biasCI);
    fprintf("Lower limit    %10.4g   [%.4g, %.4g]\n", lowerLimit, agreement.lowerLimitCI);
    fprintf("Upper limit    %10.4g   [%.4g, %.4g]\n", upperLimit, agreement.upperLimitCI);
    fprintf("With the simpler 1986 formula for the intervals of the limits:\n");
    fprintf("Lower limit    %10.4g   [%.4g, %.4g]\n", lowerLimit, agreement.lowerLimitCI1986);
    fprintf("Upper limit    %10.4g   [%.4g, %.4g]\n", upperLimit, agreement.upperLimitCI1986);
    fprintf("SD of differences = %.4g, N = %d\n", sd, n);
    clear agreement
end
end
