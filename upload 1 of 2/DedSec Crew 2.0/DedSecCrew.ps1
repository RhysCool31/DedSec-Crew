<#
    DedSec Crew 2.0 - install / check / restore / refresh
    Run it by double-clicking "Install DedSec Crew.bat" (same folder).

    1  Install / repair  - copies everything in .\files into the game folder. Anything it replaces is backed
                           up first to .\backups\<date_time>. Every copied file is hash-checked afterwards.
                           Adds DedSecCrew_Settings.txt to the game folder, but never replaces yours.
    2  Check             - read-only: says whether each mod file in the game folder still matches.
    3  Restore a backup  - puts back the files from a backup. Mod files that weren't there before are moved
                           into that backup folder (not deleted).
    4  Refresh package   - after YOU change files inside .\files (for example a new radar version),
                           this re-records their hashes in files.sha256 so Install accepts them.
#>
param(
    [string]$Mode = 'menu',
    [string]$GamePath = '',
    [switch]$Elevated,
    [switch]$Auto      # answers Y to every question and doesn't wait at the end (for testing)
)

$ErrorActionPreference = 'Stop'
$Root      = $PSScriptRoot
$FilesDir  = Join-Path $Root 'files'
$BackupDir = Join-Path $Root 'backups'
$HashFile  = Join-Path $Root 'files.sha256'
$PathFile  = Join-Path $Root 'game_path.txt'
$ExeRel    = 'bin\WatchDogs2.exe'
$SettingsName = 'DedSecCrew_Settings.txt'
$OldPatchDat  = '53A3CAF5378955589FEAFBF08C7B5FAAB2564C8A328C9577D63E1806E2675393'   # DedSec Crew 1.2's patch3
$script:HandedOff = $false

function Say($text, $color) {
    if ($color) { Write-Host $text -ForegroundColor $color } else { Write-Host $text }
}

function Ask($question) {
    if ($Auto) { Say "$question Y (auto)"; return 'Y' }
    return (Read-Host $question)
}

function Get-Sha($path) { return (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash }

function Test-GameFolder($path) { return ($path -and (Test-Path -LiteralPath (Join-Path $path $ExeRel))) }

# ---------- find the game ----------
function Find-Game {
    if (Test-GameFolder $GamePath) { return $GamePath }
    if (Test-Path -LiteralPath $PathFile) {
        $saved = (Get-Content -LiteralPath $PathFile -TotalCount 1).Trim()
        if (Test-GameFolder $saved) { return $saved }
    }
    $candidates = @('C:\Program Files (x86)\Steam\steamapps\common\Watch_Dogs2')
    try {
        $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -ErrorAction Stop).SteamPath
        if ($steam) {
            $steam = $steam -replace '/', '\'
            $candidates += (Join-Path $steam 'steamapps\common\Watch_Dogs2')
            $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
            if (Test-Path -LiteralPath $vdf) {
                foreach ($m in [regex]::Matches((Get-Content -LiteralPath $vdf -Raw), '"path"\s+"([^"]+)"')) {
                    $lib = $m.Groups[1].Value -replace '\\\\', '\'
                    $candidates += (Join-Path $lib 'steamapps\common\Watch_Dogs2')
                }
            }
        }
    } catch { }
    foreach ($c in $candidates) { if (Test-GameFolder $c) { return $c } }

    Say "Couldn't find Watch Dogs 2 automatically." Yellow
    if ($Auto) { return $null }
    while ($true) {
        $p = (Read-Host "Paste your Watch_Dogs2 game folder (the one with 'bin' and 'data_win64' in it), or press Enter to cancel").Trim('"', ' ')
        if (-not $p) { return $null }
        if (Test-GameFolder $p) { return $p }
        Say "There's no bin\WatchDogs2.exe in that folder - try again." Red
    }
}

# ---------- package ----------
function Get-PackageList {
    if (-not (Test-Path -LiteralPath $HashFile)) { throw "files.sha256 is missing next to this script." }
    $list = @()
    foreach ($line in Get-Content -LiteralPath $HashFile) {
        if ($line -match '^([0-9A-Fa-f]{64})\s+(.+)$') {
            $list += [pscustomobject]@{ Hash = $matches[1].ToUpper(); Rel = $matches[2].Trim() }
        }
    }
    if ($list.Count -eq 0) { throw "files.sha256 lists no files." }
    return $list
}

