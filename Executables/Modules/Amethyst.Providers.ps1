# Amethyst providers: one small reader and writer for every kind of Windows setting that is not a plain
# registry value. Set-AmSetting records the original first, writes, reads back, and puts the old value
# back when the result is not what was asked for.
#
# Get returns the current value as text, or $null when this PC does not have the setting.

function Get-AmNicByGuid([string]$Guid) { Get-NetAdapter -IncludeHidden -ErrorAction SilentlyContinue | Where-Object { $_.InterfaceGuid -eq $Guid } | Select-Object -First 1 }
function Get-AmTokenValue([string]$Text, [string]$Token) { foreach ($p in ($Text -split ';')) { if ($p -like "$Token=*") { return $p.Substring($Token.Length + 1) } }; return 'absent' }
function Set-AmTokenValue([string]$Text, [string]$Token, [string]$Value) {
    $parts = @($Text -split ';' | Where-Object { $_ -and $_ -notlike "$Token=*" })
    if ($Value -ne 'absent') { $parts += "$Token=$Value" }
    if ($parts.Count) { return (($parts -join ';') + ';') } else { return '' }
}
$script:AmDxKey = 'Software\Microsoft\DirectX\UserGpuPreferences'

function Invoke-AmExe([string]$File, [string[]]$Arguments) {
    $out = & $File @Arguments 2>&1
    if ($LASTEXITCODE -ne 0) { throw "$(Split-Path -Leaf $File) ended with code ${LASTEXITCODE}: $((($out | Out-String) -replace '\s+', ' ').Trim())" }
    return $out
}

