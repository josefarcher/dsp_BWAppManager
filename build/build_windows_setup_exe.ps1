<#
Build a proper Windows installer .exe using Inno Setup.

Usage:
  .\build\build_windows_setup_exe.ps1
  .\build\build_windows_setup_exe.ps1 -BuildDir "dist\win64" -OutputDir "dist\installer" -AppName "BWAppManager" -AppVersion "2.52"

Requirements:
  - Compiled standalone output folder exists (run buildBWAppManagerStandalone first).
  - Inno Setup 6 installed (ISCC.exe on machine).
#>

param(
    [string]$BuildDir = "dist\win64",
    [string]$OutputDir = "dist\installer",
    [string]$AppName = "BWAppManager",
    [string]$AppVersion = "0.1.0",
    [string]$Publisher = "Bowers & Wilkins",
    [string]$LauncherExe = "BWAppManager.exe",
    [string]$IssFile = "build\inno\BWAppManagerInstaller.iss",
    [string]$IsccPath = ""
)

$ErrorActionPreference = "Stop"

if (!(Test-Path $BuildDir)) {
    throw "Build directory not found: $BuildDir"
}
if (!(Test-Path $IssFile)) {
    throw "Inno Setup script not found: $IssFile"
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

$resolvedBuildDir = (Resolve-Path $BuildDir).Path
$resolvedOutputDir = (Resolve-Path $OutputDir).Path
$resolvedIss = (Resolve-Path $IssFile).Path

if ([string]::IsNullOrWhiteSpace($IsccPath)) {
    $candidates = @(
        "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
        "${env:ProgramFiles}\Inno Setup 6\ISCC.exe"
    )
    $IsccPath = $candidates | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
}

if ([string]::IsNullOrWhiteSpace($IsccPath) -or !(Test-Path $IsccPath)) {
    throw "ISCC.exe not found. Install Inno Setup 6 or pass -IsccPath."
}

$isccArgs = @(
    "/DAppName=$AppName",
    "/DAppVersion=$AppVersion",
    "/DPublisher=$Publisher",
    "/DBuildDir=$resolvedBuildDir",
    "/DOutputDir=$resolvedOutputDir",
    "/DLauncherExe=$LauncherExe",
    $resolvedIss
)

Write-Host "Using ISCC: $IsccPath"
& $IsccPath @isccArgs

$expected = Join-Path $resolvedOutputDir "$AppName-installer-$AppVersion.exe"
if (Test-Path $expected) {
    Write-Host "Built installer: $expected"
} else {
    Write-Host "Installer build finished. Check output folder: $resolvedOutputDir"
}

