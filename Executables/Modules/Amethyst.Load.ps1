# Loads the Amethyst engine, providers, hardware detection and all tweaks into the current scope.
# Used by Tweaks.ps1 and SelfTest.ps1. Changes nothing by itself.
$script:AmRoot = Split-Path -Parent $PSScriptRoot
if (-not $script:AmBackupRoot) { . (Join-Path $script:AmRoot 'Common.ps1') }
if (-not $script:AmComponent) { $script:AmComponent = 'Amethyst' }
$ErrorActionPreference = 'Continue'
. (Join-Path $PSScriptRoot 'Amethyst.Engine.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Hardware.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Providers.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Taskbar.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.WinRust.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Nvidia.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Profiles.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Info.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Database.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Diagnose.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Snapshot.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Package.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Report.ps1')
. (Join-Path $PSScriptRoot 'Amethyst.Menu.ps1')
# Tweaks: the original catalog defines $AmTweaks, the files in Catalog\ add to it.
. (Join-Path $script:AmRoot 'TweakCatalog.ps1')
foreach ($f in Get-ChildItem -Path (Join-Path $script:AmRoot 'Catalog') -Filter '*.ps1' | Sort-Object Name) { $AmTweaks += @(. $f.FullName) }
$tierOrder = @{ Safe = 0; Recommended = 1; Advanced = 2; Experimental = 3; Retired = 4 }
