function r = semFromVisitMatrix_2026(X)
% semFromVisitMatrix_2026 - SEM, MDC95 and variance components from an n x k visit matrix
%
% Two-way random-effects ANOVA on X (rows = participants, columns = visits),
% the same mean squares computeICC uses for ICC(A,1):
%   SEM_A   = sqrt(MSE + max(0,(MSC-MSE)/n))  absolute agreement: KEEPS the
%             systematic visit shift (matches ICC(A,1), the paper's model)
%   SEM_C   = sqrt(MSE)                       consistency: visit shift REMOVED;
%             for k = 2 this equals SD(V2-V1)/sqrt(2)
%   MDC95_x = 1.96 * sqrt(2) * SEM_x
%   SD_between = sqrt(max(0,(MSR-MSE)/k))     between-person SD (true-score)
%   SD_personMeans = SD of row means          (descriptive)
%   SEM_legacy = SD(X(:)) * sqrt(1-ICC_A)      the runICC_2026 formula, for crosswalk
% ICC_A is computeICC(X,'absolute').icc, so it is identical to icc_results.
%
% INPUT  X  n x k, no NaN.   OUTPUT  r  struct of the quantities above.
% d.s.fraser@bham.ac.uk

arguments
    X (:,:) double {mustBeFinite}
end
[n, k] = size(X);
assert(n >= 3 && k >= 2, 'semFromVisitMatrix:size', 'Need n >= 3 and k >= 2 (got %d x %d).', n, k);
gm = mean(X(:));
MSR = k * sum((mean(X, 2) - gm).^2) / (n - 1);
MSC = n * sum((mean(X, 1) - gm).^2) / (k - 1);
SSE = sum((X - mean(X, 2) - mean(X, 1) + gm).^2, 'all');
MSE = SSE / ((n - 1) * (k - 1));
icc = computeICC(X, 'absolute');
r.ICC_A = icc.icc; r.ICC_A_LB = icc.lb; r.ICC_A_UB = icc.ub;
r.SEM_A = sqrt(MSE + max(0, (MSC - MSE) / n));
r.SEM_C = sqrt(MSE);
r.MDC95_A = 1.96 * sqrt(2) * r.SEM_A;
r.MDC95_C = 1.96 * sqrt(2) * r.SEM_C;
r.SD_between = sqrt(max(0, (MSR - MSE) / k));
r.SD_personMeans = std(mean(X, 2));
r.SEM_legacy = std(X(:)) * sqrt(1 - icc.icc);
r.Mean = gm;
end