function Test-Package($list) {
    Say "Checking the mod package (the big patch file takes a few seconds)..."
    foreach ($f in $list) {
        $src = Join-Path $FilesDir $f.Rel
        if (-not (Test-Path -LiteralPath $src)) { throw "Package file missing: files\$($f.Rel)" }
        if ((Get-Sha $src) -ne $f.Hash) {
            throw "Package file doesn't match files.sha256: files\$($f.Rel). If you changed it on purpose, use option 4 (Refresh package) first."
        }
    }
    Say "Package OK." Green
}

# The settings tool writes into patch3.dat but never touches patch3.fat, so our .fat with a different .dat
# means this mod's patch3 with the player's settings in it.
function Test-HasSettings($game, $list) {
    $d = Join-Path $game 'data_win64\patch3.dat'; $f = Join-Path $game 'data_win64\patch3.fat'
    if (-not ((Test-Path -LiteralPath $d) -and (Test-Path -LiteralPath $f))) { return $false }
    $ourDat = ($list | Where-Object { $_.Rel -eq 'data_win64\patch3.dat' }).Hash
    $ourFat = ($list | Where-Object { $_.Rel -eq 'data_win64\patch3.fat' }).Hash
    return ((Get-Sha $f) -eq $ourFat -and (Get-Sha $d) -ne $ourDat)
}

# The settings tool can change the keys inside the scripts' manifest.json (its Keys tab). A manifest that only differs
# in its keys is the player's choice: Check calls it OK, Install keeps it, and an update carries the player's keys over.
function Get-KeylessText($path) { return [regex]::Replace([IO.File]::ReadAllText($path), '"keyBinds"\s*:\s*\{[^}]*\}', '"keyBinds":{}') }
function Test-OnlyKeys($dst, $src) {
    if ($dst -notlike '*manifest.json') { return $false }
    try { return ((Get-KeylessText $dst) -ceq (Get-KeylessText $src)) } catch { return $false }
}
function Read-KeyBinds($path) {
    $out = @{}
    $m = [regex]::Match([IO.File]::ReadAllText($path), '"keyBinds"\s*:\s*\{([^}]*)\}')
    if ($m.Success) { foreach ($b in [regex]::Matches($m.Groups[1].Value, '"([^"]+)"\s*:\s*"([^"]*)"')) { $out[$b.Groups[1].Value] = $b.Groups[2].Value } }
    return $out
}
# puts the player's old keys into a newly copied manifest.json (only binds the new one has too); returns how many
function Copy-OldKeys($oldKeys, $path) {
    $text = [IO.File]::ReadAllText($path); $n = 0
    foreach ($k in $oldKeys.Keys) {
        $rx = '("' + [regex]::Escape($k) + '"\s*:\s*")([^"]*)(")'
        $m = [regex]::Match($text, $rx)
        if ($m.Success -and $m.Groups[2].Value -cne $oldKeys[$k] -and $oldKeys[$k] -match '^[A-Za-z0-9]+$') { $text = [regex]::Replace($text, $rx, ('${1}' + $oldKeys[$k] + '${3}')); $n++ }
    }
    if ($n) { [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding($false))) }
    return $n
}

# after an install: offer to open the Settings Tool that came in the same download
function Open-SettingsTool {
    if ($Auto) { return }
    $bat = Join-Path (Join-Path $Root 'DedSec Crew Settings Tool') 'DedSec Crew Settings.bat'
    if (-not (Test-Path -LiteralPath $bat)) { return }
    $a = Read-Host "`nOpen the Settings Tool now to build your faction? Type Y, or press Enter to skip"
    if ($a.Trim() -match '^[Yy]') { Start-Process -FilePath $bat -WorkingDirectory (Split-Path $bat) | Out-Null; Say "Opening the Settings Tool..." Green }
}

# ---------- safety checks ----------
function Test-GameRunning { return [bool](Get-Process -Name 'WatchDogs2' -ErrorAction SilentlyContinue) }

function Test-CanWrite($game) {
    foreach ($dir in @('.', 'data_win64', 'bin')) {
        $probe = Join-Path (Join-Path $game $dir) ('dedsec_write_test_' + [guid]::NewGuid().ToString('N') + '.tmp')
        try { [IO.File]::WriteAllText($probe, 'x'); Remove-Item -LiteralPath $probe -Force }
        catch { return $false }
    }
    return $true
}

