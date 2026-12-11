function figureHandle = showGeneral3D()
% Open the general 3D graph for AEOU results in the base Workspace.
assert(evalin('base',"exist('designResults','var') == 1"), ...
    'AEOU:MissingGraphData', ...
    'Run AEOU normally or load designResults into the Workspace first.');
designResults = evalin('base','designResults');
assert(istable(designResults),'AEOU:InvalidGraphData', ...
    'designResults must be an AEOU results table.');
figureHandle = aeouPlotGeneralCharacteristics(designResults,"3D");
end
