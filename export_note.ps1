# Companion script to extract WowNoteDB.exportedTxt from SavedVariables to wownote\note.txt
# Because World of Warcraft forbids addons from writing arbitrary files directly to disk,
# click "Export TXT" in-game, /reload or logout, then double-click export_note.bat.

$ErrorActionPreference = "Stop"
$addonDir = Split-Path -Parent $MyInvocation.MyCommand.Path

# Locate _forever_\WTF\Account\*\SavedVariables\wownote.lua relative to Interface\AddOns\wownote
$interfaceDir = Split-Path -Parent (Split-Path -Parent $addonDir)
$wowFlavorDir = Split-Path -Parent $interfaceDir
$wtfAccountDir = Join-Path $wowFlavorDir "WTF\Account"

if (-not (Test-Path $wtfAccountDir)) {
    Write-Host "[wownote] Could not find WTF\Account directory at: $wtfAccountDir" -ForegroundColor Yellow
    Write-Host "Make sure this addon is installed inside World of Warcraft\_forever_\Interface\AddOns\wownote\" -ForegroundColor Yellow
    exit 1
}

$svFiles = Get-ChildItem -Path $wtfAccountDir -Filter "wownote.lua" -Recurse -ErrorAction SilentlyContinue |
    Where-Object { $_.Directory.Name -eq "SavedVariables" } |
    Sort-Object LastWriteTime -Descending

if (-not $svFiles -or $svFiles.Count -eq 0) {
    Write-Host "[wownote] No SavedVariables\wownote.lua found. Please export in-game and /reload first." -ForegroundColor Yellow
    exit 1
}

$latestSv = $svFiles[0].FullName
Write-Host "[wownote] Reading: $latestSv" -ForegroundColor Cyan
$content = Get-Content -Path $latestSv -Raw -Encoding UTF8

function Unescape-LuaString([string]$s) {
    $sb = New-Object System.Text.StringBuilder
    $i = 0
    while ($i -lt $s.Length) {
        $ch = $s[$i]
        if ($ch -eq '\' -and ($i + 1) -lt $s.Length) {
            $next = $s[$i + 1]
            switch ($next) {
                'n'  { [void]$sb.Append("`n"); $i += 2; continue }
                'r'  { [void]$sb.Append("`r"); $i += 2; continue }
                't'  { [void]$sb.Append("`t"); $i += 2; continue }
                '\'  { [void]$sb.Append('\');  $i += 2; continue }
                '"'  { [void]$sb.Append('"');  $i += 2; continue }
                "'"  { [void]$sb.Append("'");  $i += 2; continue }
                default { [void]$sb.Append($next); $i += 2; continue }
            }
        } else {
            [void]$sb.Append($ch)
            $i++
        }
    }
    return $sb.ToString()
}

$fileMatch = [regex]::Match($content, '\["exportedFilename"\]\s*=\s*"((?:[^"\\]|\\.)*)"')
$targetName = if ($fileMatch.Success) { Unescape-LuaString $fileMatch.Groups[1].Value } else { "note.txt" }
# Sanitize filename to stay inside addon directory
$targetName = [System.IO.Path]::GetFileName($targetName)
if ([string]::IsNullOrWhiteSpace($targetName)) { $targetName = "note.txt" }

$txtMatch = [regex]::Match($content, '\["exportedTxt"\]\s*=\s*"((?:[^"\\]|\\.)*)"')
if (-not $txtMatch.Success) {
    Write-Host "[wownote] No exportedTxt found in SavedVariables. Click 'Export TXT' in-game and /reload first." -ForegroundColor Yellow
    exit 1
}

$exportedText = Unescape-LuaString $txtMatch.Groups[1].Value
$outPath = Join-Path $addonDir $targetName
[System.IO.File]::WriteAllText($outPath, $exportedText, (New-Object System.Text.UTF8Encoding($true)))

Write-Host "[wownote] Exported successfully to: $outPath ($($exportedText.Length) chars)" -ForegroundColor Green