$script:AmProviders = @{
    service = @{ Component = 'Service'
        Get = { param($t)
            $k = "HKLM:\SYSTEM\CurrentControlSet\Services\$t"; if (-not (Test-Path -LiteralPath $k)) { return $null }
            $p = Get-ItemProperty -LiteralPath $k
            switch ($p.Start) { 0 { 'boot' } 1 { 'system' } 2 { if ($p.DelayedAutostart -eq 1) { 'delayed-auto' } else { 'auto' } } 3 { 'demand' } 4 { 'disabled' } default { $null } } }
        Set = { param($t, $v)
            if ($t -match $script:AmBlockedService) { throw "the service '$t' is protected and never changed" }
            . (Join-Path $script:AmRoot 'ServiceList.ps1')
            if ($AmProtectedServices -contains $t) { throw "Windows needs the service '$t'; it is never changed" }
            if ($v -notin 'auto', 'delayed-auto', 'demand', 'disabled') { throw "start type '$v' is not allowed" }
            $null = & sc.exe config $t start= $v 2>&1
            if ($LASTEXITCODE -ne 0) {   # per-user service templates are not accepted by sc.exe
                $n = @{ 'auto' = 2; 'delayed-auto' = 2; 'demand' = 3; 'disabled' = 4 }[$v]
                Set-ItemProperty -LiteralPath "HKLM:\SYSTEM\CurrentControlSet\Services\$t" -Name Start -Value $n -Type DWord -ErrorAction Stop
            } } }
    tcp = @{ Component = 'Network (TCP)'
        Get = { param($t)
            switch ($t) {
                'rss' { return ([string](Get-NetOffloadGlobalSetting -ErrorAction Stop).ReceiveSideScaling).ToLower() }
                'rsc' { return ([string](Get-NetOffloadGlobalSetting -ErrorAction Stop).ReceiveSegmentCoalescing).ToLower() }
            }
            $s = Get-NetTCPSetting -SettingName Internet -ErrorAction Stop | Select-Object -First 1
            switch ($t) { 'autotuning' { ([string]$s.AutoTuningLevelLocal).ToLower() } 'ecn' { ([string]$s.EcnCapability).ToLower() } 'timestamps' { ([string]$s.Timestamps).ToLower() } default { throw "unknown TCP setting '$t'" } } }
        Set = { param($t, $v)
            $allowed = @{ autotuning = 'disabled', 'highlyrestricted', 'restricted', 'normal'; ecn = 'enabled', 'disabled', 'default'; timestamps = 'enabled', 'disabled', 'default', 'allowed'; rss = 'enabled', 'disabled'; rsc = 'enabled', 'disabled' }
            if ($allowed[$t] -notcontains $v) { throw "'$v' is not a valid value for $t" }
            switch ($t) {
                'autotuning' { [void](Invoke-AmExe netsh.exe @('interface', 'tcp', 'set', 'global', "autotuninglevel=$v")) }
                'ecn'        { [void](Invoke-AmExe netsh.exe @('interface', 'tcp', 'set', 'global', "ecncapability=$v")) }
                'timestamps' { [void](Invoke-AmExe netsh.exe @('interface', 'tcp', 'set', 'global', "timestamps=$v")) }
                'rss'        { Set-NetOffloadGlobalSetting -ReceiveSideScaling $v -ErrorAction Stop }
                'rsc'        { Set-NetOffloadGlobalSetting -ReceiveSegmentCoalescing $v -ErrorAction Stop }
            } } }
    nicprop = @{ Component = 'Network adapter'
        Get = { param($t) $g, $k = $t -split '\|', 2; $n = Get-AmNicByGuid $g; if (-not $n) { return $null }
            $p = Get-NetAdapterAdvancedProperty -Name $n.Name -AllProperties -ErrorAction SilentlyContinue | Where-Object { $_.RegistryKeyword -eq $k } | Select-Object -First 1
            if ($p) { [string](@($p.RegistryValue)[0]) } else { $null } }
        Set = { param($t, $v) $g, $k = $t -split '\|', 2; $n = Get-AmNicByGuid $g; if (-not $n) { throw 'this network adapter is not present' }
            $p = Get-NetAdapterAdvancedProperty -Name $n.Name -AllProperties -ErrorAction Stop | Where-Object { $_.RegistryKeyword -eq $k } | Select-Object -First 1
            if (-not $p) { throw "the driver has no setting '$k'" }
            $valid = @($p.ValidRegistryValues | Where-Object { $_ -ne $null -and $_ -ne '' })
            if ($valid.Count -and $valid -notcontains $v) { throw "the driver accepts only: $($valid -join ', ')" }
            $p | Set-NetAdapterAdvancedProperty -RegistryValue $v -NoRestart -ErrorAction Stop } }
    nicpower = @{ Component = 'Network adapter'
        Get = { param($t) $n = Get-AmNicByGuid $t; if (-not $n) { return $null }
            $p = Get-NetAdapterPowerManagement -Name $n.Name -ErrorAction SilentlyContinue
            if (-not $p -or [string]$p.AllowComputerToTurnOffDevice -eq 'Unsupported') { return $null }; ([string]$p.AllowComputerToTurnOffDevice).ToLower() }
        Set = { param($t, $v) $n = Get-AmNicByGuid $t; if (-not $n) { throw 'this network adapter is not present' }
            $p = Get-NetAdapterPowerManagement -Name $n.Name -ErrorAction Stop
            $p.AllowComputerToTurnOffDevice = $(if ($v -eq 'enabled') { 'Enabled' } else { 'Disabled' })
            $p | Set-NetAdapterPowerManagement -NoRestart -ErrorAction Stop } }
    # target: plan GUID | subgroup GUID | setting GUID | ac or dc
    power = @{ Component = 'Power plan'
        Get = { param($t) $s, $g, $x, $m = $t -split '\|', 4
            $out = (& powercfg.exe /qh $s $g $x 2>&1 | Out-String); if ($LASTEXITCODE -ne 0) { return $null }
            $h = [regex]::Matches($out, '0x([0-9a-fA-F]{8})'); if ($h.Count -lt 2) { return $null }   # the last two numbers are AC and DC
            $pick = if ($m -eq 'dc') { $h[$h.Count - 1] } else { $h[$h.Count - 2] }
            [string][Convert]::ToUInt32($pick.Groups[1].Value, 16) }
        Set = { param($t, $v) $s, $g, $x, $m = $t -split '\|', 4
            $cmd = if ($m -eq 'dc') { '/setdcvalueindex' } else { '/setacvalueindex' }
            [void](Invoke-AmExe powercfg.exe @($cmd, $s, $g, $x, $v))
            if ((Get-AmActivePlan) -eq $s) { [void](Invoke-AmExe powercfg.exe @('/setactive', $s)) } } }
    powerplan = @{ Component = 'Power plan'
        Get = { param($t) Get-AmActivePlan }
        Set = { param($t, $v) if ($v -notmatch '^[0-9a-fA-F-]{36}$') { throw 'not a power plan id' }; [void](Invoke-AmExe powercfg.exe @('/setactive', $v)) } }
    # One entry of the DirectX text value behind Settings > System > Display > Graphics
    dxglobal = @{ Component = 'Graphics settings'
        Get = { param($t) $c = Read-AmRegValue ([Microsoft.Win32.Registry]::CurrentUser) $script:AmDxKey 'DirectXUserGlobalSettings'; Get-AmTokenValue ([string]$c.Value) $t }
        Set = { param($t, $v) $r = [Microsoft.Win32.Registry]::CurrentUser; $c = Read-AmRegValue $r $script:AmDxKey 'DirectXUserGlobalSettings'
            $n = Set-AmTokenValue ([string]$c.Value) $t $v
            if ($n) { Write-AmRegValue $r $script:AmDxKey 'DirectXUserGlobalSettings' 'String' $n } else { Remove-AmRegValue $r $script:AmDxKey 'DirectXUserGlobalSettings' } } }
    # target: full path of a game. 1 = power saving GPU, 2 = high performance GPU, absent = Windows decides
    # target: full path of a game. The "Disable fullscreen optimizations" box in its Properties window.
    reservedstorage = @{ Component = 'Storage'
        Get = { param($t) $s = Get-WindowsReservedStorageState -ErrorAction SilentlyContinue; $v = if ($s.ReservedStorageState) { $s.ReservedStorageState } else { $s }; if ($v) { ([string]$v).ToLower() } else { $null } }
        Set = { param($t, $v) [void](Set-WindowsReservedStorageState -State $(if ($v -eq 'enabled') { 'Enabled' } else { 'Disabled' }) -ErrorAction Stop) } }
}

