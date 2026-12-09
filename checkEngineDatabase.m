function result = checkEngineDatabase(file)
% Project Custom Task: validate one engine workbook; never modify it.
% Checks the v4 workbook format, not vehicle feasibility or source accuracy.

%% 1. Accept an XLSX engine database and read its Index sheet.
[~,name,ext] = fileparts(file);
if ~strcmpi(ext,'.xlsx') || startsWith(name,'~$')
    result = 'SKIP: Select an engine database .xlsx file.';
    return
end
lines = strings(0,1);
required = ["EngineID","SheetName","CylinderCount","CylinderLayout", ...
    "Bore_mm","Stroke_mm","Displacement_L","CompressionRatio", ...
    "LoadMetricCode","LoadUnit","ExternalRange","LoadRange", ...
    "FuelType","EngineInertia_kgm2","GearCountMinRPM","GearCountMaxRPM"];
try
    sheets = string(sheetnames(file));
    assert(any(sheets=="Index"),'Missing sheet: Index.');
    raw = readcell(file,'Sheet','Index','UseExcel',false);
    assert(size(raw,1)>=2,'Index has no engine records.');
    headers = strings(1,size(raw,2));
    for c = 1:numel(headers)
        if ~blankCell(raw{1,c})
            headers(c) = textValue(raw{1,c});
        end
    end
    cols = zeros(size(required));
    for c = 1:numel(required)
        hit = find(headers==required(c));
        assert(isscalar(hit), ...
            'Index must contain exactly one column named %s.',required(c));
        cols(c) = hit;
    end
catch ME
    result = char("FAIL: " + string(ME.message));
    return
end

%% 2. Check each engine independently; continue after an invalid engine.
seenIDs = strings(0,1);
seenSheets = strings(0,1);
checked = 0;
failed = 0;
warningCount = 0;
for r = 2:size(raw,1)
    cells = raw(r,cols);
    if all(cellfun(@blankCell,cells))
        continue
    end
    checked = checked + 1;
    context = "Index row " + r;
    try
        e = cell2struct(cells,cellstr(required),2);
        id = textValue(e.EngineID);
        sheet = textValue(e.SheetName);
        context = context + " / " + id;
        assert(~ismember(id,seenIDs),'Duplicate EngineID: %s.',id);
        seenIDs(end+1,1) = id;
        assert(~ismember(sheet,seenSheets), ...
            'More than one Index record refers to sheet %s.',sheet);
        seenSheets(end+1,1) = sheet;
        assert(any(sheets==sheet),'Missing engine sheet: %s.',sheet);
        notes = checkEngine(file,sheet,e);
        lines(end+1,1) = "PASS: " + context;
        for k = 1:numel(notes)
            lines(end+1,1) = "WARNING: " + context + " - " + notes(k);
        end
        warningCount = warningCount + numel(notes);
    catch ME
        failed = failed + 1;
        lines(end+1,1) = "FAIL: " + context + " - " + string(ME.message);
    end
end

%% 3. Return readable text for the Custom Task report.
if checked==0
    result = 'FAIL: Index contains no populated engine records.';
    return
end
status = "PASS";
if failed>0
    status = "FAIL";
elseif warningCount>0
    status = "PASS WITH WARNINGS";
end
summary = sprintf('%s: %d engines checked; %d failed; %d warnings.', ...
    status,checked,failed,warningCount);
result = char(strjoin([string(summary);lines],newline));
end

function notes = checkEngine(file,sheet,e)
notes = strings(0,1);

%% 4. Check engine parameters and fuel units.
fields = ["CylinderCount","Bore_mm","Stroke_mm","Displacement_L", ...
    "CompressionRatio","EngineInertia_kgm2", ...
    "GearCountMinRPM","GearCountMaxRPM"];
for f = fields
    assert(positiveNumber(e.(f)), ...
        '%s must contain a finite positive Excel number.',f);
end
assert(e.CylinderCount==fix(e.CylinderCount), ...
    'CylinderCount must be a whole number.');
assert(e.CompressionRatio>1,'CompressionRatio must be greater than 1.');
textValue(e.CylinderLayout);
fuel = textValue(e.FuelType);
assert(any(strcmpi(fuel,["Petrol","Diesel"])), ...
    'FuelType must be Petrol or Diesel.');
