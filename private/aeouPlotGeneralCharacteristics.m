function fig = aeouPlotGeneralCharacteristics(designResults, viewType)
    isCoarse = abs(designResults.FinalDriveSearchStep - 0.1) < 1e-9;
    useRow = isCoarse & designResults.MeetsSelectedLimits & designResults.DesignFactorValid;

    D = designResults(useRow, ["FinalDriveRatio", "HighestGearRatio", "Vmax_kmh", "TimeTo400m_s", "Dmax", "Dhigh"]);
    performance = D.Vmax_kmh ./ D.TimeTo400m_s;
    traction = D.Dmax + D.Dhigh;
    valid = isfinite(D.FinalDriveRatio) & D.FinalDriveRatio > 0 & isfinite(D.HighestGearRatio) & D.HighestGearRatio > 0 & ...
            isfinite(performance) & performance > 0 & isfinite(traction) & traction > 0;
    assert(any(valid), 'No feasible coarse candidates have valid performance and traction data.');
    finalDrive = D.FinalDriveRatio(valid);
    topGear = D.HighestGearRatio(valid);
    performance = performance(valid);
    traction = traction(valid);
    performance = performance ./ max(performance);
    traction = traction ./ max(traction);
    [pairGroup, pairFinal, pairTop] = findgroups(finalDrive, topGear);
    pairPerformance = splitapply(@max, performance, pairGroup);
    pairTraction = splitapply(@max, traction, pairGroup);
    blue = [0.00 0.35 0.70];
    orange = [0.85 0.33 0.10];           
    switch viewType
        case "3D" 
            fig = figure('Name', 'AEOU: general 3D characteristics', 'Color', 'w');
            ax = axes('Parent', fig);
            hold(ax, 'on');
            xy = [pairFinal, pairTop];
            span = max(xy, [], 1) - min(xy, [], 1);
            triangles = [];

            if size(xy, 1) >= 3 && all(span > 0)
                scaledXY = (xy - min(xy, [], 1)) ./ span;

                if rank(scaledXY - mean(scaledXY, 1)) == 2
                    triangles = delaunay(scaledXY(:,1), scaledXY(:,2));
                end
            end

            if ~isempty(triangles)
                trisurf(triangles, pairFinal, pairTop, pairPerformance, 'Parent', ax, 'FaceColor', blue, 'FaceAlpha', 0.38, ...
                    'EdgeColor', 'none', 'HandleVisibility', 'off');

                trisurf(triangles, pairFinal, pairTop, pairTraction, 'Parent', ax, 'FaceColor', orange, 'FaceAlpha', 0.38, ...
                    'EdgeColor', 'none', 'HandleVisibility', 'off');

                plot3(ax, pairFinal, pairTop, pairPerformance, '.', 'Color', blue, 'MarkerSize', 10, ...
                    'DisplayName', 'Maximum performance');
                
                plot3(ax, pairFinal, pairTop, pairTraction, '.', 'Color', orange, 'MarkerSize', 10, ...
                    'DisplayName', 'Maximum traction');
            else
                [~, order] = sortrows(xy, [1 2]);
               
                plot3(ax, pairFinal(order), pairTop(order), pairPerformance(order), '.-', 'Color', blue, ...
                    'LineWidth', 1.3, 'MarkerSize', 12, 'DisplayName', 'Maximum performance');
                
                plot3(ax, pairFinal(order), pairTop(order), pairTraction(order), '.-', 'Color', orange, ...
                    'LineWidth', 1.3, 'MarkerSize', 12, 'DisplayName', 'Maximum traction');
            end

            xlabel(ax, 'Final-drive ratio i_0');
            ylabel(ax, 'Top main-gear ratio i_{high}');
            zlabel(ax, 'Normalized value');
            title(ax, 'Best performance and traction at each tested ratio pair');
            legend(ax, 'Location', 'best');
            grid(ax, 'on');
            view(ax, 42, 27);
            rotate3d(fig, 'on');
        case "2D"
            [finalGroup, finalValues] = findgroups(pairFinal);
            performanceByFinal = splitapply(@max, pairPerformance, finalGroup);
            tractionByFinal = splitapply(@max, pairTraction, finalGroup);
            [topGroup, topValues] = findgroups(pairTop);
            performanceByTop = splitapply(@max, pairPerformance, topGroup);
            tractionByTop = splitapply(@max, pairTraction, topGroup);
            fig = figure('Name', 'AEOU: general 2D characteristics', 'Color', 'w');
            tiles = tiledlayout(fig, 2, 1, 'TileSpacing', 'compact', 'Padding', 'compact');
            ax1 = nexttile(tiles);
            plot(ax1, finalValues, performanceByFinal, '.-', 'Color', blue, 'LineWidth', 1.3, 'MarkerSize', 10);
            hold(ax1, 'on');
            plot(ax1, finalValues, tractionByFinal, '.-', 'Color', orange, 'LineWidth', 1.3, 'MarkerSize', 10);
            xlabel(ax1, 'Final-drive ratio i_0');
            ylabel(ax1, 'Normalized value');
            title(ax1, 'Best value at each final drive across tested top gears');
            legend(ax1, {'Maximum performance', 'Maximum traction'}, 'Location', 'best');
            grid(ax1, 'on');
            ax2 = nexttile(tiles);
            plot(ax2, topValues, performanceByTop, '.-', 'Color', blue, 'LineWidth', 1.3, 'MarkerSize', 10);
            hold(ax2, 'on');
            plot(ax2, topValues, tractionByTop, '.-', 'Color', orange, 'LineWidth', 1.3, 'MarkerSize', 10);
            xlabel(ax2, 'Top main-gear ratio i_{high}');
            ylabel(ax2, 'Normalized value');
            title(ax2, 'Best value at each top gear across tested final drives');
            legend(ax2, {'Maximum performance', 'Maximum traction'}, 'Location', 'best');
            grid(ax2, 'on');
            linkaxes([ax1 ax2], 'y');

        otherwise
            error('AEOU:InvalidGeneralView', 'Choose "3D" or "2D".');
    end
end