function Get-AmActivePlan { if (((& powercfg.exe /getactivescheme) -join ' ') -match '([0-9a-fA-F]{8}(-[0-9a-fA-F]{4}){3}-[0-9a-fA-F]{12})') { return $Matches[1].ToLower() } }
function Get-AmProvider([string]$Kind) { if (-not $script:AmProviders.ContainsKey($Kind)) { throw "unknown setting type '$Kind'" }; $script:AmProviders[$Kind] }
function Get-AmProviderValue([string]$Kind, [string]$Target) { $p = Get-AmProvider $Kind; return (& $p.Get $Target) }
function Set-AmProviderValue([string]$Kind, [string]$Target, [string]$Value) { $p = Get-AmProvider $Kind; & $p.Set $Target $Value | Out-Null }
function Test-AmSettingEqual([string]$Kind, [string]$Current, [string]$Want) { $p = Get-AmProvider $Kind; if ($p.Same) { return [bool](& $p.Same $Current $Want) }; return ($Current -eq $Want) }

# ------------------------------------------------------------------ originals --------------------
$script:AmSetOrigFile = Join-Path $script:AmTweakDir 'settings-originals.json'
$script:AmSetOrig = @{}
if (Test-Path $script:AmSetOrigFile) {
    try { (Get-Content $script:AmSetOrigFile -Raw | ConvertFrom-Json).PSObject.Properties | ForEach-Object { $script:AmSetOrig[$_.Name] = $_.Value } }
    catch { Write-AmLog WARN "settings-originals.json unreadable: $($_.Exception.Message)" }
}
function Save-AmSettingOriginals {
    $o = [ordered]@{}; foreach ($k in ($script:AmSetOrig.Keys | Sort-Object)) { $o[$k] = $script:AmSetOrig[$k] }
    Write-AmFileSafe $script:AmSetOrigFile ([pscustomobject]$o | ConvertTo-Json -Depth 4)
}

function Set-AmSetting {
    param([Parameter(Mandatory)][string]$Kind, [Parameter(Mandatory)][string]$Target, [Parameter(Mandatory)][string]$Value, [string]$Owner = 'manual')
    $component = (Get-AmProvider $Kind).Component
    $before = Get-AmProviderValue $Kind $Target
    if ($null -eq $before) { throw 'not available on this PC' }
    $before = [string]$before
    if (Test-AmSettingEqual $Kind $before $Value) { return [pscustomobject]@{ Changed = $false; Before = $before; After = $before; NewOriginal = $false } }
    $key = "$Kind|$Target"; $isNew = -not $script:AmSetOrig.ContainsKey($key)
    if ($isNew) {
        $script:AmSetOrig[$key] = [pscustomobject]@{ Value = $before; Owner = $Owner; Saved = (Get-Date).ToString('s') }
        Save-AmSettingOriginals
    }
    Add-AmJournal -Action Set -Id $key -Component $component -Stage Intent -Intended $Value -Before $before
    try {
        Set-AmProviderValue $Kind $Target $Value
        $after = [string](Get-AmProviderValue $Kind $Target)
        if (-not (Test-AmSettingEqual $Kind $after $Value)) { throw "Windows still reports '$after' instead of '$Value'" }
        Add-AmJournal -Action Set -Id $key -Component $component -Stage Result -Intended $Value -Before $before -After $after -Result APPLIED
        return [pscustomobject]@{ Changed = $true; Before = $before; After = $after; NewOriginal = $isNew }
    } catch {
        $why = $_.Exception.Message; $end = 'the previous value was put back'
        try { Set-AmProviderValue $Kind $Target $before } catch { $end = "the previous value '$before' could NOT be put back: $($_.Exception.Message)" }
        if ($isNew -and $end -notlike '*NOT*') { $script:AmSetOrig.Remove($key); Save-AmSettingOriginals }
        Add-AmJournal -Action Set -Id $key -Component $component -Stage Result -Intended $Value -Before $before -Result FAILED -Detail "$why - $end"
        throw "$why ($end)"
    }
}