metric = textValue(e.LoadMetricCode);
unit = textValue(e.LoadUnit);
assert((strcmpi(metric,"Gt") && unit=="kg/h") || ...
    (strcmpi(metric,"ge") && unit=="g/kWh"), ...
    'Use Gt with kg/h, or ge with g/kWh.');

%% 5. Check the external power curve referenced by Index.
external = readBlock(file,sheet,e.ExternalRange);
assert(size(external,2)==2 && size(external,1)>=3, ...
    'ExternalRange must contain two headers and at least two data rows.');
assert(textValue(external{1,1})=="RPM" && ...
    textValue(external{1,2})=="Power_kW", ...
    'ExternalRange headers must be RPM and Power_kW.');
curve = numericBlock(external(2:end,:),"ExternalRange");
rpm = curve(:,1);
assert(numel(unique(rpm))==numel(rpm), ...
    'ExternalRange contains duplicate RPM values.');
if any(diff(rpm)<0)
    notes(end+1,1) = "External RPM rows are not in ascending order.";
end

%% 6. Check the editable RPM interval used for gear-count selection.
lo = e.GearCountMinRPM;
hi = e.GearCountMaxRPM;
tol = 1e-8*max(1,max(rpm));
assert(lo<hi && lo>=min(rpm)-tol && hi<=max(rpm)+tol, ...
    ['Require min(external RPM) <= GearCountMinRPM < ' ...
     'GearCountMaxRPM <= max(external RPM).']);

%% 7. Check the load grid and the supplied Gt or ge values.
loadData = readBlock(file,sheet,e.LoadRange);
assert(size(loadData,1)>=3 && size(loadData,2)>=3, ...
    'LoadRange needs a header, at least two RPM rows and two load columns.');
assert(textValue(loadData{1,1})=="RPM", ...
    'The first LoadRange header must be RPM.');
loads = zeros(1,size(loadData,2)-1);
for c = 2:size(loadData,2)
    header = textValue(loadData{1,c});
    token = regexp(char(header), ...
        '^Load([0-9]+(?:\.[0-9]+)?)_pct$','tokens','once');
    assert(~isempty(token),'Invalid load header: %s.',header);
    loads(c-1) = str2double(token{1});
end
assert(all(loads>0 & loads<=100) && ...
    numel(unique(loads))==numel(loads), ...
    'Load percentages must be unique and in (0,100].');
if any(diff(loads)<0)
    notes(end+1,1) = "Load columns are not in ascending order.";
end
map = numericBlock(loadData(2:end,:),"LoadRange");
fuelRPM = map(:,1);
assert(numel(unique(fuelRPM))==numel(fuelRPM), ...
    'LoadRange contains duplicate RPM values.');
if any(diff(fuelRPM)<0)
    notes(end+1,1) = "Fuel-map RPM rows are not in ascending order.";
end
% A narrower fuel RPM range is valid; points outside the power curve are not.
assert(all(fuelRPM>=min(rpm)-tol & fuelRPM<=max(rpm)+tol), ...
    'Fuel-map RPM values extend outside the supplied external power curve.');
end

function C = readBlock(file,sheet,range)
range = textValue(range);
assert(~isempty(regexp(char(range), ...
    '^\$?[A-Za-z]+\$?[1-9][0-9]*:\$?[A-Za-z]+\$?[1-9][0-9]*$', ...
    'once')),'Invalid rectangular Excel range: %s.',range);
C = readcell(file,'Sheet',sheet,'Range',range,'UseExcel',false);
end

function M = numericBlock(C,description)
valid = cellfun(@positiveNumber,C);
if ~all(valid,'all')
    [r,c] = find(~valid,1);
    error('AEOU:InvalidEngineDatabase', ...
        '%s: data row %d, column %d must be a finite positive Excel number.', ...
        description,r,c);
end
M = cell2mat(C);
end

function tf = positiveNumber(v)
tf = isnumeric(v) && isscalar(v) && isreal(v) && isfinite(v) && v>0;
end

function s = textValue(v)
assert((ischar(v) && isrow(v)) || (isstring(v) && isscalar(v)), ...
    'A required text cell is empty or contains a non-text value.');
s = strtrim(string(v));
assert(~ismissing(s) && strlength(s)>0,'A required text cell is empty.');
end

function tf = blankCell(v)
tf = isempty(v) || all(ismissing(v),'all');
if ischar(v) || isstring(v)
    tf = tf || all(strlength(strtrim(string(v)))==0,'all');
end
end
