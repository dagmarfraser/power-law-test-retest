function files = exportNearRaw_2026(S, P, rawDir, outDir)
% exportNearRaw_2026 - Verbatim per-session iPad files, renamed so no real date remains
%
% For every session in S (listRawSessions_2026) copies, byte for byte:
%   <base> tracingSection-enhanced.csv -> sub-XXX/sub-XXX_ses-V_run-R_samples.csv
%       every Pencil/finger sample: trial, scene_name, response_index (= trial 1-50),
%       touch_index, time_seconds (resets each trial), x, y (UIKit points, origin at
%       screen centre; 5.209 points/mm), force (pressure), altitude_angle (tilt, rad),
%       azimuth_angle (rotation, rad), azimuth_x, azimuth_y, touch_type (2 Pencil, 0 finger)
%   <base> tracingSection.csv          -> sub-XXX/sub-XXX_ses-V_run-R_trials.csv
%       one row per trial: scene durations, image number (shape), response time
% and writes sessions.csv / participants.csv (no dates: day offsets only).
% Not copied: the StimuliApp .txt (header holds date and user) and -trajectories.csv
% (StimuliApp's own lower-resolution duplicate of the same strokes).
%
% d.s.fraser@bham.ac.uk

arguments
    S table
    P table
    rawDir (1,:) char
    outDir (1,:) char
end
files = strings(0, 1);
for k = 1:height(S)
    sub = sprintf('sub-%03d', S.ParticipantID(k));
    stem = sprintf('%s_ses-%d_run-%d', sub, S.Visit(k), S.Run(k));
    src = fullfile(rawDir, sprintf('ID%d', S.ParticipantID(k)), S.Base(k));
    dst = fullfile(outDir, sub); if ~isfolder(dst), mkdir(dst); end
    for pair = ["-enhanced.csv" "_samples.csv"; ".csv" "_trials.csv"]'
        f = src + " tracingSection" + pair(1); assert(isfile(f), 'nearRaw:missing', 'Missing %s', f);
        ok = copyfile(f, fullfile(dst, stem + pair(2))); assert(ok, 'nearRaw:copy', 'Copy failed: %s', f);
        files(end+1, 1) = string(sub) + "/" + stem + pair(2); %#ok<AGROW>
    end
end
T = S(:, {'ParticipantID', 'Visit', 'Run', 'DaysFromFirst', 'UsedInAnalysis', 'Device', 'OS', 'App'});
writetable(T, fullfile(outDir, 'sessions.csv'));
writetable(P, fullfile(outDir, 'participants.csv'));
files = [files; "sessions.csv"; "participants.csv"];
fprintf('Near-raw: %d sessions, %d participants -> %s\n', height(S), height(P), outDir);
end
