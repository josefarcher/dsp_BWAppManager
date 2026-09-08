# dsp_BWAppManager

Bowers & Wilkins App Manager (MATLAB) for launching installed B&W apps from one place.

## Documentation

- Install guide: `docs/INSTALL.md`
- Packaging guide: `docs/PACKAGING.md`
- Manifest authoring guide: `docs/AUTHORING.md`

## Run

From MATLAB:

```matlab
cd('C:\Github\dsp_BWAppManager');
openBWAppManager;
```

Optionally override discovery roots (single path or path-list):

```matlab
openBWAppManager('C:\ProgramData\BowersWilkins\Apps');
openBWAppManager('C:\ProgramData\BowersWilkins\Apps;D:\BWApps');
```

## UI behavior

- Apps are shown as large logo cards.
- Click a card to launch the app.
- `Rescan` refreshes installed app discovery.
- `Release Filter` switch toggles visible apps:
  - `Released`: shows only released apps.
  - `Beta`: shows only beta/unreleased apps.
- `Open Install Root` opens the first detected install root.
- `Manifest Template` opens the template used by app installers.
- `Open Snapshot` opens the latest discovery snapshot (`bw_apps_catalog.json`) in user app-data.

## Installed App Discovery

- Discovery is manifest-based. The manager scans for `bw_app_manifest.json` and `manifest.json`.
- Fallback discovery (for repo/dev mode): scans for `open*App.m` and `DirectivityMeasurementManagerApp.m` under discovery roots.
- Beta detection supports these manifest fields:
  - `isBeta` (preferred)
  - `beta` or `betaFlag`
  - `metadata.beta` / `metadata.isBeta` (also `meta.beta` / `meta.isBeta`)
  - `version` object/text (for example `version.channel`, `version.stage`, `version.status`, `version.tag`, `version.label`, or a text value like `13a`/`2.5.0-beta`)
  - Manifest-level defaults are also read and applied to each app entry when app-level beta/version fields are missing.
- Optional env override: `BW_APP_MANIFEST_DIRS` (path-separated list, e.g. `;` on Windows).
- Default roots:
  - Windows: `%PROGRAMDATA%\BowersWilkins\Apps`, `%LOCALAPPDATA%\BowersWilkins\Apps`, `%APPDATA%\BowersWilkins\Apps` (and `Bowers & Wilkins` variants)
  - macOS: `/Library/Application Support/BowersWilkins/Apps` and `~/Library/Application Support/BowersWilkins/Apps`
  - Linux: `/opt/bowerswilkins/apps`, `/usr/local/share/bowerswilkins/apps`, `~/.local/share/bowerswilkins/apps`
- Manifest template: `resources/bw_app_manifest.template.json`
- Supported launch types:
  - `matlab_function`
  - `matlab_command`
  - `matlab_script`
  - `executable`
  - `command`

Notes:
- Relative paths in manifest fields are resolved relative to the manifest file location.
- `bw_apps_catalog.json` is generated as a snapshot of discovered apps in user app-data; it is not the source of truth.

## Build standalone + packages

Recommended one-command packaging:

```matlab
cd('C:\Github\dsp_BWAppManager');
pkg = packageBWAppManagerStandalone;
disp(pkg.ArchivePath);
```

Or two-step flow:

1. Build standalone executable in MATLAB:

```matlab
cd('C:\Github\dsp_BWAppManager');
buildBWAppManagerStandalone;
```

2. Package for Windows (PowerShell):

```powershell
cd C:\Github\dsp_BWAppManager
.\build\build_windows_installer.ps1
```

2a. Build a proper Windows installer `.exe` (Inno Setup):

```powershell
cd C:\Github\dsp_BWAppManager
.\build\build_windows_setup_exe.ps1 -BuildDir "dist\win64" -OutputDir "dist\installer" -AppName "BWAppManager" -AppVersion "2.52"
```

3. Package for macOS (Terminal):

```bash
cd /path/to/dsp_BWAppManager
./build/build_macos_installer.sh
```

These packaging scripts create distributable archives. You can wrap them with MSI/.pkg tooling later if needed.
