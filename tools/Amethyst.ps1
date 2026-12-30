# Amethyst OS as a script, for VIRTUAL MACHINES: the same steps as the playbook, without a reinstall or AME Wizard.
# On a real PC it only shows a preview.
#
#   Amethyst.cmd                              asks which options you want (double-click)
#   .\Amethyst.ps1 -Preview                   shows what would be done, changes nothing
#   .\Amethyst.ps1 -List                      names of all options and tasks
#   .\Amethyst.ps1 -Defaults                  the options that are ticked in AME Wizard
#   .\Amethyst.ps1 -Options lean-background,rust-shell     exactly these options
#   .\Amethyst.ps1 -Skip components,appx      leaves whole tasks out (components = Edge and OneDrive)
#
# Take a snapshot of the virtual machine first.
# Undo: C:\AmethystBackup\Restore.ps1 (everything) or C:\AmethystBackup\Amethyst-Tweaks.cmd (single tweaks).
# Difference to the playbook: AME Wizard works as TrustedInstaller, this script as administrator. What Windows refuses
# to an administrator is listed at the end. Nothing is forced.
param([string[]]$Options, [string[]]$Skip, [switch]$Defaults, [switch]$Preview, [switch]$List)
$Options = @($Options | ForEach-Object { "$_" -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$Skip = @($Skip | ForEach-Object { "$_" -split ',' } | ForEach-Object { $_.Trim() } | Where-Object { $_ })
$script:Root = $PSScriptRoot
$script:Exe = Join-Path $script:Root 'Executables'

function Stop-WithMessage([string]$Text) { Write-Host "`n  $Text" -ForegroundColor Red; exit 1 }

function Test-VirtualMachine {
    $c = Get-CimInstance Win32_ComputerSystem -ErrorAction SilentlyContinue
    "$($c.Manufacturer) $($c.Model)" -match 'VMware|VirtualBox|innotek|QEMU|KVM|Parallels|Xen|Microsoft Corporation Virtual Machine'
}

# Every file has to be there and unchanged before anything starts.
function Test-Files($Plan) {
    foreach ($f in $Plan.files.PSObject.Properties) {
        $p = Join-Path $script:Root $f.Name
        if (-not [IO.File]::Exists($p)) { "$($f.Name) is missing" }
        elseif ((Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ne $f.Value) { "$($f.Name) was changed" }
    }
}

function Test-Option([string]$Need, [string[]]$Chosen) {
    if (-not $Need) { return $true }
    if ($Need.StartsWith('!')) { return $Chosen -notcontains $Need.Substring(1) }
    $Chosen -contains $Need
}

# What an exit code means: '' (fine), 'error' or 'halt'. Rules look like 1, !0 or >=2.
function Get-ExitAction($Rules, [int]$Code) {
    if (-not $Rules) { return '' }
    foreach ($r in $Rules.PSObject.Properties) {
        if ($r.Name -notmatch '^(!|>=)?(\d+)$') { throw "unknown exit code rule $($r.Name)" }
        $n = [int]$Matches[2]
        $hit = switch ([string]$Matches[1]) { '!' { $Code -ne $n } '>=' { $Code -ge $n } default { $Code -eq $n } }
        if ($hit) { return [string]$r.Value }
    }
    ''
}

function Get-Hive([string]$Path) {
    $h, $sub = $Path -split '\\', 2
    $r = switch ($h) {
        'HKLM' { [Microsoft.Win32.Registry]::LocalMachine }
        'HKCU' { [Microsoft.Win32.Registry]::CurrentUser }
        'HKCR' { [Microsoft.Win32.Registry]::ClassesRoot }
        default { throw "unknown registry root $h" }
    }
    # Never a whole branch such as HKLM\SOFTWARE.
    if (-not $sub -or ($h -ne 'HKCR' -and -not $sub.Contains('\'))) { throw "refused: $Path" }
    [pscustomobject]@{ Root = $r; Sub = $sub }
}

function Set-RegValue($s) {
    $t = Get-Hive $s.path
    if ($s.operation -eq 'delete') {
        $k = $t.Root.OpenSubKey($t.Sub, $true); if (-not $k) { return }
        try { $k.DeleteValue($s.value, $false) } finally { $k.Close() }
        return
    }
    $k = $t.Root.CreateSubKey($t.Sub); if (-not $k) { throw 'the key could not be opened' }
    try {
        if ($s.type -eq 'REG_SZ') { $k.SetValue($s.value, [string]$s.data, 'String') }
        else { $k.SetValue($s.value, [BitConverter]::ToInt32([BitConverter]::GetBytes([uint32]$s.data), 0), 'DWord') }
    } finally { $k.Close() }
}

function Remove-RegKey($s) {
    $t = Get-Hive $s.path
    if ($s.operation -eq 'add') { $k = $t.Root.CreateSubKey($t.Sub); if ($k) { $k.Close() }; return }
    $k = $t.Root.OpenSubKey($t.Sub, $false); if (-not $k) { return }
    $k.Close(); $t.Root.DeleteSubKeyTree($t.Sub, $false)
}

function Remove-App($s) {
    if ($null -eq $script:Apps) {
        $script:Apps = @(Get-AppxPackage -AllUsers -ErrorAction Stop)
        $script:Prov = @(Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue)
    }
    foreach ($p in $script:Prov | Where-Object { $_.PackageName -like "$($s.name)*" }) {
        Remove-AppxProvisionedPackage -Online -PackageName $p.PackageName -ErrorAction Stop | Out-Null
    }
    foreach ($a in $script:Apps | Where-Object { $_.PackageFamilyName -like $s.name -and -not $_.IsFramework }) {
        if ($a.NonRemovable) { throw "$($a.Name) is a fixed part of this Windows version" }
        Remove-AppxPackage -Package $a.PackageFullName -AllUsers -ErrorAction Stop
    }
}

function Stop-Named($s) {
    Get-Process -Name $s.name -ErrorAction SilentlyContinue |
        Where-Object { -not $s.pathContains -or "$($_.Path)".Contains($s.pathContains) } |
        Stop-Process -Force -ErrorAction SilentlyContinue
}

function Remove-Path($s) {
    $p = [Environment]::ExpandEnvironmentVariables($s.path)
    if ($p -match '[%*?]' -or $p.TrimEnd('\').Split('\').Count -lt 2) { throw "refused: $p" }
    if (Test-Path -LiteralPath $p) { Remove-Item -LiteralPath $p -Recurse -Force -ErrorAction Stop }
}

function Invoke-Program([string]$File, [string[]]$Arguments, $Rules) {
    Push-Location -LiteralPath $script:Exe
    try {
        & $File @Arguments 2>&1 | ForEach-Object {
            $l = [string]$_
            [IO.File]::AppendAllText($script:Log, "$l`r`n")
            if ($l -cmatch '\bFAILED\b') { $script:Problems.Add($l.Trim()) }
        }
        $code = $LASTEXITCODE
    } finally { Pop-Location }
    $a = Get-ExitAction $Rules $code
    if ($a -eq 'halt') { $script:Halt = $true }
    if ($a) { throw "exit code $code" }
}

function Invoke-Step($s) {
    $sys = Join-Path $env:SystemRoot 'System32'
    switch ($s.kind) {
        'powerShell' { Invoke-Program (Join-Path $PSHOME 'powershell.exe') @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-Command', $s.command) $s.handleExitCodes }
        'cmd' { Invoke-Program "$sys\cmd.exe" @('/d', '/c', $s.command) $s.handleExitCodes }
        'run' {
            if ($s.exeDir) { Invoke-Program "$sys\cmd.exe" @('/d', '/c', ".\$($s.exe)") $s.handleExitCodes }
            else {
                $list = @([regex]::Matches($s.args, '"([^"]*)"|\S+') | ForEach-Object { $_.Value.Trim('"') })
                Invoke-Program "$sys\$($s.exe)" $list $s.handleExitCodes
            }
        }
        'registryValue' { Set-RegValue $s }
        'registryKey' { Remove-RegKey $s }
        'appx' { Remove-App $s }
        'taskKill' { Stop-Named $s }
        'file' { Remove-Path $s }
        'service' {
            if (Get-Service -Name $s.name -ErrorAction SilentlyContinue) {
                & sc.exe stop $s.name | Out-Null
                & sc.exe delete $s.name | Out-Null
                if ($LASTEXITCODE -ne 0) { throw "sc.exe delete: $LASTEXITCODE" }
            }
        }
        default { throw "unknown step $($s.kind)" }
    }
}

function Get-StepText($s) {
    switch ($s.kind) {
        'powerShell' { $s.command -replace '; exit \$LASTEXITCODE', '' }
        'cmd' { $s.command }
        'run' { "$($s.exe) $($s.args)" }
        'registryValue' { if ($s.operation -eq 'delete') { "delete value $($s.path)\$($s.value)" } else { "$($s.path)\$($s.value) = $($s.data)" } }
        'registryKey' { if ($s.operation -eq 'add') { "create key $($s.path)" } else { "delete key $($s.path)" } }
        'file' { "delete $($s.path)" }
        'taskKill' { "close $($s.name)" }
        'appx' { "remove app $($s.name)" }
        'service' { "delete service $($s.name)" }
    }
}

function Select-Options($Plan) {
    $on = @{}
    foreach ($o in $Plan.pages | ForEach-Object { $_.options }) { $on[$o.name] = [bool]$o.on }
    $i = 0
    foreach ($p in $Plan.pages) {
        $i++; $opts = @($p.options)
        while ($true) {
            Clear-Host
            Write-Host "`n  Amethyst OS v$($Plan.version)   page $i of $(@($Plan.pages).Count)`n" -ForegroundColor Magenta
            Write-Host "  $($p.title)`n"
            for ($n = 0; $n -lt $opts.Count; $n++) { Write-Host "  $($n + 1)  [$(if ($on[$opts[$n].name]) { 'x' } else { ' ' })] $($opts[$n].text)" }
            $a = Read-Host "`n  Number = change, Enter = next page"
            if (-not $a) { break }
            if ($a -match '^\d$' -and [int]$a -ge 1 -and [int]$a -le $opts.Count) {
                $x = $opts[[int]$a - 1].name; $new = -not $on[$x]
                if ($p.one) { foreach ($o in $opts) { $on[$o.name] = $false } }
                $on[$x] = $new
            }
        }
    }
    $on.Keys | Where-Object { $on[$_] } | Sort-Object
}

# ---- Checks ----------------------------------------------------------------------------------
try { $plan = [IO.File]::ReadAllText((Join-Path $script:Root 'plan.json')) | ConvertFrom-Json }
catch { Stop-WithMessage 'plan.json is missing or damaged. Extract the whole zip again.' }
$bad = @(Test-Files $plan)
if ($bad.Count) { Stop-WithMessage "The files are damaged: $($bad -join '; '). Extract the zip again." }

$all = @($plan.pages | ForEach-Object { $_.options })
$tasks = @($plan.steps | ForEach-Object { $_.task } | Select-Object -Unique)
if ($List) {
    foreach ($p in $plan.pages) {
        Write-Host "`n$($p.title)"
        foreach ($o in $p.options) { Write-Host ('  {0} {1,-24} {2}' -f $(if ($o.on) { '[x]' } else { '[ ]' }), $o.name, $o.text) }
    }
    Write-Host "`nTasks: $($tasks -join ', ')"; exit 0
}
foreach ($x in $Options) { if (@($all | ForEach-Object { $_.name }) -notcontains $x) { Stop-WithMessage "Unknown option: $x (see -List)" } }
foreach ($x in $Skip) { if ($tasks -notcontains $x -or $x -eq 'PIS') { Stop-WithMessage "Unknown task, or one that cannot be left out: $x (see -List)" } }
if (@($Options | Where-Object { $_ -like '*-browser' }).Count -gt 1) { Stop-WithMessage 'Choose one browser only.' }

if (-not $Preview) {
    if (-not (Test-VirtualMachine)) { Stop-WithMessage 'This is not a virtual machine. The script only runs in one. -Preview works everywhere.' }
    $build = [Environment]::OSVersion.Version.Build
    if ($plan.builds -notcontains $build) { Stop-WithMessage "This Windows (build $build) is not supported. Supported: $($plan.builds -join ', ')." }
    $me = [Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not ([Security.Principal.WindowsPrincipal]$me).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { Stop-WithMessage 'Start Amethyst.cmd, or run this as administrator.' }
    # Settings of the signed-in user are written: an administrator with another account would change their own instead.
    $desk = Get-CimInstance Win32_Process -Filter "Name='sihost.exe' AND SessionId=$((Get-Process -Id $PID).SessionId)" -ErrorAction SilentlyContinue | Select-Object -First 1
    if ($desk) {
        $owner = Invoke-CimMethod -InputObject $desk -MethodName GetOwnerSid -ErrorAction SilentlyContinue
        if ($owner.Sid -and $owner.Sid -ne $me.User.Value) { Stop-WithMessage 'You are signed in with another account than the administrator. Sign in with an administrator account first.' }
    }
}

# ---- Choice ----------------------------------------------------------------------------------
if ($Options.Count) { $chosen = $Options }
elseif ($Defaults -or $Preview) { $chosen = @($all | Where-Object { $_.on } | ForEach-Object { $_.name }) }
else { $chosen = @(Select-Options $plan) }
$todo = @($plan.steps | Where-Object { $Skip -notcontains $_.task -and (Test-Option $_.option $chosen) })
$count = @($todo | Where-Object { $_.kind -ne 'status' }).Count

if ($Preview) {
    foreach ($s in $todo) {
        if ($s.kind -eq 'status') { Write-Host "`n[$($s.task)] $($s.status)" -ForegroundColor Magenta } else { Write-Host "    $(Get-StepText $s)" }
    }
    Write-Host "`n$count steps. Options: $($chosen -join ', '). Nothing was changed."; exit 0
}

Write-Host "`n  Options: $($chosen -join ', ')" -ForegroundColor Magenta
if ($Skip.Count) { Write-Host "  Left out: $($Skip -join ', ')" }
Write-Host "`n  $count steps. Take a snapshot of the virtual machine first: removed apps, Edge and OneDrive do not come back by undo."
if ((Read-Host "`n  Type YES to start") -cne 'YES') { Write-Host '  Nothing was changed.'; exit 0 }

# ---- Work ------------------------------------------------------------------------------------
$script:Log = Join-Path $env:TEMP "Amethyst-Script-$(Get-Date -Format yyyyMMdd-HHmmss).log"
[IO.File]::WriteAllText($script:Log, "Amethyst OS v$($plan.version), build $build, options: $($chosen -join ', ')`r`n")
$script:Problems = New-Object Collections.Generic.List[string]
$script:Halt = $false; $script:Apps = $null; $n = 0
foreach ($s in $todo) {
    if ($s.kind -eq 'status') { Write-Host ('  {0,3}%  {1}' -f [int](100 * $n / $count), $s.status); continue }
    $n++; $text = Get-StepText $s
    try { Invoke-Step $s; [IO.File]::AppendAllText($script:Log, "OK      $text`r`n") }
    catch {
        $m = "$text - $($_.Exception.Message)"
        [IO.File]::AppendAllText($script:Log, "ERROR   $m`r`n")
        if ($script:Halt) { Stop-WithMessage "Stopped: $m. The steps after it were not done. Log: $script:Log" }
        if ($s.errorAction -ne 'Log') { $script:Problems.Add($m) }
    }
}
Write-Host "`n  100%  Done. Problems: $($script:Problems.Count)" -ForegroundColor Magenta
$script:Problems | Select-Object -Unique -First 25 | ForEach-Object { Write-Host "    $_" -ForegroundColor Yellow }
Write-Host "`n  Log: $script:Log`n  Undo: C:\AmethystBackup\Restore.ps1`n  Restart the virtual machine now to finish."
exit [int]($script:Problems.Count -gt 0)
