function packageInfo = packageBWAppManagerStandaloneImpl(outputRoot, installerOutput, appName)
% packageBWAppManagerStandaloneImpl Build and zip a standalone artifact.
%
% Usage:
%   packageInfo = packageBWAppManagerStandaloneImpl;
%   packageInfo = packageBWAppManagerStandaloneImpl('dist', 'dist/installer', 'BWAppManager');
%
% Returns:
%   packageInfo struct with:
%     .BuildOutputDir - folder created by MATLAB Compiler
%     .ArchivePath    - zipped distributable path
%
% Notes:
%   - Must run on the target OS (Windows/macOS/Linux).
%   - Requires MATLAB Compiler.

    if nargin < 1 || isempty(outputRoot)
        outputRoot = 'dist';
    end
    if nargin < 2 || isempty(installerOutput)
        installerOutput = fullfile('dist', 'installer');
    end
    if nargin < 3 || isempty(appName)
        appName = 'BWAppManager';
    end

    buildInfo = buildBWAppManagerStandaloneImpl(outputRoot);
    buildDir = buildInfo.OutputDir;

    thisFile = mfilename('fullpath');
    thisDir = fileparts(thisFile);
    repoRoot = fileparts(thisDir);

    outputDir = fullfile(repoRoot, installerOutput);
    if ~isfolder(outputDir)
        mkdir(outputDir);
    end

    platformTag = 'linux';
    if ispc
        platformTag = 'win64';
    elseif ismac
        platformTag = 'macos';
    end

    stamp = datestr(now, 'yyyymmdd_HHMM');
    archivePath = fullfile(outputDir, sprintf('%s-%s-%s.zip', appName, platformTag, stamp));
    if exist(archivePath, 'file') == 2
        delete(archivePath);
    end

    oldPwd = pwd;
    cleanupPwd = onCleanup(@()cd(oldPwd)); %#ok<NASGU>
    buildParent = fileparts(buildDir);
    buildLeaf = appLeafName(buildDir);
    cd(buildParent);
    zip(archivePath, buildLeaf);

    packageInfo = struct();
    packageInfo.BuildOutputDir = buildDir;
    packageInfo.ArchivePath = archivePath;

    fprintf('[BWAppManager] Standalone archive created: %s\n', archivePath);
end

function leaf = appLeafName(absPath)
    [~, leaf, ext] = fileparts(absPath);
    if ~isempty(ext)
        leaf = [leaf ext];
    end
end

