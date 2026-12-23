function band = kooLiBand(limits)
%KOOLIBAND Koo and Li's (2016) reliability band for a confidence interval.
%
% SYNTAX:
%   band = kooLiBand([lower upper])
%
% INPUT:
%   limits - The two ends of a 95% confidence interval of an intraclass
%            correlation or of Lin's CCC, lower end first. Any method of finding
%            the interval will do, for example a bootstrap.
%
% OUTPUT:
%   band   - One string. If both ends lie in one band, its name, such as "Good".
%            If not, both names, such as "Good to excellent". <missing> if either
%            end is NaN.
%              above 0.90  : Excellent
%              0.75 to 0.90: Good
%              0.50 to 0.75: Moderate
%              below 0.50  : Poor
%            Koo and Li do not say where the edges themselves belong. We count
%            exactly 0.50 as Moderate, 0.75 as Good and 0.90 as Good.
%
% ERRORS:
%   kooLiBand:InvalidLimits if the lower end is above the upper end, or either is
%   outside -1 to 1.
%
% NOTES:
%   Koo and Li grade the 95% confidence interval, not the estimate. They made the
%   bands for the intraclass correlation (ICC). "help linCCC" says why they
%   also apply to the CCC. For an interval of something else, such as the median
%   CCC of several people, the bands are only a borrowed scale: say so when you
%   report it.
%
% EXAMPLE:
%   kooLiBand([0.81 0.93])    % "Good to excellent"
%
% REFERENCE:
%   Koo TK, Li MY (2016). A guideline of selecting and reporting intraclass
%   correlation coefficients for reliability research. Journal of Chiropractic
%   Medicine 15(2):155-163. doi:10.1016/j.jcm.2016.02.012
%
% See also linCCC
%
% Toolbox: concordance

arguments
    limits (1, 2) double
end

if any(isnan(limits))
    band = string(missing);
    return
end
if limits(1) > limits(2) || any(abs(limits) > 1)
    error("kooLiBand:InvalidLimits", ...
        "limits must be [lower upper], both between -1 and 1 (got [%g %g]).", limits(1), limits(2));
end

names = ["Poor" "Moderate" "Good" "Excellent"];
% The edges are our reading: Koo and Li write "between" for the middle bands and
% "greater than 0.90" for the top one, so 0.50 and 0.75 go up and 0.90 does not.
place = 1 + (limits >= 0.50) + (limits >= 0.75) + (limits > 0.90);
if place(1) == place(2)
    band = names(place(1));
else
    band = names(place(1)) + " to " + lower(names(place(2)));
end
end
