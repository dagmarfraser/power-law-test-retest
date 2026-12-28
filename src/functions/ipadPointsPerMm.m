function s = ipadPointsPerMm()
% IPADPOINTSPERMM  UIKit points per mm for the StimuliAppUoB enhanced CSVs.
%
% Single source of truth for the trajectory scale. Raw x,y in the
% tracingSection-enhanced.csv files are UIKit POINTS, not pixels. Both
% cohorts were recorded on the same model, the M4 13" iPad Pro (iPad16,5),
% so both use this one constant.
%
% Derivation (Dagmar, 26 Dec 2026): Apple's stated display density, 264
% pixels per inch, at 2 pixels per point and 25.4 mm per inch, i.e.
% 264/2/25.4 = 5.19685... points/mm. The same value is used in StimuliAppUoB.
% Neither this nor 5.209 is exact: 264 ppi is itself Apple's rounded figure, good
% to about 0.2%, and the rounded 13-inch diagonal gives 264.6 ppi instead.
%
% History: 5.209 from 2 Nov to 26 Dec 2026 (mm quantities 0.233% smaller
% than now). Before that 9.73 (the 2025 cohort's first analysis and
% Analysis_2026) and 10.418 (Fraser importer), which took x,y for pixels and
% understated every mm quantity by 1.87x and 2.00x.
%
% Scale-dependent outputs: velocity, acceleration, jerk, PathLength_mm (all
% as 1/scale) and VGF (as scale^-(1-beta)). Beta is scale-free. Until
% 2026-12-26 it was not in a few trials, where rounding residue from exactly
% straight windows got past a 1e-10 curvature cut-off (docs/AnalysisPipeline.md,
% "Trajectory scale").
pixelsPerInch  = 264;    % M4 13" iPad Pro, 2752 x 2064 pixels
pixelsPerPoint = 2;      % UIKit scale factor, so 1376 x 1032 points
mmPerInch      = 25.4;
s = pixelsPerInch / pixelsPerPoint / mmPerInch;
end
