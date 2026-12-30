# Downloads, verifies and silently installs one package, with real exit-code handling.
#
# Where the file comes from:   -Url, -GitHubRepo + -AssetRegex, or -GitLabProject + -AssetRegex
# How it is verified (at least ONE is mandatory, otherwise nothing is run):
#   SHA-256   GitHub: the digest GitHub publishes for the release asset.
#             GitLab: the "<file>.sha256sum" that the project publishes next to the file.
#   Signature -RequireSigner: valid Authenticode signature from that publisher.
# Every download is also checked for: HTTPS after all redirects, HTTP status 200, not an HTML error page,
# complete (Content-Length), at least 100 KB, and a Windows program (MZ header).
# A download is written to <name>.part and renamed only after all checks pass, so an interrupted
# download is never run. A verified file from an earlier attempt is used again, not downloaded twice.
#
# Exit code: 0 = installed, already up to date, or newer version present. 1 = failed (reason in the log).
#
# Examples:
#   Install.ps1 -Name 'VC++ x64' -Url 'https://aka.ms/vc14/vc_redist.x64.exe' -Arguments '/install /quiet /norestart' -SuccessCodes 0,1638,3010 -RequireSigner 'Microsoft Corporation'
#   Install.ps1 -Name '7-Zip' -GitHubRepo 'ip7z/7zip' -AssetRegex '^7z\d+-x64\.exe$' -Arguments '/S' -InstalledFile '%ProgramFiles%\7-Zip\7z.exe'
param(
    [Parameter(Mandatory)][string]$Name,
    [string]$Url,
    [string]$GitHubRepo,
    [string]$GitLabProject,
    [string]$AssetRegex,
    [string]$Arguments = '',
    [int[]]$SuccessCodes = @(0),
    [int]$TimeoutMinutes = 15,
    [string]$RequireSigner,
    # The checksum the file must have (a fixed version). Without it, the one published with the release is used.
    [string]$Sha256,
    # Stops after all checks. The verified file is AmethystBackup\Downloads\<Name>.exe.
    [switch]$DownloadOnly,
    # Installed program: skipped when its version is the release's version or newer.
    [string]$InstalledFile
)

. "$PSScriptRoot\Common.ps1"
$script:AmComponent = "Software:$Name"
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'
$agent = 'AmethystPlaybook'
$retryWait = @(5, 15, 30, 60)      # seconds before attempts 2..5

# Runs $Action up to 5 times. An error whose text starts with 'FINAL:' is not retried (it cannot get better).
function Invoke-AmRetry([string]$What, [scriptblock]$Action) {
    for ($i = 0; ; $i++) {
        try { return (& $Action) }
        catch {
            $m = $_.Exception.Message
            if ($m -like 'FINAL:*') { throw ($m -replace '^FINAL:\s*', '') }
            if ($i -ge $retryWait.Count) { throw "$What failed after $($i + 1) attempts: $m" }
            Write-AmLog WARN "$What failed (attempt $($i + 1) of $($retryWait.Count + 1)): $m. Retrying in $($retryWait[$i]) s."
            Start-Sleep -Seconds $retryWait[$i]
        }
    }
}

# Opens a URL. Client errors that a retry cannot fix (404, 410, 401 ...) are final.
# 403 / 408 / 429 and all server errors are retried: rate limits and overloaded servers recover.
function Open-AmUrl([string]$Address) {
    if ($Address -notlike 'https://*') { throw "FINAL: refusing a download that is not HTTPS: $Address" }
    $req = [Net.HttpWebRequest]::Create($Address)
    $req.UserAgent = $agent
    $req.Timeout = 30000            # connect + response headers
    $req.ReadWriteTimeout = 60000   # no data for 60 s = dead connection
    try { $resp = $req.GetResponse() }
    catch {
        $we = $_.Exception
        while ($we -and $we -isnot [Net.WebException]) { $we = $we.InnerException }
        if ($we -and $we.Response) {
            $code = [int]$we.Response.StatusCode; $we.Response.Close()
            $final = if ($code -ge 400 -and $code -lt 500 -and $code -notin 403, 408, 429) { 'FINAL: ' } else { '' }
            throw "${final}HTTP $code from $Address"
        }
        if ($we) { throw "$($we.Status): $($we.Message)" }
        throw
    }
    if ([int]$resp.StatusCode -ne 200) { $c = [int]$resp.StatusCode; $resp.Close(); throw "HTTP $c from $Address" }
    if ($resp.ResponseUri.Scheme -ne 'https') { $u = $resp.ResponseUri; $resp.Close(); throw "FINAL: the server redirected to an address that is not HTTPS: $u" }
    return $resp
}

