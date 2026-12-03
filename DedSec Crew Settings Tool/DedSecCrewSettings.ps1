<#
    DedSec Crew settings tool - applies the patch_ and crew name lines of DedSecCrew_Settings.txt
    Most people use the window: "DedSec Crew Settings.bat". "Apply DedSec Crew Settings.bat" runs this script
    on its own, for anyone who edits the text file by hand.

    Settings like crew health live inside data_win64\patch3.dat. This tool writes just those values into it,
    in place. It knows both DedSec Crew editions (standalone, for Extended) and refuses anything else.
    A setting that's missing or wrong uses the normal value, so setting everything back to normal gives
    the original patch3 back, byte for byte.

    Everything else in the settings file (radar_ lines and crew behaviour) needs no tool: restart the game.
#>
param(
    [string]$GamePath = '',
    [switch]$Elevated,
    [switch]$Auto,     # doesn't wait at the end (the window uses this)
    [switch]$Library,  # only loads the functions (the window uses this)
    [string]$LogFile = ''   # also writes what it says to this file (the window uses this)
)

$ErrorActionPreference = 'Stop'
$Root         = $PSScriptRoot
$DataDir      = Join-Path $Root 'settings_data'
$PathFile     = Join-Path $Root 'game_path.txt'
$ExeRel       = 'bin\WatchDogs2.exe'
$SettingsName = 'DedSecCrew_Settings.txt'
$NormalName   = 'DedSec'
$NormalMember = 'DedSec Member'
$NameMax      = 40
$NameLine     = 693337                   # main_english.loc: the name in conflict pop-ups
$MemberLines  = @(345064, 692624)        # main_english.loc: the phone profiler line
$ProfilerIcon = '[FACTION_580] '         # the DedSec hood in front of the profiler line
$script:HandedOff = $false

# patch_ settings: name -> what the table in settings_data calls it, label for the screen. "normal" always works.
$HealthLow = 1
$HealthHigh = 100000
$HealthOptions = @(
    @{ Name = 'patch_health_gunman';       Group = 'gunman';       Label = 'Gunman health' }
    @{ Name = 'patch_health_gunman_armor'; Group = 'gunman_armor'; Label = 'Armoured gunman health' }
    @{ Name = 'patch_health_marksman';     Group = 'marksman';     Label = 'Marksman health' }
    @{ Name = 'patch_health_jammer';       Group = 'jammer';       Label = 'Jammer health' }
    @{ Name = 'patch_health_grenadier';    Group = 'grenadier';    Label = 'Grenadier health' }
    @{ Name = 'patch_health_enforcer';     Group = 'enforcer';     Label = 'Enforcer health' }
)
$GunOptions = @(
    @{ Name = 'patch_gun_gunman_1';   Slot = 'gunman_1';   Label = 'Gunman weapon 1' }
    @{ Name = 'patch_gun_gunman_2';   Slot = 'gunman_2';   Label = 'Gunman weapon 2' }
    @{ Name = 'patch_gun_gunman_3';   Slot = 'gunman_3';   Label = 'Gunman weapon 3' }
    @{ Name = 'patch_gun_jammer_1';   Slot = 'jammer_1';   Label = 'Jammer weapon 1' }
    @{ Name = 'patch_gun_jammer_2';   Slot = 'jammer_2';   Label = 'Jammer weapon 2' }
    @{ Name = 'patch_gun_marksman';   Slot = 'marksman';   Label = 'Marksman weapon' }
    @{ Name = 'patch_gun_enforcer_1'; Slot = 'enforcer_1'; Label = 'Enforcer weapon 1' }
    @{ Name = 'patch_gun_enforcer_2'; Slot = 'enforcer_2'; Label = 'Enforcer weapon 2' }
    @{ Name = 'patch_gun_enforcer_3'; Slot = 'enforcer_3'; Label = 'Enforcer weapon 3' }
    @{ Name = 'patch_gun_grenadier';  Slot = 'grenadier';  Label = 'Grenadier weapon' }
)
# one faction: what the factions you tick take from your crew
$AllyNameOption  = 'patch_allies_crew_name'    # on (normal): their phone profile shows your profiler name and the hood
$AllyStatsOption = 'patch_allies_crew_stats'   # off (normal); on: your health and weapon changes go to them too
# faction editor (2.0): change any faction, ally or enemy. patch_fhealth_<faction>_<group> / patch_fgun_<faction>_<slot>
# (that faction's own value; wins over patch_allies_crew_stats), patch_car_<faction> (also while they're enemies) and
# patch_fname_<faction> = what your phone shows on them.
$FNameMax = 24
# each faction's profiler lines in main_english.loc (Extended tags them [FACTION_x]; the base game has the same line ids)
$FNameLines = [ordered]@{
    tezcas   = @(345056, 617305, 617314, 692770, 693955, 693971)
    ragnarok = @(560544, 617302, 617313, 693957, 693973)
    bratva   = @(345066, 617307, 617316)
    shuboys  = @(345070, 617308, 617317, 693951, 693960)
    prime8   = @(345072, 686792, 692675, 692676)
    umeni    = @(345528, 622666, 642448, 642453, 642457, 642468, 642472, 642510, 642514, 642518, 642522, 642526, 651207, 693027, 693938, 693940)
    police   = @(19233, 19234, 19235, 188753, 341030, 691575, 691576, 691577, 691578)
    fbi      = @(680352, 692539)
}
$FNameNormal = @{ tezcas = 'Member of the Tezcas'; ragnarok = 'Sons of Ragnarok'; bratva = 'Bratva Gang Member'; shuboys = 'Auntie Shu Gang Member'
                  prime8 = 'error message'; umeni = 'Umeni Security Corps'; police = 'Police Officer'; fbi = 'FBI Agent' }   # (police: and Sergeant, Lieutenant, Corporal)
# 2.0: each faction's name in the gang pop-ups ("<name> have engaged you in combat", "<name> are in conflict with ...")
# = patch_popup_<faction>; your crew's is crew_name (line 693337)
$PopupMax = 24
$PopupLines = [ordered]@{ tezcas = 693341; ragnarok = 693343; bratva = 693334; shuboys = 693340; prime8 = 693339; umeni = 693342; police = 693338; fbi = 693336 }
$PopupNormal = @{ tezcas = 'The Tezcas'; ragnarok = 'The Sons of Ragnarok'; bratva = 'Bratva'; shuboys = 'The Auntie Shu Boys'; prime8 = 'Prime_Eight'
                  umeni = 'Umeni Security Corps'; police = 'The Police'; fbi = 'The FBI' }
# 2.0: faction symbols = patch_symbol_<faction> (a symbol id from settings_data\symbols.txt, pictures in symbols\), painted
# into the faction's own spots of the game's icon sheet; patrols = patch_patrol_sf / _oak (who drives the free-roam
# police patrol squads: a faction id, normal = the police)
$SymbolDir = Join-Path $Root 'symbols'
$PatrolRegions = [ordered]@{ sf = 'San Francisco patrols'; oak = 'Oakland patrols' }
# a renamed line can't be turned back into the original bytes from its text, so the game text as it was before any
# faction name is kept here (in the game folder) the first time a faction gets a name
$GameTextDir = 'DedSecCrew_backup'
# 3.0: DedSec Crew pages in the game's Help (pause menu): two of its pages (title + text, in main_english.loc) say what
# the mod does, with your faction, allies, keys and patrols. patch_help_pages = false keeps the game's own pages.
# They're written with the names (same text file, same 1 KB of spare room): if they don't fit, the names win.
$HelpOption = 'patch_help_pages'
$HelpPages = @(
    @{ Title = 658324; Text = 658325 }   # the game's "Factions: Criminals"
    @{ Title = 658314; Text = 658315 }   # the game's "Enemy Reinforcement Calls"
)
$EnemyPatrolNames = @('Bratva', 'Tezcas', 'Sons of Ragnarok', 'Auntie Shu Boys', 'Prime 8', 'Umeni', 'police', 'FBI', '580s')
# ...and 7 of the 78 loading screen tips (the list is loadingscreentipsconfig.lib, patch2; these are the online /
# Ubisoft Club ones: Multiplayer app, Leaderboards, Ubisoft Club, online privacy, Hacking Invasion x2, DedSec Events)
$LoadingTips = @(688334, 688335, 688340, 688343, 688372, 688373, 688374)
# (2026-12-03: a TIP box test also rewrote the 4 "DLC Popups" items' texts here; the game's TIP box can't be shown
# from a script, so that's gone again - a Save and apply puts their texts back.)
$MaxOutfits = 10
$OutfitOptions = @(
    @{ Name = 'patch_outfit_male';   Gender = 'male';   Wrong = 'F'; WrongText = "a women's outfit"; Label = "Men's outfits" }
    @{ Name = 'patch_outfit_female'; Gender = 'female'; Wrong = 'M'; WrongText = "a men's outfit";   Label = "Women's outfits" }
)
# keys (2.0): ScriptHook reads each script's keys from its manifest.json when the game starts; the settings file's
# patch_key_ lines say which key. Only keys ScriptHook knows by these names (its key table, read from core.dll).
$ScriptsRel = 'bin\ScriptHook\data\scripts'
$OurScripts = @('dedseccrew', 'factionradar')
$KeyOptions = @(
    @{ Name = 'patch_key_call_crew';     Script = 'dedseccrew';   Bind = 'call_crew';   Normal = 'F2';  Label = 'Call your crew' }
    @{ Name = 'patch_key_call_waves';    Script = 'dedseccrew';   Bind = 'call_waves';  Normal = 'F3';  Label = 'Call your crew in waves' }
    @{ Name = 'patch_key_switch_ally';   Script = 'dedseccrew';   Bind = 'switch_ally'; Normal = 'F4';  ExtNormal = 'F5'; Label = 'Switch which faction you call' }
    @{ Name = 'patch_key_show_help';     Script = 'dedseccrew';   Bind = 'show_help';   Normal = 'Home'; Label = 'Show your keys and what''s on' }   # 3.0 (not F6: Extended's trainer)
    @{ Name = 'patch_key_radar_outline'; Script = 'factionradar'; Bind = 'outline';     Normal = 'F7';  Label = 'Radar: outline on / off' }
    @{ Name = 'patch_key_radar_toggle';  Script = 'factionradar'; Bind = 'toggle';      Normal = 'F8';  Label = 'Radar on / off' }
    @{ Name = 'patch_key_radar_scale';   Script = 'factionradar'; Bind = 'scale';       Normal = 'F9';  Label = 'Radar fix: screen scale' }
    @{ Name = 'patch_key_radar_rect';    Script = 'factionradar'; Bind = 'rect';        Normal = 'F10'; Label = 'Radar fix: drawing mode' }
    @{ Name = 'patch_key_radar_walls';   Script = 'factionradar'; Bind = 'walls';       Normal = 'F11'; Label = 'Radar: hide dots behind walls' }
)
$KeyList = @('F1', 'F2', 'F3', 'F4', 'F5', 'F6', 'F7', 'F8', 'F9', 'F10', 'F11', 'F12', 'Insert', 'Delete', 'Home', 'End', 'Prior', 'Next',
             'Numpad0', 'Numpad1', 'Numpad2', 'Numpad3', 'Numpad4', 'Numpad5', 'Numpad6', 'Numpad7', 'Numpad8', 'Numpad9',
             'Multiply', 'Add', 'Subtract', 'Divide', 'Decimal')
$KeyShow = @{ Prior = 'Page Up'; Next = 'Page Down'; Multiply = 'Numpad *'; Add = 'Numpad +'; Subtract = 'Numpad -'; Divide = 'Numpad /'; Decimal = 'Numpad .' }

function Say($text, $color) {
    if ($LogFile) { try { Add-Content -LiteralPath $LogFile -Value $text -Encoding UTF8 } catch { } }
    if ($color) { Write-Host $text -ForegroundColor $color } else { Write-Host $text }
}

