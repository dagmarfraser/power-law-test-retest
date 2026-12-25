function warnIfUntestedPlatform(isWindows)
%WARNIFUNTESTEDPLATFORM Say that CompareR has not been run on Windows.
arguments
    isWindows (1,1) logical = ispc
end
if isWindows
    warning("linCCC:CompareRUntestedWindows", "%s", ...
        "CompareR has not been tested on Windows. Attempting the R call; " + ...
        "check rInfo.available and rInfo.message.");
end
end
