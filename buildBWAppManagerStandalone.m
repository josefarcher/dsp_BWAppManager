function buildInfo = buildBWAppManagerStandalone(outputRoot)
% buildBWAppManagerStandalone Build standalone BW App Manager executable.
%
% Usage:
%   buildInfo = buildBWAppManagerStandalone;
%   buildInfo = buildBWAppManagerStandalone('dist');
%
% Wrapper entrypoint that loads build/buildBWAppManagerStandaloneImpl.m.

    if nargin < 1
        outputRoot = 'dist';
    end

    buildDir = fullfile(fileparts(mfilename('fullpath')), 'build');
    addpath(buildDir);
    cleaner = onCleanup(@()rmpath(buildDir)); %#ok<NASGU>
    buildInfo = buildBWAppManagerStandaloneImpl(outputRoot);
end
