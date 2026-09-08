function buildInfo = buildBWAppManagerStandaloneImpl(outputRoot)
% buildBWAppManagerStandalone Build standalone BW App Manager executable.
%
% Requires MATLAB Compiler.
%
% Usage:
%   buildInfo = buildBWAppManagerStandalone;
%   buildInfo = buildBWAppManagerStandalone('dist');
%
% Output:
%   buildInfo.OutputDir is the compiled bundle location:
%     <repo>/<outputRoot>/<computer('arch')>

    if nargin < 1 || isempty(outputRoot)
        outputRoot = 'dist';
    end

    if exist('compiler.build.standaloneApplication', 'file') ~= 2
        error('MATLAB Compiler is required (compiler.build.standaloneApplication not found).');
    end

    thisFile = mfilename('fullpath');
    buildDir = fileparts(thisFile);
    repoRoot = fileparts(buildDir);

    outDir = fullfile(repoRoot, outputRoot, computer('arch'));
    if ~isfolder(outDir)
        mkdir(outDir);
    end

    mainFile = fullfile(repoRoot, 'openBWAppManager.m');
    additionalFiles = { ...
        fullfile(repoRoot, 'BWAppManager.m'), ...
        fullfile(repoRoot, 'resources') ...
        };

    buildInfo = compiler.build.standaloneApplication(mainFile, ...
        'ExecutableName', 'BWAppManager', ...
        'OutputDir', outDir, ...
        'AdditionalFiles', additionalFiles);

    fprintf('[BWAppManager] Build complete: %s\n', outDir);
    fprintf('[BWAppManager] For Windows packaging run: build\\build_windows_installer.ps1\n');
    fprintf('[BWAppManager] For macOS packaging run: build/build_macos_installer.sh\n');
end
