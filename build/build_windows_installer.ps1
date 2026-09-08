<#
Build Windows distributable zip from a compiled MATLAB standalone output.

Usage:
  .\build\build_windows_installer.ps1
  .\build\build_windows_installer.ps1 -BuildDir "dist\win64" -OutputDir "dist\installer" -AppName "BWAppManager"

Notes:
  - This script does not compile MATLAB code.
  - Run buildBWAppManagerStandalone first.
#>

param(
    [string]$BuildDir = "dist\\win64",
    [string]$OutputDir = "dist\\installer",
    [string]$AppName = "BWAppManager"
)

$ErrorActionPreference = "Stop"

if (!(Test-Path $BuildDir)) {
    throw "Build directory not found: $BuildDir"
}

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null

$stamp = Get-Date -Format "yyyyMMdd_HHmm"
$zipPath = Join-Path $OutputDir "$AppName-win64-$stamp.zip"

if (Test-Path $zipPath) { Remove-Item $zipPath -Force }
Compress-Archive -Path (Join-Path $BuildDir "*") -DestinationPath $zipPath -Force

Write-Host "Packaged Windows archive: $zipPath"
Write-Host "Optional: wrap this archive with Inno Setup / MSI tooling for full installer UX."
