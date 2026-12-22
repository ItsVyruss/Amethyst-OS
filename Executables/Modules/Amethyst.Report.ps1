# Amethyst report: diagnosis, hardware and the state of every tweak as one HTML file. Works offline, loads nothing
# from the Internet and contains no user name, computer name, address or serial number.

function ConvertTo-AmHtml([string]$Text) { [Net.WebUtility]::HtmlEncode($Text) }
function New-AmReportHtml($Diagnosis, $Hardware, $Rows, $Changed) {
    $e = { param($x) ConvertTo-AmHtml ([string]$x) }
    $table = { param($list, $cols) if (-not @($list).Count) { return '<p>None.</p>' }
        '<div class="t"><table><tr>' + (($cols | ForEach-Object { "<th>$(& $e $_)</th>" }) -join '') + '</tr>' + ((@($list) | ForEach-Object { $r = $_; '<tr>' + (($cols | ForEach-Object { "<td>$(& $e $r.$_)</td>" }) -join '') + '</tr>' }) -join "`r`n") + '</table></div>' }
    $find = (@($Diagnosis.Findings) | ForEach-Object { "<li class=""$($_.Level)""><b>$(& $e $_.Level) - $(& $e $_.Area)</b><br>$(& $e $_.Text)<br><span>$(& $e $_.Advice)</span>$(if (@($_.Tweaks).Count) { "<br><code>$(& $e ($_.Tweaks -join ', '))</code>" })</li>" }) -join "`r`n"
    @"
<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width"><title>Amethyst OS report</title><style>
:root{color-scheme:light dark}body{font:15px/1.5 "Segoe UI",sans-serif;max-width:1100px;margin:2rem auto;padding:0 1rem}h1,h2{font-weight:600}h2{margin-top:2.5rem}
ul{list-style:none;padding:0}li{border:1px solid #8886;border-radius:6px;padding:.7rem 1rem;margin:.6rem 0}li.Problem{border-color:#d08700}li.Improve{border-color:#8b5cf6}span{opacity:.8}
.t{overflow-x:auto}table{border-collapse:collapse;width:100%;font-size:13px}th,td{text-align:left;padding:.35rem .6rem;border-bottom:1px solid #8884;vertical-align:top}</style></head><body>
<h1>Amethyst OS report</h1><p>$(Get-Date -Format 'yyyy-MM-dd HH:mm'). $($Diagnosis.Checked) checks done.$(if (@($Diagnosis.NotChecked).Count) { " Not checked, no data on this PC: $(& $e ($Diagnosis.NotChecked -join ', '))." })</p>
<h2>Findings</h2>$(if ($find) { "<ul>$find</ul>" } else { '<p>Nothing found.</p>' })
<h2>This PC</h2>$(& $table $Hardware @('Part', 'Value', 'Note'))
<h2>Changed by Amethyst (devices, power, services and similar)</h2>$(& $table $Changed @('Component', 'Original', 'Current', 'Owner', 'Key'))
<h2>Tweaks</h2>$(& $table $Rows @('Id', 'Name', 'Category', 'Risk', 'State', 'Supported', 'Benefit', 'Drawback'))
</body></html>
"@
}
function Save-AmReport {
    $html = New-AmReportHtml (Invoke-AmDiagnosis (Get-AmFacts)) @(Get-AmHardwareReport) @(Get-AmStatusRows) @(Get-AmChangedSettings)
    $f = Join-Path $script:AmBackupRoot "Amethyst-Report-$(Get-Date -Format 'yyyyMMdd-HHmmss').html"
    [IO.File]::WriteAllText($f, $html, (New-Object Text.UTF8Encoding($false))); $f
}
