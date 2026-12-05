# Downloads and silently installs one package, with real exit-code handling.
# Previously software.yml downloaded to %temp% as TrustedInstaller but executed "%temp%\..." as
# the user (a DIFFERENT %temp%), and treated "reboot required" (3010) / "already installed"
# (1638) as failures. Both showed up as "feature can't be applied".
#
# Examples:
#   Install.ps1 -Name 'VC++ x64' -Url 'https://aka.ms/vs/17/release/vc_redist.x64.exe' -Arguments '/install /quiet /norestart' -SuccessCodes 0,1638,3010
#   Install.ps1 -Name '7-Zip' -GitHubRepo 'ip7z/7zip' -AssetRegex '^7z\d+-x64\.exe$' -Arguments '/S'
#   Install.ps1 -Name 'LibreWolf' -GitLabProject 44042130 -AssetRegex '^librewolf-.*-windows-x86_64-setup\.exe$' -Arguments '/S'
param(
    [Parameter(Mandatory)][string]$Name,
    [string]$Url,
    [string]$GitHubRepo,
    [string]$GitLabProject,
    [string]$AssetRegex,
    [string]$Arguments = '',
    [int[]]$SuccessCodes = @(0),
    [int]$TimeoutMinutes = 15,
    # If set, the download must carry a VALID Authenticode signature whose subject contains this
    # text (e.g. 'Microsoft Corporation'). Used for vendors that sign their installers.
    [string]$RequireSigner
)

. "$PSScriptRoot\Common.ps1"
$script:AmComponent = "Software:$Name"
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'
$headers = @{ 'User-Agent' = 'AmethystPlaybook' }

try {
    if (-not $Url) {
        if ($GitHubRepo) {
            $rel = Invoke-RestMethod -Uri "https://api.github.com/repos/$GitHubRepo/releases/latest" -Headers $headers
            $asset = $rel.assets | Where-Object { $_.name -match $AssetRegex } | Select-Object -First 1
            if (-not $asset) { throw "No asset matching '$AssetRegex' in $GitHubRepo release $($rel.tag_name)" }
            $Url = $asset.browser_download_url
        } elseif ($GitLabProject) {
            $rel = (Invoke-RestMethod -Uri "https://gitlab.com/api/v4/projects/$GitLabProject/releases?per_page=1" -Headers $headers) | Select-Object -First 1
            $link = $rel.assets.links | Where-Object { $_.name -match $AssetRegex } | Select-Object -First 1
            if (-not $link) { throw "No asset matching '$AssetRegex' in GitLab project $GitLabProject release $($rel.tag_name)" }
            $Url = $link.url
        } else { throw 'Specify -Url, -GitHubRepo or -GitLabProject' }
    }

    $dir = Join-Path $env:SystemRoot 'Temp\Amethyst'
    New-Item -ItemType Directory -Path $dir -Force | Out-Null
    $file = Join-Path $dir (($Name -replace '[^\w.-]', '_') + '.exe')
    # Up to 3 attempts: a transient network error should not fail the whole install.
    for ($attempt = 1; $attempt -le 3; $attempt++) {
        try {
            Write-AmLog INFO "Downloading $Url (attempt $attempt)"
            Invoke-WebRequest -Uri $Url -OutFile $file -UseBasicParsing -Headers $headers -TimeoutSec 300
            if (-not (Test-Path $file) -or (Get-Item $file).Length -lt 100KB) { throw "Download is missing or too small: $file" }
            break
        } catch {
            if ($attempt -eq 3) { throw }
            Write-AmLog WARN "Download failed: $($_.Exception.Message). Retrying in $(5 * $attempt) s."
            Start-Sleep -Seconds (5 * $attempt)
        }
    }

    $sig = Get-AuthenticodeSignature -FilePath $file
    Write-AmLog INFO "Signature: $($sig.Status) $($sig.SignerCertificate.Subject)"
    if ($RequireSigner -and ($sig.Status -ne 'Valid' -or [string]$sig.SignerCertificate.Subject -notlike "*$RequireSigner*")) {
        Remove-Item $file -Force -ErrorAction SilentlyContinue
        throw "Signature check failed (status $($sig.Status), signer '$($sig.SignerCertificate.Subject)', expected '$RequireSigner'). Not running the download."
    }

    $p = if ($Arguments) { Start-Process -FilePath $file -ArgumentList $Arguments -PassThru } else { Start-Process -FilePath $file -PassThru }
    # Cache the process handle now: without it .NET cannot read the exit code of a process that
    # was started by Start-Process -PassThru and ExitCode comes back $null (a successful install
    # was then logged as "Installer exit code " = FAILED).
    $null = $p.Handle
    if (-not $p.WaitForExit($TimeoutMinutes * 60 * 1000)) { throw "Installer still running after $TimeoutMinutes minutes" }
    $p.WaitForExit()   # (no timeout) lets .NET finish collecting the exit code after the timed wait
    $code = $p.ExitCode
    if ($null -eq $code) { throw 'Installer finished but its exit code could not be read' }
    Remove-Item $file -Force -ErrorAction SilentlyContinue

    if ($SuccessCodes -contains $code) {
        $msg = switch ($code) { 3010 { ' (restart required)' } 1638 { ' (newer version already installed)' } default { '' } }
        Write-AmLog APPLIED "Installed, exit code $code$msg"
    } else {
        Write-AmLog FAILED "Installer exit code $code"
    }
} catch {
    Write-AmLog FAILED $_.Exception.Message
}

exit (Complete-AmRun)
