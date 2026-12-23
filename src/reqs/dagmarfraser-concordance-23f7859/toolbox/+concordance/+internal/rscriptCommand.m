function command = rscriptCommand(exe, scriptFile, isWindows)
%RSCRIPTCOMMAND Shell command that runs an R script, with quoted paths.
arguments
    exe (1,1) string
    scriptFile (1,1) string
    isWindows (1,1) logical = ispc
end
if isWindows
    % cmd.exe strips the outer quotes of a command that starts with a quote
    % and holds more than two; starting with "call" avoids that.
    command = "call """ + exe + """ """ + scriptFile + """ 2>&1";
else
    quote = @(s) "'" + replace(s, "'", "'\''") + "'";
    command = quote(exe) + " " + quote(scriptFile) + " 2>&1";
end
end
