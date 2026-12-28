function files = exportMotionBIDS_2026(S, P, Q, rawDir, outDir, options)
% exportMotionBIDS_2026 - Motion-BIDS (BIDS 1.10, BEP029) copy of every iPad session
%
% Layout: visit -> ses-1/ses-2, session within visit -> run-1..3, task-tracing,
% tracksys-ApplePencil. Per run: *_motion.tsv (no header), *_channels.tsv,
% *_motion.json, *_events.tsv (one event per trial = the tracing scene).
% Every sample is kept (finger samples flagged by touch_type, as in the raw stream).
%
% Channels (order of the motion.tsv columns):
%   latency      LATENCY s   run clock = start of this trial's tracing scene + time_seconds;
%                            trial starts rebuilt from the logged scene durations
%                            (instruction + tracing), because time_seconds resets every trial
%   x, y         POS     mm  raw UIKit points / ipadPointsPerMm, origin screen centre
%   touch_index  MISC    n/a digitiser sample counter (uniform 240 Hz clock while the pen is down;
%                            the analysis uses touch_index/240, see detectPenLifts)
%   time_raw     MISC    s   time_seconds as logged (trial-relative, 1 ms quantised)
%   pressure     MISC    a.u. Apple Pencil force
%   tilt         MISC    rad altitude_angle (pi/2 = pen perpendicular to the glass)
%   rotation     MISC    rad azimuth_angle; rotation_x/_y = its unit vector components
%   touch_type   MISC    n/a 2 = Apple Pencil, 0 = finger/palm
%   trial        MISC    n/a trial number (response_index, 1-50)
%
% INPUTS: S, P from listRawSessions_2026; Q questionnaire table (ParticipantID, CATI_*,
%   M_EDL) or empty; D (options.demographics) optional linked columns for participants.tsv.
%
% d.s.fraser@bham.ac.uk

arguments
    S table
    P table
    Q table
    rawDir (1,:) char
    outDir (1,:) char
    options.license string = "CC-BY-4.0"
    options.authors string = strings(0, 1)
    options.demographics table = table()
    options.handwritingItem string = "a fixed phrase"
    options.label string = "test-retest study"
end
shapeNames = {'phi=0.4', 'phi=0.8', 'Ellipse', 'Square', 'Cursive'};
shapeDesc = {'templated lemniscate-like curve, phi = 0.4', 'templated curve, phi = 0.8', 'templated ellipse', ...
    'templated square', char("untemplated handwriting: " + options.handwritingItem)};
fs = 240; mm = ipadPointsPerMm();
ch = table(["latency";"x";"y";"touch_index";"time_raw";"pressure";"tilt";"rotation";"rotation_x";"rotation_y";"touch_type";"trial"], ...
    ["n/a";"x";"y";repmat("n/a", 9, 1)], ["LATENCY";"POS";"POS";repmat("MISC", 9, 1)], repmat("PencilTip", 12, 1), ...
    ["s";"mm";"mm";"n/a";"s";"n/a";"rad";"rad";"n/a";"n/a";"n/a";"n/a"], ...
    ["run clock from scene durations + time_seconds";"screen x";"screen y";"digitiser sample counter";"time_seconds as logged (trial-relative)"; ...
     "Apple Pencil force (arbitrary units)";"altitude angle";"azimuth angle";"azimuth unit vector x";"azimuth unit vector y";"2 = Apple Pencil, 0 = finger/palm";"trial number 1-50"], ...
    'VariableNames', {'name', 'component', 'type', 'tracked_point', 'units', 'description'});
fmt = '%.6f\t%.4f\t%.4f\t%d\t%.3f\t%.4f\t%.4f\t%.4f\t%.4f\t%.4f\t%d\t%d\n';
if ~isfolder(outDir), mkdir(outDir); end
files = strings(0, 1);

%% Top level
dd = struct('Name', char("Speed-curvature power law, " + options.label + ": Apple Pencil tracing on iPad Pro"), ...
    'BIDSVersion', '1.10.0', 'DatasetType', 'raw', 'License', char(options.license), ...
    'HowToAcknowledge', 'Cite the dataset DOI and the analysis code at https://github.com/dagmarfraser/power-law-test-retest', ...
    'GeneratedBy', {{struct('Name', 'exportMotionBIDS_2026', 'CodeURL', 'https://github.com/dagmarfraser/power-law-test-retest')}});
if ~isempty(options.authors), dd.Authors = cellstr(options.authors); end
files(end+1, 1) = writeJson(fullfile(outDir, 'dataset_description.json'), dd, outDir);
rd = ["# Speed-curvature power law, " + options.label + " (Motion-BIDS)", "", ...
    "Apple Pencil tracing on an iPad Pro (240 Hz). Two visits (ses-1, ses-2) of three runs each; 50 trials per run of five shapes " + ...
    "(phi = 0.4, phi = 0.8, Ellipse, Square, and Cursive: " + options.handwritingItem + ").", "", ...
    "participants.tsv flags `included_in_analysis`: only participants with 3 runs at each of 2 visits enter the reported analyses; " + ...
    "the others are included so their data can be inspected. Each run's `*_scans.tsv` row says whether that run was analysed.", "", ...
    "Real acquisition dates are removed (no acq_time); `*_sessions.tsv` gives days since the first session. " + ...
    "All samples are kept, including finger/palm touches (touch_type 0); the analyses use Pencil samples only (touch_type 2).", "", ...
    "Analysis code: https://github.com/dagmarfraser/power-law-test-retest"];
