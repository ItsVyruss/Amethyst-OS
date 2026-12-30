# Safety gate run at the end of software.yml, BEFORE components.yml removes Microsoft Edge.
# Exit 0 = at least one web browser other than Edge / Internet Explorer is installed.
# Exit 1 = none found -> software.yml halts the playbook (handleExitCodes 1: halt), so Windows is
#          never left without a browser. Read-only: changes nothing.
. "$PSScriptRoot\Common.ps1"
$script:AmComponent = 'BrowserCheck'
$ErrorActionPreference = 'Continue'

function Find-AmBrowser {
    $found = New-Object System.Collections.Generic.List[string]

    # 1. Registered browsers (what Settings > Default apps lists). Chromium/Firefox installers register here.
    $clientRoots = 'HKLM:\SOFTWARE\Clients\StartMenuInternet', 'HKLM:\SOFTWARE\WOW6432Node\Clients\StartMenuInternet', 'HKCU:\SOFTWARE\Clients\StartMenuInternet'
    foreach ($root in $clientRoots) {
        foreach ($c in @(Get-ChildItem $root -ErrorAction SilentlyContinue)) {
            # VMware Tools registers itself as a browser (VMWAREHOSTOPEN.EXE) but only opens links on the host PC.
            if ($c.PSChildName -match 'Edge|IEXPLORE|VMWAREHOSTOPEN') { continue }
            $cmd = (Get-ItemProperty -Path (Join-Path $c.PSPath 'shell\open\command') -ErrorAction SilentlyContinue).'(default)'
            if (-not $cmd) { continue }
            $exe = if ($cmd -match '^\s*"([^"]+)"') { $Matches[1] } else { ($cmd -split '\s+')[0] }
            $exe = [Environment]::ExpandEnvironmentVariables($exe)
            if (Test-Path -LiteralPath $exe) { $found.Add("$($c.PSChildName) ($exe)") }
        }
    }

    # 2. Fallback: browser executables in the usual install folders (system-wide and per-user).
    if ($found.Count -eq 0) {
        $names = 'brave.exe', 'chrome.exe', 'firefox.exe', 'librewolf.exe', 'helium.exe', 'vivaldi.exe', 'opera.exe', 'thorium.exe', 'waterfox.exe', 'floorp.exe', 'zen.exe'
        $roots = @($env:ProgramFiles, ${env:ProgramFiles(x86)}) + @(Get-ChildItem "$env:SystemDrive\Users" -Directory -ErrorAction SilentlyContinue | ForEach-Object { Join-Path $_.FullName 'AppData\Local' })
        foreach ($r in $roots | Where-Object { $_ -and (Test-Path $_) }) {
            foreach ($hit in @(Get-ChildItem -Path $r -Include $names -Recurse -Depth 4 -File -ErrorAction SilentlyContinue | Select-Object -First 1)) {
                if ($hit.FullName -notmatch '\\Microsoft\\') { $found.Add($hit.FullName) }
            }
        }
    }
    return ,$found
}

# Online stub installers (Brave, Helium) can return a moment before the browser is registered:
# look again for up to 2 minutes before stopping the playbook.
$found = Find-AmBrowser
for ($i = 1; $found.Count -eq 0 -and $i -le 12; $i++) {
    if ($i -eq 1) { Write-AmLog INFO 'No browser found yet - re-checking every 10 s for up to 2 minutes' }
    Start-Sleep -Seconds 10
    $found = Find-AmBrowser
}

if ($found.Count -gt 0) {
    Write-AmLog INFO "Browser(s) found: $($found -join '; ')"
    Write-AmLog ALREADY 'A browser other than Edge is installed - Edge removal can proceed'
    exit 0
}
Write-AmLog FAILED ('No web browser other than Microsoft Edge was found. The playbook is stopped BEFORE Edge is removed, ' +
    'so this PC keeps a working browser. Nothing except the backup, restore point and the software installs has been changed. ' +
    'Check the browser install lines above in this log (download or installer error), install a browser, then run the playbook again.')
exit 1
