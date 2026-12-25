function text = rscriptText(dataFile, resultFile, alpha)
%RSCRIPTTEXT R source for the DescTools::CCC comparison. Exits with status 3
%   when DescTools is not installed.
arguments
    dataFile (1,1) string
    resultFile (1,1) string
    alpha (1,1) double
end
forRPath = @(f) replace(replace(f, "\", "/"), """", "\""");
% the escaped quote must survive the backslash conversion, hence the order
text = strjoin([ ...
    "if (!requireNamespace(""DescTools"", quietly = TRUE)) quit(status = 3)"
    "data <- read.csv(""" + forRPath(dataFile) + """, header = FALSE)"
    sprintf("ccc_result <- DescTools::CCC(data$V1, data$V2, ci = ""z-transform"", conf.level = 1 - %.17g)", alpha)
    "result_df <- data.frame(ccc = ccc_result$rho.c$est, lo = ccc_result$rho.c$lwr.ci, hi = ccc_result$rho.c$upr.ci)"
    "write.csv(result_df, """ + forRPath(resultFile) + """, row.names = FALSE)"], newline) + newline;
end