writelines(rd(:), fullfile(outDir, 'README')); files(end+1, 1) = "README";
files(end+1, 1) = writeJson(fullfile(outDir, 'sessions.json'), struct('days_from_first_session', ...
    struct('Description', 'days since the participant''s first session (real dates removed)', 'Units', 'd')), outDir);
files(end+1, 1) = writeJson(fullfile(outDir, 'scans.json'), struct( ...
    'used_in_analysis', struct('Description', 'true if this run enters the reported analyses'), ...
    'device_model', struct('Description', 'iPad hardware identifier'), 'os_version', struct('Description', 'iPadOS version'), ...
    'app_version', struct('Description', 'StimuliApp version')), outDir);

pt = table(compose("sub-%03d", P.ParticipantID), string(P.IncludedInAnalysis), P.NSessions, P.NVisits, P.ExclusionReason, ...
    'VariableNames', {'participant_id', 'included_in_analysis', 'n_sessions', 'n_visits', 'exclusion_reason'});
pt.included_in_analysis = lower(pt.included_in_analysis);
pt.exclusion_reason(pt.exclusion_reason == "") = "n/a";
pj = struct('included_in_analysis', struct('Description', 'true if all of this participant''s data enter the reported analyses (3 sessions at each of 2 visits)'), ...
    'n_sessions', struct('Description', 'sessions recorded'), 'n_visits', struct('Description', 'visits recorded (a gap > 90 min starts a new visit)'), ...
    'exclusion_reason', struct('Description', 'why the participant is not analysed'));
D = options.demographics;
if height(D)
    dv = setdiff(D.Properties.VariableNames, {'ParticipantID'}, 'stable');
    [tf, loc] = ismember(P.ParticipantID, D.ParticipantID);
    for v = dv
        x = repmat("n/a", height(P), 1); x(tf) = string(D.(v{1})(loc(tf))); x(ismissing(x) | x == "") = "n/a";
        pt.(lower(v{1})) = x; pj.(lower(v{1})) = struct('Description', v{1});
    end
end
files(end+1, 1) = writeTsv(pt, fullfile(outDir, 'participants.tsv'), outDir);
files(end+1, 1) = writeJson(fullfile(outDir, 'participants.json'), pj, outDir);

if height(Q)
    if ~isfolder(fullfile(outDir, 'phenotype')), mkdir(fullfile(outDir, 'phenotype')); end
    q = Q; q.participant_id = compose("sub-%03d", q.ParticipantID); q = movevars(removevars(q, 'ParticipantID'), 'participant_id', 'Before', 1);
    files(end+1, 1) = writeTsv(q, fullfile(outDir, 'phenotype', 'questionnaires.tsv'), outDir);
    qj = struct('MeasurementToolMetadata', struct('Description', ...
        'CATI (Comprehensive Autistic Trait Inventory; English et al., 2021) total and six subscales; M-EDL total. Collected once (first visit). CATI subscale labels follow the published order and are pending verification against the original scoring sheet.'));
    for v = q.Properties.VariableNames(2:end)
        qj.(v{1}) = struct('Description', strrep(strrep(v{1}, '_', ' '), 'Sub', 'subscale '));
    end
    files(end+1, 1) = writeJson(fullfile(outDir, 'phenotype', 'questionnaires.json'), qj, outDir);
end

ev = struct('onset', struct('Description', 'start of the tracing scene', 'Units', 's'), 'duration', struct('Units', 's'), ...
    'trial_type', struct('Description', 'shape traced', 'Levels', containers.Map(shapeNames, shapeDesc)), ...
    'trial', struct('Description', 'trial number within the run'), 'image_number', struct('Description', 'StimuliApp image number (1-5) of the shape'), ...
    'response_time', struct('Description', 'StimuliApp tracingScene_responseTime', 'Units', 's'), ...
    'StimulusPresentation', struct('OperatingSystem', 'iPadOS', 'SoftwareName', 'StimuliApp (custom build logging Apple Pencil samples)'));
files(end+1, 1) = writeJson(fullfile(outDir, 'task-tracing_events.json'), ev, outDir);

