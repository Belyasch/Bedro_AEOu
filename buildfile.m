function plan = buildfile
import matlab.buildtool.tasks.*

plan = buildplan(localfunctions);
plan("clean") = CleanTask;
plan("check") = CodeIssuesTask;
plan("test") = TestTask;
plan.DefaultTasks = ["check" "test"];

% No Inputs/Outputs or dependencies: these tasks run whenever selected.
% In particular, replayTest must never depend on recordTest.
end

function recordTestTask(context)
% Replace the reference: enter inputs and record the best design's six values.
runReferenceTest("record",context.Plan.RootFolder);
end

function replayTestTask(context)
% Replay the saved inputs and compare the best design's six values.
runReferenceTest("replay",context.Plan.RootFolder);
end

function runReferenceTest(mode,projectFolder)
key = 'AEOU_BuildTest';
assert(~isappdata(groot,key),'AEOU:TestAlreadyActive', ...
    'An AEOU reference test is already running.');
projectFolder = string(projectFolder);
scriptFile = fullfile(projectFolder,'AEOU.mlx');
if ~isfile(scriptFile)
    scriptFile = fullfile(projectFolder,'AEOU.m');
end
assert(isfile(scriptFile),'AEOU:MissingScript', ...
    'Put buildfile.m beside AEOU.mlx (or AEOU.m).');
referenceFile = fullfile(projectFolder,'AEOU_referenceTest.mat');

if mode == "record"
    % Explicitly selecting recordTest replaces the entire previous reference.
    if isfile(referenceFile)
        delete(referenceFile);
    end
    answers = struct();
    fprintf('Recording a NEW reference. Enter the setup normally.\n');
    fprintf('If this run fails or is cancelled, no valid reference is saved.\n');
else
    assert(isfile(referenceFile),'AEOU:MissingReference', ...
        'No reference exists. Run recordTest first.');
    saved = load(referenceFile,'reference');
    assert(isfield(saved,'reference'),'AEOU:InvalidReference', ...
        'The MAT file does not contain a reference. Run recordTest again.');
    reference = saved.reference;
    validateReference(reference);
    answers = reference.Answers;
    fprintf('Replaying the saved setup and generating Word reports in the recorded languages.\n');
end

previousFolder = pwd;
previousPath = path;
cleanup = onCleanup(@()restoreEnvironment(previousFolder,previousPath,key)); %#ok<NASGU>
addpath(projectFolder);
cd(projectFolder);
session = struct('Mode',mode,'Answers',answers, ...
    'UsedInputs',strings(0,1),'DataKeys',strings(0,1));
setappdata(groot,key,session);
started = tic;
actual = executeAEOU(scriptFile);
session = getappdata(groot,key);
assignin('base','aeouTestReportFiles',actual.ReportFiles);
assert(~isempty(session.UsedInputs),'AEOU:MissingTestHooks', ...
    'Install the general build-test hooks in AEOU before using these tasks.');
assert(isequal(sort(session.UsedInputs),sort(string(fieldnames(session.Answers)))), ...
    'AEOU:ChangedInputFlow','Recorded and consumed input names do not match.');

if mode == "record"
    reference = struct('FormatVersion',1,'Answers',session.Answers, ...
        'Metrics',actual.Metrics,'BestDesign',actual.BestDesign, ...
        'ReportFiles',actual.ReportFiles, ...
        'EconomySpeeds_kmh',actual.EconomySpeeds_kmh, ...
        'AbsTol',1e-10,'RelTol',1e-8, ...
        'RecordedAt',string(datetime('now')), ...
        'MATLABVersion',string(version),'ElapsedSeconds',toc(started));
    validateReference(reference);
    save(referenceFile,'reference','-v7.3');
    disp(reference.Metrics);
    fprintf('Reference saved: %s\n',referenceFile);
else
    assert(isequaln(actual.EconomySpeeds_kmh,reference.EconomySpeeds_kmh), ...
        'AEOU:ChangedEconomySpeeds','Resolved economy speeds differ from the reference.');
    comparison = compareMetrics(actual.Metrics,reference);
    assignin('base','aeouTestComparison',comparison);
    disp(comparison);
    fprintf('Replay completed in %.3f seconds.\n',toc(started));
    assert(~any(comparison.Status=="FAIL"),'AEOU:ReferenceMismatch', ...
        'Regression failed: %s. See aeouTestComparison in the Workspace.', ...
        strjoin(comparison.Parameter(comparison.Status=="FAIL"),', '));
    fprintf('PASS: all applicable characteristics match the reference.\n');
end
end

function snapshot = executeAEOU(scriptFile)
% This separate workspace contains AEOU's initial clear, away from the runner.
run(scriptFile);
assert(exist('bestDesign','var')==1 && istable(bestDesign) && height(bestDesign)==1, ...
    'AEOU:NoTestWinner','AEOU did not finish with exactly one best design.');