function Get-AmText([string]$Address) {
    $resp = Open-AmUrl $Address
    try { $r = New-Object IO.StreamReader($resp.GetResponseStream()); try { return $r.ReadToEnd() } finally { $r.Dispose() } }
    finally { $resp.Close() }
}

# Every check on a finished file. Returns nothing, throws with the reason.
function Test-AmDownload([string]$Path, [string]$Sha256) {
    if (-not (Test-Path -LiteralPath $Path)) { throw 'the downloaded file is missing (removed by antivirus?)' }
    $len = (Get-Item -LiteralPath $Path).Length
    if ($len -lt 100KB) { throw "the file is only $len bytes" }
    $fs = [IO.File]::OpenRead($Path)
    try { $mz = ($fs.ReadByte() -eq 0x4D -and $fs.ReadByte() -eq 0x5A) } finally { $fs.Dispose() }
    if (-not $mz) { throw 'the file is not a Windows program (error page or damaged download)' }
    if ($Sha256) {
        $got = (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash
        if ($got -ne $Sha256) { throw "SHA-256 mismatch: expected $Sha256, got $got" }
    }
}

# The publisher has to be the organisation (O=) of the certificate, from its first letter on.
function Test-AmSigner([string]$Subject, [string]$Publisher) { $Subject -match ('(^|,\s*)O="?' + [regex]::Escape($Publisher) + '(?=[",]|$)') }

function Save-AmDownload([string]$Address, [string]$Path, [string]$Sha256) {
    $part = "$Path.part"
    Remove-Item -LiteralPath $part, $Path -Force -ErrorAction SilentlyContinue
    $resp = Open-AmUrl $Address
    try {
        if ([string]$resp.ContentType -match 'text/html') { throw "the server sent a web page instead of a file ($($resp.ResponseUri))" }
        $want = [long]$resp.ContentLength   # -1 = not sent
        $in = $resp.GetResponseStream()
        $out = [IO.File]::Create($part)
        try { $in.CopyTo($out, 1MB) } finally { $out.Dispose(); $in.Dispose() }
    } finally { $resp.Close() }
    $got = (Get-Item -LiteralPath $part).Length
    if ($want -gt 0 -and $got -ne $want) { throw "download interrupted: $got of $want bytes" }
    Test-AmDownload $part $Sha256
    Move-Item -LiteralPath $part -Destination $Path -Force
    Write-AmLog INFO "Downloaded $got bytes from $Address"
}

# '26.06', 'v146.0.1-1' -> [version]; $null when it is not a plain version number.
function ConvertTo-AmVersion([string]$Text) {
    if ($Text -match '(\d+(?:\.\d+){1,3})') { try { return [version]$Matches[1] } catch { } }
    return $null
}

$file = $null
try {
    # ---- 1. What to download, and its published checksum -------------------------------------------
    $sha = $null; $tag = $null
    if ($GitHubRepo) {
        $rel = Invoke-AmRetry 'GitHub release lookup' { Get-AmText "https://api.github.com/repos/$GitHubRepo/releases/latest" | ConvertFrom-Json }
        $tag = $rel.tag_name
        $asset = $rel.assets | Where-Object { $_.name -match $AssetRegex } | Select-Object -First 1
        if (-not $asset) { throw "No file matching '$AssetRegex' in $GitHubRepo release $tag" }
        $Url = $asset.browser_download_url
        if ([string]$asset.digest -match '^sha256:([0-9a-fA-F]{64})$') { $sha = $Matches[1] }
    } elseif ($GitLabProject) {
        $rel = Invoke-AmRetry 'GitLab release lookup' { Get-AmText "https://gitlab.com/api/v4/projects/$GitLabProject/releases?per_page=1" | ConvertFrom-Json } | Select-Object -First 1
        $tag = $rel.tag_name
        $link = $rel.assets.links | Where-Object { $_.name -match $AssetRegex } | Select-Object -First 1
        if (-not $link) { throw "No file matching '$AssetRegex' in GitLab project $GitLabProject release $tag" }
        $Url = $link.url
        $sumLink = $rel.assets.links | Where-Object { $_.name -eq "$($link.name).sha256sum" } | Select-Object -First 1
        if ($sumLink) {
            $txt = Invoke-AmRetry 'Checksum download' { Get-AmText $sumLink.url }
            if ($txt -match '\b([0-9a-fA-F]{64})\b') { $sha = $Matches[1] }
        }
    } elseif (-not $Url) { throw 'Specify -Url, -GitHubRepo or -GitLabProject' }

    if ($Sha256) {
        if ($Sha256 -notmatch '^[0-9a-fA-F]{64}$') { throw 'the expected checksum is not a SHA-256' }
        if ($sha -and $sha -ne $Sha256) { throw 'the published checksum differs from the expected one' }
        $sha = $Sha256
    }
    if (-not $sha -and -not $RequireSigner) { throw "No published checksum for $Url and no required publisher: it cannot be verified, so it is not installed" }

    # ---- 2. Already installed? ---------------------------------------------------------------------
    if ($InstalledFile) {
        $exe = [Environment]::ExpandEnvironmentVariables($InstalledFile)
        if (Test-Path -LiteralPath $exe) {
            $have = ConvertTo-AmVersion ([string](Get-Item -LiteralPath $exe).VersionInfo.FileVersion)
            $latest = ConvertTo-AmVersion ([string]$tag)
            if ($have -and $latest -and $have -ge $latest) {
                Write-AmLog ALREADY "Version $have is installed (latest release: $tag)"
                exit (Complete-AmRun)
            }
        }
    }

    # ---- 3. Download and verify ----------------------------------------------------------------------
    # Not a Temp folder: there another program without administrator rights could prepare the folder and swap
    # the file between the check and the start. Backup.ps1 made AmethystBackup writable for administrators only.
    $dir = Join-Path $script:AmBackupRoot 'Downloads'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    if ((Get-Item -LiteralPath $dir -Force).Attributes -band [IO.FileAttributes]::ReparsePoint) { throw "$dir is a link to another folder. Delete it and try again." }
    $file = Join-Path $dir (($Name -replace '[^\w.-]', '_') + '.exe')
    $free = (New-Object IO.DriveInfo($env:SystemDrive)).AvailableFreeSpace
    if ($free -lt 1GB) { throw ('Only {0:N0} MB free on {1}: at least 1 GB is needed to download and install' -f ($free / 1MB), $env:SystemDrive) }

    $ready = $false
    if ($sha -and (Test-Path -LiteralPath $file)) {
        try { Test-AmDownload $file $sha; $ready = $true; Write-AmLog INFO 'Using the verified file from an earlier attempt' } catch { }
    }
    if (-not $ready) { Invoke-AmRetry 'Download' { Save-AmDownload $Url $file $sha } | Out-Null }
    if ($sha) { Write-AmLog INFO "SHA-256 verified: $sha" }

    $sig = Get-AuthenticodeSignature -LiteralPath $file
    Write-AmLog INFO "Signature: $($sig.Status) $($sig.SignerCertificate.Subject)"
    if ($sig.Status -eq 'HashMismatch') { throw 'The file was changed after it was signed. Not running it.' }
    if ($RequireSigner -and ($sig.Status -ne 'Valid' -or -not (Test-AmSigner ([string]$sig.SignerCertificate.Subject) $RequireSigner))) {
        throw "Signature check failed (status $($sig.Status), signer '$($sig.SignerCertificate.Subject)', expected '$RequireSigner'). Not running it."
    }

    if ($DownloadOnly) { Write-AmLog APPLIED "$Name is downloaded and verified"; exit (Complete-AmRun) }

    # ---- 4. Install ------------------------------------------------------------------------------------
    $p = if ($Arguments) { Start-Process -FilePath $file -ArgumentList $Arguments -PassThru } else { Start-Process -FilePath $file -PassThru }
    # Cache the process handle now: without it .NET cannot read the exit code of a process that
    # was started by Start-Process -PassThru and ExitCode comes back $null (a successful install
    # was then logged as "Installer exit code " = FAILED).
    $null = $p.Handle
    if (-not $p.WaitForExit($TimeoutMinutes * 60 * 1000)) {
        # Stop the installer this script started (and its children), so it cannot run on into later steps.
        & taskkill.exe /PID $p.Id /T /F 2>&1 | Out-Null
        throw "The installer was still running after $TimeoutMinutes minutes and was stopped"
    }
    $p.WaitForExit()   # (no timeout) lets .NET finish collecting the exit code after the timed wait
    $code = $p.ExitCode
    if ($null -eq $code) { throw 'Installer finished but its exit code could not be read' }

    if ($SuccessCodes -contains $code) {
        $msg = switch ($code) { 3010 { ' (restart required)' } 1638 { ' (newer version already installed)' } default { '' } }
        Write-AmLog APPLIED "Installed $tag, exit code $code$msg"
        Remove-Item -LiteralPath $file -Force -ErrorAction SilentlyContinue
    } else {
        Write-AmLog FAILED "Installer exit code $code"
    }
} catch {
    Write-AmLog FAILED $_.Exception.Message
    if ($file) { Remove-Item -LiteralPath $file, "$file.part" -Force -ErrorAction SilentlyContinue }
}

exit (Complete-AmRun)
