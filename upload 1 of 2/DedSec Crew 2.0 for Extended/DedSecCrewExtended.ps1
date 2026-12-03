<#
    DedSec Crew 2.0 for WATCH_DOGS 2 Extended - install / check / uninstall
    Run it by double-clicking "Install DedSec Crew for Extended.bat" (same folder).

    Extended's files are NOT included. The tool builds one combined patch3 on your PC from YOUR Extended patch3:
    it keeps all of Extended's files, applies DedSec Crew's changes to the 11 files both mods change (the recipes in
    .\merge hold only DedSec Crew's changes) and adds DedSec Crew's 7 other files.

    1  Install / repair  - moves Extended's patch3 into <game>\DedSecCrew_backup (kept as it is), builds the combined
                           patch3 into data_win64 and copies the DedSec Crew scripts. Everything is hash-checked.
                           Also updates 1.2 to 2.0. Adds DedSecCrew_Settings.txt, but never replaces yours.
    2  Check             - read-only: says what's installed.
    3  Uninstall         - puts Extended's patch3 back and moves the DedSec Crew scripts and settings file into the
                           backup folder.
#>
param(
    [string]$Mode = 'menu',
    [string]$GamePath = '',
    [switch]$Elevated,
    [switch]$Auto      # answers Y to every question and doesn't wait at the end (for testing)
)

$ErrorActionPreference = 'Stop'
$Root      = $PSScriptRoot
$MergeDir  = Join-Path $Root 'merge'
$ToolDir   = Join-Path $Root 'tool'
$HashFile  = Join-Path $Root 'files.sha256'
$PathFile  = Join-Path $Root 'game_path.txt'
$ExeRel    = 'bin\WatchDogs2.exe'
$BackupRel = 'DedSecCrew_backup'
$Scripts   = @('bin\ScriptHook\data\scripts\dedseccrew', 'bin\ScriptHook\data\scripts\factionradar')
$SettingsName = 'DedSecCrew_Settings.txt'
$LocSpare  = 1024      # spare bytes behind the text file, so the settings tool can change the crew's name in place
$script:HandedOff = $false
$script:Installed = $false

# patch3 versions this tool knows (SHA-256)
$Known = @{
    ExtendedDat   = '1B559512F2ED1CA1FE240DB0090A8EB7615BBF5067462981E28C6FAB93C47D2B'   # WATCH_DOGS 2 Extended 2.5.0.0
    ExtendedFat   = '4251F2083A5385AA3EC76574AD4E8611A532559FE7E09C5AE5434BF226BB753E'
    MergedDat     = '95F13C6E49165257ED44818CF39FAA88CFCE55F24B56B8A37DDEEEC9F0EAE417'   # Extended 2.5.0.0 + DedSec Crew 2.0
    MergedFat     = '973C6B07F53A06AA56D1F94E4ACBB4738F1A7D26559FCDD82A4D998C4BC2911B'
    OldMergedDat  = '2703DB88671A06B17890E179EF5174D464F9988C901DA81D4A3F8AD111520A24'   # Extended 2.5.0.0 + DedSec Crew 1.2
    OldMergedFat  = 'DEA1C64624C08AD7C5984C5EB562D59C3876252C325B099C7E8532156AEAFD7F'
    StandaloneFat = 'F2A117A78D37D2E712BB70320DF21D4CF597A7DC3A0D639C228BB98ECE2CBEF4'   # DedSec Crew 2.0 standalone
    OldStandaloneDat = '53A3CAF5378955589FEAFBF08C7B5FAAB2564C8A328C9577D63E1806E2675393'   # DedSec Crew 1.2 standalone
}
# DedSec Crew's 3 text changes in languages\main_english.loc: id = (Extended's text, new text)
$TextEdits = @{
    693337 = @("The 580's", 'DedSec')
    345064 = @('[FACTION_580] 580s Gang Member', '[FACTION_580] DedSec Member')
    692624 = @('[FACTION_580] 580s Gang Member', '[FACTION_580] DedSec Member')
}

function Say($text, $color) {
    if ($color) { Write-Host $text -ForegroundColor $color } else { Write-Host $text }
}

function Ask($question) {
    if ($Auto) { Say "$question Y (auto)"; return 'Y' }
    return (Read-Host $question)
}

function Get-Sha($path) { return (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash }

function Test-GameFolder($path) { return ($path -and (Test-Path -LiteralPath (Join-Path $path $ExeRel))) }

function Get-Stamp { return (Get-Date -Format 'yyyy-MM-dd_HH-mm-ss') }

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
    Say "Checking the mod package..."
    foreach ($f in $list) {
        $src = Join-Path $Root $f.Rel
        if (-not (Test-Path -LiteralPath $src)) { throw "Package file missing: $($f.Rel)" }
        if ((Get-Sha $src) -ne $f.Hash) { throw "Package file doesn't match files.sha256: $($f.Rel). Download the mod again." }
    }
    Say "Package OK." Green
}

function Get-MergeList {
    $list = @()
    foreach ($line in Get-Content -LiteralPath (Join-Path $MergeDir 'merge.txt')) {
        if ($line -match '^(recipe|text|file)\s+([0-9A-F]{16})\s+([0-9A-F]{64})\s+(.+)$') {
            $list += [pscustomobject]@{ Kind = $matches[1]; Hash = $matches[2]; Sha = $matches[3]; Rel = $matches[4].Trim() }
        }
    }
    if ($list.Count -ne 24) { throw "merge\merge.txt should list 24 files, it lists $($list.Count)." }
    return $list
}

# ---------- patch3 ----------
# extended / merged / custom (merged + the settings tool's changes) / oldmerged (1.2) / standalone / missing /
# broken (one half missing) / other
# The settings tool writes into patch3.dat but never touches patch3.fat, so the .fat still says what it is.
function Get-Patch3State($dir) {
    $d = Join-Path $dir 'patch3.dat'; $f = Join-Path $dir 'patch3.fat'
    $hasD = Test-Path -LiteralPath $d; $hasF = Test-Path -LiteralPath $f
    if (-not $hasD -and -not $hasF) { return 'missing' }
    if (-not ($hasD -and $hasF)) { return 'broken' }
    $hf = Get-Sha $f
    if ($hf -eq $Known.ExtendedFat) { if ((Get-Sha $d) -eq $Known.ExtendedDat) { return 'extended' }; return 'other' }
    if ($hf -eq $Known.MergedFat) { if ((Get-Sha $d) -eq $Known.MergedDat) { return 'merged' }; return 'custom' }
    if ($hf -eq $Known.OldMergedFat) { if ((Get-Sha $d) -eq $Known.OldMergedDat) { return 'oldmerged' }; return 'other' }
    if ($hf -eq $Known.StandaloneFat) { return 'standalone' }
    if ((Get-Sha $d) -eq $Known.OldStandaloneDat) { return 'standalone' }
    return 'other'
}

function Move-Patch3($from, $to) {
    New-Item -ItemType Directory -Force -Path $to | Out-Null
    foreach ($n in 'patch3.dat', 'patch3.fat') {
        $p = Join-Path $from $n
        if (Test-Path -LiteralPath $p) { Move-Item -LiteralPath $p -Destination (Join-Path $to $n) -Force }
    }
}

function Import-Tools {
    if ('DedSecMerge.FatFile' -as [type]) { return }
    Add-Type -Path (Join-Path $ToolDir 'FatTool.cs'), (Join-Path $ToolDir 'Delta.cs'), (Join-Path $ToolDir 'LocTool.cs')
}

# builds the combined patch3 from Extended's patch3 in $srcDir
function Build-Patch3($srcDir, $outDat, $outFat) {
    Import-Tools
    $srcDat = Join-Path $srcDir 'patch3.dat'; $srcFat = Join-Path $srcDir 'patch3.fat'
    $tmp = Join-Path ([IO.Path]::GetTempPath()) ('DedSecCrew_' + [guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Force -Path $tmp | Out-Null
    try {
        $fat = [DedSecMerge.FatFile]::Load($srcFat)
        $files = New-Object 'System.Collections.Generic.Dictionary[UInt64,String]'
        foreach ($m in Get-MergeList) {
            $h = [Convert]::ToUInt64($m.Hash, 16)
            if ($m.Kind -eq 'file') {
                $files.Add($h, (Join-Path $MergeDir ($m.Hash + '.file')))
                Say ("  add     " + $m.Rel)
                continue
            }
            $e = $fat.Find($h)
            if (-not $e) { throw "Extended's patch3 has no $($m.Rel)." }
            $src = [DedSecMerge.FatFile]::Read($srcDat, $e)
            $out = Join-Path $tmp $m.Hash
            if ($m.Kind -eq 'recipe') {
                $recipe = [IO.File]::ReadAllBytes((Join-Path $MergeDir ($m.Hash + '.dscd')))
                [IO.File]::WriteAllBytes($out, [DedSecMerge.Delta]::Apply($src, $recipe))
            } else {
                $in = Join-Path $tmp ($m.Hash + '.extended')
                [IO.File]::WriteAllBytes($in, $src)
                $loc = [WD2Loc.LocFile]::Load($in); $loc.DecodeAll(); $texts = $loc.AllTexts()
                $edits = New-Object 'System.Collections.Generic.Dictionary[uint32,string]'
                foreach ($id in $TextEdits.Keys) {
                    $old = $texts[[uint32]$id]
                    if ($old -ne $TextEdits[$id][0]) { throw "Text line $id in Extended reads '$old', expected '$($TextEdits[$id][0])'." }
                    $edits[[uint32]$id] = $TextEdits[$id][1]
                }
                $built = $loc.Rebuild($edits, $false)
                $withRoom = New-Object byte[] ($built.Length + $LocSpare)
                [Array]::Copy($built, $withRoom, $built.Length)
                [IO.File]::WriteAllBytes($out, $withRoom)
            }
            if ((Get-Sha $out) -ne $m.Sha) { throw "Building $($m.Rel) gave an unexpected result." }
            $files.Add($h, $out)
            Say ("  change  " + $m.Rel)
        }
        Say "Writing the combined patch3 (1.1 GB)..."
        [DedSecMerge.FatFile]::WriteMerged($fat, $srcDat, $files, $outFat, $outDat)
    } finally {
        Remove-Item -LiteralPath $tmp -Recurse -Force -ErrorAction SilentlyContinue
    }
    Say "Checking the result..."
    if ((Get-Sha $outFat) -ne $Known.MergedFat -or (Get-Sha $outDat) -ne $Known.MergedDat) { throw "The combined patch3 doesn't match the expected result." }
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

function Explain-NoExtended($state) {
    switch ($state) {
        'standalone' { Say "data_win64 has DedSec Crew STANDALONE, not WATCH_DOGS 2 Extended." Red
                       Say "Put Extended's patch3 back first (reinstall Extended 2.5.0.0, or use the standalone installer's option 3), then run this again." Yellow }
        'missing'    { Say "There's no patch3 in data_win64. Install WATCH_DOGS 2 Extended 2.5.0.0 first, then run this again." Red }
        'oldmerged'  { Say "data_win64 has DedSec Crew 1.2 for Extended, but Extended's own patch3 isn't in $BackupRel." Red
                       Say "The update needs it. Put Extended's patch3 back there (the 1.2 tool moved it there), or reinstall Extended 2.5.0.0, then run this again." Yellow }
        default      { Say "The patch3 in data_win64 isn't WATCH_DOGS 2 Extended 2.5.0.0 (another version, or another mod)." Red
                       Say "This tool only works with Extended 2.5.0.0." Yellow }
    }
    Say "Nothing was changed."
}

# ---------- 2: check ----------
function Invoke-Check($game, $list) {
    Say "Checking patch3 (about 1 GB - takes a few seconds)..."
    $now = Get-Patch3State (Join-Path $game 'data_win64')
    switch ($now) {
        'merged'     { Say "  OK         patch3 = Extended 2.5.0.0 + DedSec Crew" Green }
        'custom'     { Say "  OK         patch3 = Extended 2.5.0.0 + DedSec Crew, with changes from the settings tool" Green }
        'oldmerged'  { Say "  OLD        patch3 = Extended 2.5.0.0 + DedSec Crew 1.2 (option 1 updates it)" Yellow }
        'extended'   { Say "  NOT YET    patch3 = Extended 2.5.0.0 only (DedSec Crew not installed)" Yellow }
        'standalone' { Say "  DIFFERENT  patch3 = DedSec Crew standalone (no Extended)" Yellow }
        'missing'    { Say "  MISSING    no patch3 in data_win64" Red }
        default      { Say "  DIFFERENT  patch3 = something else (not Extended 2.5.0.0 / DedSec Crew)" Yellow }
    }
    $bk = Get-Patch3State (Join-Path $game $BackupRel)
    if ($bk -eq 'extended') { Say "  OK         Extended's patch3 is kept in $BackupRel" Green }
    else { Say "  NONE       no backup of Extended's patch3 in $BackupRel" Yellow }
    $bad = 0
    foreach ($f in ($list | Where-Object { $_.Rel -like 'files\*' })) {
        $rel = $f.Rel.Substring(6)
        $t = Join-Path $game $rel
        if (-not (Test-Path -LiteralPath $t)) { Say ("  MISSING    " + $rel) Red; $bad++ }
        elseif ((Get-Sha $t) -eq $f.Hash) { Say ("  OK         " + $rel) Green }
        elseif (Test-OnlyKeys $t (Join-Path $Root $f.Rel)) { Say ("  OK         " + $rel + " (with your keys from the settings tool)") Green }
        else { Say ("  DIFFERENT  " + $rel) Yellow; $bad++ }
    }
    if (Test-Path -LiteralPath (Join-Path $game $SettingsName)) { Say ("  OK         " + $SettingsName + " (yours to edit, so it isn't compared)") Green }
    else { Say ("  NONE       " + $SettingsName + " - normal values are used (option 1 adds the file)") Yellow }
    if (($now -eq 'merged' -or $now -eq 'custom') -and $bad -eq 0) { Say "`nEverything is installed and matches the mod." Green }
    else { Say "`nNot everything matches - run option 1 (Install / repair) to fix." Yellow }
}

# ---------- 1: install ----------
function Invoke-Install($game, $list) {
    Test-Package $list
    $d64 = Join-Path $game 'data_win64'
    $bk  = Join-Path $game $BackupRel
    Say "Checking patch3 (about 1 GB - takes a few seconds)..."
    $now = Get-Patch3State $d64
    if ($now -eq 'merged') {
        Say "patch3 is already Extended + DedSec Crew." Green
    } elseif ($now -eq 'custom') {
        Say "patch3 is already Extended + DedSec Crew, with changes from the settings tool. Keeping it." Green
    } else {
        $bkNow = Get-Patch3State $bk
        if ($now -ne 'extended' -and $bkNow -ne 'extended') { Explain-NoExtended $now; return }
        $free = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($d64))).AvailableFreeSpace
        if ($free -lt 1.3GB) { Say ("Not enough free space on the game drive: {0:N1} GB free, 1.3 GB needed. Nothing was changed." -f ($free / 1GB)) Red; return }

        if ($now -eq 'extended') {
            if ($bkNow -ne 'missing' -and $bkNow -ne 'extended') { Move-Patch3 $bk (Join-Path $bk ('old_' + (Get-Stamp))) }
            Say "Moving Extended's patch3 to $BackupRel (kept as it is)..."
        } elseif ($now -eq 'oldmerged') {
            Say "Updating DedSec Crew 1.2 to 2.0. Extended's patch3 is already kept in $BackupRel." Green
        } elseif ($now -ne 'missing') {
            $aside = Join-Path $bk ('replaced_' + (Get-Stamp))
            Say "data_win64 has a different patch3 ($now). Extended's patch3 is already kept in $BackupRel." Yellow
            Say "The one in data_win64 will be moved to $aside (not deleted)." Yellow
            if ((Ask "Go ahead? Type Y") -ne 'Y') { Say "Cancelled - nothing was changed."; return }
            Move-Patch3 $d64 $aside
        }
        $tmpDat = Join-Path $d64 'patch3.dat.dedsec_tmp'
        $tmpFat = Join-Path $d64 'patch3.fat.dedsec_tmp'
        $movedExtended = $false
        try {
            if ($now -eq 'extended') { Move-Patch3 $d64 $bk; $movedExtended = $true }
            if ((Get-Patch3State $bk) -ne 'extended') { throw "Extended's patch3 in $BackupRel doesn't check out." }
            Say "Building patch3 = Extended + DedSec Crew:"
            Build-Patch3 $bk $tmpDat $tmpFat
            Move-Item -LiteralPath $tmpDat -Destination (Join-Path $d64 'patch3.dat') -Force
            Move-Item -LiteralPath $tmpFat -Destination (Join-Path $d64 'patch3.fat') -Force
        } catch {
            Remove-Item -LiteralPath $tmpDat, $tmpFat -Force -ErrorAction SilentlyContinue
            if ($movedExtended) { Move-Patch3 $bk $d64; Say "Put Extended's patch3 back in data_win64." Yellow }
            throw
        }
        Say "Installed the combined patch3. Extended's own patch3 is kept in $BackupRel." Green
    }

    # scripts: anything different that's already there is backed up first
    $stamp = Get-Stamp
    foreach ($f in ($list | Where-Object { $_.Rel -like 'files\*' })) {
        $rel = $f.Rel.Substring(6)
        $src = Join-Path $Root $f.Rel
        $dst = Join-Path $game $rel
        $oldKeys = @{}
        if (Test-Path -LiteralPath $dst) {
            if ((Get-Sha $dst) -eq $f.Hash) { Say ("  already up to date  " + $rel) Green; continue }
            if (Test-OnlyKeys $dst $src) { Say ("  kept (your keys from the settings tool)  " + $rel) Green; continue }
            if ($rel -like '*manifest.json') { try { $oldKeys = Read-KeyBinds $dst } catch { } }
            $b = Join-Path (Join-Path $bk ('scripts_' + $stamp)) $rel
            New-Item -ItemType Directory -Force -Path (Split-Path $b) | Out-Null
            Copy-Item -LiteralPath $dst -Destination $b -Force
        }
        New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null
        Copy-Item -LiteralPath $src -Destination $dst -Force
        if ((Get-Sha $dst) -ne $f.Hash) { throw "The copy of $rel didn't stick (Windows may have blocked it)." }
        Say ("  installed           " + $rel) Green
        if ($oldKeys.Count -and (Copy-OldKeys $oldKeys $dst)) { Say ("  kept your keys      " + $rel) Green }
    }

    # the settings file is the player's: only added if it isn't there
    $settings = Join-Path $game $SettingsName
    if (Test-Path -LiteralPath $settings) { Say ("  kept yours          " + $SettingsName) Green }
    else {
        Copy-Item -LiteralPath (Join-Path (Join-Path $Root 'defaults') $SettingsName) -Destination $settings
        Say ("  installed           " + $SettingsName) Green
    }
    $script:Installed = $true
    Say "`nTo build your faction (name, allies, looks, cars, presets...): close this, open the" Cyan
    Say "'DedSec Crew Settings Tool' folder next to this installer and double-click 'DedSec Crew Settings.bat'." Cyan
}

# ---------- 3: uninstall ----------
function Invoke-Uninstall($game) {
    $d64 = Join-Path $game 'data_win64'
    $bk  = Join-Path $game $BackupRel
    Say "Checking patch3 (about 1 GB - takes a few seconds)..."
    if ((Get-Patch3State $bk) -ne 'extended') { Say "There's no backup of Extended's patch3 in $BackupRel - nothing to put back. Nothing was changed." Red; return }
    $now = Get-Patch3State $d64
    $aside = Join-Path $bk ('removed_' + (Get-Stamp))
    $rebuildable = @('merged', 'custom', 'oldmerged') -contains $now
    Say "This will:"
    if ($rebuildable) { Say "  delete the combined patch3 (the tool can build it again any time)" }
    elseif ($now -ne 'missing' -and $now -ne 'extended') { Say "  move the patch3 in data_win64 ($now) to $aside" }
    Say "  put Extended's own patch3 back in data_win64"
    Say "  move the DedSec Crew scripts (dedseccrew, factionradar) and $SettingsName to $aside"
    if ((Ask "Type Y to go ahead") -ne 'Y') { Say "Cancelled - nothing was changed."; return }

    if ($rebuildable) { Remove-Item -LiteralPath (Join-Path $d64 'patch3.dat'), (Join-Path $d64 'patch3.fat') -Force }
    elseif ($now -ne 'missing' -and $now -ne 'extended') { Move-Patch3 $d64 $aside }
    Move-Patch3 $bk $d64
    if ((Get-Patch3State $d64) -ne 'extended') { throw "Putting Extended's patch3 back didn't check out." }
    Say "  Extended's patch3 is back." Green
    foreach ($s in ($Scripts + $SettingsName)) {
        $p = Join-Path $game $s
        if (Test-Path -LiteralPath $p) {
            $to = Join-Path $aside $s
            New-Item -ItemType Directory -Force -Path (Split-Path $to) | Out-Null
            Move-Item -LiteralPath $p -Destination $to -Force
            Say ("  moved aside " + $s) Green
        }
    }
    Say "`nUninstall done." Green
}

# ---------- main ----------
function Main {
    Say "=== DedSec Crew 2.0 for WATCH_DOGS 2 Extended ===" Cyan
    $list = Get-PackageList
    $choice = $Mode
    if ($choice -eq 'menu') {
        Say "1  Install / repair   (needs WATCH_DOGS 2 Extended 2.5.0.0 installed)"
        Say "2  Check what's installed"
        Say "3  Uninstall          (puts Extended's patch3 back)"
        switch (Read-Host "Choose 1-3") {
            '1' { $choice = 'install' }
            '2' { $choice = 'check' }
            '3' { $choice = 'uninstall' }
            default { Say "Nothing chosen - nothing was changed."; return }
        }
    }

    $game = Find-Game
    if (-not $game) { Say "Cancelled - nothing was changed."; return }
    try { Set-Content -LiteralPath $PathFile -Value $game -Encoding UTF8 } catch { }
    Say "Game folder: $game"

    if ($choice -eq 'check') { Invoke-Check $game $list; return }

    if ($choice -eq 'install' -and -not (Test-Path -LiteralPath (Join-Path $game 'bin\ScriptHook'))) {
        Say "WARNING: NOMAD ScriptHook isn't installed in this game folder (no bin\ScriptHook)." Yellow
        Say "         The crew will still be DedSec, but F2/F3 calls, the local crew fixes and the radar need ScriptHook (see README)." Yellow
        if ((Ask "Install anyway? Type Y") -ne 'Y') { Say "Cancelled - nothing was changed."; return }
    }
    if (Test-GameRunning) { Say "Watch Dogs 2 is running - close it first, then run this again." Red; return }
    if (-not (Test-CanWrite $game)) { Restart-AsAdmin $game $choice; return }

    if ($choice -eq 'install') {
        Invoke-Install $game $list
        if ($script:Installed) {
            Say "`nFinal check:"
            Invoke-Check $game $list
            Open-SettingsTool
        }
    } elseif ($choice -eq 'uninstall') {
        Invoke-Uninstall $game
    } else {
        Say "Unknown mode '$choice' - nothing was changed." Red
    }
}

try { Main }
catch { Say ("`nERROR: " + $_.Exception.Message) Red; Say "Stopped here. Extended's patch3 is either still in data_win64 or kept in $BackupRel." Yellow }

if ($script:HandedOff) { Start-Sleep -Seconds 3 }
elseif (-not $Auto) { Read-Host "`nPress Enter to close" | Out-Null }