function Restore-AmSetting {
    param([Parameter(Mandatory)][string]$Kind, [Parameter(Mandatory)][string]$Target)
    $key = "$Kind|$Target"
    if (-not $script:AmSetOrig.ContainsKey($key)) { throw 'no original value is recorded for this setting' }
    $want = [string]$script:AmSetOrig[$key].Value; $before = Get-AmProviderValue $Kind $Target
    if ($null -eq $before) { throw 'the device or component is not present; the recorded original is kept' }
    if (-not (Test-AmSettingEqual $Kind ([string]$before) $want)) {
        Set-AmProviderValue $Kind $Target $want
        $after = [string](Get-AmProviderValue $Kind $Target)
        if (-not (Test-AmSettingEqual $Kind $after $want)) { throw "Windows reports '$after' instead of the original '$want'" }
    }
    $script:AmSetOrig.Remove($key); Save-AmSettingOriginals
    Add-AmJournal -Action Restore -Id $key -Component (Get-AmProvider $Kind).Component -Stage Result -Before $before -After $want -Result APPLIED
    return $want
}

# Every recorded original with its current value: the "what did Amethyst change" list.
function Get-AmChangedSettings {
    foreach ($key in @($script:AmSetOrig.Keys | Sort-Object)) {
        $kind, $target = $key -split '\|', 2; $o = $script:AmSetOrig[$key]
        $cur = try { Get-AmProviderValue $kind $target } catch { $null }
        [pscustomobject]@{ Key = $key; Component = (Get-AmProvider $kind).Component; Original = $o.Value; Current = $(if ($null -eq $cur) { '(not present)' } else { $cur }); Owner = $o.Owner; Saved = $o.Saved }
    }
}

# ------------------------------------------------------------------ helpers for the tweak files --
function New-AmSet([string]$Kind, [string]$Target, [string]$Value) { @{ Kind = $Kind; Target = $Target; Value = $Value } }

# Power settings used by Amethyst: name -> subgroup and setting (documented by Microsoft / powercfg /aliases).
$script:AmPowerIds = @{
    CpuMin    = '54533251-82be-4824-96c1-47b60b740d00|893dee8e-2bef-41e0-89c6-b55d0929964c'
    CpuMax    = '54533251-82be-4824-96c1-47b60b740d00|bc5038f7-23e0-4960-96da-33abaf5935ec'
    Boost     = '54533251-82be-4824-96c1-47b60b740d00|be337238-0d82-4146-a960-4f3749d470c7'
    Epp       = '54533251-82be-4824-96c1-47b60b740d00|36687f9e-e3a5-4dbf-b1dc-15eb381c6863'
    MinCores  = '54533251-82be-4824-96c1-47b60b740d00|0cc5b647-c1df-4637-891a-dec35c318583'
    PciLink   = '501a4d13-42af-4429-9fd1-a8218c268e20|ee12f906-d277-404b-b6da-e5fa1a576df5'
    UsbSleep  = '2a737441-1930-4402-8d77-b2bebba308a3|48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
    Sleep     = '238c9fa8-0aad-41ed-83f4-97be242c8f20|29f6c1db-86da-48c5-9fdb-f2b67b1f44da'
    Display   = '7516b95f-f776-4464-8c53-06167f40cc99|3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e'
    WifiPower = '19cbb8fa-5279-450e-9fac-8a3d5fedd0c1|12bbebe6-58d6-4636-95bb-3217ef867c1a'
}
$script:AmPlanBalanced = '381b4222-f694-41f0-9685-ff5bb260df2e'
$script:AmPlanHigh     = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
# A setting of the ACTIVE plan, only when this PC has it.
function New-AmPowerSet([string]$Name, [int]$Value, [string]$Source = 'ac') {
    $target = "$(Get-AmActivePlan)|$($script:AmPowerIds[$Name])|$Source"
    if ($null -ne (Get-AmProviderValue 'power' $target)) { New-AmSet 'power' $target "$Value" }
}
function Test-AmPlanExists([string]$Guid) { return [bool](((& powercfg.exe /list) -join ' ') -match [regex]::Escape($Guid)) }
