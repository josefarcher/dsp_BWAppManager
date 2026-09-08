<#
Package the repository source into a distributable zip archive.

Usage:
  .\build\package_source_archive.ps1
  .\build\package_source_archive.ps1 -OutputDir "dist\source" -BaseName "dsp_BWAppManager-source"
#>

param(
    [string]$OutputDir = "dist\source",
    [string]$BaseName = "dsp_BWAppManager-source"
)

$ErrorActionPreference = "Stop"

New-Item -ItemType Directory -Path $OutputDir -Force | Out-Null
$stamp = Get-Date -Format "yyyyMMdd_HHmm"
$archivePath = Join-Path $OutputDir "$BaseName-$stamp.zip"

if (Test-Path $archivePath) { Remove-Item $archivePath -Force }

$items = Get-ChildItem -Force | Where-Object {
    $_.Name -ne ".git" -and $_.Name -ne "dist"
}

Compress-Archive -Path $items.FullName -DestinationPath $archivePath -Force
Write-Host "Created source archive: $archivePath"

