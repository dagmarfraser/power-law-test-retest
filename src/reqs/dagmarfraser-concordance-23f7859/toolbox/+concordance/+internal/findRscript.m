function exe = findRscript(isWindows, searchPath, override, extraFolders)
%FINDRSCRIPT Full path of Rscript, or "" if none. Used by linCCC CompareR.
%   The override (environment variable CONCORDANCE_RSCRIPT), if set, is used or
%   fails, never falling back. Otherwise each folder of searchPath, then the
%   standard install folders (MATLAB started from the Dock may not see the
%   shell's PATH). The Windows branch has not been run on Windows.
arguments
    isWindows (1,1) logical = ispc
    searchPath (1,1) string = getenv("PATH")
    override (1,1) string = getenv("CONCORDANCE_RSCRIPT")
    extraFolders (1,:) string = ["/usr/local/bin" "/opt/homebrew/bin" ...
        "/Library/Frameworks/R.framework/Resources/bin" "/usr/bin"]
end
exe = "";
if override ~= ""
    if isfile(override)
        exe = override;
    end
    return
end
if isWindows
    separator = ";";
    names = ["Rscript.exe" "Rscript.bat"];
    extraFolders = strings(1, 0);
else
    separator = ":";
    names = "Rscript";
end
folders = split(searchPath, separator);
folders = [strip(folders(folders ~= ""), """"); extraFolders(:)];
for folder = folders(:)'
    for name = names
        candidate = string(fullfile(folder, name));
        if isfile(candidate)
            exe = candidate;
            return
        end
    end
end
end
