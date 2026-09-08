classdef BWAppManager < handle
    % BWAppManager Central launcher for Bowers & Wilkins MATLAB/EXE apps.

    properties (Access = private)
        UIFigure
        RootGrid
        TilePanel
        TileGrid
        StatusLabel
        RemoveAppDropDown
        BetaModeSwitch

        CatalogPath = ''
        DiscoveryRoots = {}
        AppEntries = struct([])
        ShowBetaOnly = false
        TileButtonSize = 220
    end

    methods
        function app = BWAppManager(catalogPath)
            if nargin < 1
                catalogPath = '';
            end
            app.CatalogPath = app.resolveCatalogPath('');
            app.DiscoveryRoots = app.resolveDiscoveryRoots(catalogPath);
            app.loadCatalog();
            app.buildUi();
            app.renderTiles();
            app.appendStatus(sprintf('Loaded %d app(s).', numel(app.AppEntries)));

            try
                setappdata(0, 'BWAppManagerSingleton', app);
            catch
            end
        end

        function delete(app)
            if isappdata(0, 'BWAppManagerSingleton')
                try
                    existing = getappdata(0, 'BWAppManagerSingleton');
                    if isa(existing, 'BWAppManager') && isvalid(existing) && (existing == app)
                        rmappdata(0, 'BWAppManagerSingleton');
                    end
                catch
                end
            end

            if ~isempty(app.UIFigure) && isvalid(app.UIFigure)
                delete(app.UIFigure);
            end
        end

        function bringToFront(app)
            if isempty(app.UIFigure) || ~isvalid(app.UIFigure)
                % Recover from stale singleton state where the figure was closed.
                app.buildUi();
                app.renderTiles();
                app.appendStatus('App manager window restored.');
                return;
            end
            app.UIFigure.Visible = 'on';
            try
                app.UIFigure.WindowState = 'normal';
            catch
            end
            drawnow;
        end

        function setCatalogPath(app, catalogPath)
            app.DiscoveryRoots = app.resolveDiscoveryRoots(catalogPath);
            if isempty(app.DiscoveryRoots)
                app.appendStatus('No discovery roots configured.');
            else
                app.appendStatus(['Discovery roots set: ' strjoin(app.DiscoveryRoots, ' | ')]);
            end
        end

        function reloadCatalog(app)
            app.loadCatalog();
            app.renderTiles();
        end
    end

    methods (Access = private)
        %% Catalog
        function catalogPath = resolveCatalogPath(~, catalogPathIn)
            if nargin >= 2 && ~isempty(catalogPathIn)
                catalogPath = char(string(catalogPathIn));
                return;
            end

            snapshotDir = '';
            if ispc
                localData = getenv('LOCALAPPDATA');
                if ~isempty(localData)
                    snapshotDir = fullfile(localData, 'BowersWilkins', 'BWAppManager');
                end
            elseif ismac
                homeDir = getenv('HOME');
                if ~isempty(homeDir)
                    snapshotDir = fullfile(homeDir, 'Library', 'Application Support', 'BowersWilkins', 'BWAppManager');
                end
            else
                homeDir = getenv('HOME');
                if ~isempty(homeDir)
                    snapshotDir = fullfile(homeDir, '.local', 'state', 'bowerswilkins', 'bwappmanager');
                end
            end

            if isempty(snapshotDir)
                snapshotDir = tempdir;
            end
            catalogPath = fullfile(snapshotDir, 'bw_apps_catalog.json');
        end

        function roots = resolveDiscoveryRoots(app, discoveryRootsIn)
            if nargin < 2 || isempty(discoveryRootsIn)
                roots = app.defaultDiscoveryRoots();
                return;
            end

            txt = char(string(discoveryRootsIn));
            roots = app.splitPathList(txt);
            if isempty(roots)
                roots = {txt};
            end
            roots = app.uniquePaths(roots);
        end

        function roots = defaultDiscoveryRoots(app)
            roots = {};

            envRoots = app.splitPathList(getenv('BW_APP_MANIFEST_DIRS'));
            roots = [roots envRoots]; %#ok<AGROW>

            if ispc
                programData = getenv('PROGRAMDATA');
                localData = getenv('LOCALAPPDATA');
                roamingData = getenv('APPDATA');
                userProfile = getenv('USERPROFILE');
                systemDrive = getenv('SystemDrive');
                roots = [roots { ...
                    fullfile(programData, 'BowersWilkins', 'Apps'), ...
                    fullfile(programData, 'Bowers & Wilkins', 'Apps'), ...
                    fullfile(localData, 'BowersWilkins', 'Apps'), ...
                    fullfile(localData, 'Bowers & Wilkins', 'Apps'), ...
                    fullfile(roamingData, 'BowersWilkins', 'Apps'), ...
                    fullfile(roamingData, 'Bowers & Wilkins', 'Apps'), ...
                    fullfile(roamingData, 'MathWorks', 'MATLAB Add-Ons', 'Apps'), ...
                    fullfile(userProfile, 'AppData', 'Roaming', 'MathWorks', 'MATLAB Add-Ons', 'Apps'), ...
                    fullfile(systemDrive, 'Github', 'App'), ...
                    fullfile(systemDrive, 'Github', 'Apps'), ...
                    'C:\Github\App', ...
                    'C:\Github\Apps' ...
                    }]; %#ok<AGROW>
            elseif ismac
                homeDir = getenv('HOME');
                roots = [roots { ...
                    '/Library/Application Support/BowersWilkins/Apps', ...
                    '/Library/Application Support/Bowers & Wilkins/Apps', ...
                    fullfile(homeDir, 'Library', 'Application Support', 'BowersWilkins', 'Apps'), ...
                    fullfile(homeDir, 'Library', 'Application Support', 'Bowers & Wilkins', 'Apps') ...
                    }]; %#ok<AGROW>
            else
                homeDir = getenv('HOME');
                roots = [roots { ...
                    '/opt/bowerswilkins/apps', ...
                    '/usr/local/share/bowerswilkins/apps', ...
                    fullfile(homeDir, '.local', 'share', 'bowerswilkins', 'apps') ...
                    }]; %#ok<AGROW>
            end

            roots = app.uniquePaths(roots);
        end

        function loadCatalog(app)
            [entries, roots, manifests] = app.discoverInstalledApps();
            app.DiscoveryRoots = roots;
            app.AppEntries = entries;
            app.AppEntries = app.deduplicateApps(app.AppEntries);
            app.AppEntries = app.sortEntriesForDisplay(app.AppEntries);
            app.saveCatalog();
            app.appendStatus(sprintf('Discovered %d app(s) from %d manifest file(s).', ...
                numel(app.AppEntries), numel(manifests)));
        end

        function saveCatalog(app)
            payload = struct();
            payload.version = 1;
            payload.apps = app.AppEntries;
            try
                txt = jsonencode(payload);
                catalogDir = fileparts(app.CatalogPath);
                if ~isempty(catalogDir) && ~isfolder(catalogDir)
                    mkdir(catalogDir);
                end
                fid = fopen(app.CatalogPath, 'w');
                if fid < 0
                    app.appendStatus(['Could not open catalog for write: ' app.CatalogPath]);
                    return;
                end
                fwrite(fid, txt, 'char');
                fclose(fid);
            catch ex
                app.appendStatus(['Catalog save failed: ' ex.message]);
            end
        end

        function [entries, roots, manifestFiles] = discoverInstalledApps(app)
            roots = app.DiscoveryRoots;
            if isempty(roots)
                roots = app.defaultDiscoveryRoots();
            end
            roots = app.uniquePaths(roots);

            manifestFiles = app.discoverManifestFiles(roots);
            entries = repmat(app.emptyEntryTemplate(), 1, 0);
            for n = 1:numel(manifestFiles)
                manifestEntries = app.loadManifestEntries(manifestFiles{n});
                if isempty(manifestEntries)
                    continue;
                end
                entries = [entries manifestEntries]; %#ok<AGROW>
            end

            repoEntries = app.discoverLaunchFileApps(roots, manifestFiles);
            if ~isempty(repoEntries)
                entries = [entries repoEntries]; %#ok<AGROW>
            end

            entries = app.applyCatalogMigrations(entries);
            entries = app.applyDefaultIconPaths(entries);
        end

        function files = discoverManifestFiles(app, roots)
            manifestNames = {'bw_app_manifest.json', 'manifest.json'};
            files = {};

            for n = 1:numel(roots)
                rootPath = strtrim(char(string(roots{n})));
                if isempty(rootPath)
                    continue;
                end

                if isfile(rootPath)
                    [~, ~, ext] = fileparts(rootPath);
                    if strcmpi(ext, '.json')
                        files{end+1} = rootPath; %#ok<AGROW>
                    end
                    continue;
                end

                if ~isfolder(rootPath)
                    continue;
                end

                for m = 1:numel(manifestNames)
                    directPath = fullfile(rootPath, manifestNames{m});
                    if isfile(directPath)
                        files{end+1} = directPath; %#ok<AGROW>
                    end

                    matches = dir(fullfile(rootPath, '**', manifestNames{m}));
                    for k = 1:numel(matches)
                        files{end+1} = fullfile(matches(k).folder, matches(k).name); %#ok<AGROW>
                    end
                end
            end

            files = app.uniquePaths(files);
        end

        function entries = loadManifestEntries(app, manifestPath)
            entries = repmat(app.emptyEntryTemplate(), 1, 0);

            try
                raw = fileread(manifestPath);
                decoded = jsondecode(raw);
            catch ex
                app.appendStatus(['Manifest parse failed: ' manifestPath ' (' ex.message ')']);
                return;
            end

            rawApps = [];
            if isstruct(decoded) && isfield(decoded, 'apps')
                rawApps = decoded.apps;
            elseif isstruct(decoded)
                rawApps = decoded;
            end

            parsed = repmat(app.emptyEntryTemplate(), 1, 0);
            if isstruct(rawApps)
                parsed = repmat(app.emptyEntryTemplate(), 1, numel(rawApps));
                for n = 1:numel(rawApps)
                    entryIn = rawApps(n);
                    if isstruct(decoded)
                        entryIn = app.mergeManifestDefaultsForEntry(entryIn, decoded);
                    end
                    parsed(n) = app.normalizeEntry(entryIn);
                end
            else
                parsed = app.normalizeApps(rawApps);
            end
            if isempty(parsed)
                return;
            end

            manifestDir = fileparts(manifestPath);
            entries = repmat(app.emptyEntryTemplate(), 1, numel(parsed));
            for n = 1:numel(parsed)
                entries(n) = app.resolveManifestPaths(parsed(n), manifestDir);
            end
        end

        function entries = discoverLaunchFileApps(app, roots, manifestFiles)
            entries = repmat(app.emptyEntryTemplate(), 1, 0);
            seenLaunch = {};

            skipDirs = cell(1, numel(manifestFiles));
            for n = 1:numel(manifestFiles)
                skipDirs{n} = fileparts(manifestFiles{n});
            end

            for n = 1:numel(roots)
                rootPath = strtrim(char(string(roots{n})));
                if isempty(rootPath) || ~isfolder(rootPath)
                    continue;
                end

                repoDirs = {rootPath};
                subDirs = dir(rootPath);
                for k = 1:numel(subDirs)
                    d = subDirs(k);
                    if ~d.isdir || strcmp(d.name, '.') || strcmp(d.name, '..')
                        continue;
                    end
                    repoDirs{end+1} = fullfile(d.folder, d.name); %#ok<AGROW>
                end

                for k = 1:numel(repoDirs)
                    repoDir = repoDirs{k};
                    if app.pathInList(skipDirs, repoDir)
                        continue;
                    end

                    launchFiles = [ ...
                        dir(fullfile(repoDir, 'open*App.m')); ...
                        dir(fullfile(repoDir, 'DirectivityMeasurementManagerApp.m')) ...
                        ];

                    for m = 1:numel(launchFiles)
                        launchPath = fullfile(launchFiles(m).folder, launchFiles(m).name);
                        if app.pathInList(seenLaunch, launchPath)
                            continue;
                        end
                        seenLaunch{end+1} = launchPath; %#ok<AGROW>

                        [~, fnName] = fileparts(launchPath);
                        appName = app.prettyNameFromFunction(fnName);
                        appId = app.idFromName(appName);
                        iconPath = app.pickRepoIcon(repoDir);
                        entry = app.makeEntry(appId, appName, 'Bowers & Wilkins', ...
                            'Discovered from launch script.', 'matlab_function', ...
                            fnName, repoDir, {}, repoDir, iconPath, true);
                        entries(end+1) = entry; %#ok<AGROW>
                    end
                end
            end
        end

        function tf = pathInList(~, list, candidatePath)
            tf = false;
            cand = strtrim(char(string(candidatePath)));
            if isempty(cand)
                return;
            end
            for n = 1:numel(list)
                if strcmpi(strtrim(char(string(list{n}))), cand)
                    tf = true;
                    return;
                end
            end
        end

        function name = prettyNameFromFunction(~, fnName)
            name = char(string(fnName));
            name = regexprep(name, '^open', '', 'ignorecase');
            name = regexprep(name, 'App$', '', 'ignorecase');
            name = regexprep(name, '(?<=[a-z0-9])([A-Z])', ' $1');
            name = strrep(name, '_', ' ');
            name = strtrim(name);
            if isempty(name)
                name = char(string(fnName));
            end
        end

        function id = idFromName(~, nameIn)
            txt = lower(char(string(nameIn)));
            txt = regexprep(txt, '[^a-z0-9]+', '_');
            txt = regexprep(txt, '_+', '_');
            txt = regexprep(txt, '^_+|_+$', '');
            txt = regexprep(txt, '^bw_', '');
            if isempty(txt)
                txt = ['app_' char(java.util.UUID.randomUUID())];
            end
            id = ['bw_' txt];
        end

        function iconPath = pickRepoIcon(app, repoDir)
            iconPath = app.firstExistingPath({ ...
                fullfile(repoDir, 'assets', 'icon.png'), ...
                fullfile(repoDir, 'assets', 'logo.png') ...
                });
            if ~isempty(iconPath)
                return;
            end

            logos = dir(fullfile(repoDir, 'assets', '*logo*.png'));
            if ~isempty(logos)
                iconPath = fullfile(logos(1).folder, logos(1).name);
                return;
            end

            icons = dir(fullfile(repoDir, 'assets', '*icon*.png'));
            if ~isempty(icons)
                iconPath = fullfile(icons(1).folder, icons(1).name);
                return;
            end

            iconPath = app.managerLogoPath();
        end

        function entry = resolveManifestPaths(app, entryIn, manifestDir)
            entry = app.normalizeEntry(entryIn);

            if isempty(entry.sourcePath)
                entry.sourcePath = manifestDir;
            else
                entry.sourcePath = app.resolvePathRelativeTo(manifestDir, entry.sourcePath);
            end

            if isempty(entry.workingDir)
                entry.workingDir = entry.sourcePath;
            else
                entry.workingDir = app.resolvePathRelativeTo(manifestDir, entry.workingDir);
            end

            if ~isempty(entry.iconPath)
                entry.iconPath = app.resolvePathRelativeTo(manifestDir, entry.iconPath);
            end

            typeName = lower(char(string(entry.type)));
            if any(strcmp(typeName, {'matlab_script', 'executable'}))
                entry.launchTarget = app.resolvePathRelativeTo(manifestDir, entry.launchTarget);
            end
        end

        function outPath = resolvePathRelativeTo(app, baseDir, inPath)
            outPath = strtrim(char(string(inPath)));
            if isempty(outPath)
                return;
            end
            if app.isAbsolutePath(outPath)
                return;
            end
            outPath = fullfile(baseDir, outPath);
        end

        function tf = isAbsolutePath(~, inPath)
            p = char(string(inPath));
            tf = ~isempty(regexp(p, '^[A-Za-z]:[\\/]', 'once')) || ...
                startsWith(p, '\\') || startsWith(p, '/');
        end

        function out = uniquePaths(~, in)
            out = {};
            for n = 1:numel(in)
                p = strtrim(char(string(in{n})));
                if isempty(p)
                    continue;
                end
                if any(strcmpi(out, p))
                    continue;
                end
                out{end+1} = p; %#ok<AGROW>
            end
        end

        function parts = splitPathList(~, rawText)
            txt = strtrim(char(string(rawText)));
            if isempty(txt)
                parts = {};
                return;
            end

            chunks = strsplit(txt, pathsep);
            parts = {};
            for n = 1:numel(chunks)
                token = strtrim(chunks{n});
                if isempty(token)
                    continue;
                end
                parts{end+1} = token; %#ok<AGROW>
            end
        end

        function entries = defaultApps(app)
            entries = repmat(app.emptyEntryTemplate(), 1, 0);
        end

        function out = mergeMissingDefaultApps(~, entriesIn)
            out = entriesIn;
        end

        function entries = applyCatalogMigrations(app, entries)
            if isempty(entries)
                entries = repmat(app.emptyEntryTemplate(), 1, 0);
                return;
            end
            for n = 1:numel(entries)
                entries(n) = app.normalizeEntry(entries(n));
            end
        end

        function entries = applyDefaultIconPaths(app, entries)
            if isempty(entries)
                return;
            end
            fallbackIcon = app.managerLogoPath();
            for n = 1:numel(entries)
                entry = app.normalizeEntry(entries(n));
                if isempty(entry.iconPath) || exist(entry.iconPath, 'file') ~= 2
                    entry.iconPath = fallbackIcon;
                end
                entries(n) = entry;
            end
        end

        function p = firstExistingPath(~, candidates)
            p = '';
            for n = 1:numel(candidates)
                c = candidates{n};
                if ~isempty(c) && exist(c, 'file') == 2
                    p = c;
                    return;
                end
            end
        end

        function logoPath = managerLogoPath(app)
            thisFile = mfilename('fullpath');
            thisDir = fileparts(thisFile);
            logoPath = app.firstExistingPath({ ...
                fullfile(thisDir, 'resources', 'assets', 'bw_logo.png'), ...
                fullfile(thisDir, 'assets', 'bw_logo.png') ...
                });
        end

        function entry = makeEntry(app, id, name, vendor, description, type, launchTarget, sourcePath, args, workingDir, iconPath, enabled)
            entry = app.emptyEntryTemplate();
            entry.id = char(string(id));
            entry.name = char(string(name));
            entry.vendor = char(string(vendor));
            entry.description = char(string(description));
            entry.type = lower(char(string(type)));
            entry.launchTarget = char(string(launchTarget));
            entry.sourcePath = char(string(sourcePath));
            entry.args = args;
            entry.workingDir = char(string(workingDir));
            entry.iconPath = char(string(iconPath));
            entry.enabled = logical(enabled);
        end

        function entries = normalizeApps(app, inApps)
            if isempty(inApps)
                entries = repmat(app.emptyEntryTemplate(), 1, 0);
                return;
            end

            if isstruct(inApps)
                entries = repmat(app.emptyEntryTemplate(), 1, numel(inApps));
                for k = 1:numel(inApps)
                    entries(k) = app.normalizeEntry(inApps(k));
                end
            else
                entries = repmat(app.emptyEntryTemplate(), 1, 0);
            end
        end

        function entry = emptyEntryTemplate(~)
            entry = struct('id', '', 'name', '', 'vendor', 'Bowers & Wilkins', ...
                'description', '', 'type', 'matlab_function', 'launchTarget', '', ...
                'sourcePath', '', 'args', {{}}, 'workingDir', '', ...
                'iconPath', '', 'enabled', true, 'isBeta', false);
        end

        function entry = normalizeEntry(app, in)
            entry = app.emptyEntryTemplate();
            fields = fieldnames(entry);
            for n = 1:numel(fields)
                key = fields{n};
                if isfield(in, key)
                    entry.(key) = in.(key);
                end
            end

            if isempty(entry.id)
                entry.id = ['app_' char(java.util.UUID.randomUUID())];
            else
                entry.id = char(string(entry.id));
            end
            entry.name = char(string(entry.name));
            if isempty(entry.name)
                entry.name = 'Unnamed App';
            end
            entry.vendor = char(string(entry.vendor));
            if isempty(entry.vendor)
                entry.vendor = 'Bowers & Wilkins';
            end
            entry.description = char(string(entry.description));
            entry.type = lower(char(string(entry.type)));
            if isempty(entry.type)
                entry.type = 'matlab_function';
            end
            entry.launchTarget = char(string(entry.launchTarget));
            entry.sourcePath = char(string(entry.sourcePath));
            entry.workingDir = char(string(entry.workingDir));
            entry.iconPath = char(string(entry.iconPath));

            if ischar(entry.args) || isstring(entry.args)
                entry.args = app.parseArgsCsv(char(string(entry.args)));
            elseif ~iscell(entry.args)
                entry.args = {};
            end
            entry.enabled = app.asLogical(entry.enabled, true);
            entry.isBeta = app.extractBetaFlag(in, entry.isBeta);
        end

        function out = deduplicateApps(app, entries)
            if isempty(entries)
                out = repmat(app.emptyEntryTemplate(), 1, 0);
                return;
            end

            out = repmat(app.emptyEntryTemplate(), 1, 0);
            keys = {};
            for k = 1:numel(entries)
                entry = app.normalizeEntry(entries(k));
                id = lower(char(string(entry.id)));
                if isempty(id)
                    id = ['app_' char(java.util.UUID.randomUUID())];
                    entry.id = id;
                end
                idx = find(strcmp(keys, id), 1, 'first');
                if isempty(idx)
                    keys{end+1} = id; %#ok<AGROW>
                    out(end+1) = entry; %#ok<AGROW>
                else
                    out(idx) = entry;
                end
            end
        end

        function out = sortEntriesForDisplay(app, entries)
            if isempty(entries)
                out = repmat(app.emptyEntryTemplate(), 1, 0);
                return;
            end

            orderRanks = zeros(1, numel(entries));
            names = cell(1, numel(entries));
            for n = 1:numel(entries)
                entry = app.normalizeEntry(entries(n));
                entries(n) = entry;
                orderRanks(n) = app.displayOrderRank(entry);
                names{n} = lower(char(string(entry.name)));
            end

            keys = cell(1, numel(entries));
            for n = 1:numel(entries)
                keys{n} = sprintf('%04d_%s', orderRanks(n), names{n});
            end

            [~, idx] = sort(keys);
            out = entries(idx);
        end

        function rank = displayOrderRank(~, entry)
            id = lower(char(string(entry.id)));
            name = lower(char(string(entry.name)));
            label = [id ' ' name];

            if contains(label, 'transducer') || contains(label, 'driver')
                rank = 100;
            elseif contains(label, 'system designer')
                rank = 200;
            elseif contains(label, 'directivity')
                rank = 300;
            elseif contains(label, 'dsp designer')
                rank = 400;
            elseif contains(label, 'connected wireless')
                rank = 500;
            elseif contains(label, 'room correction') || contains(label, 'room ')
                rank = 600;
            elseif contains(label, 'audio analyser') || contains(label, 'audio analyzer')
                rank = 700;
            elseif contains(label, 'tuning tool') || strcmp(id, 'bw_tuning_tool')
                rank = 900;
            else
                rank = 800;
            end
        end

        function entry = mergeManifestDefaultsForEntry(app, rawEntry, manifestRoot)
            entry = rawEntry;
            if ~isstruct(rawEntry) || ~isstruct(manifestRoot) || numel(manifestRoot) ~= 1
                return;
            end

            rootMeta = struct();
            if isfield(manifestRoot, 'metadata') && isstruct(manifestRoot.metadata)
                rootMeta = manifestRoot.metadata;
            elseif isfield(manifestRoot, 'meta') && isstruct(manifestRoot.meta)
                rootMeta = manifestRoot.meta;
            end

            rootKeys = {'isBeta', 'beta', 'betaFlag', 'releaseChannel', 'channel', ...
                'stage', 'status', 'track', 'releaseType'};
            for n = 1:numel(rootKeys)
                key = rootKeys{n};
                if isfield(manifestRoot, key) && ~isfield(entry, key)
                    entry.(key) = manifestRoot.(key);
                end
            end

            if isfield(manifestRoot, 'version') && ~isfield(entry, 'version')
                rootVersion = manifestRoot.version;
                if isstruct(rootVersion) || ischar(rootVersion) || isstring(rootVersion)
                    entry.version = rootVersion;
                end
            end

            if ~isempty(fieldnames(rootMeta))
                if isfield(entry, 'metadata') && isstruct(entry.metadata)
                    entry.metadata = app.mergeMissingStructFields(entry.metadata, rootMeta);
                elseif isfield(entry, 'meta') && isstruct(entry.meta)
                    entry.meta = app.mergeMissingStructFields(entry.meta, rootMeta);
                else
                    entry.metadata = rootMeta;
                end
            end
        end

        function out = mergeMissingStructFields(~, current, defaults)
            out = current;
            if ~isstruct(defaults)
                return;
            end
            if ~isstruct(current)
                out = defaults;
                return;
            end

            keys = fieldnames(defaults);
            for n = 1:numel(keys)
                key = keys{n};
                if ~isfield(out, key)
                    out.(key) = defaults.(key);
                end
            end
        end

        function out = extractBetaFlag(app, in, defaultVal)
            out = defaultVal;
            [known, inferred] = app.inferBetaFromValue(in);
            if known
                out = inferred;
            end
        end

        function [known, isBeta] = inferBetaFromValue(app, valueIn)
            known = false;
            isBeta = false;

            if isstruct(valueIn)
                [known, isBeta] = app.inferBetaFromStruct(valueIn);
                return;
            end

            if ischar(valueIn) || isstring(valueIn)
                [known, isBeta] = app.inferBetaFromText(char(string(valueIn)));
            end
        end

        function [known, isBeta] = inferBetaFromStruct(app, inStruct)
            known = false;
            isBeta = false;
            if ~isstruct(inStruct)
                return;
            end

            trueKeys = {'isBeta', 'beta', 'betaFlag', 'isUnreleased', 'unreleased', 'preRelease', 'prerelease'};
            for n = 1:numel(trueKeys)
                key = trueKeys{n};
                if isfield(inStruct, key)
                    known = true;
                    isBeta = app.asLogical(inStruct.(key), false);
                    return;
                end
            end

            falseKeys = {'isReleased', 'released', 'stable', 'ga'};
            for n = 1:numel(falseKeys)
                key = falseKeys{n};
                if isfield(inStruct, key)
                    known = true;
                    isBeta = ~app.asLogical(inStruct.(key), true);
                    return;
                end
            end

            textKeys = {'channel', 'releaseChannel', 'stage', 'status', 'track', 'ring', ...
                'releaseType', 'tag', 'label'};
            for n = 1:numel(textKeys)
                key = textKeys{n};
                if isfield(inStruct, key)
                    [known, isBeta] = app.inferBetaFromValue(inStruct.(key));
                    if known
                        return;
                    end
                end
            end

            if isfield(inStruct, 'version')
                [known, isBeta] = app.inferBetaFromVersionValue(inStruct.version);
                if known
                    return;
                end
            end

            nestedKeys = {'metadata', 'meta', 'versionInfo'};
            for n = 1:numel(nestedKeys)
                key = nestedKeys{n};
                if isfield(inStruct, key) && isstruct(inStruct.(key))
                    [known, isBeta] = app.inferBetaFromStruct(inStruct.(key));
                    if known
                        return;
                    end
                end
            end
        end

        function [known, isBeta] = inferBetaFromVersionValue(app, versionValue)
            known = false;
            isBeta = false;

            if isstruct(versionValue)
                [known, isBeta] = app.inferBetaFromStruct(versionValue);
                if known
                    return;
                end
            end

            [known, isBeta] = app.inferBetaFromValue(versionValue);
        end

        function [known, isBeta] = inferBetaFromText(~, rawText)
            known = false;
            isBeta = false;

            txt = lower(strtrim(char(string(rawText))));
            if isempty(txt)
                return;
            end

            if ~isempty(regexp(txt, '(^|[^a-z0-9])(beta|alpha|preview|nightly|canary|unreleased|dev|rc[0-9]*)([^a-z0-9]|$)', 'once'))
                known = true;
                isBeta = true;
                return;
            end

            if ~isempty(regexp(txt, '(^|[^a-z0-9])(release|released|stable|production|prod|ga|public)([^a-z0-9]|$)', 'once'))
                known = true;
                isBeta = false;
                return;
            end

            if ~isempty(regexp(txt, '^r20\d{2}[ab]$', 'once'))
                known = true;
                isBeta = false;
                return;
            end

            if ~isempty(regexp(txt, '^\d+(\.\d+){0,3}$', 'once'))
                known = true;
                isBeta = false;
                return;
            end

            if ~isempty(regexp(txt, '^\d+[a-z]$', 'once')) || ...
                    ~isempty(regexp(txt, '^\d+(\.\d+){0,3}[ab]$', 'once')) || ...
                    ~isempty(regexp(txt, '^\d+(\.\d+){0,3}[-_ ](alpha|beta|rc[0-9]*|preview|dev)$', 'once'))
                known = true;
                isBeta = true;
            end
        end

        function indices = visibleEntryIndices(app)
            indices = [];
            for n = 1:numel(app.AppEntries)
                entry = app.normalizeEntry(app.AppEntries(n));
                isBeta = app.asLogical(entry.isBeta, false);
                if app.ShowBetaOnly && isBeta
                    indices(end+1) = n; %#ok<AGROW>
                elseif ~app.ShowBetaOnly && ~isBeta
                    indices(end+1) = n; %#ok<AGROW>
                end
            end
        end

        function value = betaSwitchValue(app)
            if app.ShowBetaOnly
                value = 'Beta';
            else
                value = 'Released';
            end
        end

        function syncBetaSwitch(app)
            if isempty(app.BetaModeSwitch) || ~isvalid(app.BetaModeSwitch)
                return;
            end
            desired = app.betaSwitchValue();
            current = char(string(app.BetaModeSwitch.Value));
            if ~strcmpi(current, desired)
                app.BetaModeSwitch.Value = desired;
            end
        end

        %% UI
        function buildUi(app)
            app.UIFigure = uifigure('Name', 'Bowers & Wilkins App Manager', ...
                'Position', [120 80 1240 820]);

            app.RootGrid = uigridlayout(app.UIFigure, [3 1]);
            app.RootGrid.RowHeight = {'fit', '1x', 'fit'};
            app.RootGrid.Padding = [12 12 12 12];
            app.RootGrid.RowSpacing = 8;

            top = uipanel(app.RootGrid, 'BorderType', 'none');
            top.Layout.Row = 1;
            topGrid = uigridlayout(top, [2 11]);
            topGrid.RowHeight = {'fit', 'fit'};
            topGrid.ColumnWidth = {'1x', 'fit', 'fit', 'fit', 'fit', 240, 'fit', 'fit', 'fit', 'fit', 'fit'};
            topGrid.Padding = [0 0 0 0];
            topGrid.ColumnSpacing = 8;

            titleLbl = uilabel(topGrid, 'Text', 'Bowers & Wilkins App Manager');
            titleLbl.FontSize = 26;
            titleLbl.FontWeight = 'bold';
            titleLbl.Layout.Row = 1;
            titleLbl.Layout.Column = [1 11];

            subtitle = uilabel(topGrid, 'Text', 'Installed apps are discovered from manifest files.');
            subtitle.FontColor = [0.32 0.32 0.32];
            subtitle.Layout.Row = 2;
            subtitle.Layout.Column = 1;

            addBtn = uibutton(topGrid, 'push', 'Text', 'Rescan', ...
                'ButtonPushedFcn', @(~, ~)app.reloadCatalog());
            addBtn.Layout.Row = 2;
            addBtn.Layout.Column = 2;

            importBtn = uibutton(topGrid, 'push', 'Text', 'Open Install Root', ...
                'ButtonPushedFcn', @(~, ~)app.onOpenInstallRoot());
            importBtn.Layout.Row = 2;
            importBtn.Layout.Column = 3;

            reloadBtn = uibutton(topGrid, 'push', 'Text', 'Manifest Template', ...
                'ButtonPushedFcn', @(~, ~)app.onOpenManifestTemplate());
            reloadBtn.Layout.Row = 2;
            reloadBtn.Layout.Column = 4;

            saveBtn = uibutton(topGrid, 'push', 'Text', 'Save Snapshot', ...
                'ButtonPushedFcn', @(~, ~)app.onSaveRequested());
            saveBtn.Layout.Row = 2;
            saveBtn.Layout.Column = 5;

            app.RemoveAppDropDown = uidropdown(topGrid, 'Items', {'-'}, 'Value', '-');
            app.RemoveAppDropDown.Layout.Row = 2;
            app.RemoveAppDropDown.Layout.Column = 6;
            app.RemoveAppDropDown.Enable = 'off';
            app.RemoveAppDropDown.Visible = 'off';

            removeBtn = uibutton(topGrid, 'push', 'Text', 'Installed Only', ...
                'ButtonPushedFcn', @(~, ~)app.appendStatus('Manual app edits are disabled in installed-app mode.'));
            removeBtn.Layout.Row = 2;
            removeBtn.Layout.Column = 7;
            removeBtn.Enable = 'off';
            removeBtn.Visible = 'off';

            openCatalogBtn = uibutton(topGrid, 'push', 'Text', 'Open Snapshot', ...
                'ButtonPushedFcn', @(~, ~)app.onOpenCatalogFile());
            openCatalogBtn.Layout.Row = 2;
            openCatalogBtn.Layout.Column = 8;

            refreshTilesBtn = uibutton(topGrid, 'push', 'Text', 'Refresh View', ...
                'ButtonPushedFcn', @(~, ~)app.renderTiles());
            refreshTilesBtn.Layout.Row = 2;
            refreshTilesBtn.Layout.Column = 9;

            betaLbl = uilabel(topGrid, 'Text', 'Release Filter');
            betaLbl.Layout.Row = 2;
            betaLbl.Layout.Column = 10;

            app.BetaModeSwitch = uiswitch(topGrid, 'slider', ...
                'Items', {'Released', 'Beta'}, ...
                'Value', app.betaSwitchValue(), ...
                'ValueChangedFcn', @(src, ~)app.onBetaFilterChanged(src));
            app.BetaModeSwitch.Layout.Row = 2;
            app.BetaModeSwitch.Layout.Column = 11;

            app.TilePanel = uipanel(app.RootGrid, 'Title', 'Bowers & Wilkins Apps');
            app.TilePanel.Layout.Row = 2;
            if isprop(app.TilePanel, 'Scrollable')
                app.TilePanel.Scrollable = 'on';
            end

            app.TileGrid = uigridlayout(app.TilePanel, [1 3]);
            app.TileGrid.ColumnWidth = {app.TileButtonSize, app.TileButtonSize, app.TileButtonSize};
            app.TileGrid.RowHeight = {app.TileButtonSize};
            app.TileGrid.Padding = [10 10 10 10];
            app.TileGrid.RowSpacing = 10;
            app.TileGrid.ColumnSpacing = 10;

            app.StatusLabel = uilabel(app.RootGrid, 'Text', 'Ready');
            app.StatusLabel.Layout.Row = 3;
            app.StatusLabel.FontColor = [0.35 0.35 0.35];
        end

        function renderTiles(app)
            if isempty(app.TileGrid) || ~isvalid(app.TileGrid)
                return;
            end
            app.syncBetaSwitch();

            delete(app.TileGrid.Children);
            app.updateRemoveDropDown();

            visibleIdx = app.visibleEntryIndices();

            if isempty(visibleIdx)
                app.TileGrid.RowHeight = {'1x'};
                app.TileGrid.ColumnWidth = {'1x', '1x', '1x'};
                if isempty(app.AppEntries)
                    msgText = 'No installed apps found. Add manifests or launch scripts, then click "Rescan".';
                elseif app.ShowBetaOnly
                    msgText = 'No beta apps found. Toggle filter to Released or update app metadata.';
                else
                    msgText = 'No released apps found. Toggle filter to Beta or update app metadata.';
                end
                msg = uilabel(app.TileGrid, 'Text', msgText, 'FontAngle', 'italic');
                msg.Layout.Row = 1;
                msg.Layout.Column = [1 3];
                return;
            end

            n = numel(visibleIdx);
            tileSize = app.TileButtonSize;
            nCols = max(1, ceil(sqrt(n)));
            if ~isempty(app.TilePanel) && isvalid(app.TilePanel)
                try
                    panelPos = app.TilePanel.InnerPosition;
                catch
                    panelPos = app.TilePanel.Position;
                end
                pad = app.TileGrid.Padding;
                usableWidth = max(1, panelPos(3) - pad(1) - pad(3));
                nColsByWidth = floor((usableWidth + app.TileGrid.ColumnSpacing) / (tileSize + app.TileGrid.ColumnSpacing));
                nCols = max(1, min(n, nColsByWidth));
            end
            nRows = ceil(n / nCols);
            app.TileGrid.RowHeight = repmat({tileSize}, 1, nRows);
            app.TileGrid.ColumnWidth = repmat({tileSize}, 1, nCols);

            for k = 1:n
                row = floor((k - 1) / nCols) + 1;
                col = mod(k - 1, nCols) + 1;
                entryIdx = visibleIdx(k);
                entry = app.AppEntries(entryIdx);

                iconPath = app.resolveIconPath(entry);
                launchBtn = uibutton(app.TileGrid, 'push', 'Text', '');
                launchBtn.Layout.Row = row;
                launchBtn.Layout.Column = col;
                launchBtn.Tooltip = sprintf('%s\n%s', entry.name, entry.description);
                if ~isempty(iconPath)
                    launchBtn.Icon = iconPath;
                end
                if entry.enabled
                    launchBtn.ButtonPushedFcn = @(~, ~)app.onLaunchApp(entryIdx);
                else
                    launchBtn.Enable = 'off';
                end
            end
        end

        function updateRemoveDropDown(app)
            if isempty(app.RemoveAppDropDown) || ~isvalid(app.RemoveAppDropDown)
                return;
            end

            visibleIdx = app.visibleEntryIndices();
            if isempty(visibleIdx)
                app.RemoveAppDropDown.Items = {'-'};
                app.RemoveAppDropDown.Value = '-';
                return;
            end

            items = cell(1, numel(visibleIdx));
            for n = 1:numel(visibleIdx)
                idx = visibleIdx(n);
                items{n} = sprintf('%s (%s)', app.AppEntries(idx).name, app.AppEntries(idx).id);
            end
            app.RemoveAppDropDown.Items = items;
            if ~any(strcmp(items, app.RemoveAppDropDown.Value))
                app.RemoveAppDropDown.Value = items{1};
            end
        end

        function onAddApp(app)
            entry = app.showAppEditor([]);
            if isempty(entry)
                return;
            end

            if isempty(app.AppEntries)
                app.AppEntries = entry;
            else
                app.AppEntries(end+1) = entry;
            end
            app.AppEntries = app.deduplicateApps(app.AppEntries);
            app.saveCatalog();
            app.renderTiles();
            app.appendStatus(['Added app: ' entry.name]);
        end

        function onRemoveSelectedApp(app)
            if isempty(app.AppEntries)
                app.appendStatus('No apps to remove.');
                return;
            end

            visibleIdx = app.visibleEntryIndices();
            if isempty(visibleIdx)
                app.appendStatus('No apps available for the current filter.');
                return;
            end

            selected = char(string(app.RemoveAppDropDown.Value));
            ids = cell(1, numel(visibleIdx));
            for n = 1:numel(visibleIdx)
                idx = visibleIdx(n);
                ids{n} = sprintf('%s (%s)', app.AppEntries(idx).name, app.AppEntries(idx).id);
            end
            localIdx = find(strcmp(ids, selected), 1, 'first');
            if isempty(localIdx)
                app.appendStatus('Select an app from the remove menu first.');
                return;
            end

            idx = visibleIdx(localIdx);
            removedName = app.AppEntries(idx).name;
            app.AppEntries(idx) = [];
            app.saveCatalog();
            app.renderTiles();
            app.appendStatus(['Removed app: ' removedName]);
        end

        function onBetaFilterChanged(app, switchOrValue)
            if ischar(switchOrValue) || isstring(switchOrValue)
                switchValue = char(string(switchOrValue));
            elseif isobject(switchOrValue) && isprop(switchOrValue, 'Value')
                switchValue = char(string(switchOrValue.Value));
            else
                switchValue = app.betaSwitchValue();
            end
            app.ShowBetaOnly = strcmpi(strtrim(lower(switchValue)), 'beta');
            app.syncBetaSwitch();
            app.renderTiles();
            if app.ShowBetaOnly
                app.appendStatus('Release filter: Beta apps only.');
            else
                app.appendStatus('Release filter: Released apps only.');
            end
        end

        function onImportCatalog(app)
            [fileName, filePath] = uigetfile({'*.json', 'JSON Catalog (*.json)'}, 'Import app catalog');
            if isequal(fileName, 0)
                return;
            end

            targetFile = fullfile(filePath, fileName);
            try
                raw = fileread(targetFile);
                decoded = jsondecode(raw);
                importApps = [];
                if isstruct(decoded) && isfield(decoded, 'apps')
                    importApps = decoded.apps;
                elseif isstruct(decoded)
                    importApps = decoded;
                end

                importApps = app.normalizeApps(importApps);
                if isempty(importApps)
                    app.appendStatus('Import ignored: no apps found.');
                    return;
                end

                app.AppEntries = [app.AppEntries importApps];
                app.AppEntries = app.deduplicateApps(app.AppEntries);
                app.saveCatalog();
                app.renderTiles();
                app.appendStatus(sprintf('Imported %d app(s).', numel(importApps)));
            catch ex
                app.appendStatus(['Catalog import failed: ' ex.message]);
            end
        end

        function onOpenInstallRoot(app)
            roots = app.DiscoveryRoots;
            if isempty(roots)
                roots = app.defaultDiscoveryRoots();
            end

            openTarget = '';
            for n = 1:numel(roots)
                cand = roots{n};
                if isfolder(cand)
                    openTarget = cand;
                    break;
                end
                if isfile(cand)
                    openTarget = fileparts(cand);
                    break;
                end
            end

            if isempty(openTarget)
                if isempty(roots)
                    app.appendStatus('No install roots configured. Set BW_APP_MANIFEST_DIRS and click Rescan.');
                else
                    app.appendStatus(['Install roots configured, but not found: ' strjoin(roots, ' | ')]);
                end
                return;
            end

            try
                winopen(openTarget);
            catch
                app.appendStatus(['Install root: ' openTarget]);
            end
        end

        function onOpenManifestTemplate(app)
            thisFile = mfilename('fullpath');
            thisDir = fileparts(thisFile);
            templatePath = app.firstExistingPath({ ...
                fullfile(thisDir, 'resources', 'bw_app_manifest.template.json'), ...
                fullfile(thisDir, 'bw_app_manifest.template.json') ...
                });
            if isempty(templatePath) || exist(templatePath, 'file') ~= 2
                app.appendStatus('Manifest template not found.');
                return;
            end
            try
                winopen(templatePath);
            catch
                app.appendStatus(['Manifest template: ' templatePath]);
            end
        end

        function onOpenCatalogFile(app)
            if exist(app.CatalogPath, 'file') ~= 2
                app.saveCatalog();
            end
            try
                winopen(app.CatalogPath);
            catch
                app.appendStatus(['Catalog file: ' app.CatalogPath]);
            end
        end

        function onSaveRequested(app)
            app.saveCatalog();
            app.appendStatus('Discovery snapshot saved.');
        end

        function entry = showAppEditor(app, currentEntry)
            entry = [];
            isEdit = ~isempty(currentEntry);
            if isEdit
                seed = app.normalizeEntry(currentEntry);
            else
                seed = app.emptyEntryTemplate();
                seed.id = ['app_' char(java.util.UUID.randomUUID())];
                seed.vendor = 'Bowers & Wilkins';
                seed.type = 'matlab_function';
                seed.enabled = true;
                seed.iconPath = app.managerLogoPath();
            end

            dlg = uifigure('Name', 'Add App', 'Position', [360 200 700 500], 'WindowStyle', 'modal');
            dlg.CloseRequestFcn = @onCancel;

            root = uigridlayout(dlg, [11 3]);
            root.RowHeight = {'fit', 'fit', 'fit', 'fit', 'fit', 'fit', 'fit', 'fit', 'fit', '1x', 'fit'};
            root.ColumnWidth = {130, '1x', 'fit'};
            root.Padding = [12 12 12 12];
            root.RowSpacing = 8;
            root.ColumnSpacing = 8;

            uilabel(root, 'Text', 'Name');
            nameField = uieditfield(root, 'text', 'Value', seed.name); nameField.Layout.Column = 2;
            uilabel(root, 'Text', '');

            uilabel(root, 'Text', 'Vendor');
            vendorField = uieditfield(root, 'text', 'Value', seed.vendor); vendorField.Layout.Column = 2;
            uilabel(root, 'Text', '');

            uilabel(root, 'Text', 'Description');
            descField = uieditfield(root, 'text', 'Value', seed.description); descField.Layout.Column = 2;
            uilabel(root, 'Text', '');

            uilabel(root, 'Text', 'Launch type');
            typeField = uidropdown(root, 'Items', {'matlab_function', 'matlab_command', 'matlab_script', 'executable', 'command'}, 'Value', seed.type);
            typeField.Layout.Column = 2;
            uilabel(root, 'Text', '');

            uilabel(root, 'Text', 'Source path');
            sourceField = uieditfield(root, 'text', 'Value', seed.sourcePath); sourceField.Layout.Column = 2;
            sourceBrowse = uibutton(root, 'push', 'Text', 'Browse', 'ButtonPushedFcn', @(~, ~)onBrowseFolder(sourceField));
            sourceBrowse.Layout.Column = 3;

            uilabel(root, 'Text', 'Launch target');
            targetField = uieditfield(root, 'text', 'Value', seed.launchTarget); targetField.Layout.Column = 2;
            targetBrowse = uibutton(root, 'push', 'Text', 'Browse', 'ButtonPushedFcn', @(~, ~)onBrowseTarget(typeField, targetField));
            targetBrowse.Layout.Column = 3;

            uilabel(root, 'Text', 'Args (CSV)');
            argsField = uieditfield(root, 'text', 'Value', app.argsToCsv(seed.args)); argsField.Layout.Column = 2;
            uilabel(root, 'Text', '');

            uilabel(root, 'Text', 'Working dir');
            workingField = uieditfield(root, 'text', 'Value', seed.workingDir); workingField.Layout.Column = 2;
            workingBrowse = uibutton(root, 'push', 'Text', 'Browse', 'ButtonPushedFcn', @(~, ~)onBrowseFolder(workingField));
            workingBrowse.Layout.Column = 3;

            uilabel(root, 'Text', 'Icon path');
            iconField = uieditfield(root, 'text', 'Value', seed.iconPath); iconField.Layout.Column = 2;
            iconBrowse = uibutton(root, 'push', 'Text', 'Browse', 'ButtonPushedFcn', @(~, ~)onBrowseIcon(iconField));
            iconBrowse.Layout.Column = 3;

            uilabel(root, 'Text', 'Enabled');
            enabledCheck = uicheckbox(root, 'Text', '', 'Value', seed.enabled); enabledCheck.Layout.Column = 2;
            uilabel(root, 'Text', '');

            actions = uigridlayout(root, [1 2]);
            actions.Layout.Row = 11;
            actions.Layout.Column = [1 3];
            actions.ColumnWidth = {'1x', '1x'};
            actions.Padding = [0 0 0 0];
            actions.ColumnSpacing = 8;
            uibutton(actions, 'push', 'Text', 'Cancel', 'ButtonPushedFcn', @onCancel);
            uibutton(actions, 'push', 'Text', 'Save', 'ButtonPushedFcn', @onSave);

            uiwait(dlg);

            function onSave(~, ~)
                out = seed;
                out.name = strtrim(char(string(nameField.Value)));
                out.vendor = strtrim(char(string(vendorField.Value)));
                out.description = strtrim(char(string(descField.Value)));
                out.type = strtrim(char(string(typeField.Value)));
                out.sourcePath = strtrim(char(string(sourceField.Value)));
                out.launchTarget = strtrim(char(string(targetField.Value)));
                out.args = app.parseArgsCsv(char(string(argsField.Value)));
                out.workingDir = strtrim(char(string(workingField.Value)));
                out.iconPath = strtrim(char(string(iconField.Value)));
                out.enabled = enabledCheck.Value;

                if isempty(out.name)
                    uialert(dlg, 'Name is required.', 'Validation');
                    return;
                end
                if isempty(out.launchTarget)
                    uialert(dlg, 'Launch target is required.', 'Validation');
                    return;
                end
                if isempty(out.id)
                    out.id = ['app_' char(java.util.UUID.randomUUID())];
                end

                entry = app.normalizeEntry(out);
                uiresume(dlg);
                delete(dlg);
            end

            function onCancel(~, ~)
                entry = [];
                try
                    uiresume(dlg);
                catch
                end
                if isvalid(dlg)
                    delete(dlg);
                end
            end
        end

        function onBrowseFolder(~, field)
            dirPath = uigetdir(pwd, 'Select folder');
            if isequal(dirPath, 0)
                return;
            end
            field.Value = dirPath;
        end

        function onBrowseTarget(~, typeField, field)
            typeName = char(string(typeField.Value));
            switch lower(typeName)
                case 'matlab_script'
                    [f, p] = uigetfile({'*.m', 'MATLAB script (*.m)'; '*.*', 'All files'}, 'Select script');
                case 'executable'
                    [f, p] = uigetfile({'*.exe', 'Executable (*.exe)'; '*.*', 'All files'}, 'Select executable');
                otherwise
                    [f, p] = uigetfile({'*.*', 'All files'}, 'Select target file');
            end
            if isequal(f, 0)
                return;
            end
            field.Value = fullfile(p, f);
        end

        function onBrowseIcon(~, field)
            [f, p] = uigetfile({'*.png;*.jpg;*.jpeg;*.ico', 'Image files'; '*.*', 'All files'}, 'Select icon');
            if isequal(f, 0)
                return;
            end
            field.Value = fullfile(p, f);
        end

        function iconPath = resolveIconPath(app, entry)
            iconPath = '';
            if isfield(entry, 'iconPath') && ~isempty(entry.iconPath) && exist(entry.iconPath, 'file') == 2
                iconPath = entry.iconPath;
                return;
            end
            fallback = app.managerLogoPath();
            if ~isempty(fallback) && exist(fallback, 'file') == 2
                iconPath = fallback;
            end
        end

        %% Launching
        function onLaunchApp(app, idx)
            if idx < 1 || idx > numel(app.AppEntries)
                return;
            end

            entry = app.AppEntries(idx);
            if ~entry.enabled
                app.appendStatus(['App is disabled: ' entry.name]);
                return;
            end

            originalDir = '';
            restoreDir = false;
            try
                if ~isempty(entry.workingDir) && isfolder(entry.workingDir)
                    originalDir = pwd;
                    cd(entry.workingDir);
                    restoreDir = true;
                end

                switch lower(entry.type)
                    case 'matlab_function'
                        app.launchMatlabFunction(entry);
                    case 'matlab_command'
                        app.launchMatlabCommand(entry);
                    case 'matlab_script'
                        app.launchMatlabScript(entry);
                    case 'executable'
                        app.launchExecutable(entry);
                    case 'command'
                        app.launchCommand(entry);
                    otherwise
                        error('Unsupported launch type "%s".', entry.type);
                end

                app.appendStatus(['Launched: ' entry.name]);
            catch ex
                app.appendStatus(['Launch failed (' entry.name '): ' ex.message]);
            end

            if restoreDir
                try
                    cd(originalDir);
                catch
                end
            end
        end

        function launchMatlabFunction(~, entry)
            if ~isempty(entry.sourcePath) && isfolder(entry.sourcePath)
                addpath(genpath(entry.sourcePath));
            end
            if isempty(entry.launchTarget)
                error('Missing function name.');
            end
            fh = str2func(entry.launchTarget);
            if isempty(entry.args)
                feval(fh);
            else
                feval(fh, entry.args{:});
            end
        end

        function launchMatlabCommand(~, entry)
            if ~isempty(entry.sourcePath) && isfolder(entry.sourcePath)
                addpath(genpath(entry.sourcePath));
            end
            cmd = strtrim(char(string(entry.launchTarget)));
            if isempty(cmd)
                error('Missing MATLAB command string.');
            end
            evalin('base', cmd);
        end

        function launchMatlabScript(~, entry)
            scriptPath = entry.launchTarget;
            if ~isfile(scriptPath) && ~isempty(entry.sourcePath)
                candidate = fullfile(entry.sourcePath, scriptPath);
                if isfile(candidate)
                    scriptPath = candidate;
                end
            end
            if ~isfile(scriptPath)
                error('Script not found: %s', scriptPath);
            end
            run(scriptPath);
        end

        function launchExecutable(~, entry)
            exePath = entry.launchTarget;
            if ~isfile(exePath) && ~isempty(entry.sourcePath)
                candidate = fullfile(entry.sourcePath, exePath);
                if isfile(candidate)
                    exePath = candidate;
                end
            end
            if ~isfile(exePath)
                error('Executable not found: %s', exePath);
            end

            argLine = '';
            for n = 1:numel(entry.args)
                tok = char(string(entry.args{n}));
                if isempty(tok)
                    continue;
                end
                if contains(tok, ' ')
                    tok = ['"' tok '"'];
                end
                argLine = [argLine ' ' tok]; %#ok<AGROW>
            end

            cmd = sprintf('cmd /c start "" "%s"%s', exePath, argLine);
            [status, out] = system(cmd);
            if status ~= 0
                out = strtrim(out);
                if isempty(out)
                    out = 'unknown system error';
                end
                error('Executable launch failed: %s', out);
            end
        end

        function launchCommand(~, entry)
            cmd = strtrim(char(string(entry.launchTarget)));
            if isempty(cmd)
                error('Missing command string.');
            end
            [status, out] = system(cmd);
            if status ~= 0
                out = strtrim(out);
                if isempty(out)
                    out = 'unknown command error';
                end
                error('Command failed: %s', out);
            end
        end

        %% Utilities
        function out = parseArgsCsv(~, csvText)
            txt = strtrim(char(string(csvText)));
            if isempty(txt)
                out = {};
                return;
            end
            parts = regexp(txt, ',', 'split');
            out = cell(0, 1);
            for n = 1:numel(parts)
                token = strtrim(parts{n});
                if isempty(token)
                    continue;
                end
                if numel(token) >= 2
                    if (token(1) == '"' && token(end) == '"') || (token(1) == '''' && token(end) == '''')
                        token = token(2:end-1);
                    end
                end
                out{end+1, 1} = token; %#ok<AGROW>
            end
        end

        function txt = argsToCsv(~, args)
            if isempty(args)
                txt = '';
                return;
            end
            if ischar(args) || isstring(args)
                txt = char(string(args));
                return;
            end
            if ~iscell(args)
                txt = '';
                return;
            end
            parts = cell(numel(args), 1);
            for n = 1:numel(args)
                parts{n} = char(string(args{n}));
            end
            txt = strjoin(parts, ',');
        end

        function out = asLogical(~, in, defaultVal)
            if nargin < 3
                defaultVal = false;
            end
            if islogical(in)
                out = in;
                return;
            end
            if isnumeric(in)
                out = (in ~= 0);
                return;
            end
            s = lower(strtrim(char(string(in))));
            if any(strcmp(s, {'1', 'true', 'yes', 'on'}))
                out = true;
            elseif any(strcmp(s, {'0', 'false', 'no', 'off'}))
                out = false;
            else
                out = defaultVal;
            end
        end

        function appendStatus(app, msg)
            if isempty(app.StatusLabel) || ~isvalid(app.StatusLabel)
                return;
            end
            app.StatusLabel.Text = sprintf('[%s] %s', datestr(now, 'HH:MM:SS'), char(string(msg)));
            drawnow limitrate;
        end
    end
end