assert(exist('economySpeeds_kmh','var')==1,'AEOU:MissingEconomySpeeds', ...
    'AEOU did not produce economySpeeds_kmh.');
parameter = ["Vmax_kmh";"TimeTo400m_s";"Dmax";"Dhigh"; ...
    "Q1_Lper100km";"Q2_Lper100km"];
assert(all(ismember(parameter,string(bestDesign.Properties.VariableNames))), ...
    'AEOU:ChangedMetricSchema','The best design is missing a required test characteristic.');
value = double(bestDesign{1,cellstr(parameter)}).';
applicable = [true(4,1);numel(economySpeeds_kmh)>=1;numel(economySpeeds_kmh)>=2];
assert(isreal(value) && all(isfinite(value(applicable))), ...
    'AEOU:InvalidTestResult','An applicable characteristic is missing or nonfinite.');
value(~applicable) = NaN;
unit = ["km/h";"s";"dimensionless";"dimensionless";"L/100 km";"L/100 km"];
snapshot.Metrics = table(parameter,value,unit,applicable, ...
    'VariableNames',{'Parameter','Value','Unit','Applicable'});
snapshot.BestDesign = bestDesign;
snapshot.EconomySpeeds_kmh = reshape(economySpeeds_kmh,1,[]);
assert(exist('selectedReportLanguages','var')==1 && ...
    exist('reportFiles','var')==1 && ~isempty(reportFiles) && ...
    numel(reportFiles)==numel(selectedReportLanguages) && all(isfile(reportFiles)), ...
    'AEOU:MissingTestReport','The test did not generate every requested Word report.');
snapshot.ReportFiles = reportFiles;
end

function validateReference(reference)
needed = {'FormatVersion','Answers','Metrics','EconomySpeeds_kmh','AbsTol','RelTol'};
assert(isstruct(reference) && isscalar(reference) && all(isfield(reference,needed)), ...
    'AEOU:InvalidReference','Incomplete reference file. Run recordTest again.');
assert(isequal(reference.FormatVersion,1) && isstruct(reference.Answers) && ...
    isscalar(reference.Answers),'AEOU:InvalidReference','Unsupported reference format.');
assert(isfield(reference.Answers,'ReportLanguage'), ...
    'AEOU:MissingReportLanguage', ...
    'This reference has no recorded report language. Run recordTest again.');
language = reference.Answers.ReportLanguage;
assert(iscell(language) && numel(language)==2 && isequal(language{2},true) && ...
    isnumeric(language{1}) && isvector(language{1}) && ~isempty(language{1}) && ...
    all(ismember(language{1},1:5)), ...
    'AEOU:InvalidReference','Invalid saved report language. Run recordTest again.');
names = ["Vmax_kmh";"TimeTo400m_s";"Dmax";"Dhigh"; ...
    "Q1_Lper100km";"Q2_Lper100km"];
t = reference.Metrics;
assert(istable(t) && height(t)==6 && ...
    isequal(t.Properties.VariableNames,{'Parameter','Value','Unit','Applicable'}), ...
    'AEOU:InvalidReference','Invalid reference metric table.');
assert(isequal(t.Parameter,names) && islogical(t.Applicable) && ...
    isequal(size(t.Value),[6 1]) && isreal(t.Value) && ...
    all(isfinite(t.Value(t.Applicable))) && all(isnan(t.Value(~t.Applicable))) && ...
    isequal(t.Applicable,[true(4,1);numel(reference.EconomySpeeds_kmh)>=1; ...
        numel(reference.EconomySpeeds_kmh)>=2]), ...
    'AEOU:InvalidReference','Invalid metric values or applicability in reference.');
validateattributes(reference.AbsTol,'numeric',{'scalar','finite','nonnegative'});
validateattributes(reference.RelTol,'numeric',{'scalar','finite','nonnegative'});
end

function comparison = compareMetrics(actual,reference)
expected = reference.Metrics;
assert(isequal(actual.Parameter,expected.Parameter) && isequal(actual.Unit,expected.Unit), ...
    'AEOU:ChangedMetricSchema','Metric names or units differ from the reference.');
referenceValue = expected.Value;
currentValue = actual.Value;
difference = currentValue-referenceValue;
tolerance = reference.AbsTol + reference.RelTol*abs(referenceValue);
status = repmat("FAIL",height(expected),1);
inactive = ~actual.Applicable & ~expected.Applicable;
active = actual.Applicable & expected.Applicable;
status(inactive) = "N/A";
status(active & isfinite(currentValue) & abs(difference)<=tolerance) = "PASS";
comparison = table(expected.Parameter,referenceValue,currentValue,difference, ...
    tolerance,expected.Unit,status,'VariableNames', ...
    {'Parameter','Reference','Current','Difference','Tolerance','Unit','Status'});
end

function restoreEnvironment(previousFolder,previousPath,key)
if isappdata(groot,key)
    rmappdata(groot,key);
end
cd(previousFolder);
path(previousPath);
end