function Restart-AsAdmin($game, $mode) {
    if ($Elevated) { throw "Still can't write to the game folder, even as admin." }
    Say "Windows needs admin permission to change files in the game folder. Click Yes on the popup." Yellow
    $argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -Mode $mode -GamePath `"$game`" -Elevated"
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argLine | Out-Null
        Say "Continuing in the new admin window." Green
        $script:HandedOff = $true
    } catch {
        Say "Admin permission was declined - nothing was changed." Red
    }
}

# ---------- 2: check ----------
function Invoke-Check($game, $list) {
    $bad = 0
    $custom = Test-HasSettings $game $list
    foreach ($f in $list) {
        $t = Join-Path $game $f.Rel
        if (-not (Test-Path -LiteralPath $t)) { Say ("  MISSING    " + $f.Rel) Red; $bad++ }
        elseif ($custom -and $f.Rel -eq 'data_win64\patch3.dat') { Say ("  OK         " + $f.Rel + " (with changes from the settings tool)") Green }
        elseif ((Get-Sha $t) -eq $f.Hash) { Say ("  OK         " + $f.Rel) Green }
        elseif (Test-OnlyKeys $t (Join-Path $FilesDir $f.Rel)) { Say ("  OK         " + $f.Rel + " (with your keys from the settings tool)") Green }
        else { Say ("  DIFFERENT  " + $f.Rel) Yellow; $bad++ }
    }
    if (Test-Path -LiteralPath (Join-Path $game $SettingsName)) { Say ("  OK         " + $SettingsName + " (yours to edit, so it isn't compared)") Green }
    else { Say ("  NONE       " + $SettingsName + " - normal values are used (option 1 adds the file)") Yellow }
    if ($bad -eq 0) { Say "`nEverything is installed and matches the mod." Green }
    else { Say "`n$bad file(s) don't match the mod - run option 1 (Install / repair) to fix." Yellow }
}

# ---------- 1: install ----------
function Invoke-Install($game, $list) {
    Test-Package $list
    $stamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
    $bdir = Join-Path $BackupDir $stamp
    $info = Join-Path $bdir 'backup_info.txt'
    $changed = 0
    $custom = Test-HasSettings $game $list
    foreach ($f in $list) {
        $src = Join-Path $FilesDir $f.Rel
        $dst = Join-Path $game $f.Rel
        $exists = Test-Path -LiteralPath $dst
        if ($custom -and $f.Rel -eq 'data_win64\patch3.dat') { Say ("  kept (has changes from the settings tool)  " + $f.Rel) Green; continue }
        if ($exists -and ((Get-Sha $dst) -eq $f.Hash)) { Say ("  already up to date  " + $f.Rel) Green; continue }
        if ($exists -and (Test-OnlyKeys $dst $src)) { Say ("  kept (your keys from the settings tool)  " + $f.Rel) Green; continue }
        $oldKeys = @{}
        if ($exists -and $f.Rel -like '*manifest.json') { try { $oldKeys = Read-KeyBinds $dst } catch { } }

        if ($changed -eq 0) {
            New-Item -ItemType Directory -Force -Path $bdir | Out-Null
            Set-Content -LiteralPath $info -Value "GAME $game" -Encoding UTF8
        }
        if ($exists) {
            $b = Join-Path $bdir $f.Rel
            New-Item -ItemType Directory -Force -Path (Split-Path $b) | Out-Null
            Copy-Item -LiteralPath $dst -Destination $b -Force
            if ((Get-Sha $b) -ne (Get-Sha $dst)) { throw "Backup copy failed for $($f.Rel) - stopped before changing it." }
            Add-Content -LiteralPath $info -Value ("REPLACED " + $f.Rel) -Encoding UTF8
        } else {
            Add-Content -LiteralPath $info -Value ("ADDED " + $f.Rel) -Encoding UTF8
        }

        New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
        Copy-Item -LiteralPath $src -Destination $dst -Force
        if ((Get-Sha $dst) -ne $f.Hash) { throw "The copy of $($f.Rel) didn't stick (Windows may have blocked it)." }
        Say ("  installed           " + $f.Rel) Green
        if ($oldKeys.Count -and (Copy-OldKeys $oldKeys $dst)) { Say ("  kept your keys      " + $f.Rel) Green }
        $changed++
    }

    # the settings file is the player's: only added if it isn't there, and not part of the backup or the file check
    $settings = Join-Path $game $SettingsName
    if (Test-Path -LiteralPath $settings) { Say ("  kept yours          " + $SettingsName) Green }
    else {
        Copy-Item -LiteralPath (Join-Path (Join-Path $Root 'defaults') $SettingsName) -Destination $settings
        Say ("  installed           " + $SettingsName) Green
    }

    if ($changed -eq 0) { Say "`nNothing to do - the mod is already fully installed." Green }
    else { Say "`nInstalled $changed file(s). Backup of what was replaced: backups\$stamp" Green }
    Say "`nTo build your faction (name, allies, looks, cars, presets...): close this, open the" Cyan
    Say "'DedSec Crew Settings Tool' folder next to this installer and double-click 'DedSec Crew Settings.bat'." Cyan
}

