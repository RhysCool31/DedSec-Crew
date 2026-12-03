# Checks a DedSec Crew download from Nexus against this source code. Read-only: it only reads the zip and the
# files next to this script. Use (in this folder):
#   powershell -NoProfile -ExecutionPolicy Bypass -File .\check_against_nexus_zip.ps1 -Zip "C:\path\to\DedSec Crew 2.0.zip"
param([Parameter(Mandatory = $true)][string]$Zip)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression.FileSystem
$src = $PSScriptRoot
$gameData = '^(files/data_win64/|merge/.+\.(file|dscd)$)'
$manualTag = ' (manual install)'
$sha = [Security.Cryptography.SHA256]::Create()
function Get-Sha($bytes) { [BitConverter]::ToString($sha.ComputeHash($bytes)).Replace('-', '') }
$same = 0; $data = New-Object Collections.ArrayList; $bad = New-Object Collections.ArrayList
$zr = [IO.Compression.ZipFile]::OpenRead((Resolve-Path -LiteralPath $Zip).Path)
try {
    foreach ($e in $zr.Entries) {
        if (-not $e.Name) { continue }
        $cut = $e.FullName.IndexOf('/')
        if ($cut -lt 1) { [void]$bad.Add("unexpected place in the zip: $($e.FullName)"); continue }
        $top = $e.FullName.Substring(0, $cut); $inner = $e.FullName.Substring($cut + 1)
        if ($inner -match $gameData) { [void]$data.Add($e.FullName); continue }
        if ($inner.StartsWith('DedSec Crew Settings Tool/')) { $want = $inner }
        elseif ($top.EndsWith($manualTag) -and $inner -ne 'README.txt') {
            # the manual download = the standalone files; its settings file is the standalone defaults file
            $sa = $top.Substring(0, $top.Length - $manualTag.Length)
            $want = if ($inner -eq 'files/DedSecCrew_Settings.txt') { "$sa/defaults/DedSecCrew_Settings.txt" } else { "$sa/$inner" }
        } else { $want = "$top/$inner" }
        $file = Join-Path $src ($want.Replace('/', '\'))
        if (-not (Test-Path -LiteralPath $file)) { [void]$bad.Add("not in this source: $($e.FullName)"); continue }
        $ms = New-Object IO.MemoryStream; $st = $e.Open(); try { $st.CopyTo($ms) } finally { $st.Dispose() }
        if ((Get-Sha $ms.ToArray()) -eq (Get-Sha ([IO.File]::ReadAllBytes($file)))) { $same++ }
        else { [void]$bad.Add("DIFFERENT from this source: $($e.FullName)") }
    }
} finally { $zr.Dispose() }
"Identical to this source code: $same files"
"Watch Dogs 2 game data (not code, so not in this source): $($data.Count) files"
$data | ForEach-Object { "  $_" }
if ($bad.Count) { "PROBLEMS: $($bad.Count)"; $bad | ForEach-Object { "  $_" } }
else { 'No other files: everything else in the zip is exactly this source.' }
