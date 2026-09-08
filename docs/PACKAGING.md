# Packaging Guide

## Build Targets

- Windows standalone zip
- Windows installer `.exe` (Inno Setup)
- macOS standalone zip
- Source archive (repo snapshot)

Builds are platform-specific. Build on Windows for Windows artifacts, and on macOS for macOS artifacts.

## One-Command Packaging (Recommended)

Use the MATLAB wrapper:

```matlab
cd('C:\Github\dsp_BWAppManager');  % Windows example
pkg = packageBWAppManagerStandalone;
disp(pkg.ArchivePath);
```

Command-line form:

### Windows

```powershell
cd C:\Github\dsp_BWAppManager
matlab -batch "cd('C:\Github\dsp_BWAppManager'); pkg=packageBWAppManagerStandalone; disp(pkg.ArchivePath);"
```

### macOS

```bash
cd /path/to/dsp_BWAppManager
matlab -batch "cd('/path/to/dsp_BWAppManager'); pkg=packageBWAppManagerStandalone; disp(pkg.ArchivePath);"
```

The output zip is written to `dist/installer`.

## Two-Step Packaging (Existing Scripts)

### Step 1: Compile standalone

```matlab
cd('C:\Github\dsp_BWAppManager');  % adjust for your machine
b = buildBWAppManagerStandalone('dist');
disp(b.OutputDir);
```

### Step 2: Archive compiled output

### Windows

```powershell
cd C:\Github\dsp_BWAppManager
.\build\build_windows_installer.ps1 -BuildDir "dist\win64" -OutputDir "dist\installer" -AppName "BWAppManager"
```

### Windows installer `.exe` (recommended for distribution)

```powershell
cd C:\Github\dsp_BWAppManager
.\build\build_windows_setup_exe.ps1 -BuildDir "dist\win64" -OutputDir "dist\installer" -AppName "BWAppManager" -AppVersion "2.52"
```

Notes:

1. Requires Inno Setup 6 (`ISCC.exe`).
2. Installer script path: `build/inno/BWAppManagerInstaller.iss`.
3. Override compiler path if needed:

```powershell
.\build\build_windows_setup_exe.ps1 -IsccPath "C:\Program Files (x86)\Inno Setup 6\ISCC.exe"
```

### macOS

```bash
cd /path/to/dsp_BWAppManager
./build/build_macos_installer.sh "dist/maci64" "dist/installer" "BWAppManager"
```

If your architecture folder differs (`maca64`, etc), use that folder for `BuildDir`.

## Package Contents

The standalone build bundles:

- `openBWAppManager.m` entrypoint
- `BWAppManager.m`
- `resources/bw_app_manifest.template.json`
- `resources/assets/`

## Troubleshooting

1. `Build directory not found`: run compile step first.
2. `MATLAB Compiler is required`: install/activate Compiler toolbox.
3. Wrong architecture folder: check `b.OutputDir` from MATLAB and use that exact path.
4. `ISCC.exe not found`: install Inno Setup 6 or pass `-IsccPath`.

## Source Archive Packaging

### Windows

```powershell
cd C:\Github\dsp_BWAppManager
.\build\package_source_archive.ps1
```

### macOS/Linux

```bash
cd /path/to/dsp_BWAppManager
./build/package_source_archive.sh
```

Archive output goes to `dist/source`.
