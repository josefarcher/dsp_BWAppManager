function varargout = openBWAppManager(catalogPath)
% openBWAppManager Launch the Bowers & Wilkins app manager.
%
% Usage:
%   openBWAppManager
%   app = openBWAppManager
%   openBWAppManager('C:\ProgramData\BowersWilkins\Apps')
%   openBWAppManager('C:\ProgramData\BowersWilkins\Apps;D:\BWApps')

    if nargin < 1
        catalogPath = '';
    end

    existing = [];
    if isappdata(0, 'BWAppManagerSingleton')
        try
            existing = getappdata(0, 'BWAppManagerSingleton');
            if ~(isa(existing, 'BWAppManager') && isvalid(existing))
                existing = [];
            end
        catch
            existing = [];
        end
    end

    if ~isempty(existing)
        try
            delete(existing);
        catch
        end
        try
            if isappdata(0, 'BWAppManagerSingleton')
                rmappdata(0, 'BWAppManagerSingleton');
            end
        catch
        end
    end

    appObj = BWAppManager(catalogPath);
    if nargout > 0
        varargout{1} = appObj;
    end
end