# ---------- 3: restore ----------
function Invoke-Restore($game) {
    $sets = @(Get-ChildItem -LiteralPath $BackupDir -Directory -ErrorAction SilentlyContinue |
              Where-Object { Test-Path -LiteralPath (Join-Path $_.FullName 'backup_info.txt') } |
              Sort-Object Name -Descending)
    if ($sets.Count -eq 0) { Say "No backups yet. One is made automatically the first time Install changes something." Yellow; return }

    Say "Backups (newest first):"
    for ($i = 0; $i -lt $sets.Count; $i++) {
        $lines = @(Get-Content -LiteralPath (Join-Path $sets[$i].FullName 'backup_info.txt') | Where-Object { $_ -match '^(REPLACED|ADDED) ' })
        Say ("  {0}  {1}  ({2} file(s))" -f ($i + 1), $sets[$i].Name, $lines.Count)
    }
    $pick = if ($Auto) { '1' } else { Read-Host "Which backup? (number, or Enter to cancel)" }
    if (-not $pick) { Say "Cancelled - nothing was changed."; return }
    $n = 0
    if (-not [int]::TryParse($pick, [ref]$n) -or $n -lt 1 -or $n -gt $sets.Count) { Say "Not a valid number - nothing was changed." Red; return }
    $set = $sets[$n - 1]
    $lines = @(Get-Content -LiteralPath (Join-Path $set.FullName 'backup_info.txt') | Where-Object { $_ -match '^(REPLACED|ADDED) ' })

    Say "`nThis will undo the install from $($set.Name):"
    foreach ($l in $lines) {
        if ($l -like 'REPLACED *') { Say ("  put back old " + $l.Substring(9)) }
        else { Say ("  move aside   " + $l.Substring(6) + "  (it wasn't there before; moved into the backup folder, not deleted)") }
    }
    if ((Ask "Type Y to go ahead") -ne 'Y') { Say "Cancelled - nothing was changed."; return }

    $aside = Join-Path $set.FullName ('moved_aside_' + (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'))
    foreach ($l in $lines) {
        if ($l -like 'REPLACED *') {
            $rel = $l.Substring(9)
            $b = Join-Path $set.FullName $rel
            $dst = Join-Path $game $rel
            New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
            Copy-Item -LiteralPath $b -Destination $dst -Force
            if ((Get-Sha $dst) -ne (Get-Sha $b)) { throw "Restoring $rel didn't stick." }
            Say ("  restored    " + $rel) Green
        } else {
            $rel = $l.Substring(6)
            $dst = Join-Path $game $rel
            if (Test-Path -LiteralPath $dst) {
                $to = Join-Path $aside $rel
                New-Item -ItemType Directory -Force -Path (Split-Path $to) | Out-Null
                Move-Item -LiteralPath $dst -Destination $to -Force
                Say ("  moved aside " + $rel) Green
            }
        }
    }
    Say "`nRestore done." Green
}

# ---------- 4: refresh package hashes ----------
function Invoke-Refresh {
    $old = @{}
    foreach ($f in (Get-PackageList)) { $old[$f.Rel] = $f.Hash }
    $files = @(Get-ChildItem -LiteralPath $FilesDir -Recurse -File)
    $out = @()
    foreach ($file in $files) {
        $rel = $file.FullName.Substring($FilesDir.Length + 1)
        $h = Get-Sha $file.FullName
        if (-not $old.ContainsKey($rel)) { Say ("  new      " + $rel) Yellow }
        elseif ($old[$rel] -ne $h) { Say ("  changed  " + $rel) Yellow }
        else { Say ("  same     " + $rel) }
        $out += "$h  $rel"
    }
    foreach ($k in $old.Keys) { if (-not (Test-Path -LiteralPath (Join-Path $FilesDir $k))) { Say ("  removed  " + $k) Yellow } }
    if ((Ask "Save these as the new package list? Type Y") -ne 'Y') { Say "Cancelled - files.sha256 unchanged."; return }
    Copy-Item -LiteralPath $HashFile -Destination ($HashFile + '.old') -Force
    [IO.File]::WriteAllLines($HashFile, $out, (New-Object Text.UTF8Encoding($false)))
    Say "files.sha256 updated (previous list kept as files.sha256.old)." Green
}

# ---------- main ----------
function Main {
    Say "=== DedSec Crew 2.0 (faction overhaul for WATCH_DOGS 2) ===" Cyan
    $list = Get-PackageList
    $choice = $Mode
    if ($choice -eq 'menu') {
        Say "1  Install / repair the mod   (backs up anything it replaces)"
        Say "2  Check the mod is still installed"
        Say "3  Restore a backup   (undo an install)"
        Say "4  Refresh package    (only after you changed files inside the 'files' folder)"
        switch (Read-Host "Choose 1-4") {
            '1' { $choice = 'install' }
            '2' { $choice = 'check' }
            '3' { $choice = 'restore' }
            '4' { $choice = 'refresh' }
            default { Say "Nothing chosen - nothing was changed."; return }
        }
    }
    if ($choice -eq 'refresh') { Invoke-Refresh; return }

    $game = Find-Game
    if (-not $game) { Say "Cancelled - nothing was changed."; return }
    try { Set-Content -LiteralPath $PathFile -Value $game -Encoding UTF8 } catch { }
    Say "Game folder: $game"

    if ($choice -eq 'check') { Invoke-Check $game $list; return }

    if ($choice -eq 'install') {
        # the scripts (F2/F3 calls, local crew, radar) need ScriptHook; the patch itself doesn't
        if (-not (Test-Path -LiteralPath (Join-Path $game 'bin\ScriptHook'))) {
            Say "WARNING: NOMAD ScriptHook isn't installed in this game folder (no bin\ScriptHook)." Yellow
            Say "         The crew will still be DedSec, but F2/F3 calls, the local crew fixes and the radar need ScriptHook (see README)." Yellow
            if ((Ask "Install DedSec Crew anyway? Type Y") -ne 'Y') { Say "Cancelled - nothing was changed."; return }
        }
        # DedSec Crew ships its own patch3: any other mod's patch3 (for example WATCH_DOGS 2 Extended) gets replaced
        $p3 = Join-Path $game 'data_win64\patch3.dat'
        $ours = ($list | Where-Object { $_.Rel -eq 'data_win64\patch3.dat' }).Hash
        if (Test-Path -LiteralPath $p3) {
            $have = Get-Sha $p3
            if ($have -ne $ours -and $have -ne $OldPatchDat -and -not (Test-HasSettings $game $list)) {
                Say "WARNING: there's already a patch3 in data_win64 (another mod - for example WATCH_DOGS 2 Extended)." Yellow
                Say "         DedSec Crew replaces it, so that mod stops working. It's backed up first; option 3 (Restore) puts it back." Yellow
                if ((Ask "Replace it? Type Y") -ne 'Y') { Say "Cancelled - nothing was changed."; return }
            }
        }
    }
    if (Test-GameRunning) { Say "Watch Dogs 2 is running - close it first, then run this again." Red; return }
    if (-not (Test-CanWrite $game)) { Restart-AsAdmin $game $choice; return }

    if ($choice -eq 'install') {
        Invoke-Install $game $list
        Say "`nFinal check:"
        Invoke-Check $game $list
        Open-SettingsTool
    } elseif ($choice -eq 'restore') {
        Invoke-Restore $game
    } else {
        Say "Unknown mode '$choice' - nothing was changed." Red
    }
}

try { Main }
catch { Say ("`nERROR: " + $_.Exception.Message) Red; Say "Stopped here. Files already done above stay done; their backups are in the backups folder." Yellow }

if ($script:HandedOff) { Start-Sleep -Seconds 3 }
elseif (-not $Auto) { Read-Host "`nPress Enter to close" | Out-Null }