%% Per subject / session / run
for p = unique(S.ParticipantID)'
    sub = sprintf('sub-%03d', p); Sp = S(S.ParticipantID == p, :);
    [~, iv] = unique(Sp.Visit);
    st = table(compose("ses-%d", Sp.Visit(iv)), Sp.DaysFromFirst(iv), 'VariableNames', {'session_id', 'days_from_first_session'});
    if ~isfolder(fullfile(outDir, sub)), mkdir(fullfile(outDir, sub)); end
    files(end+1, 1) = writeTsv(st, fullfile(outDir, sub, [sub '_sessions.tsv']), outDir); %#ok<AGROW>
    for v = unique(Sp.Visit)'
        ses = sprintf('ses-%d', v); Sv = Sp(Sp.Visit == v, :);
        md = fullfile(outDir, sub, ses, 'motion'); if ~isfolder(md), mkdir(md); end
        scan = strings(height(Sv), 1);
        for r = 1:height(Sv)
            stem = sprintf('%s_%s_task-tracing_tracksys-ApplePencil_run-%d', sub, ses, Sv.Run(r));
            src = fullfile(rawDir, Sv.Folder(r), Sv.Base(r));
            M = readtable(src + " tracingSection-enhanced.csv");
            T = readtable(src + " tracingSection.csv");
            % trial onsets on the run clock: instruction scene, then tracing scene, per trial
            T = sortrows(T, 'trial');
            ends = cumsum(T.instructionScene_duration + T.tracingScene_duration);
            onset = ends - T.tracingScene_duration;
            [tf, loc] = ismember(M.response_index, T.trial);
            assert(all(tf), 'bids:trial', '%s: samples with no trial row (response_index %s).', stem, mat2str(unique(M.response_index(~tf))'));
            X = [onset(loc) + M.time_seconds, M.x / mm, M.y / mm, M.touch_index, M.time_seconds, M.force, ...
                M.altitude_angle, M.azimuth_angle, M.azimuth_x, M.azimuth_y, M.touch_type, M.response_index];
            assert(~any(isnan(X), 'all'), 'bids:nan', '%s: NaN in motion data.', stem);
            fid = fopen(fullfile(md, [stem '_motion.tsv']), 'w'); fprintf(fid, fmt, X'); fclose(fid);
            files(end+1, 1) = string([sub '/' ses '/motion/' stem '_motion.tsv']); %#ok<AGROW>
            files(end+1, 1) = writeTsv(ch, fullfile(md, [stem '_channels.tsv']), outDir); %#ok<AGROW>
            mj = struct('TaskName', 'tracing', 'TaskDescription', ...
                char("50 trials per run: trace the on-screen shape (or, for Cursive, write " + options.handwritingItem + ") with an Apple Pencil for the scene duration"), ...
                'SamplingFrequency', fs, 'TrackingSystemName', 'Apple Pencil on iPad Pro (StimuliApp)', ...
                'Manufacturer', 'Apple', 'ManufacturersModelName', char(Sv.Device(r)), 'SoftwareVersions', char(Sv.OS(r) + "; " + Sv.App(r)), ...
                'MotionChannelCount', height(ch), 'POSChannelCount', 2, 'LATENCYChannelCount', 1, 'MiscChannelCount', 9, ...
                'VELChannelCount', 0, 'ACCELChannelCount', 0, 'ANGACCELChannelCount', 0, 'GYROChannelCount', 0, ...
                'JNTANGChannelCount', 0, 'MAGNChannelCount', 0, 'ORNTChannelCount', 0, 'SubjectArtefactDescription', 'n/a', ...
                'TrackedPointsCount', 1, 'RecordingDuration', ends(end), 'MissingValues', 'Samples are recorded only while the pen or a finger touches the glass; pen lifts appear as jumps in latency.', ...
                'SpatialAxesDescription', sprintf('x, y = UIKit screen coordinates converted to mm (%.4f points/mm: 264 ppi, 2 pixels per point), origin at screen centre, landscape', mm), ...
                'UsedInAnalysis', Sv.UsedInAnalysis(r));
            files(end+1, 1) = writeJson(fullfile(md, [stem '_motion.json']), mj, outDir); %#ok<AGROW>
            e = table(onset, T.tracingScene_duration, string(shapeNames(T.tracingScene_object1_imageNumber))', T.trial, ...
                T.tracingScene_object1_imageNumber, T.tracingScene_responseTime, ...
                'VariableNames', {'onset', 'duration', 'trial_type', 'trial', 'image_number', 'response_time'});
            files(end+1, 1) = writeTsv(e, fullfile(md, [stem '_events.tsv']), outDir); %#ok<AGROW>
            scan(r) = "motion/" + stem + "_motion.tsv";
        end
        sc = table(scan, string(Sv.UsedInAnalysis), Sv.Device, Sv.OS, Sv.App, ...
            'VariableNames', {'filename', 'used_in_analysis', 'device_model', 'os_version', 'app_version'});
        sc.used_in_analysis = lower(sc.used_in_analysis);
        files(end+1, 1) = writeTsv(sc, fullfile(outDir, sub, ses, sprintf('%s_%s_scans.tsv', sub, ses)), outDir); %#ok<AGROW>
    end
end
fprintf('Motion-BIDS: %d runs, %d participants -> %s\n', height(S), height(P), outDir);
end

function rel = writeTsv(T, f, root)
writetable(T, f, 'FileType', 'text', 'Delimiter', '\t');
rel = string(erase(f, [root filesep]));
end

function rel = writeJson(f, s, root)
writelines(jsonencode(s, 'PrettyPrint', true), f);
rel = string(erase(f, [root filesep]));
end
