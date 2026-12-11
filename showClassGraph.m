function [classComparison, classBest, comparisonFigure] = showClassGraph()
% Compare design strategies using AEOU results in the base Workspace.
assert(evalin('base', "exist('designResults','var') == 1 && exist('requirements','var') == 1 && exist('vehicle','var') == 1"), 'AEOU:MissingGraphData', 'Run AEOU normally or load designResults, requirements and vehicle into the Workspace first.');
designResults = evalin('base','designResults');
requirements = evalin('base','requirements');
vehicle = evalin('base','vehicle');

if isfield(requirements,'balanceLambda')
    lambda = requirements.balanceLambda;
else
    lambda = 1;
    fprintf('Saved results have no balanceLambda; using neutral lambda = 1.\n');
end

[classComparison,classBest,comparisonFigure] = calculateClassComparison(designResults,requirements.economySpeeds_kmh,vehicle.offRoad,lambda);
assignin('base','classComparison',classComparison);
assignin('base','classBest',classBest);
assignin('base','comparisonFigure',comparisonFigure);
disp(classBest(:, ["Class","Scenario","FinalDriveRatio", "PerformanceNormalized","TractionNormalized", "Q1_Lper100km","Q2_Lper100km","ComparisonScore","PassesScoreCutoff"]));
end
function [comparisonByRatio, classBest, figureHandle] = calculateClassComparison(designResults, economySpeeds_kmh, offRoad, lambda)
validateattributes(lambda, 'numeric', {'scalar','finite','>=',0.2,'<=',5});
D = designResults(abs(designResults.FinalDriveSearchStep - 0.1) < 1e-9, :);
fuelCount = min(2, numel(economySpeeds_kmh));
fuelSum = zeros(height(D), 1);
valid = D.MeetsSelectedLimits & isfinite(D.FinalDriveRatio) & D.FinalDriveRatio > 0 & isfinite(D.Vmax_kmh) & D.Vmax_kmh > 0 & ...
    isfinite(D.TimeTo400m_s) & D.TimeTo400m_s > 0 & isfinite(D.Dmax) & isfinite(D.Dhigh) & D.Dmax + D.Dhigh > 0;

for k = 1:fuelCount
    q = D.("Q" + k + "_Lper100km");
    valid = valid & isfinite(q) & q > 0;
    fuelSum = fuelSum + q;
end

if offRoad
    valid = valid & isfinite(D.MaxClimbAngle_deg) & isfinite(D.PeakTractiveForce_N) & D.PeakTractiveForce_N > 0;
end

D = D(valid, :);
fuelSum = fuelSum(valid);
assert(~isempty(D), 'No valid coarse candidates satisfy the selected limits.');
P = D.Vmax_kmh ./ D.TimeTo400m_s;
T = D.Dmax + D.Dhigh;
[~, referenceRows] = unique(D.GearboxCandidateID, 'stable');
Ps = P / max(P(referenceRows));
Ts = T / max(T(referenceRows));
Pm = P / median(P(referenceRows));
Tm = T / median(T(referenceRows));
smallFuel = ones(height(D), 1);
otherFuel = ones(height(D), 1);

if fuelCount > 0
    smallFuel = fuelSum / min(fuelSum);
    otherFuel = fuelSum / median(fuelSum);
end
smallNumerator = (1 + lambda) ./ (1 ./ Ps + lambda ./ Ts);
mediumNumerator = (Pm + 2 * Tm) / 3;
largeNumerator = (2 * Pm + Tm) / 3;

if offRoad
    terrain = D.MaxClimbAngle_deg + D.PeakTractiveForce_N;
    terrainScale = median(terrain(referenceRows));
    assert(isfinite(terrainScale) && terrainScale > 0, 'The off-road normalization must be finite and positive.');
    terrainScore = 0.6 * terrain / terrainScale;
    smallNumerator = 0.4 * smallNumerator + terrainScore;
    mediumNumerator = 0.4 * mediumNumerator + terrainScore;
    largeNumerator = 0.4 * largeNumerator + terrainScore;
end

scores = [smallNumerator ./ smallFuel, mediumNumerator ./ otherFuel, largeNumerator ./ otherFuel];
assert(all(isfinite(scores), 'all'), 'Nonfinite comparison scores.');
classNames = ["Balance", "Dynamic", "Perfomance"];
scoreCutoff = [0, 1, 1];
comparisonByRatio = table();
classBest = table();
smallRows = [];

for k = 1:3
    selection = table(D.FinalDriveRatio, scores(:, k), (1:height(D))', 'VariableNames', {'FinalDriveRatio','Score','SourceRow'});
    selection = sortrows(selection, {'FinalDriveRatio','Score'}, {'ascend','descend'});
    [~, firstRows] = unique(selection.FinalDriveRatio, 'stable');
    rows = selection.SourceRow(firstRows);
    
    if k == 1
        smallRows = rows;
    end
    
    B = D(rows, {'GearboxCandidateID','EconomyCandidateID','Scenario', 'FinalDriveRatio','Vmax_kmh','TimeTo400m_s','Dmax','Dhigh', ...
        'Q1_Lper100km','Q2_Lper100km'});
    B.Class = repmat(classNames(k), height(B), 1);
    B.PerformanceNormalized = Ps(rows);
    B.TractionNormalized = Ts(rows);
    B.ComparisonScore = scores(rows, k);
    B.PassesScoreCutoff = B.ComparisonScore >= scoreCutoff(k);
    [~, bestRow] = max(B.ComparisonScore);
    
    if k == 1
        comparisonByRatio = B;
        classBest = B(bestRow, :);
    else
        comparisonByRatio = [comparisonByRatio; B]; %#ok<AGROW>
        classBest = [classBest; B(bestRow, :)]; %#ok<AGROW>
    end
end
figureHandle = figure('Name','AEOU: class score comparison', 'Color','w','Position',[100 70 1150 850]);
tiles = tiledlayout(figureHandle, 4, 1, 'TileSpacing','compact','Padding','compact');
axesList = gobjects(4, 1);
axesList(1) = nexttile(tiles);
plot(axesList(1), D.FinalDriveRatio(smallRows), Ps(smallRows), '.-', D.FinalDriveRatio(smallRows), Ts(smallRows), '.-', 'LineWidth',1.2);
grid(axesList(1), 'on');
ylabel(axesList(1), 'Normalized value');
title(axesList(1), 'Performance and traction: balanced best candidate at each ratio');
legend(axesList(1), {'Performance','Traction'}, 'Location','best');
colors = lines(3);

for k = 1:3
    ax = nexttile(tiles);
    axesList(k + 1) = ax;
    B = comparisonByRatio(comparisonByRatio.Class == classNames(k), :);
    plot(ax, B.FinalDriveRatio, B.ComparisonScore, '.-', 'Color',colors(k, :),'LineWidth',1.2);
    hold(ax, 'on');
    plot(ax, classBest.FinalDriveRatio(k), classBest.ComparisonScore(k), 'rp','MarkerSize',11,'MarkerFaceColor','r');
    
    if k > 1
        yline(ax, scoreCutoff(k), ':', 'Score cutoff = 1');
    end
    
    title(ax, sprintf('%s | maximum score = %.6g at i_0 = %.6g', char(classNames(k)), classBest.ComparisonScore(k), classBest.FinalDriveRatio(k)));
    ylabel(ax, 'Design factor');
    grid(ax, 'on');
end

xlabel(axesList(4), 'Final-drive ratio');
linkaxes(axesList, 'x');
title(tiles, sprintf('Same coarse candidates; balance lambda = %.6g', lambda));
end
