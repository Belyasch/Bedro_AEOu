function reportFile = aeouWriteInitialDataReport(reportFile, language, data)
% Write sections 1 and 2.1 through 2.14 for the selected design.
    import mlreportgen.dom.*

    language = string(language);
    text = aeouInitialDataText(language);
    vehicle = data.Vehicle;
    road = data.Road;
    constants = data.Constants;
    tire = data.Tire;
    layout = data.Layout;
    main = data.Gearbox;
    design = data.Design;
    requirements = data.Requirements;
    assert(height(main) == 1 && height(design) == 1 && height(tire) == 1, ...
        'The report requires exactly one design, gearbox and tire.');

    % Map the project class codes to report names.
    classCodes = ["small", "medium", "large"];
    classIndex = find(classCodes == vehicle.class, 1);
    assert(~isempty(classIndex), 'Unknown vehicle class.');
    classNames = [text.minicar, text.compact, text.luxury];
    className = classNames(classIndex);
    if vehicle.offRoad
        className = className + " (" + text.offRoad + ")";
    end

    switch layout.scenario
        case "FWD_front"
            layoutName = text.fwdFront;
            tractionWeight = vehicle.fixed.frontAxleMass_kg * constants.g;
            diagramName = "FWD_front.png";
            gearboxDescription = text.transverseGearbox;
            finalDriveDescription = text.parallelFinalDrive;
            lastLegendNumber = 4;
        case "RWD_mid"
            layoutName = text.rwdMid;
            tractionWeight = vehicle.fixed.rearAxleMass_kg * constants.g;
            diagramName = "RWD_mid.png";
            gearboxDescription = text.transverseGearbox;
            finalDriveDescription = text.parallelFinalDrive;
            lastLegendNumber = 4;
        case "RWD_front"
            layoutName = text.rwdFront;
            tractionWeight = vehicle.fixed.rearAxleMass_kg * constants.g;
            diagramName = "RWD_front.png";
            gearboxDescription = text.longitudinalGearbox;
            finalDriveDescription = text.hypoidFinalDrive;
            lastLegendNumber = 5;
        case "AWD_front"
            layoutName = text.awdFront;
            tractionWeight = vehicle.derived.grossWeight_N;
            diagramName = "AWD_front.png";
            gearboxDescription = text.longitudinalGearbox;
            finalDriveDescription = text.awdFinalDrives;
            lastLegendNumber = 6;
        otherwise
            error('AEOU:ReportLayout', 'Unknown report layout.');
    end

    diagramFile = fullfile(fileparts(mfilename('fullpath')), ...
        'report_assets', 'transmission', diagramName);

    if ~isfile(diagramFile)
        error('AEOU:MissingTransmissionDiagram', ...
            'Transmission diagram not found: %s', diagramFile);
    end


    % Open an A4 document with fonts for the selected writing system.
    document = Document(char(reportFile), 'docx');
    open(document);
    cleanup = onCleanup(@() aeouCloseInitialDataReport(document));
    document.CurrentPageLayout.PageSize = PageSize('29.7cm', '21cm', 'portrait');
    margins = PageMargins();
    margins.Left = '2cm';
    margins.Right = '2cm';
    margins.Top = '1.8cm';
    margins.Bottom = '1.8cm';
    document.CurrentPageLayout.PageMargins = margins;
    family = FontFamily('Arial');
    if language == "zh"
        family.EastAsiaFamilyName = 'Microsoft YaHei';
    elseif language == "ja"
        family.EastAsiaFamilyName = 'Yu Gothic';
    end
    title = Paragraph(char(text.title), 'Title');
    title.Style = {family, FontSize('24pt'), Bold(true), ...
        Color('#172638'), Border('none')};
    append(document, title);
    section = Heading1(char("1  " + text.initialData));
    section.Style = {family, FontSize('18pt'), Bold(true), Color('#193953')};
    append(document, section);

    % Vehicle inputs and the static weight on the driven axles.
    rows = [ ...
        text.vehicleType, text.passenger;
        text.vehicleClass, className;
        text.layout, layoutName;
        text.wheelCount, "4";
        text.wheelArrangement, string(layout.wheelFormula);
        text.grossMass, number(vehicle.fixed.grossMass_kg);
        text.curbMass, number(vehicle.fixed.curbMass_kg);
        text.grossWeight, number(vehicle.derived.grossWeight_N);
        text.frontMass, number(vehicle.fixed.frontAxleMass_kg);
        text.rearMass, number(vehicle.fixed.rearAxleMass_kg);
        text.frontShare, number(vehicle.fixed.frontAxlePercent);
        text.rearShare, number(vehicle.fixed.rearAxlePercent);
        text.tractionWeight, number(tractionWeight);
        text.wheelbase, number(1000 * vehicle.fixed.wheelbase_m);
        text.track, number(1000 * vehicle.fixed.track_m);
        text.height, number(1000 * vehicle.fixed.height_m);
        text.cgHeight, number(1000 * vehicle.fixed.cgHeight_m);
        text.area, number(vehicle.derived.frontalArea_m2);
        text.drag, number(vehicle.fixed.dragCoefficient);
        text.gravity, number(constants.g);
        text.airDensity, number(constants.airDensity_kgm3);
        text.adhesion, number(road.adhesionCoefficient);
        text.rollingAsphalt, number(road.f0Asphalt);
        text.rollingSoil, number(road.f0Soil);
        text.speedCoefficient, number(road.Af)];
    addTable(text.vehicleData, rows);

    % Preserve the base inertia and show the brake-drum adjustment.
    drumState = text.no;
    correction = 0;
    if vehicle.brakes.hasDrum
        drumState = text.yes;
        correction = 100 * data.DrumInertiaIncrease;
    end
    radiusLabel = text.kinematicRadius;
    if main.KinematicRadiusIsApproximation
        radiusLabel = radiusLabel + " (" + text.approximation + ")";
    end
    addTable(text.wheels, [ ...
        text.tireSize, string(tire.TireSizeStandard);
        text.tireWidth, number(tire.Width_B_mm);
        text.aspectRatio, number(tire.AspectRatio_HB_pct);
        text.rim, number(tire.RimDiameter_d_in);
        text.sidewall, number(tire.SidewallHeight_H_mm);
        text.staticRadius, number(tire.StaticRadius_m);
        radiusLabel, number(main.KinematicRadius_m);
        text.brakeDrums, drumState;
        text.drumCorrection, number(correction);
        text.baseInertia, number(tire.WheelInertiaBase_kgm2);
        text.effectiveInertia, number(tire.WheelInertia_kgm2)]);

    % The engine entry contains the selected model only.
    rows = [text.engineModel, string(data.EngineModel)];
    if layout.hasTransferCase
        source = text.entered;
        if main.TransferCaseLowAuto
            source = text.automatic;
        end
        rows = [rows;
            text.transferHigh, number(main.TransferCaseRatioHigh);
            text.transferLow, number(main.TransferCaseRatioLow) + " (" + source + ")"];
    end
    addTable(text.powertrain, rows);

    % Reuse calculated values and report the 100 km/h target explicitly.
    time100 = text.notReached;
    if data.Acceleration100.Reached
        time100 = number(data.Acceleration100.Time_s);
    end
    rows = [ ...
        text.maximumSpeed, number(data.MaximumSpeed_kmh);
        text.acceleration100, time100;
        text.efficiencyTop, number(100 * layout.etaTransmissionHighest);
        text.efficiencyIndirect, number(100 * layout.etaTransmissionFirstHigh)];
    if layout.hasTransferCase
        rows = [rows; text.efficiencyLow, ...
            number(100 * layout.etaTransmissionFirstLow)];
    end
    addTable(text.performance, rows);

    % Fuel values follow every entered speed and its recorded actual gear.
    speeds = requirements.economySpeeds_kmh;
    rows = strings(numel(speeds), 2);
    for option = 1:numel(speeds)
        fuel = design.("Q" + option + "_Lper100km");
        gearIndex = design.("FuelGearIndex" + option);
        gearName = text.unavailable;
        if isfinite(gearIndex)
            gearName = text.gear + " " + number(gearIndex);
            if gearIndex == 0
                gearName = text.economyGear;
            end
        end
        label = string(sprintf(char(text.fuelAtSpeed), number(speeds(option))));
        value = number(fuel);
        if isfinite(gearIndex)
            value = value + " (" + gearName + ")";
        end
        rows(option, :) = [label, value];
    end
    if isempty(speeds)
        heading = Heading2(char(text.fuel));
        heading.Style = {family, FontSize('12pt'), Bold(true)};
        append(document, heading);
        note = Paragraph(char(text.noEconomySpeeds));
        note.Style = {family, FontSize('10pt')};
        append(document, note);
    else
        addTable(text.fuel, rows);
    end

    %% Section 2.1. Diagram of the selected transmission
    append(document, PageBreak());

    chapter = Heading1(char("2  " + text.tractionCalculation));
    chapter.Style = {family, FontSize('18pt'), Bold(true), Color('#193953')};
    append(document, chapter);

    heading = Heading2(char("2.1  " + text.transmissionDiagram));
    heading.Style = {family, FontSize('14pt'), Bold(true), Color('#193953')};
    append(document, heading);

    diagram = Image(char(diagramFile));
    diagram.Style = {Width('16cm')};
    imageParagraph = Paragraph(diagram);
    imageParagraph.Style = {HAlign('center'), KeepWithNext(true)};
    append(document, imageParagraph);

    caption = Paragraph(char(text.figure + " 1  " + layoutName));
    caption.Style = {family, FontSize('9pt'), HAlign('center'), ...
        KeepWithNext(true)};
    append(document, caption);

    legendHeading = Paragraph(char(text.legend));
    legendHeading.Style = {family, FontSize('10pt'), Bold(true), ...
        KeepWithNext(true)};
    append(document, legendHeading);

    legendLabels = [ ...
        text.legendEngine;
        text.legendGearbox;
        text.legendFinalDrive;
        text.legendHalfShaft;
        text.legendPropeller;
        text.legendTransfer];

    for marker = 1:lastLegendNumber
        entry = Paragraph(char(string(marker) + "  " + legendLabels(marker)));
        entry.Style = {family, FontSize('10pt'), ...
            OuterMargin('0pt', '0pt', '0pt', '3pt'), KeepWithNext(true)};
        append(document, entry);
    end

    jointNote = Paragraph(char(text.jointSymbol));
    jointNote.Style = {family, FontSize('10pt')};
    append(document, jointNote);

    description = Paragraph(char(gearboxDescription + " " + finalDriveDescription));
    description.Style = {family, FontSize('10pt')};
    append(document, description);

    %% Section 2.2. Formulas and efficiencies already calculated by AEOU
    heading = Heading2(char("2.2  " + text.transmissionEfficiency));
    heading.Style = {family, FontSize('14pt'), Bold(true), Color('#193953')};
    append(document, heading);

    % Select the symbolic formula for the chosen layout.
    if layout.gearboxShafts == 2
        indirectFormula = "η_tr = η_c × η_m × η_fd × η_cv^2";
    else
        indirectFormula = ...
            "η_tr = η_c × η_m^2 × η_u^2 × η_fd × η_cv^2";
        directFormula = ...
            "η_tr = η_c × η_d × η_u^2 × η_fd × η_cv^2";
    end

    indirectLabel = text.effIndirect;
    directLabel = text.effDirect;

    % Add transfer-case symbols for the selected range.
    if layout.hasTransferCase
        lowFormula = indirectFormula + " × η_tc^2";
        if abs(main.TransferCaseRatioHigh - 1) <= 1e-9
            transferTerm = " × η_tc";
        else
            transferTerm = " × η_tc^2";
        end
        indirectFormula = indirectFormula + transferTerm;
        if layout.gearboxShafts == 3
            directFormula = directFormula + transferTerm;
        end
        indirectLabel = text.effIndirectHigh;
        directLabel = text.effDirectHigh;
    end

    % Read the existing AEOU results without recalculating efficiencies.
    rows = [indirectLabel, indirectFormula + " = " + ...
        number(layout.etaTransmissionFirstHigh)];
    if layout.gearboxShafts == 3
        rows(end+1,:) = [directLabel, directFormula + " = " + ...
            number(layout.etaTransmissionHighest)];
    end
    if layout.hasTransferCase
        rows(end+1,:) = [text.effIndirectLow, lowFormula + " = " + ...
            number(layout.etaTransmissionFirstLow)];
    end
    for equationRow = 1:size(rows,1)
        label = Paragraph(char(rows(equationRow,1)));
        label.Style = {family,FontSize('10pt'),Bold(true),KeepWithNext(true)};
        append(document,label);
        addEquations(rows(equationRow,2));
    end

    if layout.gearboxShafts == 2
        note = Paragraph(char(text.effNoDirect));
        note.Style = {family, FontSize('10pt')};
        append(document, note);
    end
    if layout.hasTransferCase
        note = Paragraph(char(text.effAWD));
        note.Style = {family, FontSize('10pt')};
        append(document, note);
    end

    %% Section 2.3. Engine power selection and power balance
    assert(isfield(data, 'Engine'), ...
        'Pass reportData.Engine = engine before generating the report.');
    vmax = data.MaximumSpeed_kmh;
    etaTop = layout.etaTransmissionHighest;
    validateattributes(vmax, 'numeric', {'scalar','finite','positive'});
    validateattributes(etaTop, 'numeric', {'scalar','finite','positive','<=',1});

    append(document, PageBreak());
    heading = Heading2(char("2.3  " + text.enginePowerSelection));
    heading.Style = {family, FontSize('14pt'), Bold(true), Color('#193953')};
    append(document, heading);

    % Keep the exact selected maximum as the final table speed.
    speeds = (0:10:vmax)';
    if abs(speeds(end) - vmax) <= 1e-9 * max(1, vmax)
        speeds(end) = vmax;
    else
        speeds(end+1) = vmax;
    end
    balance = reportRoadPower(speeds, etaTop);
    addTable(text.enginePowerSelection, [ ...
        text.maximumSpeed, number(vmax);
        text.efficiencyTop, number(100 * etaTop);
        text.requiredPowerAtMaximum, number(balance(end,7))]);

    addEquations([ ...
        "f(V) = f₀(1 + Af × V^2)";
        "F_f = G_a × f(V)";
        "F_w = 0.5 × ρ × C_x × A × (V/3.6)^2";
        "N_f = F_f × V/3600";
        "N_w = F_w × V/3600";
        "N_s = N_f + N_w";
        "N_req = (N_f + N_w)/η_tr"]);
    note = Paragraph(char(text.powerBalanceNote));
    note.Style = {family, FontSize('10pt')};
    append(document, note);

    % The table gives wheel resistance powers and required engine power.
    heading = Heading2(char(text.powerBalanceTable));
    heading.Style = {family, FontSize('12pt'), Bold(true)};
    append(document, heading);
    headers = [text.speedAxis, "F_f, N", "F_w, N", ...
        "N_f, kW", "N_w, kW", "N_s, kW", "N_req, kW"];
    values = strings(size(balance));
    for row = 1:size(balance,1)
        for column = 1:size(balance,2)
            values(row,column) = number(balance(row,column));
        end
    end
    output = FormalTable(cellstr(headers), cellstr(values));
    output.Width = '100%';
    output.TableEntriesStyle = {family, FontSize('9pt'), VAlign('middle')};
    output.Header.Style = {Bold(true), BackgroundColor('#DFEBF2')};
    output.Border = 'solid';
    output.BorderColor = '#D8E1E8';
    output.RowSep = 'solid';
    output.RowSepColor = '#D8E1E8';
    output.ColSep = 'solid';
    output.ColSepColor = '#D8E1E8';
    append(document, output);

    % Map the supplied engine power curve to road speed in the top main gear.
    external = data.Engine.externalSpeed;
    valid = isfinite(external.RPM) & external.RPM > 0 & ...
        isfinite(external.Power_kW) & external.Power_kW >= 0;
    external = sortrows(external(valid,:), 'RPM');
    assert(height(external) >= 2 && all(diff(external.RPM) > 0), ...
        'The report needs at least two distinct valid engine RPM points.');
    method = 'pchip';
    if height(external) == 2
        method = 'linear';
    elseif height(external) == 3
        method = 'spline';
    end
    rpm = linspace(external.RPM(1), external.RPM(end), 400)';
    available = interp1(external.RPM, external.Power_kW, rpm, method);
    ratios = main.GearRatios{1};
    totalRatio = ratios(end) * main.FinalDriveRatio * main.TransferCaseRatioHigh;
    engineSpeed = 0.377 * main.KinematicRadius_m * rpm / totalRatio;
    curve = reportRoadPower(linspace(0, vmax, 400)', etaTop);

    graphFont = 'Arial';
    if language == "zh"
        graphFont = 'Microsoft YaHei';
    elseif language == "ja"
        graphFont = 'Yu Gothic';
    end
    fig = figure('Visible','off','Color','w', ...
        'Units','centimeters','Position',[2,2,16,10]);
    figureCleanup = onCleanup(@() close(fig));
    ax = axes('Parent',fig);
    hold(ax,'on');
    plot(ax,curve(:,1),curve(:,4)/etaTop,'--','LineWidth',1.2, ...
        'DisplayName',char(text.rollingPowerLegend));
    plot(ax,curve(:,1),curve(:,5)/etaTop,':','LineWidth',1.5, ...
        'DisplayName',char(text.aeroPowerLegend));
    plot(ax,curve(:,1),curve(:,7),'-','LineWidth',1.6, ...
        'DisplayName',char(text.requiredPowerLegend));
    plot(ax,engineSpeed,available,'-','LineWidth',1.6, ...
        'DisplayName',char(text.availablePowerLegend));
    xlim(ax,[0,vmax]);
    ylim(ax,[0,Inf]);
    grid(ax,'on');
    ax.FontName = graphFont;
    ax.FontSize = 9;
    xlabel(ax,char(text.speedAxis),'Interpreter','none');
    ylabel(ax,char(text.powerAxis),'Interpreter','none');
    ax.Title.String = char(text.powerBalanceGraph);
    ax.Title.Interpreter = 'none';
    legend(ax,'Location','northwest','Interpreter','none','FontName',graphFont);
    graphFile = string(tempname) + ".png";
    exportgraphics(fig,char(graphFile),'Resolution',200);
    graphCleanup = onCleanup(@() delete(char(graphFile)));
    clear figureCleanup

    graph = Image(char(graphFile));
    graph.Style = {Width('16cm')};
    graphParagraph = Paragraph(graph);
    graphParagraph.Style = {HAlign('center'), KeepWithNext(true)};
    append(document, graphParagraph);
    caption = Paragraph(char(text.figure + " 2  " + text.powerBalanceGraph));
    caption.Style = {family, FontSize('9pt'), HAlign('center')};
    append(document, caption);

    %% Section 2.4. Engine characteristics matching the reference
    engine = data.Engine;
    loadRPM = engine.loadRPM(:);
    loadPercent = engine.loadPercent(:)';
    expectedSize = [numel(loadRPM),numel(loadPercent)];
    assert(~isempty(loadRPM) && ~isempty(loadPercent) && ...
        isequal(size(engine.ge_gkWh),expectedSize) && ...
        isequal(size(engine.Gt_kgph),expectedSize), ...
        'The report requires the completed engine fuel matrices.');
    [loadRPM,rowOrder] = sort(loadRPM);
    [loadPercent,columnOrder] = sort(loadPercent);
    ge = engine.ge_gkWh(rowOrder,columnOrder);
    gt = engine.Gt_kgph(rowOrder,columnOrder);

    append(document,PageBreak());
    heading = Heading2(char("2.4  " + text.engineCharacteristics));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);
    note = Paragraph(char(text.engineCharacteristicsNote));
    note.Style = {family,FontSize('10pt')};
    append(document,note);

    addEquations([ ...
        "M_e(n) = 1000 × N_e(n)/(2πn/60)";
        "g_e = 1000 × G_t/N_e";
        "λ_e = 100 × N_e/N_e,full(n), %"]);

    % Retain torque for the selected-design report in section 2.5.
    torque = 1000 * external.Power_kW ./ (2*pi*external.RPM/60);
    [peakPower,powerRow] = max(external.Power_kW);
    [peakTorque,torqueRow] = max(torque);
    summary = Paragraph(char(text.engineMaxPower + ": " + number(peakPower) + ...
        " kW (" + number(external.RPM(powerRow)) + " " + text.rpmUnit + ")."));
    summary.Style = {family,FontSize('10pt')};
    append(document,summary);
    summary = Paragraph(char(text.engineMaxTorque + ": " + number(peakTorque) + ...
        " N·m (" + number(external.RPM(torqueRow)) + " " + text.rpmUnit + ")."));
    summary.Style = {family,FontSize('10pt')};
    append(document,summary);

    % One fuel-map table: RPM rows, relative-load columns and absolute g_e.
    loadHeaders = strings(1,numel(loadPercent));
    for column = 1:numel(loadPercent)
        loadHeaders(column) = number(loadPercent(column)) + "%";
    end
    addEngineTable(text.specificFuelTable, ...
        ["n_e, " + text.rpmUnit,loadHeaders],[loadRPM,ge]);

    fullLoad = find(abs(loadPercent - 100) <= 1e-8,1);
    geFull = nan(size(loadRPM));
    gtFull = nan(size(loadRPM));
    if ~isempty(fullLoad)
        geFull = ge(:,fullLoad);
        gtFull = gt(:,fullLoad);
    end
    if ~any(isfinite(geFull) | isfinite(gtFull))
        note = Paragraph(char(text.fullLoadFuelMissing));
        note.Style = {family,FontSize('10pt')};
        append(document,note);
    end


    torqueCurve = 1000 * available ./ (2*pi*rpm/60);
    [geRPM, geCurve] = enginePlotCurve(loadRPM, geFull);
    [gtRPM, gtCurve] = enginePlotCurve(loadRPM, gtFull);
    curveX = {rpm, rpm, geRPM, gtRPM};
    curveY = {available, torqueCurve, geCurve, gtCurve};
    pointX = {external.RPM, external.RPM, loadRPM, loadRPM};
    pointY = {external.Power_kW, torque, geFull, gtFull};

    % Retain temporary images until Word has embedded them.
    engineImageCleanup = cell(1,3);
    engineImageCleanup{1} = addEngineSpeedPlot(curveX, curveY, pointX, pointY);

    % The load characteristic uses each RPM row's supplied load percentages.
    loadX = cell(1,numel(loadRPM));
    hourlyY = loadX;
    specificY = loadX;
    names = strings(1,numel(loadRPM));
    for row = 1:numel(loadRPM)
        loadX{row} = loadPercent;
        hourlyY{row} = gt(row,:);
        specificY{row} = ge(row,:);
        names(row) = number(loadRPM(row)) + " " + text.rpmUnit;
    end
    engineImageCleanup{2} = addEnginePlot(loadX, hourlyY, names, ...
        text.loadAxis, "G_t, kg/h", text.hourlyLoadGraph, 4);
    engineImageCleanup{3} = addEnginePlot(loadX, specificY, names, ...
        text.loadAxis, "g_e, g/(kW·h)", text.specificLoadGraph, 5); %#ok<NASGU>


    %% Section 2.5. Selected final-drive ratio and dynamic factor
    append(document, PageBreak());
    heading = Heading2(char("2.5  " + text.finalDriveDetermination));
    heading.Style = {family, FontSize('14pt'), Bold(true), Color('#193953')};
    append(document, heading);

    note = Paragraph(char(text.finalDriveNote));
    note.Style = {family, FontSize('10pt')};
    append(document, note);

    % Use the selected design inputs and the torque values prepared in section 2.4.
    addTable(text.finalDriveInputs, [ ...
        text.topGearRatio, number(main.HighestGearRatio);
        text.transferHigh, number(main.TransferCaseRatioHigh);
        radiusLabel, number(main.KinematicRadius_m);
        text.maximumSpeed, number(data.MaximumSpeed_kmh);
        text.rpmAtMaximumVehicleSpeed, number(main.RPMatVmax);
        text.peakTorqueRPM, number(main.RPMatMaxTorque);
        text.peakTorque, number(max(torque));
        text.grossWeight, number(vehicle.derived.grossWeight_N);
        text.efficiencyTop, number(100 * layout.etaTransmissionHighest)]);

    if ~layout.hasTransferCase
        addEquations("i_tc,H = 1");
    end
    label = Paragraph(char(text.selectedFinalDrive));
    label.Style = {family,FontSize('10pt'),Bold(true),KeepWithNext(true)};
    append(document,label);
    addEquations("i₀ = 0.377 × n_V × r_k / (V_max × i_top × i_tc,H) = " + ...
        number(main.FinalDriveRatio));

    addEquations([ ...
        "V_M = 0.377 × n_M × r_k / (i_top × i₀ × i_tc,H)";
        "F_k,H = M_e,max × i_top × i₀ × i_tc,H × η_tr / r_k";
        "F_w = 0.5 × ρ × C_x × A × (V_M/3.6)^2"]);

    label = Paragraph(char(text.dynamicFactorPeakTorque));
    label.Style = {family,FontSize('10pt'),Bold(true),KeepWithNext(true)};
    append(document,label);
    addEquations("D_H = (F_k,H − F_w)/G_a = " + ...
        number(main.DynamicFactorHighest) + " (" + ...
        number(100 * main.DynamicFactorHighest) + "%)");

    %% Section 2.6. Main and economy gearbox ratios
    assert(isfield(data,'Economy'), ...
        'Pass the selected economy candidate in reportData.Economy.');
    validateattributes(data.ClutchSafetyFactorLimit,'numeric',{'scalar','finite','positive'});
    append(document,PageBreak());
    heading = Heading2(char("2.6  " + text.gearboxRatios));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);

    % Report-only bounds use the same force model as the existing climb check.
    angle = requirements.maxClimbAngleMin_deg;
    common = vehicle.derived.grossWeight_N * main.KinematicRadius_m / ...
        (max(torque) * main.FinalDriveRatio);
    roadMinimum = common * (road.f0Soil*cosd(angle)+sind(angle)) / ...
        (layout.etaTransmissionFirstHigh * main.TransferCaseRatioHigh);
    if layout.hasTransferCase
        roadMinimum = max( ...
            common*(road.f0Asphalt*cosd(angle)+sind(angle)) / ...
                (layout.etaTransmissionFirstHigh * main.TransferCaseRatioHigh), ...
            common*(road.f0Soil*cosd(angle)+sind(angle)) / ...
                (layout.etaTransmissionFirstLow * main.TransferCaseRatioLow));
    end
    addTable("2.6.1  " + text.climbCheck,[ ...
        "i₁,road,min",number(roadMinimum);
        "α_req, °",number(requirements.maxClimbAngleMin_deg);
        "α_force, °",number(main.MaxClimbAngleForce_deg);
        "α_slip, °",number(main.MaxClimbAngleSlip_deg);
        "α_rollover, °",number(vehicle.fixed.physicalRolloverAngle_deg);
        "α_max, °",number(main.MaxClimbAngle_deg)]);
    addEquations([ ...
        "i₁ ≥ G_a × r_k × (f × cos(α_req) + sin(α_req)) / (M_e,max × η_tr,1 × i₀ × i_tc)";
        "i₁,road,min = " + number(roadMinimum);
        "α_max = min(α_force, α_slip, α_rollover) = " + number(main.MaxClimbAngle_deg) + "°"]);

    addTable("2.6.2  " + text.firstGearSelection,[ ...
        text.tractionWeight,number(tractionWeight);
        text.adhesion,number(road.adhesionCoefficient);
        "i₁",number(main.FirstGearRatioAsphalt)]);
    addEquations([ ...
        "i₁ ≤ G_φ × r_k × (f₀,asphalt + φ) / (M_e,max × η_tr,1,H × i₀ × i_tc,H)";
        "i₁,selected = " + number(main.FirstGearRatioAsphalt)]);

    clutchMinimum = main.FirstGearRatioAsphalt * main.ClutchSafetyFactor / data.ClutchSafetyFactorLimit;
    addTable("2.6.3  " + text.lowSpeed,[ ...
        "n_min, " + text.rpmUnit,number(main.MinimumEngineRPM);
        "β_clutch",number(main.ClutchSafetyFactor);
        "β_lim",number(data.ClutchSafetyFactorLimit);
        text.lowSpeed,number(main.FirstGearSpeedAtMinimumRPM_kmh)]);
    addEquations([ ...
        "β_clutch = 0.377 × n_min × r_k / (3 × i₁ × i₀ × i_tc,H) = " + ...
            number(main.ClutchSafetyFactor);
        "V_min,1 = 0.377 × n_min × r_k / (i₁ × i₀ × i_tc,H) = " + ...
            number(main.FirstGearSpeedAtMinimumRPM_kmh) + " km/h";
        "i₁ > i₁,clutch,min = i₁,selected × β_clutch/β_lim = " + number(clutchMinimum)]);

    append(document,PageBreak());
    addTable("2.6.4  " + text.rangeGearCount,[ ...
        text.minimumGears,number(main.MinimumGearCount);
        text.selectedGearCount,number(main.GearCount)]);
    addEquations([ ...
        "D = i₁/i_top = " + number(main.GearboxControlRange);
        "k_n = n_N/n_M = " + number(main.EngineAdaptabilityCoefficient);
        "n_lower = " + number(main.GearCountRPMLower);
        "n_upper = " + number(main.GearCountRPMUpper);
        "k_r = n_upper/n_lower = " + number(main.GearCountRPMCoefficient);
        "b ≥ ln(D)/ln(k_r) + 1 = " + number(main.MinimumGearCountRaw);
        "b_min = ceil(ln(D)/ln(k_r) + 1) = " + number(main.MinimumGearCount)]);

    heading = Heading2(char("2.6.5  " + text.mainGearRatios));
    heading.Style = {family,FontSize('12pt'),Bold(true)};
    append(document,heading);
    if main.GearCount > 1
        addEquations("i_j = i₁^((k−j)/(k−1)) × i_top^((j−1)/(k−1))");
        qEquation = Paragraph('q = ');
        qEquation.Style = {family,FontSize('10pt'), ...
            OuterMargin('0pt','0pt','2pt','4pt')};
        append(qEquation,RawText(char(aeouEquationMarkup("(i₁/i_top)^(1/(k−1))")),'docx'));
        append(qEquation,Text(char(" = (i₁/i_top)^(1/(k−1)) = " + number(main.GearStepRatio))));
        append(document,qEquation);
    end
    ratios = main.GearRatios{1};
    gearRows = strings(numel(ratios),2);
    for gearIndex = 1:numel(ratios)
        gearRows(gearIndex,:) = [text.gear + " " + string(gearIndex),number(ratios(gearIndex))];
    end
    addTable(text.mainGearRatios,gearRows);

    if design.HasEconomyGear
        append(document,PageBreak());
    end
    heading = Heading2(char("2.6.6  " + text.economyGear));
    heading.Style = {family,FontSize('12pt'),Bold(true)};
    append(document,heading);
    if ~design.HasEconomyGear
        message = text.economyNotSelected;
        if isempty(requirements.economySpeeds_kmh)
            message = text.noEconomySpeeds + " " + message;
        end
        note = Paragraph(char(message));
        note.Style = {family,FontSize('10pt')};
        append(document,note);
    else
        economy = data.Economy;
        assert(height(economy)==1 && economy.GearboxCandidateID==main.GearboxCandidateID && ...
            economy.EconomyCandidateID==design.EconomyCandidateID, ...
            'The report needs the selected design economy candidate.');
        addTable(text.economyGear,[ ...
            text.economySpeed,number(economy.EconomySpeed_kmh);
            "N_f, kW",number(economy.RollingResistancePower_kW);
            "N_w, kW",number(economy.AerodynamicPower_kW);
            text.economyRequiredPower,number(economy.RequiredEnginePower_kW);
            "n_ec, " + text.rpmUnit,number(economy.EconomyRPM);
            "λ_ec, %",number(economy.EconomyLoad_pct);
            "i_ec",number(economy.EconomyGearRatio)]);
        addEquations([ ...
            "N_req,ec = (N_f + N_w)/η_tr,ec = " + number(economy.RequiredEnginePower_kW) + " kW";
            "N_ec(n_j) = N_e(n_j) × Load_min(g_e)(n_j)/100";
            "i_ec = 0.377 × n_ec × r_k / (i₀ × i_tc,H × V_ec) = " + number(economy.EconomyGearRatio)]);
        if economy.MinimumRPMClamped
            note = Paragraph(char(text.economyClamped));
            note.Style = {family,FontSize('10pt')};
            append(document,note);
        end
        % Reconstruct the plotted minimum-g_e profile from stored map cells.
        operating = engine.operatingPower_kW(rowOrder,columnOrder);
        mapGE = ge;
        valid = isfinite(mapGE) & mapGE>0 & isfinite(operating) & operating>0;
        mapGE(~valid) = Inf;
        [minimumGE,columns] = min(mapGE,[],2);
        ecoPower = operating(sub2ind(size(operating),(1:numel(loadRPM))',columns));
        valid = isfinite(minimumGE) & isfinite(ecoPower) & ecoPower>0 & ...
            loadRPM>=external.RPM(1) & loadRPM<=external.RPM(end);
        assert(nnz(valid)>=2,'The economy profile needs two valid RPM rows.');
        % Retain the temporary graph until Word has embedded it.
        economyImageCleanup = addEconomyPlot(loadRPM(valid),ecoPower(valid),economy); %#ok<NASGU>
    end

    %% Section 2.7. Vehicle traction balance
    assert(isfield(data,'MainGearDynamics') && height(data.MainGearDynamics)==1 && ...
        data.MainGearDynamics.GearboxCandidateID==main.GearboxCandidateID, ...
        'Pass the selected design in reportData.MainGearDynamics.');
    tractionGears = data.MainGearDynamics.GearData{1};
    assert(iscell(tractionGears) && numel(tractionGears)==main.GearCount, ...
        'The main-gear dynamics do not match the selected gearbox.');
    tractionNames = text.gear + " " + string(1:numel(tractionGears));
    if design.HasEconomyGear
        assert(isfield(data,'EconomyDynamics') && height(data.EconomyDynamics)==1 && ...
            data.EconomyDynamics.GearboxCandidateID==main.GearboxCandidateID && ...
            data.EconomyDynamics.EconomyCandidateID==design.EconomyCandidateID, ...
            'Pass the selected economy gear in reportData.EconomyDynamics.');
        tractionGears{end+1} = data.EconomyDynamics.GearData{1};
        tractionNames(end+1) = text.economyGear;
    end

    append(document,PageBreak());
    heading = Heading2(char("2.7  " + text.tractionBalance));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);
    addEquations("F_Σ = F_f + F_w");

    % Explain the rolling-resistance coefficients for both road surfaces.
    label = Paragraph(char(text.asphaltRoad));
    label.Style = {family,FontSize('10pt'),KeepWithNext(true)};
    append(document,label);
    addEquations("f_0 = f_1 = " + number(road.f0Asphalt));

    label = Paragraph(char(text.soilRoad));
    label.Style = {family,FontSize('10pt'),KeepWithNext(true)};
    append(document,label);
    addEquations("f_0 = f_2 = " + number(road.f0Soil));

    % Reuse the 10 km/h grid and exact maximum-speed row from section 2.3.
    tractionSpeed = balance(:,1);
    resistanceMultiplier = 1 + road.Af * tractionSpeed.^2;
    rollingAsphalt = balance(:,2);
    rollingSoil = vehicle.derived.grossWeight_N * road.f0Soil * resistanceMultiplier;
    aeroResistance = balance(:,3);
    resistanceHeaders = [text.speedAxis,"F_w, N","F_f, N","F_Σ, N"];
    addTractionTable(text.resistanceForces + " — " + text.asphalt, ...
        resistanceHeaders,[tractionSpeed,aeroResistance,rollingAsphalt, ...
        rollingAsphalt+aeroResistance]);
    addTractionTable(text.resistanceForces + " — " + text.soil, ...
        resistanceHeaders,[tractionSpeed,aeroResistance,rollingSoil, ...
        rollingSoil+aeroResistance]);

    addEquations("F_k,i = M_e × i₀ × i_i × i_tc,H × η_tr,i / r_k");
    adhesionForce = tractionWeight * road.adhesionCoefficient;
    adhesionAsphalt = tractionWeight * ...
        (road.adhesionCoefficient + road.f0Asphalt * resistanceMultiplier);
    adhesionSoil = tractionWeight * ...
        (road.adhesionCoefficient + road.f0Soil * resistanceMultiplier);
    label = Paragraph(char(text.adhesionForceLabel));
    label.Style = {family,FontSize('10pt'),Bold(true),KeepWithNext(true)};
    append(document,label);

    addEquations("F_φ = G_φ × φ = " + number(adhesionForce) + " N");

    label = Paragraph(char(text.maximumAdhesionTractionLabel));
    label.Style = {family,FontSize('10pt'),Bold(true),KeepWithNext(true)};
    append(document,label);

    addEquations("F_k^φ = G_φ × (φ + f(V))");
    addTractionTable(text.adhesionLimit, ...
        [text.speedAxis,"F_kφ ("+text.asphalt+"), N","F_kφ ("+text.soil+"), N"], ...
        [tractionSpeed,adhesionAsphalt,adhesionSoil]);
    addEquations("V_i = 0.377 × n_e × r_k / (i₀ × i_i × i_tc,H)");

    % Speed and wheel force are the stored AEOU results; torque was read in 2.4.
    for gearIndex = 1:numel(tractionGears)
        t = tractionGears{gearIndex};
        [found,rpmRows] = ismember(t.RPM,external.RPM);
        assert(~isempty(t) && all(found) && all(diff(t.Speed_kmh)>0), ...
            'A traction table has invalid RPM or speed points.');
        addTractionTable(text.gearTractionTable + " — " + tractionNames(gearIndex), ...
            ["n_e, "+text.rpmUnit,"M_e, N·m",text.speedAxis,"F_k, N"], ...
            [t.RPM,torque(rpmRows),t.Speed_kmh,t.TractiveForce_N]);
    end

    %% Traction graph: main gears, selected economy gear and resistance curves
    append(document,PageBreak());
    tractionFigure = figure('Visible','off','Color','w', ...
        'Units','centimeters','Position',[2,2,16,12]);
    tractionFigureCleanup = onCleanup(@() close(tractionFigure));
    tractionAxes = axes('Parent',tractionFigure);
    hold(tractionAxes,'on');
    for gearIndex = 1:numel(tractionGears)
        t = tractionGears{gearIndex};
        v = t.Speed_kmh;
        force = t.TractiveForce_N;
        if numel(v)>1
            query = linspace(v(1),v(end),200)';
            curveForce = interp1(v,force,query,'pchip');
        else
            query = v;
            curveForce = force;
        end
        forceLine = plot(tractionAxes,query,curveForce,'LineWidth',1.3, ...
            'DisplayName',char(tractionNames(gearIndex)));
        plot(tractionAxes,v,force,'o','Color',forceLine.Color,'MarkerSize',3, ...
            'HandleVisibility','off');
    end
    plot(tractionAxes,tractionSpeed,aeroResistance,':','LineWidth',1.2, ...
        'DisplayName','F_w');
    plot(tractionAxes,tractionSpeed,rollingAsphalt,'-.','LineWidth',1.1, ...
        'DisplayName',char("F_f ("+text.asphalt+")"));
    plot(tractionAxes,tractionSpeed,rollingSoil,'-.','LineWidth',1.1, ...
        'DisplayName',char("F_f ("+text.soil+")"));
    plot(tractionAxes,tractionSpeed,rollingAsphalt+aeroResistance,'k-', ...
        'LineWidth',1.5,'DisplayName',char("F_Σ ("+text.asphalt+")"));
    plot(tractionAxes,tractionSpeed,rollingSoil+aeroResistance,'k--', ...
        'LineWidth',1.5,'DisplayName',char("F_Σ ("+text.soil+")"));
    plot(tractionAxes,tractionSpeed,adhesionForce+zeros(size(tractionSpeed)), ...
        '--','LineWidth',1.1,'DisplayName','F_φ');
    plot(tractionAxes,tractionSpeed,adhesionAsphalt,'-','LineWidth',1.1, ...
        'DisplayName',char("F_kφ ("+text.asphalt+")"));
    plot(tractionAxes,tractionSpeed,adhesionSoil,'-','LineWidth',1.1, ...
        'DisplayName',char("F_kφ ("+text.soil+")"));
    grid(tractionAxes,'on');
    tractionAxes.FontName = graphFont;
    tractionAxes.FontSize = 9;
    xlabel(tractionAxes,char(text.speedAxis),'Interpreter','none');
    ylabel(tractionAxes,char(text.forceAxis),'Interpreter','none');
    tractionAxes.Title.String = char(text.tractionBalance);
    tractionAxes.Title.Interpreter = 'none';
    xlim(tractionAxes,[0,vmax]);
    forcePeaks = cellfun(@(t) max(t.TractiveForce_N),tractionGears(:));
    ylim(tractionAxes,[0,1.10*max([forcePeaks;adhesionAsphalt;adhesionSoil; ...
        rollingAsphalt+aeroResistance;rollingSoil+aeroResistance])]);
    legend(tractionAxes,'Location','southoutside','NumColumns',2, ...
        'Interpreter','none','FontName',graphFont,'FontSize',8);
    tractionFile = string(tempname) + ".png";
    exportgraphics(tractionFigure,char(tractionFile),'Resolution',200);
    tractionImageCleanup = onCleanup(@() delete(char(tractionFile)));
    clear tractionFigureCleanup
    tractionImage = Image(char(tractionFile));
    tractionImage.Style = {Width('16cm')};
    paragraph = Paragraph(tractionImage);
    paragraph.Style = {HAlign('center'),KeepWithNext(true)};
    append(document,paragraph);
    caption = Paragraph(char(text.figure + " " + string(6+double(design.HasEconomyGear)) + ...
        "  " + text.tractionBalance));
    caption.Style = {family,FontSize('9pt'),HAlign('center')};
    append(document,caption);

    %% Section 2.8. Dynamic factor
    append(document,PageBreak());
    heading = Heading2(char("2.8  " + text.dynamicFactor));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);

    addEquations([ ...
        "D = (F_k − F_w)/G_a × 100%";
        "f = f_0 × (1 + Af × V^2) × 100%"]);

    note = Paragraph(char(text.dynamicUnitsNote));
    note.Style = {family,FontSize('10pt')};
    append(document,note);

    % The adhesion limit neglects rolling resistance, as in the reference.
    label = Paragraph(char(text.dynamicAdhesionNote));
    label.Style = {family,FontSize('10pt'),KeepWithNext(true)};
    append(document,label);
    dynamicAdhesion = adhesionForce / vehicle.derived.grossWeight_N;
    dynamicAdhesion_pct = 100 * dynamicAdhesion;
    addEquations("D_φ = F_φ/G_a = G_φ × φ/G_a = " + ...
        number(dynamicAdhesion) + " (" + number(dynamicAdhesion_pct) + "%)");

    %% Per-gear dynamic-factor tables: use the stored percentages unchanged
    dynamicColumns = ["Speed_kmh","TractiveForce_N","AeroForce_N", ...
        "DynamicFactor_pct","RollingResistance_pct"];
    for gearIndex = 1:numel(tractionGears)
        t = tractionGears{gearIndex};
        assert(all(ismember(dynamicColumns,string(t.Properties.VariableNames))), ...
            'Pass complete gear-dynamics tables from the current AEOU.mlx.');
        addTractionTable(text.dynamicFactor + " — " + tractionNames(gearIndex), ...
            [text.speedAxis,"F_k, N","F_w, N","D, %","f, %"], ...
            [t.Speed_kmh,t.TractiveForce_N,t.AeroForce_N, ...
            t.DynamicFactor_pct,t.RollingResistance_pct]);
    end

    %% Dynamic-factor graph, including both road surfaces and the adhesion limit
    append(document,PageBreak());
    dynamicFigure = figure('Visible','off','Color','w', ...
        'Units','centimeters','Position',[2,2,16,11]);
    dynamicFigureCleanup = onCleanup(@() close(dynamicFigure));
    dynamicAxes = axes('Parent',dynamicFigure);
    hold(dynamicAxes,'on');

    fAsphalt_pct = 100 * rollingAsphalt / vehicle.derived.grossWeight_N;
    fSoil_pct = 100 * rollingSoil / vehicle.derived.grossWeight_N;
    dynamicMinimum = 0;
    dynamicMaximum = max([dynamicAdhesion_pct;fAsphalt_pct;fSoil_pct]);

    for gearIndex = 1:numel(tractionGears)
        t = tractionGears{gearIndex};
        v = t.Speed_kmh;
        D = t.DynamicFactor_pct;
        if numel(v)>1
            query = unique([v;linspace(v(1),v(end),200)']);
            curveD = interp1(v,D,query,'pchip');
        else
            query = v;
            curveD = D;
        end
        dynamicLine = plot(dynamicAxes,query,curveD,'LineWidth',1.3, ...
            'DisplayName',char(tractionNames(gearIndex)));
        plot(dynamicAxes,v,D,'o','Color',dynamicLine.Color,'MarkerSize',3, ...
            'HandleVisibility','off');

        % Retain any negative values visible within the vehicle speed range.
        visible = query<=vmax;
        if any(visible)
            dynamicMinimum = min(dynamicMinimum,min(curveD(visible)));
            dynamicMaximum = max(dynamicMaximum,max(curveD(visible)));
        end
    end

    plot(dynamicAxes,tractionSpeed,fAsphalt_pct,'k-', ...
        'LineWidth',1.3,'DisplayName',char("f ("+text.asphalt+")"));
    plot(dynamicAxes,tractionSpeed,fSoil_pct,'k--', ...
        'LineWidth',1.3,'DisplayName',char("f ("+text.soil+")"));
    plot(dynamicAxes,tractionSpeed, ...
        dynamicAdhesion_pct+zeros(size(tractionSpeed)),':', ...
        'LineWidth',1.5,'DisplayName','D_φ');

    grid(dynamicAxes,'on');
    dynamicAxes.FontName = graphFont;
    dynamicAxes.FontSize = 9;
    xlabel(dynamicAxes,char(text.speedAxis),'Interpreter','none');
    ylabel(dynamicAxes,char(text.dynamicFactorAxis),'Interpreter','none');
    dynamicAxes.Title.String = char(text.dynamicFactor);
    dynamicAxes.Title.Interpreter = 'none';
    xlim(dynamicAxes,[0,vmax]);

    % Add headroom and preserve the negative part of any visible curve.
    dynamicSpan = max(1,dynamicMaximum-dynamicMinimum);
    lowerLimit = 0;
    if dynamicMinimum<0
        lowerLimit = dynamicMinimum-0.05*dynamicSpan;
    end
    ylim(dynamicAxes,[lowerLimit,dynamicMaximum+0.10*dynamicSpan]);
    legend(dynamicAxes,'Location','southoutside','NumColumns',2, ...
        'Interpreter','none','FontName',graphFont,'FontSize',8);

    dynamicFile = string(tempname) + ".png";
    exportgraphics(dynamicFigure,char(dynamicFile),'Resolution',200);
    dynamicImageCleanup = onCleanup(@() delete(char(dynamicFile)));
    clear dynamicFigureCleanup
    dynamicImage = Image(char(dynamicFile));
    dynamicImage.Style = {Width('16cm')};
    paragraph = Paragraph(dynamicImage);
    paragraph.Style = {HAlign('center'),KeepWithNext(true)};
    append(document,paragraph);
    caption = Paragraph(char(text.figure + " " + string(7+double(design.HasEconomyGear)) + ...
        "  " + text.dynamicFactor));
    caption.Style = {family,FontSize('9pt'),HAlign('center')};
    append(document,caption);

    %% Section 2.9. Acceleration characteristics
    assert(isfield(data,'Acceleration90') && height(data.Acceleration90)==1 && ...
        data.Acceleration90.GearboxCandidateID==main.GearboxCandidateID, ...
        'Pass the selected gearbox row in reportData.Acceleration90.');
    run90 = data.Acceleration90;
    shiftLog = run90.ShiftLog{1};
    assert(abs(run90.TargetSpeed_kmh-0.9*vmax)<=1e-8*max(1,vmax), ...
        'The shift log must belong to this design acceleration to 0.9 Vmax.');

    append(document,PageBreak());
    heading = Heading2(char("2.9  " + text.accelerationCharacteristics));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);
    addEquations([ ...
        "J_Σ = 4 × J_k";
        "δ_i = 1 + (J_e × i_tr,i^2 × η_tr,i + J_Σ) × g / (r_k^2 × G_a)";
        "j_a = (D − f) × g / (100 × δ_i)"]);

    %% Adhesion-limited maximum acceleration
    label = Paragraph(char(text.accelerationAdhesionNote));
    label.Style = {family,FontSize('10pt'),KeepWithNext(true)};
    append(document,label);
    assert(isfield(layout,'accelerationLimit_mps2'), ...
        'Regenerate reportData after adding the acceleration limiter in AEOU.mlx.');
    adhesionAcceleration = layout.accelerationLimit_mps2;
    validateattributes(adhesionAcceleration,'numeric',{'scalar','real','finite','nonnegative'});
    switch string(layout.driveType)
        case "FWD"
            limitFormula = "j_φ = L_2 × g × φ / (L + h_g × φ)";
        case "RWD"
            limitFormula = "j_φ = L_1 × g × φ / (L − h_g × φ)";
        case "AWD"
            limitFormula = "j_φ = g × φ";
        otherwise
            error('AEOU:UnsupportedReportDrive','Unsupported report drive type.');
    end
    addEquations(limitFormula + " = " + number(adhesionAcceleration) + " m/s^2");

    %% Per-gear tables, using the acceleration values already calculated by AEOU
    accelerationColumns = ["RotatingMassFactor","Acceleration_mps2", ...
        "InverseAcceleration_s2pm"];
    for gearIndex = 1:numel(tractionGears)
        t = tractionGears{gearIndex};
        assert(all(ismember(accelerationColumns,string(t.Properties.VariableNames))), ...
            'Pass the complete stored acceleration columns from AEOU.mlx.');
        assert(all(t.Acceleration_mps2<=adhesionAcceleration+1e-9*max(1,adhesionAcceleration)), ...
            'Acceleration data exceed the drive limit. Rebuild the AEOU results.');
        addTractionTable(text.accelerationCharacteristics + " — " + tractionNames(gearIndex), ...
            [text.speedAxis,"D, %","f, %","δ","j_a, m/s²","1/j_a, s²/m"], ...
            [t.Speed_kmh,t.DynamicFactor_pct,t.RollingResistance_pct, ...
            t.RotatingMassFactor,t.Acceleration_mps2,t.InverseAcceleration_s2pm]);
    end

    %% Constant launch approximation and recorded gear shifts
    firstGear = tractionGears{1};
    launchSpeed = firstGear.Speed_kmh(1);
    launchAcceleration = firstGear.Acceleration_mps2(1);
    assert(isfinite(launchAcceleration) && launchAcceleration>0, ...
        'The selected design must have positive first-row launch acceleration.');
    addTable(text.launchApproximation,[ ...
        text.minimumFirstGearSpeed,number(launchSpeed);
        text.launchAcceleration,number(launchAcceleration)]);
    note = Paragraph(char(text.launchNote));
    note.Style = {family,FontSize('10pt')};
    append(document,note);

    heading = Heading2(char(text.gearShiftMoments));
    heading.Style = {family,FontSize('12pt'),Bold(true),KeepWithNext(true)};
    append(document,heading);
    targetEquation = Paragraph();
    targetEquation.Style = {family,FontSize('10pt'),KeepWithNext(true)};
    append(targetEquation,RawText(char(aeouEquationMarkup( ...
        "V_target = 0.9 × V_max = " + number(run90.TargetSpeed_kmh) + " km/h")),'docx'));
    append(document,targetEquation);
    if ~run90.AccelerationTargetReached
        note = Paragraph(char(text.shiftRunIncomplete));
        note.Style = {family,FontSize('10pt'),KeepWithNext(true)};
        append(document,note);
    end
    if isempty(shiftLog)
        note = Paragraph(char(text.noRecordedShifts));
        note.Style = {family,FontSize('10pt')};
        append(document,note);
    else
        addTractionTable(text.recordedShifts, ...
            [text.fromGear,text.toGear,text.shiftStartSpeed,text.shiftEndSpeed, ...
            text.shiftStartTime,text.shiftDuration], ...
            [shiftLog.FromGear,shiftLog.ToGear,shiftLog.StartSpeed_kmh, ...
            shiftLog.EndSpeed_kmh,shiftLog.StartTime_s,shiftLog.Duration_s]);
    end

    %% Acceleration graph and the constant launch segment
    append(document,PageBreak());
    accelerationFigure = figure('Visible','off','Color','w', ...
        'Units','centimeters','Position',[2,2,16,11]);
    accelerationFigureCleanup = onCleanup(@() close(accelerationFigure));
    accelerationAxes = axes('Parent',accelerationFigure);
    hold(accelerationAxes,'on');
    accelerationMinimum = 0;
    accelerationMaximum = launchAcceleration;
    for gearIndex = 1:numel(tractionGears)
        t = tractionGears{gearIndex};
        v = t.Speed_kmh;
        a = t.Acceleration_mps2;
        if numel(v)>1
            query = unique([v;linspace(v(1),v(end),200)']);
            curveA = interp1(v,a,query,'pchip');
        else
            query = v;
            curveA = a;
        end
        accelerationLine = plot(accelerationAxes,query,curveA,'LineWidth',1.3, ...
            'DisplayName',char(tractionNames(gearIndex)));
        plot(accelerationAxes,v,a,'o','Color',accelerationLine.Color,'MarkerSize',3, ...
            'HandleVisibility','off');
        visible = query<=vmax;
        if any(visible)
            accelerationMinimum = min(accelerationMinimum,min(curveA(visible)));
            accelerationMaximum = max(accelerationMaximum,max(curveA(visible)));
        end
    end
    plot(accelerationAxes,[0,launchSpeed],[launchAcceleration,launchAcceleration], ...
        'k--','LineWidth',1.2,'DisplayName',char(text.launchApproximation));
    grid(accelerationAxes,'on');
    accelerationAxes.FontName = graphFont;
    accelerationAxes.FontSize = 9;
    xlabel(accelerationAxes,char(text.speedAxis),'Interpreter','none');
    ylabel(accelerationAxes,char(text.accelerationAxis),'Interpreter','none');
    accelerationAxes.Title.String = char(text.accelerationCharacteristics);
    accelerationAxes.Title.Interpreter = 'none';
    xlim(accelerationAxes,[0,vmax]);
    accelerationSpan = max(0.1,accelerationMaximum-accelerationMinimum);
    lowerLimit = 0;
    if accelerationMinimum<0
        lowerLimit = accelerationMinimum-0.05*accelerationSpan;
    end
    ylim(accelerationAxes,[lowerLimit,accelerationMaximum+0.10*accelerationSpan]);
    legend(accelerationAxes,'Location','southoutside','NumColumns',2, ...
        'Interpreter','none','FontName',graphFont,'FontSize',8);
    accelerationFile = string(tempname) + ".png";
    exportgraphics(accelerationFigure,char(accelerationFile),'Resolution',200);
    accelerationImageCleanup = onCleanup(@() delete(char(accelerationFile)));
    clear accelerationFigureCleanup
    accelerationImage = Image(char(accelerationFile));
    accelerationImage.Style = {Width('16cm')};
    paragraph = Paragraph(accelerationImage);
    paragraph.Style = {HAlign('center'),KeepWithNext(true)};
    append(document,paragraph);
    caption = Paragraph(char(text.figure + " " + string(8+double(design.HasEconomyGear)) + ...
        "  " + text.accelerationCharacteristics));
    caption.Style = {family,FontSize('9pt'),HAlign('center')};
    append(document,caption);

    %% Section 2.10. Inverse acceleration characteristics
    append(document,PageBreak());
    heading = Heading2(char("2.10  " + text.inverseAcceleration));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);
    addEquations("1/j_a");
    note = Paragraph(char(text.inverseAccelerationNote));
    note.Style = {family,FontSize('10pt')};
    append(document,note);

    inverseSpeedLimit = 0.9*vmax;

    inverseFigure = figure('Visible','off','Color','w', ...
        'Units','centimeters','Position',[2,2,16,11]);
    inverseFigureCleanup = onCleanup(@() close(inverseFigure));
    inverseAxes = axes('Parent',inverseFigure);
    hold(inverseAxes,'on');
    inverseMinimum = 0;
    inverseMaximum = 1/launchAcceleration;

    % Follow the reference: plot the main gears used in the acceleration run.
    for gearIndex = 1:main.GearCount
        t = tractionGears{gearIndex};
        [query,inverseCurve] = aeouInverseAccelerationCurve( ...
            t.Speed_kmh,t.Acceleration_mps2,inverseSpeedLimit);
        if isempty(query)
            continue
        end
        inverseLine = plot(inverseAxes,query,inverseCurve,'LineWidth',1.3, ...
            'DisplayName',char(tractionNames(gearIndex)));
        visible = t.Speed_kmh<=inverseSpeedLimit & ...
            isfinite(t.InverseAcceleration_s2pm);
        samples = t.InverseAcceleration_s2pm(visible);
        plot(inverseAxes,t.Speed_kmh(visible),samples,'o', ...
            'Color',inverseLine.Color,'MarkerSize',3,'HandleVisibility','off');
        % Determine axis limits from values inside the displayed speed range.
        finiteValues = [samples; inverseCurve(isfinite(inverseCurve))];
        if ~isempty(finiteValues)
            inverseMinimum = min(inverseMinimum,min(finiteValues));
            inverseMaximum = max(inverseMaximum,max(finiteValues));
        end
    end
    plot(inverseAxes,[0,launchSpeed],[1,1]/launchAcceleration,'k--', ...
        'LineWidth',1.2,'DisplayName',char(text.launchApproximation));
    grid(inverseAxes,'on');
    inverseAxes.FontName = graphFont;
    inverseAxes.FontSize = 9;
    xlabel(inverseAxes,char(text.speedAxis),'Interpreter','none');
    ylabel(inverseAxes,char(text.inverseAccelerationAxis),'Interpreter','none');
    inverseAxes.Title.String = char(text.inverseAcceleration);
    inverseAxes.Title.Interpreter = 'none';
    xlim(inverseAxes,[0,inverseSpeedLimit]);
    inverseSpan = max(0.1,inverseMaximum-inverseMinimum);
    lowerLimit = 0;
    if inverseMinimum<0
        lowerLimit = inverseMinimum-0.05*inverseSpan;
    end
    ylim(inverseAxes,[lowerLimit,inverseMaximum]);
    legend(inverseAxes,'Location','southoutside','NumColumns',2, ...
        'Interpreter','none','FontName',graphFont,'FontSize',8);
    inverseFile = string(tempname) + ".png";
    exportgraphics(inverseFigure,char(inverseFile),'Resolution',200);
    inverseImageCleanup = onCleanup(@() delete(char(inverseFile)));
    clear inverseFigureCleanup
    inverseImage = Image(char(inverseFile));
    inverseImage.Style = {Width('16cm')};
    paragraph = Paragraph(inverseImage);
    paragraph.Style = {HAlign('center'),KeepWithNext(true)};
    append(document,paragraph);
    caption = Paragraph(char(text.figure + " " + string(9+double(design.HasEconomyGear)) + ...
        "  " + text.inverseAcceleration));
    caption.Style = {family,FontSize('9pt'),HAlign('center')};
    append(document,caption);

    %% Section 2.11. Acceleration to 0.9 Vmax
    append(document,PageBreak());
    heading = Heading2(char("2.11  " + text.accelerationRun));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);
    runEquations = aeouAccelerationRunEquationMarkup(number(0.9));
    for runEquationIndex = 1:numel(runEquations)
        runEquation = Paragraph();
        runEquation.Style = {family,FontSize('10pt'), ...
            OuterMargin('0pt','0pt','2pt','4pt')};
        append(runEquation,RawText(char(runEquations(runEquationIndex)),'docx'));
        append(document,runEquation);
    end
    note = Paragraph(char(text.accelerationRunNote));
    note.Style = {family,FontSize('10pt')};
    append(document,note);
    addTable(text.accelerationRunResults,[ ...
        text.targetSpeed,number(run90.TargetSpeed_kmh);
        text.timeToTarget,number(run90.TimeTo90Vmax_s);
        text.distanceToTarget,number(run90.DistanceTo90Vmax_m)]);

    if run90.AccelerationTargetReached
        assert(isfield(data,'AccelerationGearData') && ...
            iscell(data.AccelerationGearData) && ...
            numel(data.AccelerationGearData)==main.GearCount, ...
            'Pass accelerationGears in reportData.AccelerationGearData.');
        runTrace = aeouAccelerationTrace(data.AccelerationGearData,run90, ...
            vehicle,road,constants,main.KinematicRadius_m,4*tire.WheelInertia_kgm2);
        for gearIndex = 1:max(runTrace.Gear)
            powered = runTrace.Gear==gearIndex & runTrace.Phase~=3;
            t = runTrace(powered,:);
            source = data.AccelerationGearData{gearIndex};
            speedLabels = strings(height(t),1);
            for point = 1:height(t)
                pointSpeed = t.Speed_kmh(point);
                speedLabels(point) = number(pointSpeed);
                tolerance = 1e-8*max(1,abs(pointSpeed));
                regular = abs(pointSpeed-2.5*round(pointSpeed/2.5))<=tolerance;
                if point==1 || point==height(t) || regular
                    continue
                end
                reason = "";
                if gearIndex==1 && abs(pointSpeed-launchSpeed)<=tolerance
                    reason = text.clutchReleaseEnd;
                else
                    rpmRow = find(abs(source.Speed_kmh-pointSpeed)<=tolerance,1);
                    if ~isempty(rpmRow)
                        reason = number(source.RPM(rpmRow)) + " " + text.rpmUnit;
                    end
                end
                if strlength(reason)>0
                    speedLabels(point) = speedLabels(point) + " (" + reason + ")";
                end
            end
            addTractionTable(text.accelerationRun + " — " + ...
                text.gear + " " + string(gearIndex), ...
                [text.speedAxis,"j_a, m/s²","1/j_a, s²/m", ...
                text.timeAxis,text.distanceAxis], ...
                [t.Speed_kmh,t.Acceleration_mps2,t.InverseAcceleration_s2pm, ...
                t.Time_s,t.Distance_m],speedLabels);
            shifting = runTrace.Gear==gearIndex & runTrace.Phase==3;
            if any(shifting)
                t = runTrace(shifting,:);
                addTractionTable(text.shiftInterval + " " + string(gearIndex) + ...
                    " → " + string(gearIndex+1), ...
                    [text.speedAxis,text.timeAxis,text.distanceAxis], ...
                    [t.Speed_kmh,t.Time_s,t.Distance_m]);
            end
        end
        append(document,PageBreak());
        runTimeImageCleanup = addRunPlot(runTrace,runTrace.Time_s, ...
            text.timeAxis,text.accelerationTimeGraph,10+double(design.HasEconomyGear)); %#ok<NASGU>
        runDistanceImageCleanup = addRunPlot(runTrace,runTrace.Distance_m, ...
            text.distanceAxis,text.accelerationDistanceGraph,11+double(design.HasEconomyGear)); %#ok<NASGU>
    else
        note = Paragraph(char(text.accelerationRunUnavailable));
        note.Style = {family,FontSize('10pt')};
        append(document,note);
    end

    %% Section 2.12. Vehicle power balance
    append(document,PageBreak());
    heading = Heading2(char("2.12  " + text.powerBalanceGraph));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);
    addEquations([ ...
        "N_k,i = N_e × η_tr,i";
        "V_a = 0.377 × n_e × r_k / (i₀ × i_i × i_tc,H)"]);
    note = Paragraph(char(text.gearPowerBalanceNote));
    note.Style = {family,FontSize('10pt')};
    append(document,note);

    %% Main gears and the selected economy gear
    powerRatios = reshape(main.GearRatios{1},1,[]);
    powerEfficiencies = repmat(layout.etaTransmissionFirstHigh,size(powerRatios));
    if layout.gearboxShafts==3
        powerEfficiencies(abs(powerRatios-1)<=1e-9) = layout.etaTransmissionHighest;
    end
    if design.HasEconomyGear
        powerRatios(end+1) = data.Economy.EconomyGearRatio;
        powerEfficiencies(end+1) = data.Economy.EtaTransmissionEconomy;
    end
    validateattributes(powerEfficiencies,'numeric',{'finite','positive','<=',1});
    powerTables = cell(1,numel(powerRatios));
    for gearIndex = 1:numel(powerRatios)
        totalPowerRatio = powerRatios(gearIndex)*main.FinalDriveRatio*main.TransferCaseRatioHigh;
        gearSpeed = 0.377*external.RPM*main.KinematicRadius_m/totalPowerRatio;
        gearWheelPower = external.Power_kW*powerEfficiencies(gearIndex);
        powerTables{gearIndex} = table(external.RPM,torque,external.Power_kW, ...
            gearWheelPower,gearSpeed,'VariableNames', ...
            {'RPM','Torque_Nm','EnginePower_kW','WheelPower_kW','Speed_kmh'});
        addTractionTable(text.powerBalanceGraph + " — " + tractionNames(gearIndex), ...
            ["n_e, "+text.rpmUnit,"M_e, N·m","N_e, kW","N_k, kW",text.speedAxis], ...
            [external.RPM,torque,external.Power_kW,gearWheelPower,gearSpeed]);
    end

    %% One graph: wheel power in each gear and road resistance power
    append(document,PageBreak());
    gearPowerFigure = figure('Visible','off','Color','w', ...
        'Units','centimeters','Position',[2,2,16,12]);
    gearPowerFigureCleanup = onCleanup(@() close(gearPowerFigure));
    gearPowerAxes = axes('Parent',gearPowerFigure);
    hold(gearPowerAxes,'on');
    roadWheelPower = reportRoadPower(linspace(0,vmax,400)',1);
    powerPeak = max(roadWheelPower(:,6));
    powerMethod = 'pchip';
    if height(external)==2
        powerMethod = 'linear';
    elseif height(external)==3
        powerMethod = 'spline';
    end
    for gearIndex = 1:numel(powerTables)
        t = powerTables{gearIndex};
        powerQuery = unique([t.Speed_kmh;linspace(t.Speed_kmh(1),t.Speed_kmh(end),300)']);
        powerCurve = interp1(t.Speed_kmh,t.WheelPower_kW,powerQuery,powerMethod);
        powerLine = plot(gearPowerAxes,powerQuery,powerCurve,'LineWidth',1.3, ...
            'DisplayName',char("N_k — " + tractionNames(gearIndex)));
        plot(gearPowerAxes,t.Speed_kmh,t.WheelPower_kW,'o', ...
            'Color',powerLine.Color,'MarkerSize',3,'HandleVisibility','off');
        visible = powerQuery<=vmax;
        if any(visible)
            powerPeak = max(powerPeak,max(powerCurve(visible)));
        end
    end
    plot(gearPowerAxes,roadWheelPower(:,1),roadWheelPower(:,4),'--', ...
        'Color',[.35,.35,.35],'LineWidth',1.2, ...
        'DisplayName',char(text.rollingWheelPowerLegend));
    plot(gearPowerAxes,roadWheelPower(:,1),roadWheelPower(:,5),':', ...
        'Color',[.15,.15,.15],'LineWidth',1.4, ...
        'DisplayName',char(text.aeroWheelPowerLegend));
    plot(gearPowerAxes,roadWheelPower(:,1),roadWheelPower(:,6),'k-', ...
        'LineWidth',1.6,'DisplayName',char(text.totalWheelPowerLegend));
    grid(gearPowerAxes,'on');
    gearPowerAxes.FontName = graphFont;
    gearPowerAxes.FontSize = 9;
    xlabel(gearPowerAxes,char(text.speedAxis),'Interpreter','none');
    ylabel(gearPowerAxes,char(text.powerAxis),'Interpreter','none');
    gearPowerAxes.Title.String = char(text.powerBalanceGraph);
    gearPowerAxes.Title.Interpreter = 'none';
    xlim(gearPowerAxes,[0,vmax]);
    ylim(gearPowerAxes,[0,1.10*max(1,powerPeak)]);
    legend(gearPowerAxes,'Location','southoutside','NumColumns',2, ...
        'Interpreter','none','FontName',graphFont,'FontSize',8);
    gearPowerFile = string(tempname) + ".png";
    exportgraphics(gearPowerFigure,char(gearPowerFile),'Resolution',200);
    gearPowerImageCleanup = onCleanup(@() delete(char(gearPowerFile)));
    clear gearPowerFigureCleanup
    gearPowerImage = Image(char(gearPowerFile));
    gearPowerImage.Style = {Width('16cm')};
    paragraph = Paragraph(gearPowerImage);
    paragraph.Style = {HAlign('center'),KeepWithNext(true)};
    append(document,paragraph);
    caption = Paragraph(char(text.figure + " " + string(12+double(design.HasEconomyGear)) + ...
        "  " + text.powerBalanceGraph));
    caption.Style = {family,FontSize('9pt'),HAlign('center')};
    append(document,caption);

    %% Section 2.13. Vehicle fuel efficiency
    append(document,PageBreak());
    heading = Heading2(char("2.13  " + text.vehicleFuelEfficiency));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);
    reportFuelDensity = 0.73; % kg/L, as in AEOU.mlx
    addEquations(["Q_s = g_e × N_Σ / (10 × ρ_t × η_tr × V_a)";
        "ρ_t = " + number(reportFuelDensity) + " kg/L"]);
    note = Paragraph(char(text.vehicleFuelNote));
    note.Style = {family,FontSize('10pt')};
    append(document,note);

    % The economy gear, when selected, is the last entry in powerRatios.
    fuelGears = max(1,main.GearCount-1):main.GearCount;
    fuelRoads = [repmat(road.f0Asphalt,size(fuelGears)), ...
        repmat(road.f0Soil,size(fuelGears))];
    fuelSurfaces = [repmat(text.asphalt,size(fuelGears)), ...
        repmat(text.soil,size(fuelGears))];
    fuelGears = [fuelGears,fuelGears];
    if design.HasEconomyGear
        fuelGears(end+1) = numel(powerRatios);
        fuelRoads(end+1) = road.f0Asphalt;
        fuelSurfaces(end+1) = text.asphalt;
    end

    % Use the original fine grid to locate each valid fuel range.
    fuelRPM = unique([loadRPM;linspace(loadRPM(1),loadRPM(end),300)']);
    [~,fuelTableRows] = ismember(loadRPM,fuelRPM);
    fuelEnginePower = interp1(external.RPM,external.Power_kW, ...
        fuelRPM,powerMethod,NaN);
    fuelHeaders = ["n_e, " + text.rpmUnit,text.speedAxis,"N_f, kW", ...
        "N_w, kW","N_Σ, kW","N_e, kW","λ_e, %", ...
        "g_e, g/(kW·h)",text.roadFuelAxis];

    roadFuelFigure = figure('Visible','off','Color','w', ...
        'Units','centimeters','Position',[2,2,16,11]);
    roadFuelFigureCleanup = onCleanup(@() close(roadFuelFigure));
    roadFuelAxes = axes('Parent',roadFuelFigure,'FontName',graphFont,'FontSize',9);
    hold(roadFuelAxes,'on');
    for fuelCase = 1:numel(fuelGears)
        fuelGear = fuelGears(fuelCase);
        fuelEta = powerEfficiencies(fuelGear);
        fuelRatio = powerRatios(fuelGear)*main.FinalDriveRatio*main.TransferCaseRatioHigh;
        fuelSpeed = 0.377*fuelRPM*main.KinematicRadius_m/fuelRatio;
        fuelPower = reportRoadPower(fuelSpeed,fuelEta,fuelRoads(fuelCase));
        fuelLoad = 100*fuelPower(:,7)./fuelEnginePower;
        fuelSpecific = nan(size(fuelRPM));
        validFuelLoad = fuelEnginePower>0 & fuelLoad>0 & fuelLoad<=100+1e-8;
        for fuelPoint = find(validFuelLoad)'
            fuelSpecific(fuelPoint) = aeouReportSpecificFuel( ...
                loadRPM,loadPercent,ge,fuelRPM(fuelPoint),min(fuelLoad(fuelPoint),100));
        end
        roadFuel = fuelSpecific.*fuelPower(:,6)./(10*reportFuelDensity*fuelEta*fuelSpeed);
        fuelName = tractionNames(fuelGear) + " — " + fuelSurfaces(fuelCase);
        fuelValues = [fuelRPM,fuelSpeed,fuelPower(:,4:6),fuelEnginePower, ...
            fuelLoad,fuelSpecific,roadFuel];
        addTractionTable(fuelName,fuelHeaders,fuelValues(fuelTableRows,:));

        finiteFuel = isfinite(roadFuel);
        if any(finiteFuel)
            fuelEdges = diff([false;finiteFuel;false]);
            fuelStarts = find(fuelEdges==1);
            fuelStops = find(fuelEdges==-1)-1;
            % Keep one invalid sample after each range so the curves stay separate.
            fuelGaps = fuelStops(fuelStops<numel(roadFuel))+1;
            fuelAnchors = unique([fuelTableRows;fuelStarts;fuelStops;fuelGaps]);
            [fuelPlotSpeed,fuelPlotValues] = enginePlotCurve( ...
                fuelSpeed(fuelAnchors),roadFuel(fuelAnchors));
            fuelLine = plot(roadFuelAxes,fuelPlotSpeed,fuelPlotValues, ...
                'LineWidth',1.3,'DisplayName',char(fuelName));
            % Show table points and any valid range consisting of a single point.
            fuelMarks = unique([fuelTableRows(finiteFuel(fuelTableRows)); ...
                fuelStarts(fuelStarts==fuelStops)]);
            if ~isempty(fuelMarks)
                plot(roadFuelAxes,fuelSpeed(fuelMarks),roadFuel(fuelMarks),'o', ...
                    'Color',fuelLine.Color,'MarkerSize',3,'HandleVisibility','off');
            end
        end
    end

    if isempty(roadFuelAxes.Children)
        note = Paragraph(char(text.roadFuelUnavailable));
        note.Style = {family,FontSize('10pt')};
        append(document,note);
    else
        grid(roadFuelAxes,'on');
        xlabel(roadFuelAxes,char(text.speedAxis),'Interpreter','none');
        ylabel(roadFuelAxes,char(text.roadFuelAxis),'Interpreter','none');
        roadFuelAxes.Title.String = char(text.vehicleFuelEfficiency);
        roadFuelAxes.Title.Interpreter = 'none';
        legend(roadFuelAxes,'Location','southoutside','NumColumns',2, ...
            'Interpreter','none','FontName',graphFont,'FontSize',8);
        roadFuelFile = string(tempname) + ".png";
        roadFuelImageCleanup = onCleanup(@() delete(char(roadFuelFile)));
        exportgraphics(roadFuelFigure,char(roadFuelFile),'Resolution',200);
        roadFuelImage = Image(char(roadFuelFile));
        roadFuelImage.Style = {Width('16cm')};
        paragraph = Paragraph(roadFuelImage);
        paragraph.Style = {HAlign('center'),KeepWithNext(true)};
        append(document,paragraph);
        caption = Paragraph(char(text.figure + " " + ...
            string(13+double(design.HasEconomyGear)) + "  " + text.vehicleFuelEfficiency));
        caption.Style = {family,FontSize('9pt'),HAlign('center')};
        append(document,caption);
    end
    clear roadFuelFigureCleanup

    %% Section 2.14. Summary table
    append(document,PageBreak());
    heading = Heading2(char("2.14  " + text.summaryTable));
    heading.Style = {family,FontSize('14pt'),Bold(true),Color('#193953')};
    append(document,heading);

    summaryMainGears = tractionGears(1:main.GearCount);
    summaryTopGear = summaryMainGears{end};
    [~,summaryPeakDRow] = max(summaryTopGear.DynamicFactor_pct);
    summaryForceAdhesion = max(cellfun(@(t) max(min(t.TractiveForce_N, ...
        tractionWeight*(road.adhesionCoefficient + ...
        road.f0Asphalt*(1 + road.Af*t.Speed_kmh.^2)))),summaryMainGears));
    summaryAcceleration = max(cellfun(@(t) max(t.Acceleration_mps2),summaryMainGears));

    summarySpeed400 = NaN;
    if isfield(data,'Run400m') && data.Run400m.Reached
        summarySpeed400 = data.Run400m.Speed_kmh;
    end

    summaryFuel = nan(2,1);
    summaryFuelSpeeds = [60;90];
    for kSummary = 1:numel(summaryFuelSpeeds)
        optionSummary = find(abs(requirements.economySpeeds_kmh- ...
            summaryFuelSpeeds(kSummary))<=1e-6,1);
        if ~isempty(optionSummary)
            summaryFuel(kSummary) = design.("Q" + optionSummary + "_Lper100km");
        end
    end

    summaryRows = [ ...
        text.summaryVmax, "Vmax", number(vmax), "km/h";
        text.summaryForceMax, "Fφ", number(adhesionForce), "N";
        text.summaryForceAdhesion, "Fk,φ", number(summaryForceAdhesion), "N";
        text.summaryForceTop, "Fk,top", number(max(summaryTopGear.TractiveForce_N)), "N";
        text.summaryDmax, "Dmax", number(100*design.Dmax), "%";
        text.summaryDtop, "Dtop", number(100*design.Dhigh), "%";
        text.summaryVD, "VD", number(summaryTopGear.Speed_kmh(summaryPeakDRow)), "km/h";
        text.summaryAccelMax, "jmax", number(summaryAcceleration), "m/s²";
        text.summaryAccelTop, "jtop", number(max(summaryTopGear.Acceleration_mps2)), "m/s²";
        text.summaryTime100, "t100", time100, "s";
        text.summaryTime400, "t400", number(design.TimeTo400m_s), "s";
        text.summarySpeed400, "V400", number(summarySpeed400), "km/h";
        text.summaryClimb, "αmax / imax", number(main.MaxClimbAngle_deg) + ...
            " / " + number(100*tand(main.MaxClimbAngle_deg)), "°/%";
        string(sprintf(char(text.summaryFuelAtSpeed),60)), "Qs60", number(summaryFuel(1)), "L/100 km";
        string(sprintf(char(text.summaryFuelAtSpeed),90)), "Qs90", number(summaryFuel(2)), "L/100 km"];

    summaryTable = FormalTable(cellstr([text.parameter,text.summarySymbol, ...
        text.value,text.summaryUnit]),cellstr(summaryRows));
    summaryTable.Width = '100%';
    summaryTable.TableEntriesStyle = {family,FontSize('9pt'),VAlign('middle')};
    summaryTable.Header.Style = {Bold(true),BackgroundColor('#DFEBF2')};
    summaryTable.Border = 'solid';
    summaryTable.BorderColor = '#D8E1E8';
    summaryTable.RowSep = 'solid';
    summaryTable.RowSepColor = '#D8E1E8';
    summaryTable.ColSep = 'solid';
    summaryTable.ColSepColor = '#D8E1E8';
    append(document,summaryTable);

    close(document);
    reportFile = string(document.OutputPath);
    clear cleanup
    clear graphCleanup
    clear engineImageCleanup
    clear economyImageCleanup
    clear tractionImageCleanup
    clear dynamicImageCleanup
    clear accelerationImageCleanup
    clear inverseImageCleanup
    clear runTimeImageCleanup
    clear runDistanceImageCleanup
    clear gearPowerImageCleanup
    clear roadFuelImageCleanup

    function imageCleanup = addRunPlot(trace,values,axisLabel,plotTitle,figureNumber)
        runFigure = figure('Visible','off','Color','w', ...
            'Units','centimeters','Position',[2,2,16,9.5]);
        figureCleanup = onCleanup(@() close(runFigure));
        runAxes = axes('Parent',runFigure);
        plot(runAxes,trace.Speed_kmh,values,'LineWidth',1.4);
        grid(runAxes,'on');
        runAxes.FontName = graphFont;
        runAxes.FontSize = 9;
        xlabel(runAxes,char(text.speedAxis),'Interpreter','none');
        ylabel(runAxes,char(axisLabel),'Interpreter','none');
        runAxes.Title.String = char(plotTitle);
        runAxes.Title.Interpreter = 'none';
        xlim(runAxes,[0,run90.TargetSpeed_kmh]);
        ylim(runAxes,[0,1.05*values(end)]);
        runFile = string(tempname) + ".png";
        exportgraphics(runFigure,char(runFile),'Resolution',200);
        imageCleanup = onCleanup(@() delete(char(runFile)));
        clear figureCleanup
        runImage = Image(char(runFile));
        runImage.Style = {Width('16cm')};
        paragraph = Paragraph(runImage);
        paragraph.Style = {HAlign('center'),KeepWithNext(true)};
        append(document,paragraph);
        caption = Paragraph(char(text.figure + " " + string(figureNumber) + ...
            "  " + plotTitle));
        caption.Style = {family,FontSize('9pt'),HAlign('center')};
        append(document,caption);
    end

    function addTractionTable(tableTitle,headers,values,firstColumnText)
        heading = Heading2(char(tableTitle));
        heading.Style = {family,FontSize('12pt'),Bold(true), ...
            Color('#193953'),KeepWithNext(true)};
        append(document,heading);
        entries = strings(size(values));
        for r = 1:size(values,1)
            for c = 1:size(values,2)
                if isinf(values(r,c))
                    entries(r,c) = "∞";
                    if values(r,c)<0
                        entries(r,c) = "−∞";
                    end
                else
                    entries(r,c) = number(values(r,c));
                end
            end
        end
        if nargin>=4
            entries(:,1) = firstColumnText;
        end
        output = FormalTable(cellstr(headers),cellstr(entries));
        output.Width = '100%';
        output.TableEntriesStyle = {family,FontSize('9pt'),VAlign('middle')};
        output.Header.Style = {Bold(true),BackgroundColor('#DFEBF2')};
        output.Header.Children(1).Style = {KeepWithNext(true)};
        output.Border = 'solid';
        output.BorderColor = '#D8E1E8';
        output.RowSep = 'solid';
        output.RowSepColor = '#D8E1E8';
        output.ColSep = 'solid';
        output.ColSepColor = '#D8E1E8';
        append(document,output);
    end

    function imageCleanup = addEconomyPlot(profileRPM, profilePower, economy)
        economyFigure = figure('Visible','off','Color','w', ...
            'Units','centimeters','Position',[2,2,16,10]);
        economyFigureCleanup = onCleanup(@() close(economyFigure));
        economyAxes = axes('Parent',economyFigure);
        hold(economyAxes,'on');
        plot(economyAxes,rpm,available,'LineWidth',1.4, ...
            'DisplayName','N_e');
        profileQuery = unique([profileRPM;linspace(profileRPM(1),profileRPM(end),300)']);
        plot(economyAxes,profileQuery,pchip(profileRPM,profilePower,profileQuery), ...
            'LineWidth',1.4,'DisplayName','N_ec');
        plot(economyAxes,profileRPM,profilePower,'o','HandleVisibility','off');
        plot(economyAxes,economy.EconomyRPM,economy.RequiredEnginePower_kW, ...
            'ks','MarkerFaceColor','k','DisplayName','(n_ec, N_req,ec)');
        grid(economyAxes,'on');
        economyAxes.FontName = graphFont;
        economyAxes.FontSize = 9;
        xlabel(economyAxes,char(text.rpmAxis),'Interpreter','none');
        ylabel(economyAxes,char(text.powerAxis),'Interpreter','none');
        economyAxes.Title.String = char(text.economyProfile);
        economyAxes.Title.Interpreter = 'none';
        ylim(economyAxes,[0,1.10*max([available;profilePower])]);
        legend(economyAxes,'Location','best','Interpreter','none','FontName',graphFont);
        economyFile = string(tempname) + ".png";
        exportgraphics(economyFigure,char(economyFile),'Resolution',200);
        imageCleanup = onCleanup(@() delete(char(economyFile)));
        image = Image(char(economyFile));
        image.Style = {Width('16cm')};
        paragraph = Paragraph(image);
        paragraph.Style = {HAlign('center'),KeepWithNext(true)};
        append(document,paragraph);
        caption = Paragraph(char(text.figure + " 6  " + text.economyProfile));
        caption.Style = {family,FontSize('9pt'),HAlign('center')};
        append(document,caption);
        clear economyFigureCleanup
    end

    function addEngineTable(tableTitle, headers, values)
        % Continue wide maps in parts, retaining RPM and a grouped units heading.
        for first = 2:6:size(values,2)
            columns = [1,first:min(first+5,size(values,2))];
            heading = Heading2(char(tableTitle));
            heading.Style = {family,FontSize('12pt'),Bold(true)};
            append(document,heading);
            entries = strings(size(values,1),numel(columns));
            for r = 1:size(values,1)
                for c = 1:numel(columns)
                    entries(r,c) = number(values(r,columns(c)));
                end
            end
            output = FormalTable(cellstr(entries));
            topRow = TableRow();
            rpmEntry = TableEntry(char(headers(1)));
            rpmEntry.RowSpan = 2;
            append(topRow,rpmEntry);
            unitEntry = TableEntry('g_e, g/(kW·h)');
            unitEntry.ColSpan = numel(columns)-1;
            append(topRow,unitEntry);
            append(output.Header,topRow);
            loadRow = TableRow();
            for c = 2:numel(columns)
                append(loadRow,TableEntry(char(headers(columns(c)))));
            end
            append(output.Header,loadRow);
            output.Width = '100%';
            output.TableEntriesStyle = {family,FontSize('9pt'),VAlign('middle')};
            output.Header.Style = {Bold(true),BackgroundColor('#DFEBF2')};
            output.Border = 'solid';
            output.BorderColor = '#D8E1E8';
            output.RowSep = 'solid';
            output.RowSepColor = '#D8E1E8';
            output.ColSep = 'solid';
            output.ColSepColor = '#D8E1E8';
            append(document,output);
        end
    end

    function [query, values] = enginePlotCurve(x, y)
        x = x(:);
        y = y(:);
        assert(numel(x) == numel(y), 'Plot coordinates must have equal lengths.');
        valid = isfinite(x) & isfinite(y);
        edges = diff([false;valid;false]);
        starts = find(edges == 1);
        stops = find(edges == -1) - 1;
        queryParts = cell(numel(starts),1);
        valueParts = queryParts;
        for segment = 1:numel(starts)
            rows = starts(segment):stops(segment);
            xs = x(rows);
            ys = y(rows);
            assert(all(diff(xs) > 0), 'Plot coordinates must be strictly increasing.');
            if isscalar(xs)
                xq = xs;
                yq = ys;
            else
                method = 'pchip';
                if numel(xs) == 2
                    method = 'linear';
                end
                xq = unique([xs;linspace(xs(1),xs(end),200)']);
                yq = interp1(xs,ys,xq,method);
            end
            queryParts{segment} = [xq;NaN];
            valueParts{segment} = [yq;NaN];
        end
        query = vertcat(queryParts{:});
        values = vertcat(valueParts{:});
    end

    function imageCleanup = addEngineSpeedPlot(x, y, pointX, pointY)
        speedFigure = figure('Visible','off','Color','w', ...
            'Units','centimeters','Position',[2,2,16,11]);
        speedFigureCleanup = onCleanup(@() close(speedFigure));
        position = [.24,.16,.52,.65];
        colors = [0,.447,.741; .85,.1,.1; .494,.184,.556; .2,.55,.2];
        labels = ["N_e, kW", "M_e, N·m", "g_e, g/(kW·h)", "G_t, kg/h"];
        peaks = ones(1,4);
        shown = false(1,4);
        axesList = gobjects(1,4);
        for k = 1:4
            finite = isfinite(y{k});
            shown(k) = any(finite) && max(y{k}(finite)) > 0;
            if shown(k)
                peaks(k) = max(y{k}(finite));
            end
            axesList(k) = axes('Parent',speedFigure,'Position',position, ...
                'Color','none','Box','off','FontName',graphFont,'FontSize',8);
            hold(axesList(k),'on');
            plot(axesList(k),x{k},y{k},'-','Color',colors(k,:),'LineWidth',1.4);
            plot(axesList(k),pointX{k},pointY{k},'o', ...
                'Color',colors(k,:),'MarkerSize',3,'HandleVisibility','off');
            if k <= 2
                ylim(axesList(k),[0,1.10*peaks(k)]);
            else
                ylim(axesList(k),[0,2*peaks(k)]);
                axesList(k).Visible = 'off';
            end
        end
        limits = [external.RPM(1),external.RPM(end)];
        limits = limits + [-1,1]*.02*diff(limits);
        set(axesList,'XLim',limits);
        axesList(1).YAxisLocation = 'right';
        axesList(1).YColor = colors(1,:);
        axesList(1).XGrid = 'on';
        axesList(1).YGrid = 'on';
        xlabel(axesList(1),char(text.rpmAxis),'Interpreter','none');
        ylabel(axesList(1),char(labels(1)),'Interpreter','none');
        axesList(2).XColor = 'none';
        axesList(2).XTick = [];
        axesList(2).YColor = colors(2,:);
        ylabel(axesList(2),char(labels(2)),'Interpreter','none');

        % Fuel scales occupy the lower half while retaining physical units.
        sidePositions = [.84,.16,.06,.325; .08,.16,.08,.325];
        for k = 3:4
            if ~shown(k), continue; end
            side = axes('Parent',speedFigure,'Position',sidePositions(k-2,:), ...
                'Color','none','Box','off','XColor','none','XTick',[], ...
                'YLim',[0,peaks(k)],'YColor',colors(k,:), ...
                'FontName',graphFont,'FontSize',8);
            if k == 3, side.YAxisLocation = 'right'; end
            ylabel(side,char(labels(k)),'Interpreter','none');
        end
        proxies = gobjects(1,nnz(shown));
        next = 0;
        for k = find(shown)
            next = next + 1;
            proxies(next) = plot(axesList(1),NaN,NaN,'-', ...
                'Color',colors(k,:),'LineWidth',1.4);
        end
        legend(axesList(1),proxies,cellstr(labels(shown)), ...
            'Interpreter','none','FontName',graphFont,'FontSize',8, ...
            'Orientation','horizontal','Units','normalized', ...
            'Position',[.18,.86,.66,.05]);
        set(axesList,'Position',position);
        sgtitle(speedFigure,char(text.engineSpeedGraph), ...
            'FontName',graphFont,'FontSize',11,'FontWeight','bold', ...
            'Interpreter','none');
        speedFile = string(tempname) + ".png";
        exportgraphics(speedFigure,char(speedFile),'Resolution',200);
        imageCleanup = onCleanup(@() delete(char(speedFile)));
        picture = Image(char(speedFile));
        picture.Style = {Width('16cm')};
        paragraph = Paragraph(picture);
        paragraph.Style = {HAlign('center'), KeepWithNext(true), ...
            OuterMargin('0pt','0pt','6pt','0pt')};
        append(document,paragraph);
        caption = Paragraph(char(text.figure + " 3  " + text.engineSpeedGraph));
        caption.Style = {family,FontSize('9pt'),HAlign('center')};
        append(document,caption);
        clear speedFigureCleanup
    end

    function imageCleanup = addEnginePlot(x, y, names, xLabel, yLabel, plotTitle, figureNumber)
        engineFigure = figure('Visible','off','Color','w', ...
            'Units','centimeters','Position',[2,2,16,10]);
        engineFigureCleanup = onCleanup(@() close(engineFigure));
        engineAxes = axes('Parent',engineFigure);
        hold(engineAxes,'on');
        enginePeak = 0;
        for k = 1:numel(x)
            if ~any(isfinite(x{k}) & isfinite(y{k}))
                continue
            end
            finite = isfinite(x{k}) & isfinite(y{k});
            enginePeak = max(enginePeak,max(y{k}(finite)));
            [smoothX,smoothY] = enginePlotCurve(x{k},y{k});
            engineLine = plot(engineAxes,smoothX,smoothY,'-','LineWidth',1.3, ...
                'DisplayName',char(names(k)));
            plot(engineAxes,x{k},y{k},'o','Color',engineLine.Color, ...
                'MarkerSize',4,'HandleVisibility','off');
        end
        grid(engineAxes,'on');
        xlim(engineAxes,[0,100]);
        ylim(engineAxes,[0,max(1e-6,1.10*enginePeak)]);
        engineAxes.FontName = graphFont;
        engineAxes.FontSize = 9;
        xlabel(engineAxes,char(xLabel),'Interpreter','none');
        ylabel(engineAxes,char(yLabel),'Interpreter','none');
        engineAxes.Title.String = char(plotTitle);
        engineAxes.Title.Interpreter = 'none';
        legend(engineAxes,'Location','best','Interpreter','none','FontName',graphFont);
        imageFile = string(tempname) + ".png";
        exportgraphics(engineFigure,char(imageFile),'Resolution',200);
        imageCleanup = onCleanup(@() delete(char(imageFile)));
        picture = Image(char(imageFile));
        picture.Style = {Width('16cm')};
        paragraph = Paragraph(picture);
        paragraph.Style = {HAlign('center'), KeepWithNext(true), ...
            OuterMargin('0pt','0pt','6pt','0pt')};
        append(document, paragraph);
        caption = Paragraph(char(text.figure + " " + string(figureNumber) + "  " + plotTitle));
        caption.Style = {family, FontSize('9pt'), HAlign('center')};
        append(document, caption);
        clear engineFigureCleanup
    end

    function addEquations(equations)
        for equationIndex = 1:numel(equations)
            equation = Paragraph();
            equation.Style = {family,FontSize('10pt'), ...
                OuterMargin('0pt','0pt','2pt','4pt')};
            append(equation,RawText(char(aeouEquationMarkup(equations(equationIndex))),'docx'));
            append(document,equation);
        end
    end

    function values = reportRoadPower(speed_kmh, efficiency, f0)
        if nargin<3
            f0 = road.f0Asphalt;
        end
        speed_kmh = speed_kmh(:);
        speed_mps = speed_kmh / 3.6;
        rolling = vehicle.derived.grossWeight_N * f0 .* ...
            (1 + road.Af .* speed_kmh.^2);
        aero = 0.5 * constants.airDensity_kgm3 * ...
            vehicle.fixed.dragCoefficient * vehicle.derived.frontalArea_m2 .* speed_mps.^2;
        rollingPower = rolling .* speed_mps / 1000;
        aeroPower = aero .* speed_mps / 1000;
        wheelPower = rollingPower + aeroPower;
        values = [speed_kmh, rolling, aero, rollingPower, aeroPower, ...
            wheelPower, wheelPower / efficiency];
    end

    function value = number(value)
        if ~isfinite(value)
            value = text.unavailable;
            return
        end
        value = string(sprintf('%.6g', value));
        if ismember(language, ["ru", "de"])
            value = replace(value, ".", ",");
        end
    end

    function addTable(title, values)
        heading = Heading2(char(title));
        heading.Style = {family, FontSize('12pt'), Bold(true)};
        append(document, heading);
        output = FormalTable(cellstr([text.parameter, text.value]), cellstr(values));
        output.Width = '100%';
        output.TableEntriesStyle = {family, FontSize('10pt'), VAlign('middle')};
        output.Header.Style = {Bold(true), BackgroundColor('#DFEBF2')};
        output.Border = 'solid';
        output.BorderColor = '#D8E1E8';
        output.RowSep = 'solid';
        output.RowSepColor = '#D8E1E8';
        append(document, output);
    end

end

function aeouCloseInitialDataReport(document)
    if strcmp(document.OpenStatus, 'open')
        close(document);
    end
end

function text = aeouInitialDataText(language)
% Columns follow the UI language codes ru, en, zh, de, ja.
    languages = ["ru", "en", "zh", "de", "ja"];
    column = find(languages == language, 1);
    assert(~isempty(column), 'Unsupported report language.');
    labels = {
        'title', 'Отчёт о проектировании автомобиля AEOU', 'AEOU Vehicle Design Report', 'AEOU 车辆设计报告', 'AEOU Fahrzeugentwurfsbericht', 'AEOU 車両設計報告書';
        'initialData', 'Исходные данные', 'Initial data', '初始数据', 'Ausgangsdaten', '初期データ';
        'parameter', 'Параметр', 'Parameter', '参数', 'Parameter', '項目';
        'value', 'Значение', 'Value', '数值', 'Wert', '値';
        'vehicleData', 'Данные автомобиля', 'Vehicle data', '车辆数据', 'Fahrzeugdaten', '車両データ';
        'vehicleType', 'Тип автомобиля', 'Vehicle type', '车辆类型', 'Fahrzeugtyp', '車両種別';
        'passenger', 'Легковой автомобиль', 'Passenger vehicle', '乘用车', 'Personenkraftwagen', '乗用車';
        'vehicleClass', 'Класс автомобиля', 'Vehicle class', '车辆级别', 'Fahrzeugklasse', '車両クラス';
        'minicar', 'Особо малый класс', 'Minicar', '微型车级', 'Kleinstwagen', 'ミニカークラス';
        'compact', 'Компактный класс', 'Compact class', '紧凑级', 'Kompaktklasse', 'コンパクトクラス';
        'luxury', 'Люкс-класс', 'Luxury class', '豪华级', 'Oberklasse', 'ラグジュアリークラス';
        'offRoad', 'внедорожный', 'off-road', '越野', 'geländegängig', 'オフロード';
        'layout', 'Компоновка', 'Layout', '动力总成布置', 'Antriebsanordnung', '駆動系レイアウト';
        'fwdFront', 'Передний поперечный двигатель, передний привод', 'Front transverse engine, front-wheel drive', '前置横向发动机，前轮驱动', 'Frontmotor quer, Frontantrieb', 'フロント横置きエンジン、前輪駆動';
        'rwdMid', 'Средний поперечный двигатель, задний привод', 'Mid-mounted transverse engine, rear-wheel drive', '中置横向发动机，后轮驱动', 'Mittelmotor quer, Heckantrieb', 'ミッドシップ横置きエンジン、後輪駆動';
        'rwdFront', 'Передний продольный двигатель, задний привод', 'Front longitudinal engine, rear-wheel drive', '前置纵向发动机，后轮驱动', 'Frontmotor längs, Heckantrieb', 'フロント縦置きエンジン、後輪駆動';
        'awdFront', 'Передний продольный двигатель, полный привод', 'Front longitudinal engine, all-wheel drive', '前置纵向发动机，全轮驱动', 'Frontmotor längs, Allradantrieb', 'フロント縦置きエンジン、全輪駆動';
        'wheelCount', 'Число колёс', 'Number of wheels', '车轮数量', 'Anzahl der Räder', '車輪数';
        'wheelArrangement', 'Колёсная формула', 'Wheel arrangement', '驱动形式', 'Radformel', '駆動方式';
        'grossMass', 'Полная масса, кг', 'Gross mass, kg', '总质量，kg', 'Gesamtmasse, kg', '車両総質量、kg';
        'curbMass', 'Снаряжённая масса, кг', 'Curb mass, kg', '整备质量，kg', 'Leermasse, kg', '車両質量、kg';
        'grossWeight', 'Полный вес, Н', 'Gross weight, N', '总重力，N', 'Gesamtgewichtskraft, N', '総重量、N';
        'frontMass', 'Масса на передней оси, кг', 'Front axle mass, kg', '前轴静态质量，kg', 'Statische Vorderachslast, kg', '前軸静的荷重相当質量、kg';
        'rearMass', 'Масса на задней оси, кг', 'Rear axle mass, kg', '后轴静态质量，kg', 'Statische Hinterachslast, kg', '後軸静的荷重相当質量、kg';
        'frontShare', 'Доля массы на передней оси, %', 'Front axle mass share, %', '前轴质量分配，%', 'Massenanteil Vorderachse, %', '前軸質量配分、%';
        'rearShare', 'Доля массы на задней оси, %', 'Rear axle mass share, %', '后轴质量分配，%', 'Massenanteil Hinterachse, %', '後軸質量配分、%';
        'tractionWeight', 'Статический сцепной вес, Н', 'Static traction weight, N', '驱动轮静态附着重量，N', 'Statische Gewichtskraft an den Antriebsachsen, N', '駆動輪の静的接地荷重、N';
        'wheelbase', 'Колёсная база, мм', 'Wheelbase, mm', '轴距，mm', 'Radstand, mm', 'ホイールベース、mm';
        'track', 'Колея, мм', 'Track, mm', '轮距，mm', 'Spurweite, mm', 'トレッド、mm';
        'height', 'Высота автомобиля, мм', 'Vehicle height, mm', '车高，mm', 'Fahrzeughöhe, mm', '全高、mm';
        'cgHeight', 'Высота центра масс, мм', 'CG height, mm', '质心高度，mm', 'Schwerpunkthöhe, mm', '重心高、mm';
        'area', 'Расчётная лобовая площадь, м²', 'Estimated frontal area, m²', '估算迎风面积，m²', 'Berechnete Stirnfläche, m²', '推定前面投影面積、m²';
        'drag', 'Коэффициент аэродинамического сопротивления', 'Drag coefficient', '空气阻力系数', 'Luftwiderstandsbeiwert', '空気抵抗係数';
        'gravity', 'Ускорение свободного падения, м/с²', 'Gravitational acceleration, m/s²', '重力加速度，m/s²', 'Erdbeschleunigung, m/s²', '重力加速度、m/s²';
        'airDensity', 'Плотность воздуха, кг/м³', 'Air density, kg/m³', '空气密度，kg/m³', 'Luftdichte, kg/m³', '空気密度、kg/m³';
        'adhesion', 'Коэффициент сцепления', 'Adhesion coefficient', '附着系数', 'Haftreibungsbeiwert', '路面摩擦係数';
        'rollingAsphalt', 'Коэффициент качения f₀, асфальт', 'Rolling resistance f₀, asphalt', '沥青路面滚动阻力系数 f₀', 'Rollwiderstandsbeiwert f₀ auf Asphalt', 'アスファルトの転がり抵抗係数 f₀';
        'rollingSoil', 'Коэффициент качения f₀, грунт', 'Rolling resistance f₀, dirt', '土路滚动阻力系数 f₀', 'Rollwiderstandsbeiwert f₀ auf unbefestigtem Boden', '未舗装路の転がり抵抗係数 f₀';
        'speedCoefficient', 'Коэффициент влияния скорости Af, (км/ч)⁻²', 'Speed influence Af, (km/h)⁻²', '速度影响系数 Af，(km/h)⁻²', 'Geschwindigkeitseinfluss Af, (km/h)⁻²', '速度影響係数 Af、(km/h)⁻²';
        'wheels', 'Выбранные колёса', 'Selected wheels', '选用车轮', 'Ausgewählte Räder', '選定した車輪';
        'tireSize', 'Типоразмер шины', 'Tire size', '轮胎规格', 'Reifengröße', 'タイヤサイズ';
        'tireWidth', 'Ширина профиля, мм', 'Section width, mm', '断面宽度，mm', 'Reifenbreite, mm', 'タイヤ断面幅、mm';
        'aspectRatio', 'Отношение высоты к ширине, %', 'Aspect ratio, %', '扁平比，%', 'Querschnittsverhältnis, %', '扁平率、%';
        'rim', 'Посадочный диаметр, дюймы', 'Rim diameter, inches', '轮辋直径，英寸', 'Felgendurchmesser, Zoll', 'リム径、インチ';
        'sidewall', 'Высота профиля, мм', 'Sidewall height, mm', '胎侧高度，mm', 'Flankenhöhe, mm', 'サイドウォール高さ、mm';
        'staticRadius', 'Статический радиус, м', 'Static radius, m', '静态半径，m', 'Statischer Radius, m', '静的半径、m';
        'kinematicRadius', 'Кинематический радиус, м', 'Kinematic radius, m', '运动学半径，m', 'Kinematischer Radius, m', '運動学的半径、m';
        'approximation', 'приближение', 'approximation', '近似值', 'Näherung', '近似値';
        'brakeDrums', 'Тормозные барабаны', 'Brake drums', '制动鼓', 'Bremstrommeln', 'ブレーキドラム';
        'yes', 'Установлены', 'Fitted', '已安装', 'Vorhanden', '装着あり';
        'no', 'Отсутствуют', 'Absent', '未安装', 'Nicht vorhanden', '装着なし';
        'drumCorrection', 'Поправка к инерции от барабанов, %', 'Drum inertia increase, %', '制动鼓惯量增幅，%', 'Trägheitszuschlag für Bremstrommeln, %', 'ドラムによる慣性増加率、%';
        'baseInertia', 'Исходная инерция одного колеса, кг·м²', 'Base inertia per wheel, kg·m²', '单轮基础转动惯量，kg·m²', 'Basisträgheitsmoment je Rad, kg·m²', '車輪単体の基準慣性モーメント、kg·m²';
        'effectiveInertia', 'Инерция одного колеса с поправкой, кг·м²', 'Effective inertia per wheel, kg·m²', '单轮修正转动惯量，kg·m²', 'Korrigiertes Trägheitsmoment je Rad, kg·m²', '補正後の車輪慣性モーメント、kg·m²';
        'powertrain', 'Двигатель и раздаточная коробка', 'Engine and transfer case', '发动机与分动箱', 'Motor und Verteilergetriebe', 'エンジンとトランスファー';
        'engineModel', 'Модель двигателя', 'Engine model', '发动机型号', 'Motormodell', 'エンジン型式';
        'transferHigh', 'Высшая ступень раздаточной коробки', 'Transfer-case high ratio', '分动箱高速挡传动比', 'Übersetzung des Verteilergetriebes im Straßengang', 'トランスファー高速段比';
        'transferLow', 'Низшая ступень раздаточной коробки', 'Transfer-case low ratio', '分动箱低速挡传动比', 'Übersetzung des Verteilergetriebes im Geländegang', 'トランスファー低速段比';
        'entered', 'введена пользователем', 'user entered', '用户输入', 'Benutzereingabe', 'ユーザー入力';
        'automatic', 'рассчитана автоматически', 'calculated automatically', '自动计算', 'automatisch berechnet', '自動計算';
        'performance', 'Расчётные характеристики', 'Calculated performance', '计算性能', 'Berechnete Fahrleistungen', '計算された性能';
        'maximumSpeed', 'Максимальная скорость автомобиля, км/ч', 'Maximum vehicle speed, km/h', '车辆最高速度，km/h', 'Höchstgeschwindigkeit des Fahrzeugs, km/h', '車両の最高速度、km/h';
        'acceleration100', 'Время разгона до 100 км/ч, с', 'Acceleration time to 100 km/h, s', '加速至 100 km/h 的时间，s', 'Beschleunigungszeit auf 100 km/h, s', '100 km/h までの加速時間、s';
        'notReached', '100 км/ч не достигнуты', '100 km/h not reached', '未达到 100 km/h', '100 km/h nicht erreicht', '100 km/h に未到達';
        'efficiencyTop', 'Общий КПД на высшей передаче, %', 'Overall efficiency in top gear, %', '最高挡总传动效率，%', 'Gesamtwirkungsgrad im höchsten Gang, %', '最高段の総伝達効率、%';
        'efficiencyIndirect', 'Общий КПД на непрямой передаче, %', 'Overall efficiency in an indirect gear, %', '非直接挡总传动效率，%', 'Gesamtwirkungsgrad im indirekten Gang, %', '間接段の総伝達効率、%';
        'efficiencyLow', 'Общий КПД на первой передаче низшего диапазона, %', 'Overall efficiency in first gear, low range, %', '低速范围一挡总传动效率，%', 'Gesamtwirkungsgrad im ersten Gang mit Geländeuntersetzung, %', '低速レンジ第1速の総伝達効率、%';
        'fuel', 'Расход топлива на заданных скоростях', 'Fuel consumption at entered speeds', '设定车速下的油耗', 'Kraftstoffverbrauch bei den eingegebenen Geschwindigkeiten', '入力速度での燃料消費量';
        'fuelAtSpeed', 'Расход при %s км/ч, л/100 км', 'Fuel at %s km/h, L/100 km', '%s km/h 时的油耗，L/100 km', 'Verbrauch bei %s km/h, L/100 km', '%s km/h での燃料消費量、L/100 km';
        'gear', 'Передача', 'Gear', '挡位', 'Gang', '変速段';
        'economyGear', 'Экономическая передача', 'Economy gear', '经济挡', 'Spargang', '経済走行用変速段';
        'noEconomySpeeds', 'Экономические скорости не заданы.', 'Economy speeds were left blank.', '未设定经济车速。', 'Es wurden keine wirtschaftlichen Geschwindigkeiten eingegeben.', '経済走行速度の入力なし。';
        'tractionCalculation', 'Тяговый расчёт автомобиля', 'Traction calculation', '车辆牵引计算', 'Zugkraftberechnung des Fahrzeugs', '車両の駆動性能計算';
        'transmissionDiagram', 'Схема трансмиссии', 'Transmission diagram', '传动系统示意图', 'Schema des Antriebsstrangs', '駆動系構成図';
        'figure', 'Рисунок', 'Figure', '图', 'Abbildung', '図';
        'legend', 'Обозначения', 'Legend', '图例', 'Legende', '凡例';
        'legendEngine', 'Двигатель', 'Engine', '发动机', 'Motor', 'エンジン';
        'legendGearbox', 'Ступенчатая коробка передач', 'Step-up gear unit', '有级变速器', 'Stufengetriebe', '有段変速機';
        'legendFinalDrive', 'Главная передача с дифференциалом', 'Final-drive differential', '主减速器及差速器', 'Achsantrieb mit Differenzial', '最終減速・差動装置';
        'legendHalfShaft', 'Приводной вал', 'Drive shaft', '驱动轴', 'Antriebswelle', 'ドライブシャフト';
        'legendPropeller', 'Карданный вал', 'Propeller shaft', '传动轴', 'Kardanwelle', 'プロペラシャフト';
        'legendTransfer', 'Раздаточная коробка', 'Transfer case', '分动箱', 'Verteilergetriebe', 'トランスファー';
        'jointSymbol', 'Окружностями обозначены шарниры валов.', 'Circles indicate shaft joints.', '圆圈表示轴的铰接点。', 'Kreise kennzeichnen die Wellengelenke.', '円は軸のジョイントを表す。';
        'transverseGearbox', 'Механическая двухвальная коробка передач расположена поперечно и объединена с главной передачей.', 'The two-shaft manual gearbox is mounted transversely and integrated with the final drive.', '两轴式手动变速箱横向布置，并与主减速器集成为一体。', 'Das Zweiwellen-Schaltgetriebe ist quer eingebaut und mit dem Achsantrieb integriert.', '2軸式手動変速機は横置きで、最終減速機と一体化されている。';
        'longitudinalGearbox', 'Механическая трёхвальная коробка передач расположена продольно за двигателем.', 'The three-shaft manual gearbox is mounted longitudinally behind the engine.', '三轴式手动变速箱纵向布置于发动机后方。', 'Das Dreiwellen-Schaltgetriebe ist längs hinter dem Motor eingebaut.', '3軸式手動変速機はエンジン後方に縦置きで配置されている。';
        'parallelFinalDrive', 'Главная передача одноступенчатая цилиндрическая, с дифференциалом.', 'The final drive is a single-stage cylindrical gear drive with a differential.', '主减速器采用单级圆柱齿轮传动，并配有差速器。', 'Der Achsantrieb ist als einstufiges Stirnradgetriebe mit Differenzial ausgeführt.', '最終減速機は差動装置を備えた1段の円筒歯車式である。';
        'hypoidFinalDrive', 'Главная передача одноступенчатая гипоидная, с дифференциалом.', 'The final drive is a single-stage hypoid gear drive with a differential.', '主减速器采用单级准双曲面齿轮传动，并配有差速器。', 'Der Achsantrieb ist als einstufiges Hypoidgetriebe mit Differenzial ausgeführt.', '最終減速機は差動装置を備えた1段のハイポイド歯車式である。';
        'awdFinalDrives', 'Раздаточная коробка передаёт мощность карданными валами к передней и задней одноступенчатым гипоидным главным передачам с дифференциалами.', 'The transfer case supplies the front and rear single-stage hypoid final drives and differentials through propeller shafts.', '分动箱通过传动轴向前后驱动桥的单级准双曲面主减速器和差速器传递动力。', 'Das Verteilergetriebe überträgt die Leistung über Kardanwellen auf die einstufigen Hypoid-Achsantriebe mit Differenzialen an Vorder- und Hinterachse.', 'トランスファーはプロペラシャフトを介して、前後の差動装置付き1段ハイポイド最終減速機に動力を伝える。';
        'transmissionEfficiency', 'КПД трансмиссии', 'Transmission efficiency', '传动系统效率', 'Wirkungsgrad des Antriebsstrangs', '駆動系の伝達効率';
        'effCalculations', 'Формулы и рассчитанные значения КПД', 'Efficiency formulas and calculated values', '效率公式与计算结果', 'Wirkungsgradformeln und berechnete Werte', '伝達効率の式と計算値';
        'effIndirect', 'Непрямая передача', 'Indirect gear', '非直接挡', 'Indirekter Gang', '間接段';
        'effDirect', 'Прямая передача', 'Direct gear', '直接挡', 'Direkter Gang', '直結段';
        'effIndirectHigh', 'Непрямая передача, высший диапазон', 'Indirect gear, high range', '非直接挡，高速范围', 'Indirekter Gang, Straßengang', '間接段・高速レンジ';
        'effDirectHigh', 'Прямая передача, высший диапазон', 'Direct gear, high range', '直接挡，高速范围', 'Direkter Gang, Straßengang', '直結段・高速レンジ';
        'effIndirectLow', 'Непрямая передача, низший диапазон', 'Indirect gear, low range', '非直接挡，低速范围', 'Indirekter Gang, Geländegang', '間接段・低速レンジ';
        'effNoDirect', 'В двухвальной коробке все передачи, включая высшую, передают мощность через одну зубчатую пару. Прямая передача отсутствует.', 'In the two-shaft gearbox, every gear, including top gear, transmits power through one gear mesh. There is no direct gear.', '两轴式变速箱的所有挡位（包括最高挡）均通过一对齿轮传递动力，无直接挡。', 'Im Zweiwellengetriebe wird die Leistung in allen Gängen einschließlich des höchsten Gangs über einen Zahneingriff übertragen. Ein direkter Gang ist nicht vorhanden.', '2軸式変速機では最高段を含むすべての段で1組の歯車を介して動力を伝達する。直結段はない。';
        'effAWD', 'В принятой модели передняя и задняя ветви имеют одинаковый КПД. Их средневзвешенный КПД равен КПД одной ветви. Формула описывает один путь мощности с учётом раздаточной коробки.', 'In the model, the front and rear branches have identical efficiencies. Their power-weighted efficiency equals that of one branch. The formula represents one power path including the transfer case.', '模型中前后支路效率相同，按功率加权后的效率等于单支路效率。公式表示包含分动箱的一条动力路径。', 'Im Modell haben Vorder- und Hinterachsstrang denselben Wirkungsgrad. Ihr leistungsgewichteter Wirkungsgrad entspricht dem eines Strangs. Die Formel beschreibt einen Leistungspfad einschließlich des Verteilergetriebes.', 'モデルでは前後の動力分岐の効率は等しく、動力で重み付けした効率は片側分岐の効率に等しい。式はトランスファーを含む1つの動力経路を表す。';
        'enginePowerSelection', 'Выбор мощности двигателя', 'Engine power selection', '发动机功率选择', 'Auswahl der Motorleistung', 'エンジン出力の選定';
        'requiredPowerAtMaximum', 'Требуемая мощность двигателя при максимальной скорости, кВт', 'Required engine power at maximum speed, kW', '最高车速所需发动机功率，kW', 'Erforderliche Motorleistung bei Höchstgeschwindigkeit, kW', '最高速度で必要なエンジン出力、kW';
        'powerBalanceTable', 'Силы сопротивления и требуемая мощность', 'Resistance forces and required power', '阻力与所需功率', 'Fahrwiderstände und erforderliche Leistung', '走行抵抗と必要出力';
        'powerBalanceGraph', 'Баланс мощности автомобиля', 'Vehicle power balance', '车辆功率平衡', 'Leistungsbilanz des Fahrzeugs', '車両の出力バランス';
        'speedAxis', 'Скорость, км/ч', 'Speed, km/h', '车速，km/h', 'Geschwindigkeit, km/h', '速度、km/h';
        'powerAxis', 'Мощность, кВт', 'Power, kW', '功率，kW', 'Leistung, kW', '出力、kW';
        'rollingPowerLegend', 'Качение: N_f/η_tr', 'Rolling: N_f/η_tr', '滚动阻力：N_f/η_tr', 'Rollwiderstand: N_f/η_tr', '転がり抵抗：N_f/η_tr';
        'aeroPowerLegend', 'Воздух: N_w/η_tr', 'Aerodynamic: N_w/η_tr', '空气阻力：N_w/η_tr', 'Luftwiderstand: N_w/η_tr', '空気抵抗：N_w/η_tr';
        'requiredPowerLegend', 'Требуемая мощность двигателя', 'Required engine power', '所需发动机功率', 'Erforderliche Motorleistung', '必要なエンジン出力';
        'availablePowerLegend', 'Доступная мощность двигателя', 'Available engine power', '可用发动机功率', 'Verfügbare Motorleistung', '利用可能なエンジン出力';
        'powerBalanceNote', 'Расчёт выполнен для асфальта и горизонтальной дороги. V задана в км/ч, силы — в Н, мощности — в кВт.', 'The calculation uses asphalt and a level road. V is in km/h, forces in N and powers in kW.', '按沥青水平路面计算。V 的单位为 km/h，力为 N，功率为 kW。', 'Die Berechnung gilt für Asphalt und eine ebene Straße. V wird in km/h, Kräfte in N und Leistungen in kW angegeben.', 'アスファルトの平坦路で計算する。Vはkm/h、力はN、出力はkWで表す。';

        'engineCharacteristics', 'Внешняя скоростная и нагрузочные характеристики двигателя', 'Engine external speed and load characteristics', '发动机外特性与负荷特性', 'Volllast- und Lastkennlinien des Motors', 'エンジンの全負荷回転数特性と負荷特性';
        'enginePowerTable', 'Мощность двигателя, кВт', 'Engine power, kW', '发动机功率，kW', 'Motorleistung, kW', 'エンジン出力、kW';
        'engineTorqueTable', 'Крутящий момент двигателя, Н·м', 'Engine torque, N·m', '发动机转矩，N·m', 'Motordrehmoment, N·m', 'エンジントルク、N·m';
        'specificFuelTable', 'Нагрузочная характеристика двигателя g_e', 'Engine load characteristic g_e', '发动机负荷特性 g_e', 'Lastkennfeld des Motors g_e', 'エンジン負荷特性 g_e';
        'hourlyFuelTable', 'Часовой расход топлива, кг/ч; столбцы — нагрузка', 'Hourly fuel consumption, kg/h; columns indicate load', '每小时燃油消耗量，kg/h；各列为负荷百分比', 'Stündlicher Kraftstoffverbrauch, kg/h; Spalten zeigen die Last', '時間当たり燃料消費量、kg/h；各列は負荷率';
        'engineSpeedGraph', 'Внешняя скоростная характеристика', 'External speed characteristic', '发动机外特性', 'Volllastkennlinien', '全負荷回転数特性';
        'hourlyLoadGraph', 'Нагрузочная характеристика: G_t', 'Load characteristic: G_t', '负荷特性：G_t', 'Lastkennlinien: G_t', '負荷特性：G_t';
        'specificLoadGraph', 'Нагрузочная характеристика: g_e', 'Load characteristic: g_e', '负荷特性：g_e', 'Lastkennlinien: g_e', '負荷特性：g_e';
        'rpmAxis', 'Частота вращения, об/мин', 'Engine speed, rpm', '发动机转速，r/min', 'Motordrehzahl, min⁻¹', 'エンジン回転数、min⁻¹';
        'rpmUnit', 'об/мин', 'rpm', 'r/min', 'min⁻¹', 'min⁻¹';
        'relativeAxis', 'Доля от максимума каждой кривой, %', 'Percentage of each curve maximum, %', '各曲线最大值的百分比，%', 'Anteil am jeweiligen Kurvenmaximum, %', '各曲線の最大値に対する割合、%';
        'fullLoadFuelMissing', 'Топливные данные при нагрузке 100% отсутствуют. На совместном графике показаны только мощность и крутящий момент.', 'Fuel data at 100% load are unavailable. The combined graph shows only power and torque.', '缺少100%负荷燃油数据，综合图仅显示功率和转矩。', 'Verbrauchsdaten bei 100% Last fehlen. Das gemeinsame Diagramm zeigt nur Leistung und Drehmoment.', '100%負荷の燃料データがないため、統合グラフには出力とトルクのみを表示する。';
        'engineCharacteristicsNote', 'Таблица содержит удельный расход топлива g_e: строки соответствуют частотам вращения, столбцы — заданным нагрузкам в процентах. Между топливными точками применяется PCHIP, при двух точках — линейная интерполяция; исходные точки отмечены маркерами. В нагрузочных графиках по оси X отложена нагрузка двигателя λ_e, %.', 'The table gives specific fuel consumption g_e, with RPM rows and supplied load-percentage columns. Fuel points are joined using PCHIP, or linear interpolation for two points; markers show the stored points. The load graphs use engine load λ_e, % on the X-axis.', '表格为比油耗 g_e，行表示转速，列表示输入的负荷百分比。燃油数据点间采用PCHIP插值，仅有两点时采用线性插值，标记表示保存的数据点。负荷图横轴为发动机负荷λ_e，%。', 'Die Tabelle enthält den spezifischen Kraftstoffverbrauch g_e mit Drehzahlzeilen und Spalten für die vorgegebenen Lastprozente. Zwischen den Verbrauchspunkten wird mit PCHIP interpoliert, bei zwei Punkten linear; Marker zeigen die gespeicherten Punkte. Die X-Achse der Lastdiagramme zeigt die Motorlast λ_e, %.', '表は燃料消費率g_eを示し、行は回転数、列は入力された負荷率に対応する。燃料データ点間はPCHIPで補間し、2点の場合は線形補間する。マーカーは保存された点を示す。負荷特性の横軸はエンジン負荷λ_e、%とする。';

        'finalDriveDetermination', 'Определение передаточного числа главной передачи', 'Determining the final-drive ratio', '主减速器传动比的确定', 'Bestimmung der Achsantriebsübersetzung', '最終減速比の決定';
        'finalDriveInputs', 'Исходные значения для главной передачи', 'Final-drive calculation inputs', '主减速器计算参数', 'Eingangswerte für den Achsantrieb', '最終減速比の計算に用いる値';
        'topGearRatio', 'Передаточное число высшей основной передачи i_top', 'Top main-gear ratio i_top', '主变速箱最高挡传动比 i_top', 'Übersetzung des höchsten Hauptgangs i_top', '主変速機最高段の変速比 i_top';
        'rpmAtMaximumVehicleSpeed', 'Частота двигателя при максимальной скорости n_V, об/мин', 'Engine speed at maximum vehicle speed n_V, rpm', '最高车速时发动机转速 n_V，r/min', 'Motordrehzahl bei Höchstgeschwindigkeit n_V, min⁻¹', '最高車速でのエンジン回転数 n_V、min⁻¹';
        'peakTorqueRPM', 'Частота двигателя при максимальном моменте n_M, об/мин', 'Engine speed at maximum torque n_M, rpm', '最大转矩时发动机转速 n_M，r/min', 'Motordrehzahl bei maximalem Drehmoment n_M, min⁻¹', '最大トルク時のエンジン回転数 n_M、min⁻¹';
        'peakTorque', 'Максимальный табличный момент двигателя M_e,max, Н·м', 'Maximum tabulated engine torque M_e,max, N·m', '表中发动机最大转矩 M_e,max，N·m', 'Maximales tabelliertes Motordrehmoment M_e,max, N·m', '表の最大エンジントルク M_e,max、N·m';
        'selectedFinalDrive', 'Выбранное передаточное число главной передачи', 'Selected final-drive ratio', '选定的主减速器传动比', 'Gewählte Achsantriebsübersetzung', '選定した最終減速比';
        'dynamicFactorPeakTorque', 'Динамический фактор на высшей передаче при n_M', 'Top-gear dynamic factor at n_M', 'n_M 时最高挡动力因数', 'Dynamischer Faktor im höchsten Gang bei n_M', 'n_Mでの最高段の動的係数';
        'finalDriveNote', 'i₀ — передаточное число, выбранное при сравнении конструкций и уточнении главной передачи. В скоростной зависимости n_V — частота двигателя при фактической максимальной скорости; она может отличаться от частоты максимальной мощности. При отсутствии раздаточной коробки её передаточный множитель принимается равным единице. Динамический фактор приведён для высшей основной передачи при n_M — частоте максимального момента двигателя.', 'i₀ is the ratio selected by design comparison and final-drive refinement. In the speed relationship, n_V is the engine RPM at the actual maximum speed; it can differ from the RPM of maximum power. Without a transfer case, its ratio factor is unity. The dynamic factor is reported in the top main gear at n_M, the engine RPM of maximum torque.', 'i₀ 为设计比较和主减速比细化后选定的传动比。速度关系中的 n_V 为实际最高车速时的发动机转速，可能与最大功率转速不同。无分动箱时，相应传动比因子取一。动力因数取主变速箱最高挡在 n_M（发动机最大转矩转速）时的值。', 'i₀ ist die durch Entwurfsvergleich und Verfeinerung gewählte Achsantriebsübersetzung. In der Geschwindigkeitsbeziehung ist n_V die Motordrehzahl bei der tatsächlichen Höchstgeschwindigkeit; sie kann von der Drehzahl der maximalen Leistung abweichen. Ohne Verteilergetriebe wird dessen Übersetzungsfaktor gleich eins gesetzt. Der dynamische Faktor wird im höchsten Hauptgang bei n_M, der Motordrehzahl des maximalen Drehmoments, angegeben.', 'i₀は設計比較と最終減速比の詳細探索で選定した値である。速度関係式のn_Vは実際の最高速度でのエンジン回転数であり、最大出力回転数と異なる場合がある。トランスファーがない場合、その変速比係数は1とする。動的係数は主変速機最高段のn_M（最大トルク時の回転数）における値を示す。';

        'loadAxis', 'Нагрузка двигателя, %', 'Engine load, %', '发动机负荷，%', 'Motorlast, %', 'エンジン負荷率、%';
        'engineMaxPower', 'Максимальная табличная мощность', 'Maximum tabulated power', '表中最大功率', 'Maximale tabellierte Leistung', '表の最大出力';
        'engineMaxTorque', 'Максимальный табличный момент', 'Maximum tabulated torque', '表中最大转矩', 'Maximales tabelliertes Drehmoment', '表の最大トルク';

        'gearboxRatios', 'Определение передаточных чисел коробки передач', 'Determining gearbox ratios', '变速箱传动比的确定', 'Bestimmung der Getriebeübersetzungen', '変速機の変速比の決定';
        'climbCheck', 'Преодоление дорожного сопротивления', 'Overcoming road resistance', '克服道路阻力', 'Überwindung des Fahrwiderstands', '走行抵抗の克服';
        'firstGearSelection', 'Выбор первой передачи по сцеплению колёс', 'First gear from wheel adhesion', '按车轮附着条件选择一挡', 'Erster Gang nach Radhaftung', 'タイヤの粘着条件による第1速';
        'lowSpeed', 'Минимальная скорость на первой передаче, км/ч', 'Minimum speed in first gear, km/h', '一挡最低车速，km/h', 'Mindestgeschwindigkeit im ersten Gang, km/h', '第1速の最低速度、km/h';
        'rangeGearCount', 'Диапазон регулирования и число передач', 'Control range and gear count', '调节范围与挡位数', 'Übersetzungsbereich und Gangzahl', '変速比範囲と変速段数';
        'minimumGears', 'Минимальное число основных передач', 'Minimum main-gear count', '主变速箱最少挡位数', 'Mindestzahl der Hauptgänge', '主変速機の最小段数';
        'maximumGears', 'Максимальное число основных передач по классу', 'Class maximum main-gear count', '该车型级别主变速箱最多挡位数', 'Klassenabhängige Höchstzahl der Hauptgänge', '車両クラスによる主変速機の最大段数';
        'selectedGearCount', 'Выбранное число основных передач', 'Selected main-gear count', '选定的主变速箱挡位数', 'Gewählte Zahl der Hauptgänge', '選定した主変速機の段数';
        'mainGearRatios', 'Передаточные числа основных передач', 'Main-gear ratios', '主变速箱各挡传动比', 'Übersetzungen der Hauptgänge', '主変速機の各段の変速比';
        'economyNotSelected', 'В выбранной конструкции экономическая передача отсутствует. Для оценки расхода используются доступные основные передачи.', 'The selected design has no economy gear. Fuel evaluation uses the available main gears.', '选定方案无经济挡，油耗评估使用现有主变速箱挡位。', 'Der gewählte Entwurf hat keinen Spargang. Die Verbrauchsbewertung nutzt die verfügbaren Hauptgänge.', '選定した設計には経済走行用変速段がなく、燃料消費の評価には利用可能な主変速段を使用する。';
        'economySpeed', 'Выбранная экономическая скорость, км/ч', 'Selected economy speed, km/h', '选定经济车速，km/h', 'Gewählte wirtschaftliche Geschwindigkeit, km/h', '選定した経済走行速度、km/h';
        'economyRequiredPower', 'Требуемая мощность двигателя, кВт', 'Required engine power, kW', '所需发动机功率，kW', 'Erforderliche Motorleistung, kW', '必要なエンジン出力、kW';
        'economyClamped', 'Выбрана минимальная частота топливной карты; нагрузка уменьшена до требуемой мощности.', 'The minimum fuel-map RPM is used; load is reduced to the required power.', '采用燃油图最低转速，并降低负荷以满足所需功率。', 'Die kleinste Drehzahl des Verbrauchskennfelds wird verwendet; die Last wird auf die erforderliche Leistung reduziert.', '燃料マップの最低回転数を使用し、必要出力に合わせて負荷を下げる。';
        'economyProfile', 'Экономическая мощностная характеристика двигателя', 'Engine economy power characteristic', '发动机经济功率特性', 'Wirtschaftliche Leistungskennlinie des Motors', 'エンジンの経済運転出力特性';

        'tractionBalance', 'Тяговый баланс автомобиля', 'Vehicle traction balance', '车辆牵引力平衡', 'Zugkraftbilanz des Fahrzeugs', '車両の駆動力バランス';
        'asphalt', 'Асфальт', 'Asphalt', '沥青路面', 'Asphalt', '舗装路';
        'soil', 'Грунт', 'Soil', '土路', 'Unbefestigte Straße', '未舗装路';
        'resistanceForces', 'Силы сопротивления движению', 'Resistance forces', '行驶阻力', 'Fahrwiderstandskräfte', '走行抵抗力';
        'adhesionLimit', 'Максимальная сила тяги по условию сцепления', 'Adhesion-limited tractive force', '附着条件限制的最大牵引力', 'Haftungsbegrenzte Zugkraft', 'タイヤの粘着条件による駆動力上限';
        'gearTractionTable', 'Тяговый баланс', 'Traction balance', '牵引力平衡', 'Zugkraftbilanz', '駆動力バランス';
        'forceAxis', 'Сила, Н', 'Force, N', '力，N', 'Kraft, N', '力、N';

        'asphaltRoad', 'Для асфальтированной дороги', 'For an asphalt road', '对于沥青路面', 'Für eine asphaltierte Straße', '舗装路では';
        'soilRoad', 'Для грунтовой дороги', 'For an unpaved road', '对于土路', 'Für eine unbefestigte Straße', '未舗装路では';
        'adhesionForceLabel', 'Сила сцепления:', 'Adhesion force:', '附着力：', 'Haftkraft:', '粘着力：';
        'maximumAdhesionTractionLabel', 'Максимальная по условию сцепления сила тяги:', 'Maximum tractive force permitted by adhesion:', '附着条件允许的最大牵引力：', 'Maximale durch die Haftung begrenzte Zugkraft:', '粘着条件による最大駆動力：';

        'dynamicFactor', 'Динамический фактор', 'Dynamic factor', '动力因数', 'Dynamischer Faktor', '動的係数';
        'dynamicFactorAxis', 'D, f, %', 'D, f, %', 'D、f，%', 'D, f, %', 'D、f、%';
        'dynamicUnitsNote', 'В таблицах и на графике D и f приведены в процентах. В таблицах коэффициент f соответствует асфальтированной дороге.', 'D and f in the tables and graph are expressed in percent. The table coefficient f corresponds to asphalt.', '表格和图中的 D 与 f 均以百分数表示。表中的系数 f 对应沥青路面。', 'D und f werden in den Tabellen und im Diagramm in Prozent angegeben. Der Tabellenwert f gilt für Asphalt.', '表とグラフのDおよびfは百分率で示す。表の係数fは舗装路に対応する。';
        'dynamicAdhesionNote', 'Пренебрегая f, динамический фактор, ограниченный условием сцепления колёс с дорогой:', 'Neglecting f, the dynamic factor limited by tyre–road adhesion is:', '忽略 f 时，受轮胎与路面附着条件限制的动力因数为：', 'Unter Vernachlässigung von f ergibt sich der durch die Reifenhaftung begrenzte dynamische Faktor:', 'fを無視した場合、タイヤと路面の粘着条件で制限される動的係数は次のとおりである。';

        'accelerationCharacteristics', 'Характеристика ускорений', 'Acceleration characteristics', '加速度特性', 'Beschleunigungskennlinien', '加速度特性';
        'accelerationAxis', 'Ускорение, м/с²', 'Acceleration, m/s²', '加速度，m/s²', 'Beschleunigung, m/s²', '加速度、m/s²';
        'accelerationAdhesionNote', 'Предельное ускорение по условию сцепления без учёта сопротивления качению:', 'Adhesion-limited acceleration, neglecting rolling resistance:', '忽略滚动阻力时，附着条件限制的加速度为：', 'Haftungsbegrenzte Beschleunigung unter Vernachlässigung des Rollwiderstands:', '転がり抵抗を無視した粘着限界加速度：';
        'launchApproximation', 'Аппроксимация разгона при трогании', 'Launch approximation', '起步加速近似', 'Anfahrnäherung', '発進加速の近似';
        'minimumFirstGearSpeed', 'Минимальная скорость на первой передаче, км/ч', 'Minimum first-gear speed, km/h', '一挡最低车速，km/h', 'Mindestgeschwindigkeit im ersten Gang, km/h', '第1速の最低速度、km/h';
        'launchAcceleration', 'Ускорение при трогании, м/с²', 'Launch acceleration, m/s²', '起步加速度，m/s²', 'Anfahrbeschleunigung, m/s²', '発進加速度、m/s²';
        'launchNote', 'От нулевой скорости до указанной минимальной скорости принято постоянное ускорение, равное ускорению первой строки первой передачи.', 'From rest to the stated minimum speed, acceleration is assumed constant and equal to the first row of the first-gear table.', '从静止到上述最低车速，采用一挡表首行的加速度作为恒定加速度。', 'Vom Stillstand bis zur angegebenen Mindestgeschwindigkeit wird die Beschleunigung der ersten Tabellenzeile des ersten Gangs konstant angesetzt.', '停止状態から上記の最低速度までは、第1速の表の先頭行に示す加速度を一定として使用する。';
        'gearShiftMoments', 'Моменты переключения передач', 'Gear-shift moments', '换挡时刻', 'Schaltzeitpunkte', '変速タイミング';
        'recordedShifts', 'Зарегистрированные переключения', 'Recorded gear shifts', '记录的换挡', 'Aufgezeichnete Schaltvorgänge', '記録された変速';
        'fromGear', 'С передачи', 'From gear', '原挡位', 'Ausgangsgang', '変速前';
        'toGear', 'На передачу', 'To gear', '目标挡位', 'Zielgang', '変速後';
        'shiftStartSpeed', 'Скорость до, км/ч', 'Start speed, km/h', '换挡前车速，km/h', 'Anfangstempo, km/h', '開始速度、km/h';
        'shiftEndSpeed', 'Скорость после, км/ч', 'End speed, km/h', '换挡后车速，km/h', 'Endtempo, km/h', '終了速度、km/h';
        'shiftStartTime', 'Начало, с', 'Start time, s', '开始时刻，s', 'Beginn, s', '開始時刻、s';
        'shiftDuration', 'Длительность, с', 'Duration, s', '持续时间，s', 'Dauer, s', '所要時間、s';
        'noRecordedShifts', 'Для этого разгона переключения не зарегистрированы.', 'No gear shifts were recorded for this run.', '此次加速未记录到换挡。', 'Für diesen Beschleunigungslauf wurden keine Schaltvorgänge aufgezeichnet.', 'この加速走行では変速が記録されていない。';
        'shiftRunIncomplete', 'Заданная скорость разгона не достигнута. Ниже приведены имеющиеся записи переключений.', 'The target speed was not reached. Available gear-shift records are shown below.', '未达到目标车速。下方显示已有的换挡记录。', 'Die Zielgeschwindigkeit wurde nicht erreicht. Nachstehend sind die verfügbaren Schaltvorgänge aufgeführt.', '目標速度には到達していない。以下に記録された変速を示す。';

        'inverseAcceleration', 'Характеристика величин обратных ускорений', 'Inverse acceleration characteristics', '加速度倒数特性', 'Kennlinien der inversen Beschleunigung', '加速度の逆数特性';
        'inverseAccelerationAxis', '1/j_a, с²/м', '1/j_a, s²/m', '1/j_a，s²/m', '1/j_a, s²/m', '1/j_a、s²/m';
        'inverseAccelerationNote', 'Показаны основные передачи и аппроксимация трогания. При нулевом ускорении обратная величина неограниченна; кривая в этой точке разрывается. Вертикальный диапазон выбран по конечным табличным значениям.', 'The graph shows the main gears and the launch approximation. Inverse acceleration is unbounded at zero acceleration, and the curve is interrupted there. The vertical range is based on finite tabulated values.', '图中显示主变速箱各挡位和起步近似。加速度为零时，其倒数无界，曲线在该处断开。纵轴范围根据表中的有限值确定。', 'Das Diagramm zeigt die Hauptgänge und die Anfahrnäherung. Bei Beschleunigung null ist der Kehrwert unbeschränkt; die Kurve wird dort unterbrochen. Der vertikale Bereich richtet sich nach den endlichen Tabellenwerten.', '主変速段と発進加速の近似を示す。加速度がゼロの点では逆数が発散するため、曲線をそこで分断する。縦軸範囲は表中の有限値に基づく。';

        'accelerationRun', 'Разгон автомобиля до 0,9 Vmax', 'Vehicle acceleration to 0.9 Vmax', '车辆加速至 0.9 Vmax', 'Fahrzeugbeschleunigung auf 0,9 Vmax', '0.9 Vmax までの車両加速';
        'accelerationRunNote', 'Интегралы берутся по каждому участку разгона под тягой, включая трогание; v выражена в м/с. В таблицах указаны время и путь от начала движения. Учтены время, потеря скорости и путь при переключениях.', 'Integrals cover each powered interval, including launch; v is in m/s. Tables show cumulative time and distance from rest. Shift duration, speed loss and distance during shifts are included.', '积分覆盖各驱动加速区间，包括起步；v 的单位为 m/s。表中时间和距离从静止起累计，并计入换挡时间、车速损失及换挡期间行驶距离。', 'Die Integrale gelten für jeden angetriebenen Beschleunigungsabschnitt einschließlich Anfahren; v wird in m/s eingesetzt. Die Tabellen zeigen Zeit und Strecke ab Stillstand. Schaltdauer, Geschwindigkeitsverlust und Schaltweg sind berücksichtigt.', '積分は発進を含む各駆動加速区間に適用し、v の単位は m/s とする。表は停止状態からの累積時間と走行距離を示す。変速時間、速度低下および変速中の走行距離を含む。';
        'accelerationRunResults', 'Результаты разгона', 'Acceleration results', '加速结果', 'Beschleunigungsergebnisse', '加速結果';
        'targetSpeed', 'Скорость 0,9 Vmax, км/ч', 'Target speed, km/h', '目标车速，km/h', 'Zielgeschwindigkeit, km/h', '目標速度、km/h';
        'timeToTarget', 'Время разгона, с', 'Acceleration time, s', '加速时间，s', 'Beschleunigungszeit, s', '加速時間、s';
        'distanceToTarget', 'Путь разгона, м', 'Acceleration distance, m', '加速距离，m', 'Beschleunigungsstrecke, m', '加速走行距離、m';
        'timeAxis', 'Время, с', 'Time, s', '时间，s', 'Zeit, s', '時間、s';
        'distanceAxis', 'Путь, м', 'Distance, m', '距离，m', 'Strecke, m', '走行距離、m';
        'shiftInterval', 'Переключение', 'Gear shift', '换挡', 'Schaltvorgang', '変速';
        'accelerationTimeGraph', 'Время разгона в зависимости от скорости', 'Acceleration time versus vehicle speed', '加速时间与车速的关系', 'Beschleunigungszeit über der Geschwindigkeit', '車速に対する加速時間';
        'accelerationDistanceGraph', 'Путь разгона в зависимости от скорости', 'Acceleration distance versus vehicle speed', '加速距离与车速的关系', 'Beschleunigungsstrecke über der Geschwindigkeit', '車速に対する加速走行距離';
        'clutchReleaseEnd', 'окончание включения сцепления', 'end of clutch release', '离合器接合结束', 'Ende des Einkuppelns', 'クラッチ接続完了';
        'accelerationRunUnavailable', 'Заданная скорость не достигнута. Подробные таблицы и графики разгона недоступны.', 'The target speed was not reached. Detailed acceleration tables and graphs are unavailable.', '未达到目标车速，无法提供详细加速表和曲线。', 'Die Zielgeschwindigkeit wurde nicht erreicht. Detaillierte Beschleunigungstabellen und Diagramme sind nicht verfügbar.', '目標速度に到達していないため、詳細な加速表とグラフは表示できない。';

        'gearPowerBalanceNote', 'Мощности сопротивлений N_f, N_w и N_Σ приведены в разделе 2.3. В таблицах использован весь заданный диапазон оборотов двигателя. Расчёт выполнен для асфальта и горизонтальной дороги.', 'Resistance powers N_f, N_w and N_Σ are given in section 2.3. The tables use the full supplied engine RPM range. The calculation uses asphalt and a level road.', '阻力功率 N_f、N_w 和 N_Σ 见第 2.3 节。表格采用所提供的全部发动机转速范围。按沥青水平路面计算。', 'Die Widerstandsleistungen N_f, N_w und N_Σ sind in Abschnitt 2.3 angegeben. Die Tabellen nutzen den gesamten vorgegebenen Motordrehzahlbereich. Die Berechnung gilt für Asphalt und eine ebene Straße.', '抵抗動力 N_f、N_w、N_Σ は 2.3 節に示す。表には与えられた全エンジン回転数範囲を使用する。アスファルトの平坦路で計算する。';
        'rollingWheelPowerLegend', 'N_f — сопротивление качению', 'N_f — rolling resistance', 'N_f — 滚动阻力', 'N_f — Rollwiderstand', 'N_f — 転がり抵抗';
        'aeroWheelPowerLegend', 'N_w — сопротивление воздуха', 'N_w — aerodynamic resistance', 'N_w — 空气阻力', 'N_w — Luftwiderstand', 'N_w — 空気抵抗';
        'totalWheelPowerLegend', 'N_Σ — суммарное сопротивление', 'N_Σ — total resistance', 'N_Σ — 总阻力', 'N_Σ — Gesamtwiderstand', 'N_Σ — 総走行抵抗';

        'vehicleFuelEfficiency', 'Топливная экономичность автомобиля', 'Vehicle fuel efficiency', '车辆燃油经济性', 'Kraftstoffverbrauch des Fahrzeugs', '車両の燃費性能';
        'roadFuelAxis', 'Q_s, л/100 км', 'Q_s, L/100 km', 'Q_s，L/100 km', 'Q_s, L/100 km', 'Q_s、L/100 km';
        'vehicleFuelNote', ...
        'Расход рассчитан при установившемся движении по горизонтальной дороге. Отмеченные на графике точки соответствуют точкам нагрузочной характеристики двигателя. Границы кривых определяются возможностью преодоления сопротивления движению и поддержания установившегося движения в заданных условиях.', ...
        'Fuel consumption is calculated at steady speed on a level road. The points marked on the graph correspond to the points defined by the load characteristic. The boundaries of the graph curves are determined based on the ability to overcome environmental resistance and the ability to operate sustainably under the given conditions.', ...
        '油耗按平路匀速行驶计算。图中标记点对应发动机负荷特性中的数据点。曲线范围由车辆能否克服行驶阻力并在给定条件下维持稳定行驶决定。', ...
        'Der Verbrauch gilt für gleichmäßige Fahrt auf ebener Straße. Die markierten Diagrammpunkte entsprechen den Stützstellen des Motorlastkennfelds. Die Kurvengrenzen ergeben sich daraus, ob das Fahrzeug die Fahrwiderstände überwinden und unter den gegebenen Bedingungen dauerhaft gleichmäßig fahren kann.', ...
        '燃料消費量は平坦路を一定速度で走行する場合について計算する。グラフ上のマーカーはエンジン負荷特性のデータ点に対応する。曲線の範囲は、車両が走行抵抗を克服し、所定の条件下で定常走行を維持できるかどうかで決まる。';
        'roadFuelUnavailable', 'Недостаточно данных для построения графика расхода топлива.', 'No fuel-consumption values are available to plot.', '没有可绘制的油耗数据。', 'Für das Verbrauchsdiagramm sind keine Werte verfügbar.', 'グラフに表示できる燃料消費量の値がない。';
        'summaryTable', 'Сводная таблица', 'Summary table', '汇总表', 'Übersichtstabelle', '総括表';
        'summarySymbol', 'Обозначение', 'Symbol', '符号', 'Symbol', '記号';
        'summaryUnit', 'Ед. изм.', 'Unit', '单位', 'Einheit', '単位';
        'summaryVmax', 'Максимальная скорость', 'Maximum vehicle speed', '车辆最高速度', 'Höchstgeschwindigkeit', '車両の最高速度';
        'summaryForceMax', 'Максимальная сила тяги без ограничения по сцеплению', 'Maximum tractive force without adhesion limit', '未计附着限制的最大牵引力', 'Maximale Zugkraft ohne Haftgrenze', '粘着限界を考慮しない最大駆動力';
        'summaryForceAdhesion', 'Максимальная сила тяги с ограничением по сцеплению', 'Maximum tractive force with adhesion limit', '计及附着限制的最大牵引力', 'Maximale Zugkraft mit Haftgrenze', '粘着限界を考慮した最大駆動力';
        'summaryForceTop', 'Максимальная сила тяги на высшей передаче', 'Maximum tractive force in top gear', '最高挡最大牵引力', 'Maximale Zugkraft im höchsten Gang', '最高変速段の最大駆動力';
        'summaryDmax', 'Максимальный динамический фактор', 'Maximum dynamic factor', '最大动力因数', 'Maximaler Dynamikfaktor', '最大動力係数';
        'summaryDtop', 'Максимальный динамический фактор на высшей передаче', 'Maximum dynamic factor in top gear', '最高挡最大动力因数', 'Maximaler Dynamikfaktor im höchsten Gang', '最高変速段の最大動力係数';
        'summaryVD', 'Скорость при максимальном динамическом факторе на высшей передаче', 'Speed at peak dynamic factor in top gear', '最高挡达到最大动力因数时的车速', 'Geschwindigkeit beim maximalen Dynamikfaktor im höchsten Gang', '最高変速段の最大動力係数に対応する車速';
        'summaryAccelMax', 'Максимальное ускорение', 'Maximum acceleration', '最大加速度', 'Maximale Beschleunigung', '最大加速度';
        'summaryAccelTop', 'Максимальное ускорение на высшей передаче', 'Maximum acceleration in top gear', '最高挡最大加速度', 'Maximale Beschleunigung im höchsten Gang', '最高変速段の最大加速度';
        'summaryTime100', 'Время разгона до 100 км/ч', 'Acceleration time to 100 km/h', '加速至 100 km/h 的时间', 'Beschleunigungszeit auf 100 km/h', '100 km/h までの加速時間';
        'summaryTime400', 'Время прохождения 400 м', 'Time to cover 400 m', '行驶 400 m 的时间', 'Zeit für 400 m', '400 m 到達時間';
        'summarySpeed400', 'Скорость на отметке 400 м', 'Speed at the 400 m mark', '到达 400 m 时的车速', 'Geschwindigkeit bei 400 m', '400 m 到達時の車速';
        'summaryClimb', 'Максимальный преодолеваемый подъём', 'Maximum climb', '最大爬坡能力', 'Maximale Steigfähigkeit', '最大登坂能力';
        'summaryFuelAtSpeed', 'Расход топлива при %d км/ч', 'Fuel consumption at %d km/h', '%d km/h 时的油耗', 'Kraftstoffverbrauch bei %d km/h', '%d km/h での燃料消費量';
        'unavailable', 'Нет данных', 'Unavailable', '无数据', 'Keine Daten', 'データなし'
    };
    text = cell2struct(labels(:, column + 1), labels(:, 1), 1);
    names = fieldnames(text);
    for k = 1:numel(names)
        text.(names{k}) = string(text.(names{k}));
    end
end

function markup = aeouEquationMarkup(expression)
% Convert the report's arithmetic notation to editable Word mathematics.
    expression = replace(string(expression),["₀","₁"],["_0","_1"]);
    pattern = ['km/h|[0-9]+(?:[.,][0-9]+)?(?:[eE][+\-]?[0-9]+)?|' ...
        '(?:[A-Za-z]+|[Α-Ωα-ωϕ])(?:_(?:[A-Za-z0-9]+|[Α-Ωα-ωϕ])' ...
        '(?:,(?:[A-Za-z0-9]+|[Α-Ωα-ωϕ]))*)?|\S'];
    tokens = string(regexp(char(expression),pattern,'match'));
    position = 1;
    result = parseExpression(0);
    assert(position>numel(tokens),'Unparsed report equation: %s',expression);
    markup = '<m:oMath xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math">' + ...
        result.xml + "</m:oMath>";

    function node = parseExpression(minimumPrecedence)
        node = parseAtom();
        while position<=numel(tokens) && tokens(position)~=")"
            operator = tokens(position);
            implicit = false;
            switch operator
                case ","
                    precedence = 0;
                case {"=","≥","≤",">","<"}
                    precedence = 1;
                case {"+","−","-"}
                    precedence = 10;
                case {"×","·","/"}
                    precedence = 20;
                case "^"
                    precedence = 30;
                otherwise
                    precedence = 20;
                    implicit = true;
            end
            if precedence<minimumPrecedence
                break
            end
            if ~implicit
                position = position+1;
            end
            right = parseExpression(precedence+double(operator~="^"));
            if implicit
                separator = "";
                if node.numeric
                    separator = mathRun(" ",true);
                end
                xml = node.xml + separator + right.xml;
            elseif operator=="/"
                xml = "<m:f><m:num>" + node.bare + "</m:num><m:den>" + ...
                    right.bare + "</m:den></m:f>";
            elseif operator=="^"
                xml = "<m:sSup><m:e>" + node.xml + "</m:e><m:sup>" + ...
                    right.bare + "</m:sup></m:sSup>";
            else
                xml = node.xml + mathRun(" " + operator + " ",true) + right.xml;
            end
            node = struct('xml',xml,'bare',xml,'numeric',false);
        end
    end

    function node = parseAtom()
        assert(position<=numel(tokens),'Incomplete report equation: %s',expression);
        token = tokens(position);
        position = position+1;
        if token=="("
            inside = parseExpression(0);
            assert(position<=numel(tokens) && tokens(position)==")", ...
                'Unbalanced report equation: %s',expression);
            position = position+1;
            xml = '<m:d><m:dPr><m:begChr m:val="("/><m:endChr m:val=")"/>' + ...
                "</m:dPr><m:e>" + inside.xml + "</m:e></m:d>";
            node = struct('xml',xml,'bare',inside.xml,'numeric',false);
        elseif ismember(token,["−","-","+"])
            inside = parseExpression(30);
            xml = mathRun(token,true) + inside.xml;
            node = struct('xml',xml,'bare',xml,'numeric',false);
        else
            assert(~ismember(token,[")","/","^","=","×","≥","≤",">","<",","]), ...
                'Unexpected token in report equation: %s',expression);
            parts = split(token,"_");
            upright = ismember(parts(1),["sin","cos","ln","min","ceil","Load","km/h","kW"]);
            xml = mathRun(parts(1),upright);
            if numel(parts)>1
                xml = "<m:sSub><m:e>" + xml + "</m:e><m:sub>" + ...
                    mathRun(parts(2),strlength(parts(2))>1) + "</m:sub></m:sSub>";
            end
            numeric = ~isempty(regexp(char(token),'^[0-9]','once'));
            node = struct('xml',xml,'bare',xml,'numeric',numeric);
            % Keep arguments with their function, including in denominators.
            if ~numeric && ~isempty(regexp(char(parts(1)),'^[A-Za-zΑ-Ωα-ωϕ]','once'))
                while position<=numel(tokens) && tokens(position)=="("
                    argument = parseAtom();
                    node.xml = node.xml + argument.xml;
                    node.bare = node.xml;
                end
            end
        end
    end

    function xml = mathRun(value,upright)
        value = replace(value,["&","<",">"],["&amp;","&lt;","&gt;"]);
        properties = "";
        if upright
            properties = '<m:rPr><m:sty m:val="p"/></m:rPr>';
        end
        xml = "<m:r>" + properties + '<m:t xml:space="preserve">' + value + "</m:t></m:r>";
    end
end

function [query,inverseValues] = aeouInverseAccelerationCurve(speed,acceleration,maxSpeed)
    speed = speed(:);
    acceleration = acceleration(:);
    assert(~isempty(speed) && numel(speed)==numel(acceleration) && ...
        all(isfinite(speed)) && all(isfinite(acceleration)) && all(diff(speed)>0), ...
        'Inverse acceleration requires finite points and increasing speeds.');
    upper = min(maxSpeed,speed(end));
    if upper<speed(1)
        query = zeros(0,1);
        inverseValues = zeros(0,1);
        return
    end
    if isscalar(speed)
        query = speed;
        inverseValues = 1./acceleration;
        inverseValues(~isfinite(inverseValues)) = NaN;
        return
    end
    curve = pchip(speed,acceleration);
    zeroSpeeds = speed(acceleration==0);
    crossings = find(sign(acceleration(1:end-1)).*sign(acceleration(2:end))<0);
    for k = crossings(:)'
        zeroSpeeds(end+1,1) = fzero(@(v) ppval(curve,v), ...
            [speed(k),speed(k+1)]); %#ok<AGROW>
    end
    zeroSpeeds = zeroSpeeds(zeroSpeeds>=speed(1) & zeroSpeeds<=upper);
    query = unique([speed(speed<=upper);linspace(speed(1),upper,400)';zeroSpeeds]);
    inverseValues = 1./ppval(curve,query);
    % NaN breaks the plotted line at each pole, without joining opposite signs.
    inverseValues(~isfinite(inverseValues) | ismember(query,zeroSpeeds)) = NaN;
end

function trace = aeouAccelerationTrace(perGear,run,vehicle,road,constants,radius,wheelInertia)
    target=run.TargetSpeed_kmh/3.6;
    shifts=run.ShiftLog{1};
    assert(run.AccelerationTargetReached && ...
        all(isfinite([run.TimeTo90Vmax_s,run.DistanceTo90Vmax_m])), ...
        'The stored acceleration run must have reached its target.');
    assert(numel(perGear)>=height(shifts)+1 && ...
        isequal(shifts.FromGear,(1:height(shifts))') && ...
        isequal(shifts.ToGear,(2:height(shifts)+1)'), ...
        'The shift log must contain consecutive main gears.');

    Ga=vehicle.derived.grossWeight_N;
    mass=Ga/constants.g+wheelInertia/radius^2;
    A=Ga*road.f0Asphalt/mass;
    B=(Ga*road.f0Asphalt*road.Af*3.6^2+ ...
        .5*constants.airDensity_kgm3*vehicle.fixed.dragCoefficient* ...
        vehicle.derived.frontalArea_m2)/mass;
    step=2.5/3.6;
    a0=perGear{1}.Acceleration_mps2(1);
    assert(isfinite(a0) && a0>0,'Launch acceleration must be positive.');
    speed=min(target,perGear{1}.Speed_kmh(1)/3.6);
    launch=unique([0;(step:step:speed)';speed]);
    rows=[ones(numel(launch),2),launch*3.6,repmat(a0,numel(launch),1), ...
        launch/a0,launch.^2/(2*a0)];
    time=speed/a0;
    distance=speed^2/(2*a0);

    for gear=1:height(shifts)+1
        if speed>=target
            break
        end
        t=perGear{gear};
        v=t.Speed_kmh(:)/3.6;
        a=t.Acceleration_mps2(:);
        assert(numel(v)>=2 && all(isfinite([v;a])) && all(diff(v)>0), ...
            'Pass the full-RPM acceleration tables for the selected gearbox.');
        curve=pchip(v,a);
        upper=target;
        if gear<=height(shifts)
            upper=shifts.StartSpeed_kmh(gear)/3.6;
        end
        tol=1e-9*max(1,target);
        assert(speed>=v(1)-tol && upper<=v(end)+tol && upper>=speed-tol, ...
            'The recorded run is outside the supplied full-RPM gear range.');
        grid=(ceil(speed/step)*step:step:upper)';
        query=unique([speed;grid(grid>speed & grid<upper); ...
            v(v>speed & v<upper);upper]);
        assert(isscalar(query) || all(ppval(curve,query)>0), ...
            'Nonpositive acceleration blocks the recorded powered interval.');
        if gear>1
            rows(end+1,:)=[gear,2,speed*3.6,ppval(curve,speed),time,distance]; %#ok<AGROW>
        end
        for k=2:numel(query)
            low=query(k-1);
            high=query(k);
            time=time+integral(@(u) 1./ppval(curve,u),low,high);
            distance=distance+integral(@(u) u./ppval(curve,u),low,high);
            rows(end+1,:)=[gear,2,high*3.6,ppval(curve,high),time,distance]; %#ok<AGROW>
        end
        speed=upper;
        if gear<=height(shifts)
            s=shifts(gear,:);
            assert(abs(time-s.StartTime_s)<=1e-5*max(1,time), ...
                'The gear curves do not match the recorded shift time.');
            tau=linspace(0,s.Duration_s,6)';
            [coastV,coastS]=aeouReportCoast(speed,tau,A,B);
            assert(abs(coastV(end)*3.6-s.EndSpeed_kmh)<=1e-6*max(1,s.EndSpeed_kmh) && ...
                abs(coastS(end)-s.Distance_m)<=1e-5*max(1,s.Distance_m), ...
                'The resistance inputs do not match the stored shift.');
            coastA=-(A+B*coastV.^2);
            rows=[rows;repmat([gear,3],numel(tau),1),coastV*3.6,coastA, ...
                time+tau,distance+coastS]; %#ok<AGROW>
            time=time+s.Duration_s;
            distance=distance+s.Distance_m;
            speed=s.EndSpeed_kmh/3.6;
        end
    end
    assert(abs(time-run.TimeTo90Vmax_s)<=1e-5*max(1,run.TimeTo90Vmax_s) && ...
        abs(distance-run.DistanceTo90Vmax_m)<=1e-5*max(1,run.DistanceTo90Vmax_m), ...
        'The detailed trajectory does not match the saved acceleration totals.');
    rows(end,5:6)=[run.TimeTo90Vmax_s,run.DistanceTo90Vmax_m];
    trace=array2table(rows,'VariableNames', ...
        {'Gear','Phase','Speed_kmh','Acceleration_mps2','Time_s','Distance_m'});
    trace.InverseAcceleration_s2pm=1./trace.Acceleration_mps2;
end

function [v,s] = aeouReportCoast(v0,t,A,B)
    if B==0
        v=max(0,v0-A*t);
        moving=t;
        if A>0
            moving=min(t,v0/A);
        end
        s=(v0+v).*moving/2;
    elseif A==0
        v=v0./(1+B*v0*t);
        s=log1p(B*v0*t)/B;
    else
        angle=max(0,atan(v0/sqrt(A/B))-sqrt(A*B)*t);
        v=sqrt(A/B)*tan(angle);
        s=log1p(B*(v0^2-v.^2)./(A+B*v.^2))/(2*B);
    end
end

function equations = aeouAccelerationRunEquationMarkup(decimal)
    run = @(value) '<m:r><m:t xml:space="preserve">' + value + '</m:t></m:r>';
    sub = @(base,index) '<m:sSub><m:e>' + base + ...
        '</m:e><m:sub>' + index + '</m:sub></m:sSub>';
    speed = sub(run("V"),run("a"));
    maximumSpeed = sub(run("V"),run("amax"));
    upperSpeed = run(decimal) + maximumSpeed;
    upperTime = sub(run("t"),upperSpeed);
    acceleration = sub(run("j"),run("a"));
    timeTerm = '<m:f><m:num>' + run("1") + '</m:num><m:den>' + ...
        acceleration + '</m:den></m:f>' + run(" d") + speed;
    distanceTerm = speed + run(" Δt");
    bodies = [timeTerm,distanceTerm];
    upperLimits = [upperSpeed,upperTime];
    names = ["t","S"];
    equations = strings(1,2);
    for k = 1:2
        summation = "<m:nary><m:naryPr><m:chr m:val=""∑""/>" + ...
            '<m:limLoc m:val="undOvr"/><m:grow m:val="1"/></m:naryPr>' + ...
            '<m:sub>' + run("0") + '</m:sub><m:sup>' + upperLimits(k) + ...
            '</m:sup><m:e>' + bodies(k) + '</m:e></m:nary>';
        equations(k) = '<m:oMath xmlns:m="http://schemas.openxmlformats.org/officeDocument/2006/math">' + ...
            run(names(k) + " = ") + summation + '</m:oMath>';
    end
end

function specific = aeouReportSpecificFuel(rpmGrid,loadGrid,fuelMap,rpm,loadPct)
    specific = NaN;
    [rpmError,rpmIndex] = min(abs(rpmGrid-rpm));
    [loadError,loadIndex] = min(abs(loadGrid-loadPct));
    if rpmError<=1e-9*max(1,abs(rpm))
        rpm = rpmGrid(rpmIndex);
    end
    if loadError<=1e-9*max(1,abs(loadPct))
        loadPct = loadGrid(loadIndex);
    end
    if rpm<rpmGrid(1) || rpm>rpmGrid(end) || ...
            loadPct<loadGrid(1) || loadPct>loadGrid(end)
        return
    end

    rows = unique([find(rpmGrid<=rpm,1,'last'),find(rpmGrid>=rpm,1,'first')]);
    cols = unique([find(loadGrid<=loadPct,1,'last'),find(loadGrid>=loadPct,1,'first')]);
    cells = fuelMap(rows,cols);
    if any(~isfinite(cells) | cells<=0,'all')
        return
    end
    atRows = cells(:,1);
    if numel(cols)==2
        atRows = interp1(loadGrid(cols),cells.',loadPct,'linear').';
    end
    specific = atRows(1);
    if numel(rows)==2
        specific = interp1(rpmGrid(rows),atRows,rpm,'linear');
    end
end
