# Install Guide

This repo supports two install models:

1. MATLAB source install (for developers)
2. Standalone desktop app package (for end users without source setup)

## Prerequisites

- MATLAB R2022b+ recommended
- MATLAB Compiler is required only for standalone packaging

## Option 1: MATLAB Source Install

### Windows

```powershell
cd C:\Github\dsp_BWAppManager
matlab -batch "cd('C:\Github\dsp_BWAppManager'); openBWAppManager;"
```

### macOS

```bash
cd /path/to/dsp_BWAppManager
matlab -batch "cd('/path/to/dsp_BWAppManager'); openBWAppManager;"
```

## Option 2: Install From Standalone Package

Build the package first (see `PACKAGING.md`), then:

1. Unzip the archive from `dist/installer`.
2. Open the unzipped folder.
3. Launch the generated app executable.
4. If prompted, install MATLAB Runtime using the runtime installer in the bundle.

## Option 3: Install From Windows Installer `.exe`

1. Build installer with `.\build\build_windows_setup_exe.ps1` (see `docs/PACKAGING.md`).
2. Run the generated installer from `dist\installer`.
3. Complete installer wizard.
4. Launch app from Start Menu shortcut.

## Optional: MATLAB Toolbox (.mltbx)

If you need Add-On style installation inside MATLAB:

1. In MATLAB, open this repo.
2. Go to `Home > Add-Ons > Package Toolbox`.
3. Include at least:
- `openBWAppManager.m`
- `BWAppManager.m`
- `resources/bw_app_manifest.template.json`
- `resources/assets/`
4. Package to `.mltbx`.
5. Install with:

```matlab
matlab.addons.install('BWAppManager.mltbx');
openBWAppManager;
```

When packaging the toolbox, fill metadata fields:

1. Name: `BW App Manager`
2. Version: your app release version (for example `2.52`)
3. Author: your team/owner name
4. Summary/Description: short install/use context