function Get-Sha($path) { return (Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash }

function Get-ByteSha($bytes) {
    $s = [Security.Cryptography.SHA256]::Create()
    return ([BitConverter]::ToString($s.ComputeHash($bytes))).Replace('-', '')
}

function Test-GameFolder($path) { return ($path -and (Test-Path -LiteralPath (Join-Path $path $ExeRel))) }

function Fmt($n) { return ([double]$n).ToString('0.####', [Globalization.CultureInfo]::InvariantCulture) }

function Get-HexBytes($hex) {
    $b = New-Object byte[] ($hex.Length / 2)
    for ($i = 0; $i -lt $b.Length; $i++) { $b[$i] = [Convert]::ToByte($hex.Substring($i * 2, 2), 16) }
    return ,$b
}

function Get-Hex($bytes, $at) { return [BitConverter]::ToString($bytes, $at, 8).Replace('-', '') }

# a weapon set id as a name for the screen
function Get-GunName($ed, $hex) {
    if ($ed.Names.ContainsKey($hex)) { return $ed.Names[$hex] }
    return $hex
}

# ---------- keys ----------
# a key as a player calls it ("Prior" -> "Page Up", "Numpad5" -> "Numpad 5")
function Get-KeyShow($k) {
    $k = [string]$k
    if ($KeyShow.ContainsKey($k)) { return $KeyShow[$k] }
    if ($k -match '^Numpad(\d)$') { return "Numpad $($matches[1])" }
    return $k
}
# a key's normal value in this edition: the for Extended version switches factions with F5, because Extended's own
# trainer opens with F4
function Get-KeyNormal($opt, $ed) { if ($ed -and $ed.Name -eq 'extended' -and $opt.ExtNormal) { return $opt.ExtNormal }; return $opt.Normal }
# the key's name the way ScriptHook spells it, or $null if this tool doesn't offer it
function Get-KeyName($text) { foreach ($k in $KeyList) { if ($k -eq ([string]$text).Trim()) { return $k } }; return $null }

function Get-ManifestPath($game, $script) { return (Join-Path (Join-Path (Join-Path $game $ScriptsRel) $script) 'manifest.json') }

# the key binds in a manifest.json: bind name -> key
function Read-KeyBinds($text) {
    $out = [ordered]@{}
    $m = [regex]::Match([string]$text, '"keyBinds"\s*:\s*\{([^}]*)\}')
    if ($m.Success) { foreach ($b in [regex]::Matches($m.Groups[1].Value, '"([^"]+)"\s*:\s*"([^"]*)"')) { $out[$b.Groups[1].Value] = $b.Groups[2].Value } }
    return $out
}

# keys that other ScriptHook scripts use (for example Extended's trainer: F4 opens its menu): KEY (upper case) -> @("Name (bind)")
function Get-OtherKeys($game) {
    $out = @{}
    $dir = Join-Path $game $ScriptsRel
    if (-not (Test-Path -LiteralPath $dir)) { return $out }
    foreach ($d in Get-ChildItem -LiteralPath $dir -Directory -ErrorAction SilentlyContinue) {
        if ($OurScripts -contains $d.Name.ToLower()) { continue }
        $mf = Join-Path $d.FullName 'manifest.json'
        if (-not (Test-Path -LiteralPath $mf)) { continue }
        try { $text = [IO.File]::ReadAllText($mf) } catch { continue }
        $nm = $d.Name
        $mm = [regex]::Match($text, '"name"\s*:\s*"([^"]+)"'); if ($mm.Success) { $nm = $mm.Groups[1].Value }
        $binds = Read-KeyBinds $text
        foreach ($b in $binds.Keys) {
            $k = ([string]$binds[$b]).Trim().ToUpper(); if (-not $k) { continue }
            if (-not $out.ContainsKey($k)) { $out[$k] = @() }
            $out[$k] += "$nm ($b)"
        }
    }
    return $out
}

# the keys this mod's scripts have right now: option name -> key ($null if that script isn't installed)
function Get-CurrentKeys($game) {
    $out = @{}
    foreach ($s in $OurScripts) {
        $mf = Get-ManifestPath $game $s
        $binds = if (Test-Path -LiteralPath $mf) { Read-KeyBinds ([IO.File]::ReadAllText($mf)) } else { @{} }
        foreach ($opt in ($KeyOptions | Where-Object { $_.Script -eq $s })) { $out[$opt.Name] = if ($binds.Contains($opt.Bind)) { $binds[$opt.Bind] } else { $null } }
    }
    return $out
}

# writes the keys into the two scripts' manifest.json (the game reads them when it starts)
function Invoke-Keys($game, $values, $ed) {
    $others = Get-OtherKeys $game
    $mine = @{}
    foreach ($opt in $KeyOptions) { $mine[$opt.Name] = if ($values.ContainsKey($opt.Name)) { $values[$opt.Name] } else { Get-KeyNormal $opt $ed } }
    foreach ($g in ($KeyOptions | Group-Object { $mine[$_.Name].ToUpper() } | Where-Object { $_.Count -gt 1 })) {
        Say ("  note: {0} is the key for more than one thing ({1}) - give each its own key" -f (Get-KeyShow $mine[$g.Group[0].Name]), (($g.Group | ForEach-Object { $_.Label }) -join ', ')) Yellow
    }
    $changed = 0
    foreach ($s in $OurScripts) {
        $mf = Get-ManifestPath $game $s
        $opts = @($KeyOptions | Where-Object { $_.Script -eq $s })
        if (-not (Test-Path -LiteralPath $mf)) { Say "  Keys: $s isn't installed in this game folder - skipped" Yellow; continue }
        $text = [IO.File]::ReadAllText($mf)
        $binds = Read-KeyBinds $text
        $new = $text
        foreach ($opt in $opts) {
            $want = $mine[$opt.Name]
            if (-not $binds.Contains($opt.Bind)) { Say "  Keys: this $s version has no '$($opt.Bind)' key ($($opt.Label)) - skipped" Yellow; continue }
            $old = [string]$binds[$opt.Bind]
            if ($old -cne $want) {
                $new = [regex]::Replace($new, '("' + [regex]::Escape($opt.Bind) + '"\s*:\s*")[^"]*(")', ('${1}' + $want + '${2}'))
                Say ("  Key - {0}: {1} -> {2}" -f $opt.Label, (Get-KeyShow $old), (Get-KeyShow $want)) Green
                $changed++
            } elseif ($want -ne (Get-KeyNormal $opt $ed)) { Say ("  Key - {0}: {1}" -f $opt.Label, (Get-KeyShow $want)) }
            $clash = $others[$want.ToUpper()]
            if ($clash) { Say ("  note: {0} ({1}) is also used by {2}" -f (Get-KeyShow $want), $opt.Label, ($clash -join ', ')) Yellow }
        }
        if ($new -cne $text) {
            [IO.File]::WriteAllText($mf, $new, (New-Object Text.UTF8Encoding($false)))
            $back = Read-KeyBinds ([IO.File]::ReadAllText($mf))
            foreach ($opt in $opts) { if ($back.Contains($opt.Bind) -and [string]$back[$opt.Bind] -cne $mine[$opt.Name]) { throw "A key didn't stick in $s\manifest.json. Run this again." } }
        }
    }
    if (-not $changed) { Say "  Keys: no change" }
    return $changed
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

# ---------- safety checks ----------
function Test-GameRunning { return [bool](Get-Process -Name 'WatchDogs2' -ErrorAction SilentlyContinue) }

function Test-CanWrite($game) {
    $dirs = @('.', 'data_win64')
    foreach ($s in $OurScripts) { $d = Join-Path $ScriptsRel $s; if (Test-Path -LiteralPath (Join-Path $game $d)) { $dirs += $d } }   # keys
    foreach ($dir in $dirs) {
        $probe = Join-Path (Join-Path $game $dir) ('dedsec_write_test_' + [guid]::NewGuid().ToString('N') + '.tmp')
        try { [IO.File]::WriteAllText($probe, 'x'); Remove-Item -LiteralPath $probe -Force }
        catch { return $false }
    }
    return $true
}

function Restart-AsAdmin($game) {
    if ($Elevated) { throw "Still can't write to the game folder, even as admin." }
    Say "Windows needs admin permission to change files in the game folder. Click Yes on the popup." Yellow
    $argLine = "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`" -GamePath `"$game`" -Elevated"
    try {
        Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $argLine | Out-Null
        Say "Continuing in the new admin window." Green
        $script:HandedOff = $true
    } catch {
        Say "Admin permission was declined - nothing was changed." Red
    }
}

# ---------- settings data ----------
# the table for the edition whose patch3.fat this is, or $null
function Get-Edition($fatPath) {
    $sha = Get-Sha $fatPath
    foreach ($f in Get-ChildItem -LiteralPath $DataDir -Filter '*.txt') {
        $lines = Get-Content -LiteralPath $f.FullName
        if (($lines | Where-Object { $_ -like 'fat *' }) -ne "fat $sha") { continue }
        $ed = @{ Name = $f.BaseName; Spots = @(); Guns = @(); Weapons = @{}; Sets = @{}; Names = @{}; Outfits = @(); Kits = @{}; WeaponInfo = @{}
                 Designs = @(); DBytes = (New-Object System.Collections.ArrayList)
                 Factions = (New-Object System.Collections.ArrayList); FSets = (New-Object System.Collections.ArrayList); FKits = (New-Object System.Collections.ArrayList)
                 VGreen = @{}; VPicks = (New-Object System.Collections.ArrayList); VSlots = (New-Object System.Collections.ArrayList)
                 FProfs = (New-Object System.Collections.ArrayList); AHealth = (New-Object System.Collections.ArrayList); AGuns = (New-Object System.Collections.ArrayList)
                 Patrols = (New-Object System.Collections.ArrayList); PUnits = @{}; SymSpots = (New-Object System.Collections.ArrayList)
                 SymBlocks = (New-Object System.Collections.ArrayList); SymPoints = (New-Object System.Collections.ArrayList) }
        foreach ($l in $lines) {
            $p = $l -split ' '
            # 2.0 patrols: the patrol squads' unit values (unitpreset.lib) and each faction's patrol car + crew units
            if ($p[0] -eq 'entry6') { $ed.Hash6 = $p[1]; $ed.Size6 = [int]$p[2]; $ed.Sha6 = $p[3]; continue }
            if ($p[0] -eq 'patrol') { [void]$ed.Patrols.Add([pscustomobject]@{ Region = $p[1]; Offset = [int]$p[2]; Normal = $p[3]; Role = $p[4]; Squad = $p[5] }); continue }
            if ($p[0] -eq 'punit') { $ed.PUnits[$p[1]] = @($p[2], $p[3], $p[4]); continue }
            # 2.0 symbols: the icon sheet, each faction's spots, the sheet's normal blocks, the crew's two pointers
            if ($p[0] -eq 'entry7') { $ed.Hash7 = $p[1]; $ed.Size7 = [int]$p[2]; $ed.Sha7 = $p[3]; continue }
            if ($p[0] -eq 'entry8') { $ed.Hash8 = $p[1]; $ed.Size8 = [int]$p[2]; $ed.Sha8 = $p[3]; continue }
            if ($p[0] -eq 'entry9') { $ed.Hash9 = $p[1]; $ed.Size9 = [int]$p[2]; $ed.Sha9 = $p[3]; continue }
            if ($p[0] -eq 'symspot') { [void]$ed.SymSpots.Add([pscustomobject]@{ Faction = $p[1]; Size = [int]$p[2]; X = [int]$p[3]; Y = [int]$p[4]; Icon = $p[5] }); continue }
            if ($p[0] -eq 'symblock') { [void]$ed.SymBlocks.Add([pscustomobject]@{ Offset = [int]$p[1]; Hex = $p[2] }); continue }
            if ($p[0] -eq 'sympoint') { [void]$ed.SymPoints.Add([pscustomobject]@{ File = [int]$p[1]; Offset = [int]$p[2]; Hood = $p[3]; Own = $p[4] }); continue }
            if ($p[0] -eq 'dbytes') { [void]$ed.DBytes.Add(@{ Kit = $p[1]; Offset = [int]$p[2]; Hex = $p[3] }); continue }
            # one faction: a ticked faction's phone profile tag (spawn file), and its health / weapons where the crew has the same type
            if ($p[0] -eq 'fprof') { [void]$ed.FProfs.Add([pscustomobject]@{ Faction = $p[1]; Offset = [int]$p[2]; Off = $p[3]; On = $p[4]; Entry = $p[5] }); continue }
            # ahealth / agun: types the crew also has; fhealth / fgun: the rest (Elite...), only for the faction editor
            if ($p[0] -eq 'ahealth' -or $p[0] -eq 'fhealth') { [void]$ed.AHealth.Add([pscustomobject]@{ Faction = $p[1]; Group = $p[2]; Offset = [int]$p[3]; Default = [single]::Parse($p[4], [Globalization.CultureInfo]::InvariantCulture); Entry = $p[5] }); continue }
            if ($p[0] -eq 'agun' -or $p[0] -eq 'fgun') { [void]$ed.AGuns.Add([pscustomobject]@{ Faction = $p[1]; Slot = $p[2]; Offset = [int]$p[3]; Default = $p[4]; Entry = $p[5] }); continue }
            if ($p[0] -eq 'fset') {
                # one faction switch byte (or marker): file 1 = humanconfig, 2 = spawn file; off / on bytes
                [void]$ed.FSets.Add([pscustomobject]@{ Faction = $p[1]; File = [int]$p[2]; Offset = [int]$p[3]; Off = $p[4]; On = $p[5]; Entry = $p[6] })
                continue
            }
            # faction cars: the green-icon copy of each car, the cars players can pick, each faction's car slots
            if ($p[0] -eq 'entry5') { $ed.Hash5 = $p[1]; $ed.Size5 = [int]$p[2]; $ed.Sha5 = $p[3]; continue }
            if ($p[0] -eq 'vgreen') { $ed.VGreen[$p[1]] = $p[2]; continue }
            if ($p[0] -eq 'vpick') { [void]$ed.VPicks.Add([pscustomobject]@{ Id = $p[1]; Key = $p[2]; Label = (($p | Select-Object -Skip 3) -join ' ') }); continue }
            if ($p[0] -eq 'vslot') { [void]$ed.VSlots.Add([pscustomobject]@{ Faction = $p[1]; Offset = [int]$p[2]; Off = $p[3]; Own = $p[4]; Entry = $p[5] }); continue }
            if ($p[0] -eq 'fkit') { [void]$ed.FKits.Add([pscustomobject]@{ Faction = $p[1]; Gender = $p[2]; Offset = [int]$p[3]; Default = $p[4]; Entry = $p[5] }); continue }
            if ($p[0] -eq 'faction') {
                [void]$ed.Factions.Add([pscustomobject]@{ Id = $p[1]; Normal = $p[2]; Slot = [int]$p[3]; Owners = $p[4]; Label = (($p | Select-Object -Skip 5) -join ' '); Option = "patch_faction_$($p[1])" })
                continue
            }
            if ($p[0] -eq 'entry') { $ed.Hash = $p[1]; $ed.Size = [int]$p[2]; $ed.Sha = $p[3] }
            elseif ($p[0] -eq 'entry4') { $ed.Hash4 = $p[1]; $ed.Size4 = [int]$p[2]; $ed.Sha4 = $p[3] }
            elseif ($p[0] -eq 'design') { $ed.Designs += [pscustomobject]@{ Kit = $p[1]; Gender = $p[2]; Number = [int]$p[3]; Normal = $p[4]; Option = ('patch_design_{0}{1}' -f $p[2].ToLower(), $p[3]) } }
            elseif ($p[0] -eq 'entry2') { $ed.Hash2 = $p[1]; $ed.Size2 = [int]$p[2]; $ed.Sha2 = $p[3] }
            elseif ($p[0] -eq 'loc') { $ed.LocHash = $p[1]; $ed.LocSlot = [int]$p[2]; $ed.LocTail = [int]$p[3]; $ed.LocSha = $p[4] }
            elseif ($p[0] -eq 'wlabel') { $ed.WeaponInfo[$p[1]] = @{ Type = $p[2]; Extras = (($p | Select-Object -Skip 3) -join ' ') } }
            elseif ($p[0] -eq 'kit') { $ed.Kits[$p[3]] = @{ Gender = $p[1]; Id = $p[2] } }
            elseif ($p[0] -eq 'outfit') { $ed.Outfits += [pscustomobject]@{ Gender = $p[1]; Offset = [int]$p[2]; Default = $p[3]; Entry = $p[4] } }
            elseif ($p[0] -eq 'health') {
                $ed.Spots += @{ Group = $p[1]; Offset = [int]$p[2]; Default = [single]::Parse($p[3], [Globalization.CultureInfo]::InvariantCulture) }
            }
            elseif ($p[0] -eq 'gun') { $ed.Guns += @{ Slot = $p[1]; Offset = [int]$p[2]; Default = $p[3] } }
            elseif ($p[0] -eq 'weapon') {
                $ed.Weapons[$p[1]] = $p[2]
                if (-not $ed.Names.ContainsKey($p[2])) { $ed.Names[$p[2]] = $p[1] }
            }
            elseif ($p[0] -eq 'set') {
                $ed.Sets[$p[1]] = $p[2]
                if (-not $ed.Names.ContainsKey($p[2])) { $ed.Names[$p[2]] = $p[1] }
            }
        }
        return $ed
    }
    return $null
}

# the outfit packs this edition has: id, label, men's names, women's names
function Get-Packs($ed) {
    $list = New-Object System.Collections.ArrayList
    $byId = @{}
    $file = Join-Path $DataDir 'packs.txt'
    if (-not (Test-Path -LiteralPath $file)) { return }
    foreach ($l in Get-Content -LiteralPath $file) {
        $p = $l -split ' '
        if ($p[0] -eq 'pack') {
            $one = [pscustomobject]@{ Id = $p[1]; Label = (($p | Select-Object -Skip 2) -join ' '); Male = @(); Female = @() }
            $byId[$p[1]] = $one
            [void]$list.Add($one)
        } elseif ($p[0] -eq 'packkit') {
            $k = $ed.Kits[$p[2]]
            if ($k -and $k.Gender -eq 'M') { $byId[$p[1]].Male += $p[2] }
            elseif ($k -and $k.Gender -eq 'F') { $byId[$p[1]].Female += $p[2] }
        }
    }
    return $list
}

# position and size of one stored file inside patch3.dat
function Find-Entry($fatPath, $hash) {
    $b = [IO.File]::ReadAllBytes($fatPath)
    $want = [Convert]::ToUInt64($hash, 16)
    $count = [BitConverter]::ToUInt32($b, 24)
    for ($i = 0; $i -lt $count; $i++) {
        $o = 28 + $i * 20
        if ([BitConverter]::ToUInt64($b, $o) -eq $want) {
            $bb = [uint64][BitConverter]::ToUInt32($b, $o + 8)
            $cc = [uint64][BitConverter]::ToUInt32($b, $o + 12)
            if ([BitConverter]::ToUInt32($b, $o + 16) -ne 0) { throw "That file is compressed in patch3, which this tool doesn't expect." }
            return @{ Offset = [long](($cc -shl 2) -bor ($bb -shr 30)); Size = [int]($bb -band 0x3FFFFFFF) }
        }
    }
    throw "patch3 doesn't contain the file this tool edits."
}

function Read-Entry($datPath, $entry) {
    $s = New-Object IO.FileStream($datPath, 'Open', 'Read', 'Read')
    try {
        $s.Position = $entry.Offset
        $buf = New-Object byte[] $entry.Size
        $got = 0
        while ($got -lt $buf.Length) {
            $r = $s.Read($buf, $got, $buf.Length - $got)
            if ($r -le 0) { throw "patch3.dat is shorter than its index says." }
            $got += $r
        }
        return ,$buf
    } finally { $s.Dispose() }
}

# a faction's normal state ('on' for the 580s) and the bytes one of its switches holds in a state
function Get-FactionNormal($ed, $id) { $f = $ed.Factions | Where-Object { $_.Id -eq $id } | Select-Object -First 1; if ($f) { return ($f.Normal -eq 'on') }; return $false }
function Get-FSetHex($row, $on) { if ($on) { return $row.On }; return $row.Off }

# the file with every setting back at normal must be exactly the known file
function Test-Entry($bytes, $ed) {
    $copy = [byte[]]$bytes.Clone()
    foreach ($spot in $ed.Spots) { [Array]::Copy([BitConverter]::GetBytes($spot.Default), 0, $copy, $spot.Offset, 4) }
    foreach ($spot in $ed.Guns) { [Array]::Copy((Get-HexBytes $spot.Default), 0, $copy, $spot.Offset, 8) }
    foreach ($row in $ed.AHealth) { [Array]::Copy([BitConverter]::GetBytes($row.Default), 0, $copy, $row.Offset, 4) }
    foreach ($row in $ed.AGuns) { [Array]::Copy((Get-HexBytes $row.Default), 0, $copy, $row.Offset, 8) }
    foreach ($row in $ed.FSets) {
        if ($row.File -ne 1) { continue }
        $hex = Get-FSetHex $row (Get-FactionNormal $ed $row.Faction)
        [Array]::Copy((Get-HexBytes $hex), 0, $copy, $row.Offset, $hex.Length / 2)
    }
    return ((Get-ByteSha $copy) -eq $ed.Sha)
}

# the outfit library with every design back at normal must be exactly the known file
function Test-Designs($bytes, $ed) {
    $copy = [byte[]]$bytes.Clone()
    foreach ($b in $ed.DBytes) { [Array]::Copy((Get-HexBytes $b.Hex), 0, $copy, $b.Offset, $b.Hex.Length / 2) }
    return ((Get-ByteSha $copy) -eq $ed.Sha4)
}

# a design's place in the outfit library is at its normal bytes
function Test-DesignNormal($bytes, $ed, $kit) {
    foreach ($b in $ed.DBytes) {
        if ($b.Kit -ne $kit) { continue }
        if ([BitConverter]::ToString($bytes, $b.Offset, $b.Hex.Length / 2).Replace('-', '') -ne $b.Hex) { return $false }
    }
    return $true
}

# ---------- 2.0: patrols and symbols ----------
# the patrol squads with every patrol back to the police must be exactly the known file
function Test-Patrols($bytes, $ed) {
    $copy = [byte[]]$bytes.Clone()
    foreach ($r in $ed.Patrols) { [Array]::Copy((Get-HexBytes $r.Normal), 0, $copy, $r.Offset, 8) }
    return ((Get-ByteSha $copy) -eq $ed.Sha6)
}
# the icon sheet with every symbol spot back to normal must be exactly the known file
function Test-Sheet($bytes, $ed) {
    $copy = [byte[]]$bytes.Clone()
    foreach ($b in $ed.SymBlocks) { [Array]::Copy((Get-HexBytes $b.Hex), 0, $copy, $b.Offset, 8) }
    return ((Get-ByteSha $copy) -eq $ed.Sha7)
}
# the crew's symbol pointers (8 = icon layout, 9 = tag file) back at the DedSec hood must give the known file
function Test-Pointer($bytes, $ed, $file) {
    $copy = [byte[]]$bytes.Clone()
    foreach ($r in @($ed.SymPoints | Where-Object { $_.File -eq $file })) { [Array]::Copy((Get-HexBytes $r.Hood), 0, $copy, $r.Offset, 8) }
    $want = if ($file -eq 8) { $ed.Sha8 } else { $ed.Sha9 }
    return ((Get-ByteSha $copy) -eq $want)
}
# the symbol library: id, group, label (settings_data\symbols.txt; pictures symbols\<id>_48.png / _24.png)
function Get-Symbols {
    $list = New-Object System.Collections.ArrayList
    $file = Join-Path $DataDir 'symbols.txt'
    if (-not (Test-Path -LiteralPath $file)) { return ,$list }
    foreach ($l in Get-Content -LiteralPath $file) {
        $p = $l -split ' '
        if ($p[0] -ne 'symbol' -or $p.Count -lt 4) { continue }
        [void]$list.Add([pscustomobject]@{ Id = $p[1]; Genre = $p[2].Replace('_', ' '); Label = (($p | Select-Object -Skip 3) -join ' ') })
    }
    return ,$list
}
# a symbol's picture as grey values (white symbol on black), size 24 or 48
function Get-SymbolGrey($id, $size) {
    Add-Type -AssemblyName System.Drawing
    $path = Join-Path $SymbolDir ("{0}_{1}.png" -f $id, $size)
    if (-not (Test-Path -LiteralPath $path)) { throw "the symbol picture $id is missing from the tool's symbols folder" }
    $bmp = [Drawing.Bitmap]::FromFile($path)
    try {
        if ($bmp.Width -ne $size -or $bmp.Height -ne $size) { throw "the symbol picture $id has the wrong size" }
        $g = New-Object byte[] ($size * $size)
        for ($y = 0; $y -lt $size; $y++) { for ($x = 0; $x -lt $size; $x++) { $g[$y * $size + $x] = $bmp.GetPixel($x, $y).G } }
        return ,$g
    } finally { $bmp.Dispose() }
}
function Import-SheetTool {
    if ('SheetTool' -as [type]) { return }
    Add-Type -Path (Join-Path (Join-Path $Root 'tool') 'SheetTool.cs')
}
# the icon sheet as it should be: every symbol spot back to normal, then each chosen symbol painted into its
# faction's spots ($choice: faction id -> symbol id). Neighbouring icons keep their pixels (SheetTool).
function Get-SheetWanted($now, $ed, $choice) {
    Import-SheetTool
    $sheet = [byte[]]$now.Clone()
    foreach ($b in $ed.SymBlocks) { [Array]::Copy((Get-HexBytes $b.Hex), 0, $sheet, $b.Offset, 8) }
    foreach ($fid in @($choice.Keys)) {
        foreach ($s in @($ed.SymSpots | Where-Object { $_.Faction -eq $fid })) {
            $grey = Get-SymbolGrey $choice[$fid] $s.Size
            $sheet = [SheetTool]::Apply($sheet, [SheetTool]::Paint($sheet, $s.X, $s.Y, $s.Size, $s.Size, $grey))
        }
    }
    return ,$sheet
}
# patch_popup_<faction> = that faction's name in the gang pop-ups (free text, like the phone names)
function Read-PopupNames($path) {
    $out = [ordered]@{}
    foreach ($line in Get-Content -LiteralPath $path) {
        if ($line -notmatch '^\s*patch_popup_([A-Za-z0-9]+)\s*=\s*(.*?)\s*$') { continue }
        $fid = $matches[1].ToLower(); $t = $matches[2]
        if (-not $t -or $t -eq 'normal') { $out.Remove($fid); continue }
        if (-not $PopupLines.Contains($fid)) { Say "  ignored (no pop-up name for that faction; your crew's is the faction name): $($line.Trim())" Yellow; continue }
        if ($t.Length -gt $PopupMax -or $t -match '[^\x20-\x7E]' -or $t -match '[\[\]]') { Say "  ignored (pop-up names: up to $PopupMax plain English letters, numbers and common symbols, no [ ]): $($line.Trim())" Yellow; continue }
        $out[$fid] = $t
    }
    return $out
}

# the character maker's code (tool\preview): outfit reader + designs
function Import-DesignTools {
    if ('Designs' -as [type]) { return }
    $usings = New-Object Collections.Generic.List[string]; $body = New-Object Text.StringBuilder
    $dir = Join-Path (Join-Path $Root 'tool') 'preview'
    foreach ($f in 'WdArchive.cs', 'OutfitData.cs', 'Designs.cs') {
        foreach ($l in ((Get-Content -LiteralPath (Join-Path $dir $f) -Raw) -split "`r?`n")) {
            if ($l -match '^\s*using\s+[\w\.]+;\s*$') { if (-not $usings.Contains($l.Trim())) { $usings.Add($l.Trim()) } } else { [void]$body.AppendLine($l) }
        }
    }
    Add-Type -TypeDefinition (($usings -join "`n") + "`n" + $body.ToString())
}

# every archive in data_win64, patches first (the first one that has a file wins, like the game)
function Get-GameArchives($game) {
    $data = Join-Path $game 'data_win64'
    $list = New-Object Collections.Generic.List[string]
    foreach ($n in 'patch3', 'patch2', 'patch', 'common') { $f = Join-Path $data "$n.fat"; if (Test-Path -LiteralPath $f) { $list.Add($f) } }
    foreach ($f in Get-ChildItem -LiteralPath $data -Recurse -Filter '*.fat') {
        if ($list.Contains($f.FullName) -or $f.Name -match '^(sound|videos|shadersobj)') { continue }
        $list.Add($f.FullName)
    }
    return ,$list.ToArray()
}

function Test-Spawn($bytes, $ed) {
    $copy = [byte[]]$bytes.Clone()
    foreach ($spot in $ed.Outfits) { [Array]::Copy((Get-HexBytes $spot.Default), 0, $copy, $spot.Offset, 8) }
    foreach ($spot in $ed.FKits) { [Array]::Copy((Get-HexBytes $spot.Default), 0, $copy, $spot.Offset, 8) }
    foreach ($row in $ed.FProfs) { [Array]::Copy((Get-HexBytes $row.Off), 0, $copy, $row.Offset, 8) }
    foreach ($row in $ed.FSets) {
        if ($row.File -ne 2) { continue }
        $hex = Get-FSetHex $row (Get-FactionNormal $ed $row.Faction)
        [Array]::Copy((Get-HexBytes $hex), 0, $copy, $row.Offset, $hex.Length / 2)
    }
    return ((Get-ByteSha $copy) -eq $ed.Sha2)
}

# a faction car slot's bytes: while the faction is an ally the green-icon copy of its chosen car (or of its own);
# otherwise its own. (The copies crashed in Havok on spawn until the patch's load list was sorted - fixed 2026-11-15,
# CONFIRMED in game with the DedSec muscle car copy.)
# A picked car is used whether the faction is an ally or an enemy (faction editor); only allies get the green icon.
function Get-VSlotHex($ed, $slot, $ally, $pickId) {
    $key = if ($ally) { $slot.Own } else { $slot.Off }
    if ($pickId) { $pk = $ed.VPicks | Where-Object { $_.Id -eq $pickId } | Select-Object -First 1; if ($pk) { $key = $pk.Key } }
    if (-not $ally) { return $key }
    $g = $ed.VGreen[$key]; if ($g) { return $g }
    return $key
}
# the car file with every faction at normal (580s ally with their own car, the rest not) must be exactly the known file
function Test-Vehicles($bytes, $ed) {
    $copy = [byte[]]$bytes.Clone()
    foreach ($s in $ed.VSlots) { [Array]::Copy((Get-HexBytes (Get-VSlotHex $ed $s (Get-FactionNormal $ed $s.Faction) $null)), 0, $copy, $s.Offset, 8) }
    return ((Get-ByteSha $copy) -eq $ed.Sha5)
}

# outfit settings of one faction (not the 580s, whose outfits are patch_outfit_male / _female): name, gender, label
function Get-FactionOutfitOptions($ed) {
    $list = @()
    foreach ($f in $ed.Factions) {
        if ($f.Id -eq '580s') { continue }
        foreach ($g in 'male', 'female') {
            if (-not ($ed.FKits | Where-Object { $_.Faction -eq $f.Id -and $_.Gender -eq $g } | Select-Object -First 1)) { continue }
            $list += [pscustomobject]@{ Name = "patch_outfit_$($f.Id)_$g"; Faction = $f.Id; Gender = $g; Wrong = $(if ($g -eq 'male') { 'F' } else { 'M' })
                                        WrongText = $(if ($g -eq 'male') { "a women's outfit" } else { "a men's outfit" }); Label = ('{0} {1} outfits' -f $f.Label, $(if ($g -eq 'male') { "men's" } else { "women's" })) }
        }
    }
    return $list
}

# ---------- crew name ----------
# The game's text file is packed, so a new name changes its length. The patch keeps spare room behind it, so the
# file stays the same size: rebuild it, drop the old spare bytes, fill up to the same size again.
function Import-LocTool {
    if ('WD2Loc.LocFile' -as [type]) { return }
    Add-Type -Path (Join-Path (Join-Path $Root 'tool') 'LocTool.cs')
}

function Open-Loc($bytes) {
    $tmp = [IO.Path]::GetTempFileName()
    try {
        [IO.File]::WriteAllBytes($tmp, $bytes)
        $l = [WD2Loc.LocFile]::Load($tmp)
        $l.DecodeAll()
        return $l
    } finally { Remove-Item -LiteralPath $tmp -Force -ErrorAction SilentlyContinue }
}

function New-LocBytes($loc, $ed, $name, $member) {
    $edits = New-Object 'System.Collections.Generic.Dictionary[uint32,string]'
    $edits[[uint32]$NameLine] = $name
    foreach ($id in $MemberLines) { $edits[[uint32]$id] = $ProfilerIcon + $member }
    return ,(New-LocFrom $loc $ed $edits)
}
# the text file with these lines changed, filled up to the patch's slot size ("too long" if it doesn't fit)
function New-LocFrom($loc, $ed, $edits) {
    $oldSpare = $loc.D.Length - $loc.TreeMetaOffset - $ed.LocTail
    $built = $loc.Rebuild($edits, $false)
    $real = $built.Length - $oldSpare
    if ($real -gt $ed.LocSlot) { throw 'too long' }
    $o = New-Object byte[] $ed.LocSlot
    [Array]::Copy($built, $o, $real)
    return ,$o
}

# 3.0: the two DedSec Crew Help pages ($HelpPages): line id -> text, from the NORMAL texts $nt. Empty when they're off
# or this game's text has no such pages. Plain ASCII apart from the game's own bullet, so every letter can be coded.
function Get-HelpEdits($values, $settings, $name, $ed, $nt) {
    $out = @{}
    if ($values.ContainsKey($HelpOption) -and -not $values[$HelpOption]) { return $out }
    foreach ($p in $HelpPages) { if (-not ($nt.ContainsKey([uint32]$p.Title) -and $nt.ContainsKey([uint32]$p.Text))) { return $out } }
    $nl = if (([string]$nt[[uint32]$HelpPages[0].Text]).Contains("`r`n")) { "`r`n" } else { "`n" }
    $dot = [string][char]0x2022
    $nm = ([string]$name -replace '[\[\]]', '').Trim()
    # allies: the ticks (or each faction's normal)
    $allies = @(foreach ($f in $ed.Factions) {
        $on = if ($values.ContainsKey($f.Option)) { [bool]$values[$f.Option] } else { $f.Normal -eq 'on' }
        if ($on) { if ($f.Id -eq '580s') { 'the 580s' } else { $f.Label } }
    })
    if (-not $allies.Count) { $allies = @('nobody') }
    # the crew script's keys
    $key = @{}
    foreach ($opt in ($KeyOptions | Where-Object { $_.Script -eq 'dedseccrew' })) { $key[$opt.Bind] = Get-KeyShow $(if ($values.ContainsKey($opt.Name)) { $values[$opt.Name] } else { Get-KeyNormal $opt $ed }) }
    # patrols: plain lines of the settings file (the crew script reads them)
    $plain = @{}
    foreach ($l in Get-Content -LiteralPath $settings) { if ($l -match '^\s*((crew|enemy)_patrol[a-z_]*)\s*=\s*([^#\s]+)') { $plain[$matches[1].ToLower()] = $matches[3].ToLower() } }
    $isOn = { param($k) @('on', 'true', 'yes', '1') -contains $plain[$k] }
    $num = { param($k, $d) $n = 0; if ([int]::TryParse([string]$plain[$k], [ref]$n)) { $n } else { $d } }
    $crew = if (& $isOn 'crew_patrols') { "every $(& $num 'crew_patrol_every' 60) s" } else { 'off' }
    $ei = [Math]::Min([Math]::Max([int](& $num 'enemy_patrol_faction' 0), 0), $EnemyPatrolNames.Count - 1)
    $enemy = if (& $isOn 'enemy_patrols') { "$($EnemyPatrolNames[$ei]) every $(& $num 'enemy_patrol_every' 120) s" } else { 'off' }
    $backup = if ((& $isOn 'crew_patrol_backup') -or (& $isOn 'enemy_patrol_backup')) { ' They call backup in fights.' } else { '' }
    $out[$HelpPages[0].Title] = 'DedSec Crew: Your Faction'
    $out[$HelpPages[0].Text] = (@(
        "[FACTION_580] $nm is your faction. On your side: $($allies -join ', ').",
        '',
        "$dot Their people fight for you and never turn on you.",
        "$dot Their restricted areas are your territory.",
        "$dot Factions you didn't pick stay enemies.",
        "$dot Change all of it in the DedSec Crew Settings window."
    ) -join $nl)
    $calls = @(
        "$dot $($key['call_crew']): call your crew on whoever you aim at.",
        "$dot $($key['call_waves']): call them in waves (2, then 4, then 6...).",
        "$dot $($key['switch_ally']): switch which faction you call."
    )
    if ($key['show_help']) { $calls += "$dot $($key['show_help']): show your keys and what's on." }
    $out[$HelpPages[1].Title] = 'DedSec Crew: Calls and Patrols'
    $out[$HelpPages[1].Text] = (@($calls) + @(
        "$dot Crew patrols: $crew. Enemy patrols: $enemy.$backup",
        "$dot Enemies call reinforcements too: knock out or distract the caller."
    ) -join $nl)
    # loading screen tips (one line each)
    $tips = @(
        "DedSec Crew: press $($key['call_crew']) to call $nm on whoever you aim at, or $($key['call_waves']) to call them in waves.",
        $(if ($key['show_help']) { "DedSec Crew: press $($key['show_help']) in game to see your keys, who's on your side and your patrols." } else { "DedSec Crew: your keys are on the Keys tab of the DedSec Crew Settings window." }),
        'DedSec Crew: factions on your side fight for you, and their restricted areas become your territory.',
        $(if (& $isOn 'crew_patrols') { "DedSec Crew: a $nm patrol drives through your area $crew. Change it on the Patrols tab." } else { 'DedSec Crew: switch on crew patrols (Settings window, Patrols tab) and your crew drive through wherever you are.' }),
        'DedSec Crew: presets on the Your faction tab change your looks, allies or patrols in one click. Surprise me picks two.',
        "DedSec Crew: $($key['switch_ally']) switches which faction $($key['call_crew']) calls, when more than one is on your side.",
        'DedSec Crew: the pause menu Help has two DedSec Crew pages about your faction, keys and patrols.'
    )
    for ($i = 0; $i -lt $LoadingTips.Count; $i++) { if ($nt.ContainsKey([uint32]$LoadingTips[$i])) { $out[$LoadingTips[$i]] = $tips[$i] } }
    return $out
}

# faction editor: patch_fname_<faction> = what your phone shows on them (free text: spaces and capitals stay)
function Read-FactionNames($path) {
    $out = [ordered]@{}
    foreach ($line in Get-Content -LiteralPath $path) {
        if ($line -notmatch '^\s*patch_fname_([A-Za-z0-9]+)\s*=\s*(.*?)\s*$') { continue }
        $fid = $matches[1].ToLower(); $t = $matches[2]
        if (-not $t -or $t -eq 'normal') { $out.Remove($fid); continue }
        if (-not $FNameLines.Contains($fid)) { Say "  ignored (no phone name for that faction): $($line.Trim())" Yellow; continue }
        if ($t.Length -gt $FNameMax -or $t -match '[^\x20-\x7E]' -or $t -match '[\[\]]') { Say "  ignored (phone names: up to $FNameMax plain English letters, numbers and common symbols, no [ ]): $($line.Trim())" Yellow; continue }
        $out[$fid] = $t
    }
    return $out
}

# the two name lines of the settings file; a missing member line follows the name
function Read-Names($path) {
    $name = $null; $member = $null
    foreach ($line in Get-Content -LiteralPath $path) {
        if ($line -match '^\s*crew_name\s*=\s*(.*?)\s*$') { $name = $matches[1] }
        elseif ($line -match '^\s*crew_member_name\s*=\s*(.*?)\s*$') { $member = $matches[1] }
    }
    if (-not $name) { $name = $NormalName }
    if (-not $member) { $member = "$name Member" }
    if ($name.Length -gt $NameMax -or $member.Length -gt $NameMax) {
        Say "  ignored (names can be up to $NameMax letters): crew name" Yellow
        return @{ Name = $NormalName; Member = $NormalMember }
    }
    return @{ Name = $name; Member = $member }
}

# ---------- settings file ----------
function Read-Settings($path, $ed) {
    $values = @{}
    $bad = 0
    $pack = $null
    $factionOutfits = @(Get-FactionOutfitOptions $ed)
    foreach ($line in Get-Content -LiteralPath $path) {
        if ($line -notmatch '^\s*(patch_[A-Za-z0-9_]+)\s*=\s*([^#\s]+)') { continue }
        $name = $matches[1].ToLower(); $text = $matches[2].ToLower()
        if ($name -like 'patch_designname_*') { continue }   # a design's name: only the window uses it
        $keyOpt = $KeyOptions | Where-Object { $_.Name -eq $name } | Select-Object -First 1
        if ($keyOpt) {
            # a key: written into the scripts' manifest.json (Invoke-Keys)
            if ($text -eq 'normal') { continue }
            $k = Get-KeyName $text
            if (-not $k) { Say "  ignored (not a key this tool can set: F1-F12, Insert, Delete, Home, End, Prior, Next, Numpad0-9...): $($line.Trim())" Yellow; $bad++; continue }
            $values[$name] = $k
            continue
        }
        if ($name -eq 'patch_outfit_pack') {
            if ($text -eq 'normal') { continue }
            $pack = @(Get-Packs $ed) | Where-Object { $_.Id -eq $text } | Select-Object -First 1
            if (-not $pack) { Say "  ignored (no outfit pack called that): $($line.Trim())" Yellow; $bad++ }
            continue
        }
        $design = $ed.Designs | Where-Object { $_.Option -eq $name } | Select-Object -First 1
        if ($design) {
            # a character maker design: checked piece by piece when it's applied
            if ($text -ne 'normal') { $values[$name] = $text }
            continue
        }
        if ($name -like 'patch_car_*') {
            # a faction's car (used while it's an ally): own / normal, or one of the cars in the list
            if ($text -eq 'normal' -or $text -eq 'own') { continue }
            if (-not ($ed.VPicks | Where-Object { $_.Id -eq $text })) { Say "  ignored (no car called that): $($line.Trim())" Yellow; $bad++; continue }
            $values[$name] = $text
            continue
        }
        if ($name -eq $AllyNameOption -or $name -eq $AllyStatsOption) {
            # one faction: on / off
            if ($text -eq 'normal') { continue }
            if (@('on', 'true', 'yes', '1') -contains $text) { $values[$name] = $true }
            elseif (@('off', 'false', 'no', '0') -contains $text) { $values[$name] = $false }
            else { Say "  ignored (use on or off): $($line.Trim())" Yellow; $bad++ }
            continue
        }
        $faction = $ed.Factions | Where-Object { $_.Option -eq $name } | Select-Object -First 1
        if ($faction) {
            # an ally faction switch: on / off
            if ($text -eq 'normal') { continue }
            if (@('on', 'true', 'yes', '1') -contains $text) { $values[$name] = $true }
            elseif (@('off', 'false', 'no', '0') -contains $text) { $values[$name] = $false }
            else { Say "  ignored (use on or off): $($line.Trim())" Yellow; $bad++ }
            continue
        }
        if ($name -like 'patch_fname_*' -or $name -like 'patch_popup_*') { continue }   # faction names: Read-FactionNames / Read-PopupNames (free text)
        if ($name -eq $HelpOption) {
            # 3.0: DedSec Crew pages in the game's Help (on normally)
            if ($text -eq 'normal') { continue }
            if (@('on', 'true', 'yes', '1') -contains $text) { $values[$name] = $true }
            elseif (@('off', 'false', 'no', '0') -contains $text) { $values[$name] = $false }
            else { Say "  ignored (use true or false): $($line.Trim())" Yellow; $bad++ }
            continue
        }
        if ($name -match '^patch_symbol_([a-z0-9]+)$') {
            # 2.0: a faction's symbol (normal = its own)
            $fid = $matches[1]
            if (-not ($ed.SymSpots | Where-Object { $_.Faction -eq $fid } | Select-Object -First 1)) { Say "  ignored (no symbol for that faction in the $($ed.Name) version): $($line.Trim())" Yellow; $bad++; continue }
            if ($text -eq 'normal') { continue }
            if (-not $script:SymbolIds) { $script:SymbolIds = @(Get-Symbols | ForEach-Object { $_.Id }) }
            if ($script:SymbolIds -notcontains $text) { Say "  ignored (no symbol called that, see the Symbol picker): $($line.Trim())" Yellow; $bad++; continue }
            $values[$name] = $text
            continue
        }
        if ($name -match '^patch_patrol_([a-z]+)$') {
            # 2.0: who drives this region's police patrols (normal / police = the police)
            $rg = $matches[1]
            if (-not ($ed.Patrols | Where-Object { $_.Region -eq $rg } | Select-Object -First 1)) { Say "  ignored (no patrols called that in the $($ed.Name) version): $($line.Trim())" Yellow; $bad++; continue }
            if ($text -eq 'normal' -or $text -eq 'police') { continue }
            if (-not $ed.PUnits.ContainsKey($text)) { Say "  ignored (that faction can't patrol: use normal, 580s, tezcas, ragnarok, bratva, shuboys, prime8, umeni or fbi): $($line.Trim())" Yellow; $bad++; continue }
            $values[$name] = $text
            continue
        }
        if ($name -match '^patch_fhealth_([a-z0-9]+)_(.+)$') {
            # faction editor: one type's health in one faction
            $fid = $matches[1]; $grp = $matches[2]
            if (-not ($ed.AHealth | Where-Object { $_.Faction -eq $fid -and $_.Group -eq $grp } | Select-Object -First 1)) { Say "  ignored (that faction has no such type in the $($ed.Name) version): $($line.Trim())" Yellow; $bad++; continue }
            if ($text -eq 'normal') { continue }
            $n = 0.0
            if (-not [double]::TryParse($text, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)) { Say "  ignored (not a number): $($line.Trim())" Yellow; $bad++; continue }
            if ($n -lt $HealthLow -or $n -gt $HealthHigh) { Say "  ignored (allowed: $HealthLow to $HealthHigh): $($line.Trim())" Yellow; $bad++; continue }
            $values[$name] = $n
            continue
        }
        if ($name -match '^patch_fgun_([a-z0-9]+)_(.+)$') {
            # faction editor: one weapon slot in one faction
            $fid = $matches[1]; $slot = $matches[2]
            if (-not ($ed.AGuns | Where-Object { $_.Faction -eq $fid -and $_.Slot -eq $slot } | Select-Object -First 1)) { Say "  ignored (that faction has no such type in the $($ed.Name) version): $($line.Trim())" Yellow; $bad++; continue }
            if ($text -eq 'normal') { continue }
            $id = $ed.Weapons[$text]
            if (-not $id) { $id = $ed.Sets[$text] }
            if (-not $id) { Say "  ignored (no weapon called that in the $($ed.Name) version, see DedSec Crew Weapon List.txt): $($line.Trim())" Yellow; $bad++; continue }
            $values[$name] = $id
            continue
        }
        $health = $HealthOptions | Where-Object { $_.Name -eq $name }
        $gun = $GunOptions | Where-Object { $_.Name -eq $name }
        $outfit = $OutfitOptions | Where-Object { $_.Name -eq $name }
        if (-not $outfit) { $outfit = $factionOutfits | Where-Object { $_.Name -eq $name } | Select-Object -First 1 }
        if (-not $health -and -not $gun -and -not $outfit) { Say "  ignored (unknown setting): $($line.Trim())" Yellow; $bad++; continue }
        if ($text -eq 'normal') { continue }
        if ($outfit) {
            $ids = @()
            foreach ($o in ($text -split ',')) {
                if (-not $o) { continue }
                $k = $ed.Kits[$o]
                if (-not $k) { Say "  ignored (no outfit called that in the $($ed.Name) version, see DedSec Crew Outfit List.txt): $o" Yellow; $bad++; continue }
                if ($k.Gender -eq $outfit.Wrong) { Say "  ignored ($($outfit.WrongText) in $name): $o" Yellow; $bad++; continue }
                $ids += $k.Id
            }
            if ($ids.Count -gt $MaxOutfits) {
                Say "  only the first $MaxOutfits outfits in $name are used" Yellow
                $ids = $ids[0..($MaxOutfits - 1)]
            }
            if ($ids.Count) { $values[$name] = $ids }
        } elseif ($health) {
            $n = 0.0
            if (-not [double]::TryParse($text, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)) { Say "  ignored (not a number): $($line.Trim())" Yellow; $bad++; continue }
            if ($n -lt $HealthLow -or $n -gt $HealthHigh) { Say "  ignored (allowed: $HealthLow to $HealthHigh): $($line.Trim())" Yellow; $bad++; continue }
            $values[$name] = $n
        } else {
            $id = $ed.Weapons[$text]
            if (-not $id) { $id = $ed.Sets[$text] }
            if (-not $id) { Say "  ignored (no weapon called that in the $($ed.Name) version, see DedSec Crew Weapon List.txt): $($line.Trim())" Yellow; $bad++; continue }
            $values[$name] = $id
        }
    }
    # a pack fills whichever of the two outfit lines is still normal
    if ($pack) {
        if (-not $values.ContainsKey('patch_outfit_male') -and $pack.Male.Count) { $values['patch_outfit_male'] = @($pack.Male | ForEach-Object { $ed.Kits[$_].Id }) }
        if (-not $values.ContainsKey('patch_outfit_female') -and $pack.Female.Count) { $values['patch_outfit_female'] = @($pack.Female | ForEach-Object { $ed.Kits[$_].Id }) }
    }
    if ($bad) { Say "Anything ignored uses the normal value." Yellow }
    return $values
}

# ---------- apply ----------
function Invoke-Apply($game) {
    $settings = Join-Path $game $SettingsName
    if (-not (Test-Path -LiteralPath $settings)) { Say "There's no $SettingsName in your game folder. Nothing was changed." Red; return }
    $dat = Join-Path $game 'data_win64\patch3.dat'
    $fat = Join-Path $game 'data_win64\patch3.fat'
    if (-not ((Test-Path -LiteralPath $dat) -and (Test-Path -LiteralPath $fat))) { Say "There's no patch3 in data_win64. Install DedSec Crew first. Nothing was changed." Red; return }

    $ed = Get-Edition $fat
    if (-not $ed) {
        Say "The patch3 in data_win64 isn't one this tool knows." Red
        Say "It needs DedSec Crew 2.0 (standalone or for Extended). Nothing was changed." Yellow
        return
    }
    Say "Found DedSec Crew: $($ed.Name) edition."

    $entry = Find-Entry $fat $ed.Hash
    if ($entry.Size -ne $ed.Size) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
    $now = Read-Entry $dat $entry
    if (-not (Test-Entry $now $ed)) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
    $entry2 = Find-Entry $fat $ed.Hash2
    if ($entry2.Size -ne $ed.Size2) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
    $now2 = Read-Entry $dat $entry2
    if (-not (Test-Spawn $now2 $ed)) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
    $entry3 = Find-Entry $fat $ed.LocHash
    if ($entry3.Size -ne $ed.LocSlot) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
    $now3 = Read-Entry $dat $entry3
    $entry4 = $null; $now4 = $null
    if ($ed.Hash4) {
        # the outfit library with the character maker's design outfits
        $entry4 = Find-Entry $fat $ed.Hash4
        if ($entry4.Size -ne $ed.Size4) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
        $now4 = Read-Entry $dat $entry4
        if (-not (Test-Designs $now4 $ed)) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
    }

    $entry5 = $null; $now5 = $null
    if ($ed.Hash5) {
        # the factions' car slots
        $entry5 = Find-Entry $fat $ed.Hash5
        if ($entry5.Size -ne $ed.Size5) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
        $now5 = Read-Entry $dat $entry5
        if (-not (Test-Vehicles $now5 $ed)) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
    }
    # 2.0: patrol squads (6), icon sheet (7), icon layout (8), tag file (9)
    $entry6 = $null; $now6 = $null; $entry7 = $null; $now7 = $null; $entry8 = $null; $now8 = $null; $entry9 = $null; $now9 = $null
    if ($ed.Hash6) {
        $entry6 = Find-Entry $fat $ed.Hash6
        if ($entry6.Size -ne $ed.Size6) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
        $now6 = Read-Entry $dat $entry6
        if (-not (Test-Patrols $now6 $ed)) { Say "patch3 doesn't match what this tool expects (patrols). Nothing was changed." Red; return }
    }
    if ($ed.Hash7) {
        $entry7 = Find-Entry $fat $ed.Hash7; $entry8 = Find-Entry $fat $ed.Hash8; $entry9 = Find-Entry $fat $ed.Hash9
        if ($entry7.Size -ne $ed.Size7 -or $entry8.Size -ne $ed.Size8 -or $entry9.Size -ne $ed.Size9) { Say "patch3 doesn't match what this tool expects. Nothing was changed." Red; return }
        $now7 = Read-Entry $dat $entry7; $now8 = Read-Entry $dat $entry8; $now9 = Read-Entry $dat $entry9
        if (-not ((Test-Sheet $now7 $ed) -and (Test-Pointer $now8 $ed 8) -and (Test-Pointer $now9 $ed 9))) { Say "patch3 doesn't match what this tool expects (symbols). Nothing was changed." Red; return }
    }

    Say "Reading $SettingsName..."
    $values = Read-Settings $settings $ed
    $names = Read-Names $settings
    $wantNormal = ($names.Name -ceq $NormalName -and $names.Member -ceq $NormalMember)

    # the game's text file: the crew name and (faction editor) each faction's phone name. Everything is rebuilt from
    # the NORMAL text file: the file itself when it's normal; else the copy kept in the game folder; else the crew lines
    # put back to normal (a file with only the crew name changed turns back into the known file exactly).
    $fnames = Read-FactionNames $settings
    $pnames = Read-PopupNames $settings
    $cache = Join-Path (Join-Path $game $GameTextDir) ("game_text_{0}.bin" -f $ed.Name)
    Import-LocTool
    $normal3 = $null; $curLoc = $null
    if ((Get-ByteSha $now3) -eq $ed.LocSha) { $normal3 = $now3 }
    else {
        $curLoc = Open-Loc $now3
        if (Test-Path -LiteralPath $cache) { $c = [IO.File]::ReadAllBytes($cache); if ($c.Length -eq $ed.LocSlot -and (Get-ByteSha $c) -eq $ed.LocSha) { $normal3 = $c } }
        if (-not $normal3) { try { $try = New-LocBytes $curLoc $ed $NormalName $NormalMember; if ((Get-ByteSha $try) -eq $ed.LocSha) { $normal3 = $try } } catch { } }
    }
    # what the file says now (for the screen)
    $curTexts = if ($curLoc) { $curLoc.AllTexts() } else { $null }
    $oldName = if ($curTexts) { [string]$curTexts[[uint32]$NameLine] } else { $NormalName }
    $oldMember = if ($curTexts) { ([string]$curTexts[[uint32]$MemberLines[0]]).Replace($ProfilerIcon, '') } else { $NormalMember }
    $oldF = @{}
    foreach ($fid in $FNameLines.Keys) {
        $oldF[$fid] = $FNameNormal[$fid]
        if ($curTexts) { foreach ($id in $FNameLines[$fid]) { if ($curTexts.ContainsKey([uint32]$id)) { $oldF[$fid] = ([string]$curTexts[[uint32]$id]) -replace '^\[FACTION_[A-Z0-9_]+\] ', ''; break } } }
    }
    $oldP = @{}
    foreach ($fid in $PopupLines.Keys) { $oldP[$fid] = $PopupNormal[$fid]; if ($curTexts -and $curTexts.ContainsKey([uint32]$PopupLines[$fid])) { $oldP[$fid] = [string]$curTexts[[uint32]$PopupLines[$fid]] } }
    $want3 = $now3
    $helpDone = $false; $helpSkip = $null; $help = @{}
    $helpWas = [bool]($curTexts -and ([string]$curTexts[[uint32]$HelpPages[0].Title]) -like 'DedSec Crew*')
    if (-not $normal3) {
        Say "  Names: the game text has faction names in it, and the saved normal copy ($GameTextDir\game_text_$($ed.Name).bin in the game folder) is missing, so names can't be changed. Reinstall DedSec Crew to reset them." Yellow
        $names = @{ Name = $oldName; Member = $oldMember }; $fnames = [ordered]@{}; $pnames = [ordered]@{}
    } else {
        $want3 = $normal3
        # 3.0: the DedSec Crew Help pages (see $HelpPages) go in with the names; if they don't fit, the names win
        $nl = Open-Loc $normal3; $nt = $nl.AllTexts()
        $help = Get-HelpEdits $values $settings $names.Name $ed $nt
        if (-not $wantNormal -or $fnames.Count -or $pnames.Count -or $help.Count) {
            $edits = New-Object 'System.Collections.Generic.Dictionary[uint32,string]'
            if (-not $wantNormal) { $edits[[uint32]$NameLine] = $names.Name; foreach ($id in $MemberLines) { $edits[[uint32]$id] = $ProfilerIcon + $names.Member } }
            foreach ($fid in $fnames.Keys) {
                foreach ($id in $FNameLines[$fid]) {
                    if (-not $nt.ContainsKey([uint32]$id)) { continue }
                    $pre = [regex]::Match([string]$nt[[uint32]$id], '^\[FACTION_[A-Z0-9_]+\] ').Value
                    $edits[[uint32]$id] = $pre + $fnames[$fid]
                }
            }
            foreach ($fid in $pnames.Keys) { if ($nt.ContainsKey([uint32]$PopupLines[$fid])) { $edits[[uint32]$PopupLines[$fid]] = $pnames[$fid] } }
            if ($help.Count) {
                $withHelp = New-Object 'System.Collections.Generic.Dictionary[uint32,string]'
                foreach ($kv in $edits.GetEnumerator()) { $withHelp[$kv.Key] = $kv.Value }
                foreach ($id in $help.Keys) { $withHelp[[uint32]$id] = $help[$id] }
                try { $want3 = New-LocFrom $nl $ed $withHelp; $helpDone = $true }
                catch {
                    $helpSkip = if ($_.Exception.Message -match 'too long') { "not enough room in the game's text next to your names (shorter names leave more room)" } else { "your faction name has a letter the game's Help can't show" }
                }
            }
            if ($helpDone) { }
            elseif (-not $edits.Count) { $want3 = $normal3 }
            else { try { $want3 = New-LocFrom $nl $ed $edits }
            catch {
                if ($_.Exception.Message -match 'too long') { Say "  ignored: the names don't fit in the game's text file. Use shorter phone / pop-up names, or fewer." Yellow }
                else { Say "  ignored: a name has a letter the game can't show. Plain English letters, numbers and common symbols work." Yellow }
                $want3 = $now3; $names = @{ Name = $oldName; Member = $oldMember }
                $fnames = [ordered]@{}; foreach ($fid in $oldF.Keys) { if ($oldF[$fid] -cne $FNameNormal[$fid]) { $fnames[$fid] = $oldF[$fid] } }
                $pnames = [ordered]@{}; foreach ($fid in $oldP.Keys) { if ($oldP[$fid] -cne $PopupNormal[$fid]) { $pnames[$fid] = $oldP[$fid] } }
            } }
        }
    }

    # work out the bytes to write
    $writes = @()
    $textChanged = ((Get-ByteSha $want3) -ne (Get-ByteSha $now3))
    if ($textChanged) {
        # keep the normal text the first time a faction gets a name (it can't be rebuilt from text later)
        if ((($fnames.Count + $pnames.Count) -or $helpDone) -and -not (Test-Path -LiteralPath $cache)) {
            New-Item -ItemType Directory -Force -Path (Split-Path $cache) | Out-Null
            [IO.File]::WriteAllBytes($cache, $normal3)
            if ((Get-ByteSha ([IO.File]::ReadAllBytes($cache))) -ne $ed.LocSha) { throw "Couldn't save the normal game text in $GameTextDir. Nothing was changed." }
            Say "  (saved your normal game text in $GameTextDir, so the names can always be put back)"
        }
        $writes += @{ At = $entry3.Offset; Offset = 0; Bytes = $want3; Text = $true }
    }
    if ($helpDone) { Say "  Help pages: DedSec Crew's (pause menu Help: ""DedSec Crew: Your Faction"" and ""DedSec Crew: Calls and Patrols"", and 7 loading screen tips)" $(if (-not $helpWas) { 'Green' } else { $null }) }
    elseif ($helpSkip) { Say "  Help pages: the game's own - DedSec Crew's skipped: $helpSkip" Yellow }
    elseif ($normal3) { Say "  Help pages: the game's own" $(if ($helpWas) { 'Green' } else { $null }) }
    $col = $(if ($names.Name -cne $oldName -or $names.Member -cne $oldMember) { 'Green' } else { $null })
    if ($col) { Say ("  Crew name: {0} -> {1}" -f $oldName, $names.Name) Green; Say ("  Phone profiler: {0} -> {1}" -f $oldMember, $names.Member) Green }
    else { Say ("  Crew name: {0}" -f $names.Name); Say ("  Phone profiler: {0}" -f $names.Member) }
    foreach ($fid in $FNameLines.Keys) {
        $newF = if ($fnames.Contains($fid)) { $fnames[$fid] } else { $FNameNormal[$fid] }
        $label = ($ed.Factions | Where-Object { $_.Id -eq $fid } | Select-Object -First 1).Label; if (-not $label) { $label = $fid }
        if ($oldF[$fid] -cne $newF -and $textChanged) { Say ("  {0} phone name: {1} -> {2}" -f $label, $oldF[$fid], $newF) Green }
        elseif ($fnames.Contains($fid)) { Say ("  {0} phone name: {1}" -f $label, $newF) }
    }
    foreach ($fid in $PopupLines.Keys) {
        $newP = if ($pnames.Contains($fid)) { $pnames[$fid] } else { $PopupNormal[$fid] }
        $label = ($ed.Factions | Where-Object { $_.Id -eq $fid } | Select-Object -First 1).Label; if (-not $label) { $label = $fid }
        if ($oldP[$fid] -cne $newP -and $textChanged) { Say ("  {0} pop-up name: {1} -> {2}" -f $label, $oldP[$fid], $newP) Green }
        elseif ($pnames.Contains($fid)) { Say ("  {0} pop-up name: {1}" -f $label, $newP) }
    }
    foreach ($opt in $HealthOptions) {
        $spots = @($ed.Spots | Where-Object { $_.Group -eq $opt.Group })
        $value = if ($values.ContainsKey($opt.Name)) { [single]$values[$opt.Name] } else { $spots[0].Default }
        $old = [BitConverter]::ToSingle($now, $spots[0].Offset)
        if ($old -ne $value) { Say ("  {0}: {1} -> {2}" -f $opt.Label, (Fmt $old), (Fmt $value)) Green }
        else { Say ("  {0}: {1}" -f $opt.Label, (Fmt $value)) }
        foreach ($spot in $spots) {
            if ([BitConverter]::ToSingle($now, $spot.Offset) -ne $value) { $writes += @{ At = $entry.Offset + $spot.Offset; Offset = $spot.Offset; Bytes = [BitConverter]::GetBytes($value) } }
        }
    }
    foreach ($opt in $GunOptions) {
        $spots = @($ed.Guns | Where-Object { $_.Slot -eq $opt.Slot })
        $hex = if ($values.ContainsKey($opt.Name)) { $values[$opt.Name] } else { $spots[0].Default }
        $old = Get-Hex $now $spots[0].Offset
        if ($old -ne $hex) { Say ("  {0}: {1} -> {2}" -f $opt.Label, (Get-GunName $ed $old), (Get-GunName $ed $hex)) Green }
        else { Say ("  {0}: {1}" -f $opt.Label, (Get-GunName $ed $hex)) }
        foreach ($spot in $spots) {
            if ((Get-Hex $now $spot.Offset) -ne $hex) { $writes += @{ At = $entry.Offset + $spot.Offset; Offset = $spot.Offset; Bytes = (Get-HexBytes $hex) } }
        }
    }
    foreach ($opt in $OutfitOptions) {
        $spots = @($ed.Outfits | Where-Object { $_.Gender -eq $opt.Gender })
        $ids = $null
        if ($values.ContainsKey($opt.Name)) { $ids = @($values[$opt.Name]) }
        $wasNormal = $true
        foreach ($spot in $spots) { if ((Get-Hex $now2 $spot.Offset) -ne $spot.Default) { $wasNormal = $false; break } }
        $before = if ($wasNormal) { 'normal' } else { 'custom' }
        $after = if ($ids) { "$($ids.Count) chosen" } else { 'normal' }
        $changed = $false
        foreach ($group in ($spots | Group-Object Entry)) {
            $i = 0
            foreach ($spot in $group.Group) {
                $hex = if ($ids) { $ids[$i % $ids.Count] } else { $spot.Default }
                $i++
                if ((Get-Hex $now2 $spot.Offset) -ne $hex) {
                    $writes += @{ At = $entry2.Offset + $spot.Offset; Offset = $spot.Offset; Bytes = (Get-HexBytes $hex); Spawn = $true }
                    $changed = $true
                }
            }
        }
        if ($changed) { Say ("  {0}: {1} -> {2}" -f $opt.Label, $before, $after) Green }
        else { Say ("  {0}: {1}" -f $opt.Label, $after) }
    }
    # ally factions: each picked faction gets the ally flag on all its regular types, the DedSec side and the crew
    # marker on its spawn entries; "off" puts the game's own values back
    foreach ($f in $ed.Factions) {
        $want = if ($values.ContainsKey($f.Option)) { [bool]$values[$f.Option] } else { $f.Normal -eq 'on' }
        $rows = @($ed.FSets | Where-Object { $_.Faction -eq $f.Id })
        $wasOn = $true; $wasOff = $true
        $changed = $false
        foreach ($row in $rows) {
            $buf = $now; $base = $entry.Offset
            if ($row.File -eq 2) { $buf = $now2; $base = $entry2.Offset }
            $len = $row.On.Length / 2
            $cur = [BitConverter]::ToString($buf, $row.Offset, $len).Replace('-', '')
            if ($cur -ne $row.On) { $wasOn = $false }
            if ($cur -ne $row.Off) { $wasOff = $false }
            $hex = Get-FSetHex $row $want
            if ($cur -ne $hex) {
                $writes += @{ At = $base + $row.Offset; Offset = $row.Offset; Bytes = (Get-HexBytes $hex); Spawn = ($row.File -eq 2) }
                $changed = $true
            }
        }
        $before = if ($wasOn) { 'ally' } elseif ($wasOff) { 'not ally' } else { 'mixed' }
        $after = if ($want) { 'ally' } else { 'not ally' }
        if ($changed) { Say ("  Faction {0}: {1} -> {2}" -f $f.Label, $before, $after) Green } else { Say ("  Faction {0}: {1}" -f $f.Label, $after) }
    }
    # one faction: while a faction is ticked its phone profile shows your profiler name with the hood, and (if you want)
    # its types take your health and weapon changes (same type as the crew's; a value at the crew's normal isn't a change)
    $showCrew = if ($values.ContainsKey($AllyNameOption)) { [bool]$values[$AllyNameOption] } else { $true }
    $useStats = if ($values.ContainsKey($AllyStatsOption)) { [bool]$values[$AllyStatsOption] } else { $false }
    $myHealth = @{}; $myGun = @{}
    foreach ($opt in $HealthOptions) {
        if (-not $values.ContainsKey($opt.Name)) { continue }
        $def = @($ed.Spots | Where-Object { $_.Group -eq $opt.Group })[0].Default
        if ([single]$values[$opt.Name] -ne $def) { $myHealth[$opt.Group] = [single]$values[$opt.Name] }
    }
    foreach ($opt in $GunOptions) {
        if (-not $values.ContainsKey($opt.Name)) { continue }
        $def = @($ed.Guns | Where-Object { $_.Slot -eq $opt.Slot })[0].Default
        if ($values[$opt.Name] -ne $def) { $myGun[$opt.Slot] = $values[$opt.Name] }
    }
    foreach ($f in $ed.Factions) {
        $prof = @($ed.FProfs | Where-Object { $_.Faction -eq $f.Id })
        $hps = @($ed.AHealth | Where-Object { $_.Faction -eq $f.Id })
        $guns = @($ed.AGuns | Where-Object { $_.Faction -eq $f.Id })
        if (($prof.Count + $hps.Count + $guns.Count) -eq 0) { continue }
        $ally = if ($values.ContainsKey($f.Option)) { [bool]$values[$f.Option] } else { $f.Normal -eq 'on' }
        $stats = ($ally -and $useStats)
        $changed = $false
        # the faction editor's own values for this faction win over the crew's ("use these too")
        $ownSet = @($values.Keys | Where-Object { $_ -like "patch_fhealth_$($f.Id)_*" -or $_ -like "patch_fgun_$($f.Id)_*" }).Count
        foreach ($row in $prof) {
            $hex = if ($ally -and $showCrew) { $row.On } else { $row.Off }
            if ((Get-Hex $now2 $row.Offset) -ne $hex) { $writes += @{ At = $entry2.Offset + $row.Offset; Offset = $row.Offset; Bytes = (Get-HexBytes $hex); Spawn = $true }; $changed = $true }
        }
        foreach ($row in $hps) {
            $mine = "patch_fhealth_$($f.Id)_$($row.Group)"
            $value = if ($values.ContainsKey($mine)) { [single]$values[$mine] } elseif ($stats -and $myHealth.ContainsKey($row.Group)) { $myHealth[$row.Group] } else { $row.Default }
            if ([BitConverter]::ToSingle($now, $row.Offset) -ne $value) { $writes += @{ At = $entry.Offset + $row.Offset; Offset = $row.Offset; Bytes = [BitConverter]::GetBytes([single]$value) }; $changed = $true }
        }
        foreach ($row in $guns) {
            $mine = "patch_fgun_$($f.Id)_$($row.Slot)"
            $hex = if ($values.ContainsKey($mine)) { $values[$mine] } elseif ($stats -and $myGun.ContainsKey($row.Slot)) { $myGun[$row.Slot] } else { $row.Default }
            if ((Get-Hex $now $row.Offset) -ne $hex) { $writes += @{ At = $entry.Offset + $row.Offset; Offset = $row.Offset; Bytes = (Get-HexBytes $hex) }; $changed = $true }
        }
        if (-not $ally -and -not $changed -and -not $ownSet) { continue }
        $parts = @()
        $parts += $(if ($ally) { 'ally' } else { 'enemy' })
        if ($prof.Count) { $parts += $(if ($ally -and $showCrew) { "phone shows $($names.Member)" } else { 'their own phone profile' }) }
        if ($ownSet) { $parts += "$ownSet health / weapon change$(if ($ownSet -ne 1) { 's' }) of their own" + $(if ($stats -and ($myHealth.Count + $myGun.Count)) { ', your crew''s for the rest' } else { '' }) }
        else { $parts += $(if ($stats -and ($myHealth.Count + $myGun.Count)) { 'your health and weapon changes' } else { 'their own health and weapons' }) }
        Say ("  {0}: {1}" -f $f.Label, ($parts -join ', ')) $(if ($changed) { 'Green' } else { $null })
    }
    if ($entry5) {
        foreach ($f in $ed.Factions) {
            $ally = if ($values.ContainsKey($f.Option)) { [bool]$values[$f.Option] } else { $f.Normal -eq 'on' }
            $pick = $values["patch_car_$($f.Id)"]
            $label = if ($pick) { ($ed.VPicks | Where-Object { $_.Id -eq $pick } | Select-Object -First 1).Label } else { 'their own' }
            $changed = $false
            foreach ($s in @($ed.VSlots | Where-Object { $_.Faction -eq $f.Id })) {
                $hex = Get-VSlotHex $ed $s $ally $pick
                if ((Get-Hex $now5 $s.Offset) -ne $hex) { $writes += @{ At = $entry5.Offset + $s.Offset; Offset = $s.Offset; Bytes = (Get-HexBytes $hex); Vehicle = $true }; $changed = $true }
            }
            if ($changed) { Say ("  {0} cars: {1}" -f $f.Label, $label) Green }
            elseif ($pick) { Say ("  {0} cars: {1}" -f $f.Label, $label) }
        }
    }
    # 2.0 patrols: each region's patrol squads get the chosen faction's patrol car + 2 crew (normal = the police)
    if ($entry6) {
        $roleIx = @{ car = 0; male = 1; female = 2 }
        foreach ($rg in $PatrolRegions.Keys) {
            $rows = @($ed.Patrols | Where-Object { $_.Region -eq $rg }); if (-not $rows.Count) { continue }
            $who = $values["patch_patrol_$rg"]
            $changed = $false
            foreach ($r in $rows) {
                $hex = if ($who) { $ed.PUnits[$who][$roleIx[$r.Role]] } else { $r.Normal }
                if ((Get-Hex $now6 $r.Offset) -ne $hex) { $writes += @{ At = $entry6.Offset + $r.Offset; Offset = $r.Offset; Bytes = (Get-HexBytes $hex); File = 6 }; $changed = $true }
            }
            $label = if ($who) { $fl = ($ed.Factions | Where-Object { $_.Id -eq $who } | Select-Object -First 1).Label; if ($fl) { $fl } else { $who } } else { 'the police (normal)' }
            Say ("  {0}: {1}" -f $PatrolRegions[$rg], $label) $(if ($changed) { 'Green' } else { $null })
        }
    }
    # 2.0 symbols: the icon sheet's faction spots (normal, or the chosen symbol painted in) and the crew's pointers
    # (the DedSec hood, or the crew's own spots when it has a symbol)
    if ($entry7) {
        $choice = @{}
        foreach ($k in @($values.Keys)) { if ($k -match '^patch_symbol_([a-z0-9]+)$') { $choice[$matches[1]] = $values[$k] } }
        $want7 = $now7
        try { $want7 = Get-SheetWanted $now7 $ed $choice }
        catch { Say "  Symbols: couldn't draw them ($($_.Exception.Message)) - left as they are." Yellow; $choice = $null }
        if ($null -ne $choice) {
            $symLabels = @{}; foreach ($s in (Get-Symbols)) { $symLabels[$s.Id] = $s.Label }
            $changedF = @{}
            foreach ($b in $ed.SymBlocks) {
                $same = $true; for ($i = 0; $i -lt 8; $i++) { if ($want7[$b.Offset + $i] -ne $now7[$b.Offset + $i]) { $same = $false; break } }
                if (-not $same) { $bytes = New-Object byte[] 8; [Array]::Copy($want7, $b.Offset, $bytes, 0, 8); $writes += @{ At = $entry7.Offset + $b.Offset; Offset = $b.Offset; Bytes = $bytes; File = 7 }; $changedF['any'] = $true }
            }
            $own = $choice.ContainsKey('580s')
            foreach ($r in $ed.SymPoints) {
                $hex = if ($own) { $r.Own } else { $r.Hood }
                if ($r.File -eq 8) { $cur = Get-Hex $now8 $r.Offset; $ent = $entry8 } else { $cur = Get-Hex $now9 $r.Offset; $ent = $entry9 }
                if ($cur -ne $hex) { $writes += @{ At = $ent.Offset + $r.Offset; Offset = $r.Offset; Bytes = (Get-HexBytes $hex); File = $r.File }; $changedF['any'] = $true }
            }
            foreach ($fid in @($ed.SymSpots | ForEach-Object { $_.Faction } | Select-Object -Unique)) {
                $label = if ($fid -eq '580s') { 'Your crew' } else { ($ed.Factions | Where-Object { $_.Id -eq $fid } | Select-Object -First 1).Label }
                if ($choice.ContainsKey($fid)) { Say ("  {0} symbol: {1}" -f $label, $symLabels[$choice[$fid]]) $(if ($changedF['any']) { 'Green' } else { $null }) }
            }
            if ($changedF['any'] -and -not $choice.Count) { Say '  Symbols: all back to normal' Green }
        }
    }
    foreach ($opt in (Get-FactionOutfitOptions $ed)) {
        $spots = @($ed.FKits | Where-Object { $_.Faction -eq $opt.Faction -and $_.Gender -eq $opt.Gender })
        $ids = $null
        if ($values.ContainsKey($opt.Name)) { $ids = @($values[$opt.Name]) }
        $wasNormal = $true
        foreach ($spot in $spots) { if ((Get-Hex $now2 $spot.Offset) -ne $spot.Default) { $wasNormal = $false; break } }
        $changed = $false
        foreach ($group in ($spots | Group-Object Entry)) {
            $i = 0
            foreach ($spot in $group.Group) {
                $hex = if ($ids) { $ids[$i % $ids.Count] } else { $spot.Default }
                $i++
                if ((Get-Hex $now2 $spot.Offset) -ne $hex) { $writes += @{ At = $entry2.Offset + $spot.Offset; Offset = $spot.Offset; Bytes = (Get-HexBytes $hex); Spawn = $true }; $changed = $true }
            }
        }
        if ($changed) { Say ("  {0}: {1} -> {2}" -f $opt.Label, $(if ($wasNormal) { 'normal' } else { 'custom' }), $(if ($ids) { "$($ids.Count) chosen" } else { 'normal' })) Green }
        elseif ($ids -or -not $wasNormal) { Say ("  {0}: {1}" -f $opt.Label, $(if ($ids) { "$($ids.Count) chosen" } else { 'normal' })) }
    }
    if ($entry4) {
        # character maker designs: a custom one is checked against the pieces real outfits use, then written in place;
        # "normal" puts the design's original bytes back
        $wanted = @($ed.Designs | Where-Object { $values.ContainsKey($_.Option) })
        $cat = $null; $kits = $null
        if ($wanted.Count) {
            Say "Reading the game's outfits for your designs (a few seconds)..."
            Import-DesignTools
            $idx = [WdArchive]::Index([string[]](Get-GameArchives $game))
            $od = [OutfitData]::Load($idx)
            $cat = [Designs]::BuildCatalog($od)
            $kits = [Designs]::FindKits($now4)
        }
        foreach ($dz in $ed.Designs) {
            $label = '{0} design {1}' -f $(if ($dz.Gender -eq 'M') { "Men's" } else { "Women's" }), $dz.Number
            $wasNormal = Test-DesignNormal $now4 $ed $dz.Kit
            $planned = $null
            if ($values.ContainsKey($dz.Option)) {
                try {
                    $kit = $kits | Where-Object { $_.Name -eq $dz.Kit } | Select-Object -First 1
                    if (-not $kit) { throw "its outfit isn't in patch3" }
                    $planned = [Designs]::Plan($now4, $kit, [Designs]::ParseSpec($values[$dz.Option]), $cat)
                } catch { Say "  ignored ($label): $($_.Exception.Message)" Yellow; $planned = $null }
            }
            $list = @()
            if ($planned) { foreach ($p in $planned) { $list += @{ Offset = $p.At; Bytes = $p.Bytes } } }
            else { foreach ($b in $ed.DBytes) { if ($b.Kit -eq $dz.Kit) { $list += @{ Offset = $b.Offset; Bytes = (Get-HexBytes $b.Hex) } } } }
            $changed = $false
            foreach ($x in $list) {
                $same = $true
                for ($i = 0; $i -lt $x.Bytes.Length; $i++) { if ($now4[$x.Offset + $i] -ne $x.Bytes[$i]) { $same = $false; break } }
                if (-not $same) { $writes += @{ At = $entry4.Offset + $x.Offset; Offset = $x.Offset; Bytes = $x.Bytes; Design = $true }; $changed = $true }
            }
            $before = if ($wasNormal) { 'normal' } else { 'custom' }
            $after = if ($planned) { 'custom' } else { 'normal' }
            if ($changed) { Say ("  {0}: {1} -> {2}" -f $label, $before, $after) Green } else { Say ("  {0}: {1}" -f $label, $after) }
        }
    }
    # keys live in the scripts' manifest.json, not in patch3
    try { $null = Invoke-Keys $game $values $ed } catch { Say "  Keys: couldn't change them: $($_.Exception.Message)" Yellow }
    if ($writes.Count -eq 0) { Say "`nNothing to change - patch3 already has these settings." Green; return }

    $s = New-Object IO.FileStream($dat, 'Open', 'ReadWrite', 'None')
    try {
        foreach ($w in $writes) {
            $s.Position = $w.At
            $s.Write($w.Bytes, 0, $w.Bytes.Length)
        }
        $s.Flush($true)
    } finally { $s.Dispose() }

    $after = Read-Entry $dat $entry
    $after2 = Read-Entry $dat $entry2
    $after3 = Read-Entry $dat $entry3
    $after4 = $null
    if ($entry4) { $after4 = Read-Entry $dat $entry4 }
    $after5 = $null
    if ($entry5) { $after5 = Read-Entry $dat $entry5 }
    $after6 = $null; $after7 = $null; $after8 = $null; $after9 = $null
    if ($entry6) { $after6 = Read-Entry $dat $entry6 }
    if ($entry7) { $after7 = Read-Entry $dat $entry7; $after8 = Read-Entry $dat $entry8; $after9 = Read-Entry $dat $entry9 }
    foreach ($w in $writes) {
        if ($w.Text) {
            if ((Get-ByteSha $after3) -ne (Get-ByteSha $w.Bytes)) { throw "The crew name didn't stick. Run this again." }
            continue
        }
        # (plain assignments: "$read = if (...) { $array }" would unpack a 93 MB array into 93 million items)
        if ($w.File -eq 6) { $read = $after6 } elseif ($w.File -eq 7) { $read = $after7 } elseif ($w.File -eq 8) { $read = $after8 } elseif ($w.File -eq 9) { $read = $after9 }
        elseif ($w.Spawn) { $read = $after2 } elseif ($w.Design) { $read = $after4 } elseif ($w.Vehicle) { $read = $after5 } else { $read = $after }
        for ($i = 0; $i -lt $w.Bytes.Length; $i++) {
            if ($read[$w.Offset + $i] -ne $w.Bytes[$i]) { throw "A value didn't stick. Run this again." }
        }
    }
    if (-not ((Test-Entry $after $ed) -and (Test-Spawn $after2 $ed) -and ((-not $entry4) -or (Test-Designs $after4 $ed)) -and ((-not $entry5) -or (Test-Vehicles $after5 $ed)) -and
              ((-not $entry6) -or (Test-Patrols $after6 $ed)) -and ((-not $entry7) -or ((Test-Sheet $after7 $ed) -and (Test-Pointer $after8 $ed 8) -and (Test-Pointer $after9 $ed 9))))) { throw "patch3 failed the check after writing. Run this again, or reinstall DedSec Crew." }
    Say "`nDone: $($writes.Count) values written and checked. Start the game to use them." Green
}

# ---------- main ----------
function Main {
    Say "=== DedSec Crew settings tool ===" Cyan
    $game = Find-Game
    if (-not $game) { Say "Cancelled - nothing was changed."; return }
    if (-not $GamePath) { try { Set-Content -LiteralPath $PathFile -Value $game -Encoding UTF8 } catch { } }   # a folder passed in (window, tests) is not saved
    Say "Game folder: $game"
    if (Test-GameRunning) { Say "Watch Dogs 2 is running - close it first, then run this again." Red; return }
    if (-not (Test-CanWrite $game)) { Restart-AsAdmin $game; return }
    Invoke-Apply $game
}

if ($Library) { return }

try { Main }
catch { Say ("`nERROR: " + $_.Exception.Message) Red }

if ($script:HandedOff) { Start-Sleep -Seconds 3 }
elseif (-not $Auto) { Read-Host "`nPress Enter to close" | Out-Null }
