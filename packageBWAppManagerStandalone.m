function packageInfo = packageBWAppManagerStandalone(outputRoot, installerOutput, appName)
% packageBWAppManagerStandalone Build and archive the standalone app.
%
% Usage:
%   packageInfo = packageBWAppManagerStandalone;
%   packageInfo = packageBWAppManagerStandalone('dist', 'dist/installer', 'BWAppManager');
%
% This is a thin wrapper that keeps the implementation in build/.

    if nargin < 1
        outputRoot = 'dist';
    end
    if nargin < 2
        installerOutput = fullfile('dist', 'installer');
    end
    if nargin < 3
        appName = 'BWAppManager';
    end

    buildDir = fullfile(fileparts(mfilename('fullpath')), 'build');
    addpath(buildDir);
    cleaner = onCleanup(@()rmpath(buildDir)); %#ok<NASGU>
    packageInfo = packageBWAppManagerStandaloneImpl(outputRoot, installerOutput, appName);
end

