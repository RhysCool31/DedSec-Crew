<#
    DedSec Crew settings window. Run it by double-clicking "DedSec Crew Settings.bat" (same folder).

    Everything in DedSecCrew_Settings.txt in one window. "Save and apply" writes the file, then runs the settings
    tool (DedSecCrewSettings.ps1), so the text file and the window always agree and the file still works by hand.
#>
param(
    [string]$GamePath = '',
    [switch]$Elevated,
    [string]$Shots = '',   # testing: draws each tab to a PNG in this folder and closes
    [switch]$NoShow,       # testing: builds everything without opening the window
    [string]$PreviewTest = '',  # testing (with -Shots): search for this, click the first result, turn it; extra shots
    [string]$GroupTest = '',    # testing (with -PreviewTest): pick this group first
    [int]$SexTest = 0           # testing (with -PreviewTest): 0 men and women, 1 men, 2 women
)

$ErrorActionPreference = 'Stop'
$WinScript = $PSCommandPath
$WinRoot   = $PSScriptRoot
$Engine    = Join-Path $WinRoot 'DedSecCrewSettings.ps1'
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
. $Engine -Library -Auto -GamePath $GamePath -Elevated:$Elevated
. (Join-Path (Join-Path $WinRoot 'tool') 'kit_labels.ps1')   # outfit groups + readable names
$Everything = 'Everything'
$SexChoices = @('Men and women', 'Men', 'Women')

$NormalWord = 'normal'
$Choice     = 'My own mix'
$MixMax     = 10
$PreviewW   = 212        # outfit preview picture size (pixels)
$PreviewH   = 370
$CrewLook   = 'W2CH_MOD_fac_dedsec.CrewMilitant.Oaklandmember_M_04'   # shown for "Normal (the crew's own gear)"
# character maker places 1-12, same order as Designs.Slots in tool\preview\Designs.cs (13 = weapon holder, not shown)
$DesignLabels = @('Body and skin', 'Face', 'Hair', 'Beard', 'Top', 'Vest / jacket', 'Trousers', 'Shoes', 'Gloves', 'Hat', 'Face item', 'Accessory')

$BehaviourRows = @(
    @{ Title = 'Calling the crew (your call keys: see the Keys tab)' }
    @{ Key = 'aim_range';           Label = 'How far away your target can be (metres)';                     Min = 10; Max = 500; Normal = 150 }
    @{ Key = 'aim_radius_px';       Label = 'How close to the crosshair your target must be (pixels)';      Min = 10; Max = 400; Normal = 90 }
    @{ Key = 'call_target_seconds'; Label = 'How long local crew treat your target as an enemy (seconds)';  Min = 5;  Max = 600; Normal = 90 }
    @{ Title = 'Local crew (the crew standing around the city)' }
    @{ Key = 'locals';              Label = 'Local crew help out';                                          Normal = 'true' }
    @{ Key = 'range';               Label = 'How far around you they are looked after (metres)';            Min = 20; Max = 300; Normal = 120 }
    @{ Key = 'alert_radius';        Label = 'How close they must be to a fight to join in (metres)';        Min = 5;  Max = 300; Normal = 100 }
    @{ Key = 'enemy_radius';        Label = 'How close to fighting crew someone counts as an enemy (metres)'; Min = 5; Max = 200; Normal = 40 }
    @{ Key = 'retarget';            Label = 'Seconds before a local who isn''t fighting gets told again';   Min = 1;  Max = 60;  Normal = 5 }
    @{ Key = 'calm_after';          Label = 'Seconds without a fight before they calm down';                Min = 5;  Max = 300; Normal = 20 }
    @{ Key = 'engage_notice';       Label = 'Show a pop-up when a fight starts';                            Normal = 'true' }
    @{ Title = 'Defending you' }
    @{ Key = 'defend';              Label = 'Local crew go for whoever is hurting you';                     Normal = 'true' }
    @{ Key = 'defend_radius';       Label = 'How close to you someone counts as your attacker (metres)';    Min = 5;  Max = 200; Normal = 40 }
    @{ Key = 'defend_seconds';      Label = 'How long they keep defending you after you get hurt (seconds)'; Min = 1; Max = 120; Normal = 15 }
    @{ Key = 'defend_notice';       Label = 'Show a pop-up when they defend you';                           Normal = 'true' }
    @{ Title = 'Your territory' }
    @{ Key = 'base_notice';         Label = 'Show a pop-up when you walk into your territory';                 Normal = 'true' }
)
# the Patrols tab (3.0): extra patrol cars that come to wherever you are, on top of the city's own police patrols
$PatrolRows = @(
    @{ Note = 'Who drives the city''s own police patrols (right), and extra patrol cars that come to wherever you are on top of them. Gameplay presets on the Your faction tab can set all of this in one go.' }
    @{ Title = 'Crew patrols (crew cars that drive through wherever you are)' }
    @{ Key = 'crew_patrols';        Label = 'Crew patrols: now and then a crew car drives through your area';   Normal = 'false'
       Tip = 'Now and then (you pick how often) the faction your call key calls sends a car of crew into your area. It drives in, looks around, drives off and the game cleans it up later; sometimes no car comes, then it tries again. Paused for 2 minutes after you call the crew, and while they fight or defend you. Works on top of the city''s own patrols (City patrols, on the right)' }
    @{ Key = 'crew_patrol_every';   Label = 'How often a patrol comes (seconds)';                              Min = 10; Max = 600; Normal = 60 }
    @{ Key = 'crew_patrol_max';     Label = 'How many patrol cars can be out at once';                         Min = 1;  Max = 5;   Normal = 2 }
    @{ Key = 'crew_patrol_notice';  Label = 'Show a pop-up when a patrol comes';                               Normal = 'true' }
    @{ Key = 'crew_patrol_backup';  Label = 'Patrols call for backup: a fight near one brings your crew in waves'; Normal = 'false'
       Tip = 'Patrol cars don''t join fights themselves (the game keeps them in their car). With this on, when your crew fight or defend you near a patrol car, it calls your crew in on the closest enemy in waves (2, then 4, then 6...), like your waves key. At most once a minute' }
    @{ Title = 'Enemy patrols (cars from a faction you pick drive through wherever you are)' }
    @{ Key = 'enemy_patrols';       Label = 'Enemy patrols: now and then a car of the faction below drives through'; Normal = 'false'
       Tip = 'Like crew patrols, but the car comes from the faction you pick here. A faction you didn''t tick as an ally = enemies: they drive in calmly and fight you when they see you. One you ticked = friendly. Sometimes no car comes; then it tries again' }
    @{ Key = 'enemy_patrol_faction'; Label = 'Which faction';                                                  Normal = 0
       Options = @('Bratva', 'Tezcas', 'Sons of Ragnarok', 'Auntie Shu Boys', 'Prime 8', 'Umeni', 'Police', 'FBI', '580s') }
    @{ Key = 'enemy_patrol_every';  Label = 'How often an enemy patrol comes (seconds)';                       Min = 10; Max = 600; Normal = 120 }
    @{ Key = 'enemy_patrol_max';    Label = 'How many enemy patrol cars can be out at once';                   Min = 1;  Max = 5;   Normal = 1 }
    @{ Key = 'enemy_patrol_notice'; Label = 'Show a pop-up when an enemy patrol comes';                         Normal = 'true' }
    @{ Key = 'enemy_patrol_backup'; Label = 'Enemy patrols call for backup when they attack you (lots of chaos)'; Normal = 'false'
       Tip = 'When an enemy patrol hurts you or starts fighting close to you, it calls its whole faction in on you in waves (2, then 4, then 6...): a real gang chase. At most once a minute. Never for a faction you ticked as an ally' }
)
$RadarRows = @(
    @{ Title = 'Your screen' }
    @{ Key = 'radar_screen_width';  Label = 'Game resolution: width';      Min = 640; Max = 7680; Normal = 1920; Keep = $true }
    @{ Key = 'radar_screen_height'; Label = 'Game resolution: height';     Min = 480; Max = 4320; Normal = 1080; Keep = $true }
    @{ Title = 'Markers' }
    @{ Key = 'radar_range';         Label = 'How far away crew get marked (metres)'; Min = 20; Max = 300; Normal = 120 }
    @{ Key = 'radar_dot';           Label = 'Dot above crew heads';        Normal = 'true' }
    @{ Key = 'radar_dot_size';      Label = 'Dot size up close (pixels)';  Min = 3;   Max = 20;   Normal = 7 }
    @{ Key = 'radar_dot_red';       Label = 'Dot colour: red';             Min = 0;   Max = 255;  Normal = 70 }
    @{ Key = 'radar_dot_green';     Label = 'Dot colour: green';           Min = 0;   Max = 255;  Normal = 230 }
    @{ Key = 'radar_dot_blue';      Label = 'Dot colour: blue';            Min = 0;   Max = 255;  Normal = 90 }
    @{ Key = 'radar_outline';       Label = 'Outline around crew when the game starts'; Normal = 'true' }
    @{ Key = 'radar_outline_color'; Label = 'Outline colour'; Normal = 4; Options = @('White', 'Yellow', 'Red', 'Blue', 'Green', 'Purple', 'Orange', 'Teal') }
    @{ Key = 'radar_hide_behind_walls'; Label = 'Hide dots behind walls';  Normal = 'true' }
)
$GunLabels = @{
    gunman_1 = 'Gunmen, rifle kind'; gunman_2 = 'Gunmen, SMG kind'; gunman_3 = 'Gunmen, shotgun kind'
    jammer_1 = 'Jammers, rifle kind'; jammer_2 = 'Jammers, SMG kind'; marksman = 'Marksmen'
    enforcer_1 = 'Enforcers, rifle kind'; enforcer_2 = 'Enforcers, shotgun kind'; enforcer_3 = 'Enforcers, SMG kind'; grenadier = 'Grenadiers'
    elite = 'Elite'; enforcerlight = 'Light enforcers'; enforcerheavy = 'Heavy enforcers'
}
$WeaponOrder = @('Pistol', 'SMG', 'Shotgun', 'Rifle', 'Sniper', 'Launcher')
# faction editor: the types a faction can have, in this order (health groups / weapon slots from the tool's tables)
$GroupOrder = @('gunman', 'gunman_armor', 'marksman', 'jammer', 'grenadier', 'enforcer', 'enforcerlight', 'enforcerheavy', 'elite')
$GroupLabels = @{ gunman = 'Gunmen'; gunman_armor = 'Armoured gunmen'; marksman = 'Marksmen'; jammer = 'Jammers'; grenadier = 'Grenadiers'; enforcer = 'Enforcers'
                  enforcerlight = 'Light enforcers'; enforcerheavy = 'Heavy enforcers'; elite = 'Elite' }
$SlotOrder = @('gunman_1', 'gunman_2', 'gunman_3', 'jammer_1', 'jammer_2', 'marksman', 'enforcer_1', 'enforcer_2', 'enforcer_3', 'grenadier', 'enforcerlight', 'enforcerheavy', 'elite')
# Factions tab: one line next to each faction's tick box
$FactionNotes = @{
    '580s'   = 'Your crew as normal. 50 restricted areas.'
    tezcas   = '24 areas. Some story missions have Tezcas enemies.'
    ragnarok = 'The biker gang. 20 areas. One story mission uses them.'
    bratva   = '21 areas. Some late story missions have Bratva enemies.'
    shuboys  = '19 areas.'
    prime8   = 'Only 1 area, and few of them on the street.'
    umeni    = '62 guarded areas. Story missions use Umeni guards.'
    police   = 'SF + Oakland. Wanted levels probably stop being a threat.'
    fbi      = 'The armed FBI units from high wanted levels.'
}
$CrewWho = 'Your crew (580s)'
# preview framing: whole body, the top half, or the face (PreviewService.Zoom)
$ZoomLabels = @('Whole body', 'Top half', 'Face')
$ZoomValues = @(1.0, 0.55, 0.2)
$PresetPicW = 148        # preset picture on the Your faction tab (same shape as the outfit preview)
$PresetPicH = 258
$WarnColour = [Drawing.Color]::FromArgb(240, 190, 90)

# ---------- the look: dark, with DedSec's cyan ----------
$Theme = @{
    Bg = [Drawing.Color]::FromArgb(20, 22, 27); Page = [Drawing.Color]::FromArgb(27, 30, 36); Input = [Drawing.Color]::FromArgb(36, 40, 48)
    Text = [Drawing.Color]::FromArgb(228, 231, 235); Muted = [Drawing.Color]::FromArgb(150, 158, 168)
    Accent = [Drawing.Color]::FromArgb(51, 224, 200); AccentDark = [Drawing.Color]::FromArgb(24, 120, 108); Button = [Drawing.Color]::FromArgb(38, 43, 51); Hover = [Drawing.Color]::FromArgb(50, 58, 68)
}
if (-not ('DedSecTabs' -as [type]) -or -not ('DarkCombo' -as [type])) {
    Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @"
using System.Drawing; using System.Windows.Forms;
// a tab strip that can be dark (the normal one is always drawn in Windows' light grey)
public class DedSecTabs : TabControl {
    public Color Back = Color.FromArgb(20, 22, 27), Tab = Color.FromArgb(32, 36, 43), Sel = Color.FromArgb(51, 224, 200), Fore = Color.FromArgb(228, 231, 235), SelFore = Color.FromArgb(14, 16, 20);
    public DedSecTabs() { SetStyle(ControlStyles.UserPaint | ControlStyles.AllPaintingInWmPaint | ControlStyles.OptimizedDoubleBuffer | ControlStyles.ResizeRedraw, true); }
    protected override void OnPaint(PaintEventArgs e) {
        e.Graphics.Clear(Back);
        for (int i = 0; i < TabCount; i++) {
            Rectangle r = GetTabRect(i); bool sel = i == SelectedIndex;
            using (var b = new SolidBrush(sel ? Sel : Tab)) e.Graphics.FillRectangle(b, r.X + 1, r.Y + 1, r.Width - 2, r.Height - 1);
            TextRenderer.DrawText(e.Graphics, TabPages[i].Text, Font, r, sel ? SelFore : Fore, TextFormatFlags.HorizontalCenter | TextFormatFlags.VerticalCenter);
        }
        if (SelectedTab != null) { var pr = SelectedTab.Bounds; pr.Inflate(1, 1); using (var p = new Pen(Sel)) e.Graphics.DrawRectangle(p, pr); }
    }
}
// dropdowns drawn dark (Windows ignores a dark BackColor on a pick-only dropdown)
public static class DarkCombo {
    public static void Apply(ComboBox c, Color back, Color fore, Color selBack, Color selFore) {
        if (c.DrawMode == DrawMode.OwnerDrawFixed) return;
        c.DrawMode = DrawMode.OwnerDrawFixed; c.FlatStyle = FlatStyle.Flat; c.BackColor = back; c.ForeColor = fore;
        c.DrawItem += (s, e) => {
            var cb = (ComboBox)s;
            bool edit = (e.State & DrawItemState.ComboBoxEdit) != 0, sel = !edit && (e.State & DrawItemState.Selected) != 0;
            using (var b = new SolidBrush(sel ? selBack : back)) e.Graphics.FillRectangle(b, e.Bounds);
            string t = e.Index >= 0 ? cb.GetItemText(cb.Items[e.Index]) : "";
            // (3.0) the closed box: a name too long for it drops its "(extras)" part first (the open list and the
            // hover tip show it all), then gets "..."
            if (edit && t.EndsWith(")") && t.LastIndexOf(" (") > 0 && TextRenderer.MeasureText(t, cb.Font).Width > e.Bounds.Width)
                t = t.Substring(0, t.LastIndexOf(" (")).TrimEnd();
            if (e.Index >= 0) TextRenderer.DrawText(e.Graphics, t, cb.Font, e.Bounds,
                !cb.Enabled ? Color.FromArgb(110, 116, 124) : (sel ? selFore : fore), TextFormatFlags.VerticalCenter | TextFormatFlags.Left | TextFormatFlags.EndEllipsis | TextFormatFlags.NoPrefix);
        };
    }
}
"@
}
function Set-DarkTheme($c) {
    if ($c -is [Windows.Forms.Form]) { $c.BackColor = $Theme.Bg; $c.ForeColor = $Theme.Text }
    elseif ($c -is [Windows.Forms.TabPage] -or $c -is [Windows.Forms.Panel]) { $c.BackColor = $Theme.Page; $c.ForeColor = $Theme.Text }
    elseif ($c -is [Windows.Forms.Label]) {
        # headings in cyan, notes dimmer than the things you change (Tag 'muted'), "changed" notes in cyan, warnings in amber
        $c.BackColor = [Drawing.Color]::Transparent
        $c.ForeColor = if ($c.Tag -eq 'muted') { $Theme.Muted } elseif ($c.Tag -eq 'accent' -or $c.Font.Bold) { $Theme.Accent } elseif ($c.Tag -eq 'warn') { $WarnColour } else { $Theme.Text }
    }
    elseif ($c -is [Windows.Forms.Button]) {
        $c.FlatStyle = 'Flat'; $c.BackColor = $Theme.Button; $c.ForeColor = $Theme.Text
        $c.FlatAppearance.BorderColor = $Theme.AccentDark; $c.FlatAppearance.MouseOverBackColor = $Theme.Hover; $c.FlatAppearance.MouseDownBackColor = $Theme.AccentDark
    }
    elseif ($c -is [Windows.Forms.ComboBox]) { [DarkCombo]::Apply($c, $Theme.Input, $Theme.Text, $Theme.AccentDark, [Drawing.Color]::White) }
    elseif ($c -is [Windows.Forms.TextBoxBase] -or $c -is [Windows.Forms.ListBox] -or $c -is [Windows.Forms.ListView]) { $c.BackColor = $Theme.Input; $c.ForeColor = $Theme.Text; $c.BorderStyle = 'FixedSingle' }
    elseif ($c -is [Windows.Forms.NumericUpDown]) { $c.BackColor = $Theme.Input; $c.ForeColor = $Theme.Text; $c.BorderStyle = 'FixedSingle' }
    elseif ($c -is [Windows.Forms.CheckBox]) { $c.ForeColor = $Theme.Text; $c.FlatStyle = 'Flat'; $c.FlatAppearance.BorderColor = $Theme.Accent; $c.FlatAppearance.CheckedBackColor = $Theme.AccentDark }
    foreach ($k in $c.Controls) { Set-DarkTheme $k }
}

function Show-Stop($text) {
    if ($NoShow -or $Shots) { throw $text }
    [void][Windows.Forms.MessageBox]::Show($text, 'DedSec Crew settings', 'OK', 'Warning')
}

# ---------- the text file ----------
function Read-Values($path) {
    $v = @{}
    foreach ($l in Get-Content -LiteralPath $path) {
        if ($l -match '^\s*([A-Za-z0-9_]+)\s*=\s*(.*?)\s*$') { $v[$matches[1].ToLower()] = $matches[2] }
    }
    return $v
}

# changes only the lines it has to, so the notes in the file stay
function Save-Values($path, $values) {
    $text = [IO.File]::ReadAllText($path)
    $nl = if ($text.Contains("`r`n")) { "`r`n" } else { "`n" }
    foreach ($k in ($values.Keys | Sort-Object)) {
        $line = "$k = $($values[$k])"
        $rx = New-Object Text.RegularExpressions.Regex ("(?m)^[ \t]*" + [regex]::Escape($k) + "[ \t]*=[^\r\n]*")
        if ($rx.IsMatch($text)) { $text = $rx.Replace($text, $line.Replace('$', '$$'), 1) }
        else { $text = $text.TrimEnd() + $nl + $line + $nl }
    }
    [IO.File]::WriteAllText($path, $text, (New-Object Text.UTF8Encoding($false)))
}

function Get-Number($row, $values) {
    $n = 0.0
    $t = [string]$values[$row.Key]
    if (-not [double]::TryParse(($t -split '\s')[0], [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)) { $n = [double]$row.Normal }
    if ($n -lt $row.Min) { $n = $row.Min }
    if ($n -gt $row.Max) { $n = $row.Max }
    return [decimal]$n
}

function Test-On($text) { return (@('true', 'on', 'yes') -contains ([string]$text).Trim().ToLower()) }

# ---------- building blocks ----------
function New-Page($title) {
    $page = New-Object Windows.Forms.TabPage $title
    $page.AutoScroll = $true
    $page.Padding = New-Object Windows.Forms.Padding 10
    [void]$script:Tabs.TabPages.Add($page)
    return $page
}

function Add-Label($parent, $text, $x, $y, $w, $bold, $h) {
    $l = New-Object Windows.Forms.Label
    $l.Text = $text
    $l.Location = New-Object Drawing.Point $x, $y
    if (-not $h) { $h = 20 }
    $l.Size = New-Object Drawing.Size $w, $h
    if ($bold) { $l.Font = New-Object Drawing.Font $script:Form.Font, ([Drawing.FontStyle]::Bold) }
    $parent.Controls.Add($l)
    return $l
}
# a note: dimmer text, so headings and the things you change stand out
function Add-Note($parent, $text, $x, $y, $w, $h) { $l = Add-Label $parent $text $x $y $w $false $h; $l.Tag = 'muted'; return $l }

# "changed (normal: x)" next to a number or a dropdown, only while it isn't at its normal value
$script:NormalNotes = @{}
function Add-NormalNote($parent, $ctrl, $x, $y, $normal, $show, $w) {
    if (-not $w) { $w = 150 }
    $n = Add-Label $parent '' $x $y $w $false
    $n.Tag = 'accent'
    $script:NormalNotes[$ctrl] = @{ Label = $n; Normal = [string]$normal; Show = [string]$show }
    if ($ctrl -is [Windows.Forms.NumericUpDown]) { $ctrl.Add_ValueChanged({ param($s, $e) Update-NormalNote $s }) }
    else { $ctrl.Add_SelectedIndexChanged({ param($s, $e) Update-NormalNote $s }) }
    Update-NormalNote $ctrl
}
function Update-NormalNote($c) {
    $i = $script:NormalNotes[$c]; if (-not $i) { return }
    $now = if ($c -is [Windows.Forms.NumericUpDown]) { [string][int]$c.Value } else { [string]$c.SelectedIndex }
    $i.Label.Text = if ($now -eq $i.Normal) { '' } else { "changed (normal: $($i.Show))" }
}

# one page of plain settings, from a table
# ($step: the space per row; a long page uses a bit less so it fits without a scroll bar)
function Add-Rows($page, $rows, $values, $step = 30) {
    $y = 12
    $compact = $step -lt 30
    foreach ($row in $rows) {
        if ($row.Note) {   # a few lines of explanation (no setting)
            [void](Add-Note $page $row.Note 12 $y 600 36)
            $y += 44
            continue
        }
        if ($row.Title) {
            if ($y -gt 12) { $y += $(if ($compact) { 6 } else { 8 }) }
            [void](Add-Label $page $row.Title 12 $y 600 $true)
            $y += $(if ($compact) { 24 } else { 26 })
            continue
        }
        if ($row.Options) {
            [void](Add-Label $page $row.Label 24 ($y + 3) 390 $false)
            $c = New-Object Windows.Forms.ComboBox
            $c.DropDownStyle = 'DropDownList'
            $c.Location = New-Object Drawing.Point 424, $y
            $c.Width = 120
            foreach ($o in $row.Options) { [void]$c.Items.Add($o) }
            $c.SelectedIndex = [int](Get-Number @{ Key = $row.Key; Min = 0; Max = ($row.Options.Count - 1); Normal = $row.Normal } $values)
        } elseif ($row.ContainsKey('Min')) {
            [void](Add-Label $page $row.Label 24 ($y + 3) 390 $false)
            $c = New-Object Windows.Forms.NumericUpDown
            $c.Minimum = $row.Min
            $c.Maximum = $row.Max
            $c.Location = New-Object Drawing.Point 424, $y
            $c.Width = 80
            $c.Value = Get-Number $row $values
        } else {
            $c = New-Object Windows.Forms.CheckBox
            $c.Text = $row.Label
            $c.Location = New-Object Drawing.Point 24, $y
            $c.Width = 520; $c.Height = 21   # (normal 24 is taller than the text and made the last row stick out)
            $v = $values[$row.Key]
            $c.Checked = if ($null -eq $v) { Test-On $row.Normal } else { Test-On $v }
        }
        $page.Controls.Add($c)
        $script:Plain[$row.Key] = @{ Row = $row; Control = $c }
        # only says its normal value once you've changed it
        if ($row.Options) { Add-NormalNote $page $c ($c.Right + 10) ($y + 3) ([int]$row.Normal) $row.Options[[int]$row.Normal] 180 }
        elseif ($row.ContainsKey('Min') -and -not $row.Keep) { Add-NormalNote $page $c ($c.Right + 10) ($y + 3) ([int]$row.Normal) $row.Normal }
        # hover help: the row's own tip, or what it is and its normal value
        $tip = if ($row.Tip) { $row.Tip } else { $row.Label }
        if ($row.Options) { $tip += ". Normal: $($row.Options[[int]$row.Normal])." }
        elseif ($row.ContainsKey('Min')) { $tip += ". Normal: $($row.Normal). Allowed: $($row.Min) to $($row.Max)." }
        else { $tip += ". Normal: $(if (Test-On $row.Normal) { 'on' } else { 'off' })." }
        Set-Tip $c $tip
        $y += $step
    }
}

# ---------- hover help ----------
# line breaks so a tip isn't one very long line
function Format-Tip($text) {
    $out = New-Object Collections.Generic.List[string]
    foreach ($para in ([string]$text -split "`n")) {
        $line = ''
        foreach ($w in ($para -split ' ')) {
            if ($line.Length -and ($line.Length + 1 + $w.Length) -gt 56) { $out.Add($line); $line = $w }
            elseif ($line.Length) { $line += ' ' + $w } else { $line = $w }
        }
        $out.Add($line)
    }
    return ($out -join "`n")
}
function Set-Tip($c, $text) { if ($script:Tip -and $c -and $text) { $script:Tip.SetToolTip($c, (Format-Tip $text)) } }
# "Tezcas'" / "FBI's" (3.0; was always "...'", which read "FBI' elite")
function Get-Possessive($name) { if ($name -match '[sS]$') { "$name'" } else { "$name's" } }
# (3.0) a dropdown's tip that also says, in full, what's picked now (long weapon names are cut in the closed box)
$script:PickTips = @{}
function Set-PickTip($c, $text) {
    $script:PickTips[$c] = $text
    Update-PickTip $c
    $c.Add_SelectedIndexChanged({ param($s, $e) Update-PickTip $s })
}
function Update-PickTip($c) {
    $base = $script:PickTips[$c]; if (-not $base) { return }
    $now = if ($c.SelectedIndex -ge 0) { [string]$c.SelectedItem } else { '' }
    Set-Tip $c $(if ($now) { "Now: $now`n$base" } else { $base })
}
# The tip box is sized and drawn here with one font. (Windows' own sizing used a different font than the drawing on a
# scaled screen, e.g. 150%, so the text spilled out of the box.)
$TipFont = New-Object Drawing.Font('Segoe UI', 9)
$TipFlags = [Windows.Forms.TextFormatFlags]'NoPrefix, Left, Top'
function Get-TipSize($text) {
    $sz = [Windows.Forms.TextRenderer]::MeasureText([string]$text, $TipFont, (New-Object Drawing.Size 2000, 2000), $TipFlags)
    return (New-Object Drawing.Size ($sz.Width + 22), ($sz.Height + 14))
}
function Draw-Tip($g, $bounds, $text) {
    $b = New-Object Drawing.SolidBrush $Theme.Input; $g.FillRectangle($b, $bounds); $b.Dispose()
    $p = New-Object Drawing.Pen $Theme.AccentDark; $g.DrawRectangle($p, $bounds.X, $bounds.Y, $bounds.Width - 1, $bounds.Height - 1); $p.Dispose()
    $r = New-Object Drawing.Rectangle ($bounds.X + 11), ($bounds.Y + 7), ($bounds.Width - 22), ($bounds.Height - 14)
    [Windows.Forms.TextRenderer]::DrawText($g, [string]$text, $TipFont, $r, $Theme.Text, $TipFlags)
}
function New-TipBox {
    $t = New-Object Windows.Forms.ToolTip
    $t.AutoPopDelay = 30000; $t.InitialDelay = 450; $t.ReshowDelay = 150; $t.ShowAlways = $true
    $t.OwnerDraw = $true; $t.BackColor = $Theme.Input; $t.ForeColor = $Theme.Text
    $t.Add_Popup({ param($s, $e) $e.ToolTipSize = Get-TipSize ($s.GetToolTip($e.AssociatedControl)) })
    $t.Add_Draw({ param($s, $e) Draw-Tip $e.Graphics $e.Bounds $e.ToolTipText })
    return $t
}

function Get-PlainValue($item) {
    $c = $item.Control
    if ($item.Row.Options) { return $c.SelectedIndex }
    if ($c -is [Windows.Forms.CheckBox]) { return $(if ($c.Checked) { 'true' } else { 'false' }) }
    return [int]$c.Value
}

function Set-PlainNormal($item) {
    if ($item.Row.Keep) { return }
    $c = $item.Control
    if ($item.Row.Options) { $c.SelectedIndex = [int]$item.Row.Normal }
    elseif ($c -is [Windows.Forms.CheckBox]) { $c.Checked = Test-On $item.Row.Normal }
    else { $c.Value = [decimal]$item.Row.Normal }
}

# the name a player sees for an outfit
function Get-NiceKit($name) { return (($name -replace '^W2CH_MOD_', '') -replace '^(fac|nei|fil|occ|nar)_', '') }

# ---------- outfit preview (read-only: draws from the game files, never changes them) ----------
# The drawing code is C# in tool\preview, compiled the first time a preview is needed; the drawing itself runs in the
# background (PreviewService), and a timer puts the finished picture in the window.
function Initialize-Preview {
    if ($script:PreviewSvc -or $script:PreviewFailed) { return [bool]$script:PreviewSvc }
    try {
        if (-not ([System.Management.Automation.PSTypeName]'PreviewService').Type) {
            $usings = New-Object Collections.Generic.List[string]; $body = New-Object Text.StringBuilder
            $dir = Join-Path (Join-Path $WinRoot 'tool') 'preview'
            foreach ($f in 'WdArchive.cs', 'Bc7.cs', 'XbtTexture.cs', 'XbgView.cs', 'XbgModel.cs', 'CharacterPreview.cs', 'OutfitData.cs', 'Designs.cs', 'PreviewService.cs', 'ThumbService.cs') {
                foreach ($l in ((Get-Content -LiteralPath (Join-Path $dir $f) -Raw) -split "`r?`n")) {
                    if ($l -match '^\s*using\s+[\w\.]+;\s*$') { if (-not $usings.Contains($l.Trim())) { $usings.Add($l.Trim()) } } else { [void]$body.AppendLine($l) }
                }
            }
            Add-Type -TypeDefinition (($usings -join "`n") + "`n" + $body.ToString()) -ReferencedAssemblies System.Drawing
        }
        $script:PreviewSvc = New-Object PreviewService($script:Game)
        $script:PreviewYaw = 180
        $script:PreviewTimer.Start()
        return $true
    } catch {
        $script:PreviewFailed = $true
        $script:PreviewNote.Text = "Preview not available: $($_.Exception.Message)"
        return $false
    }
}

function Show-PreviewName($name) {
    if (-not $name -or $script:Building) { return }
    if (-not (Initialize-Preview)) { return }
    # already on screen (same outfit, same turn): nothing to do
    if (-not $script:PreviewZoom) { $script:PreviewZoom = 1.0 }
    if ($name -eq $script:PreviewShown -and $script:PreviewYaw -eq $script:PreviewShownYaw -and $script:PreviewZoom -eq $script:PreviewShownZoom -and -not $script:PreviewSvc.Busy) { $script:PreviewName = $name; return }
    $script:PreviewName = $name
    $script:PreviewSvc.Zoom = $script:PreviewZoom
    $script:PreviewSvc.Ask($name, $script:PreviewYaw, $PreviewW, $PreviewH)
    $nice = if ($name -eq $CrewLook) { "the crew's own gear" } elseif ($script:KitByName.ContainsKey($name)) { $script:KitByName[$name].Full } else { Get-NiceKit $name }
    $script:PreviewNote.Text = if ($script:PreviewSvc.Ready) { "Drawing $nice..." } else { 'Loading the preview... the first one takes a few seconds.' }
}

# a name as shown in the window (results list or the men's / women's lists)
function Show-PreviewNice($text) {
    if ($script:ShownRows -and $script:ShownRows.ContainsKey($text)) { Show-PreviewName $script:ShownRows[$text].Name }
    elseif ($script:KitByFull.ContainsKey($text)) { Show-PreviewName $script:KitByFull[$text].Name }
}

# a look pack: its first men's outfit (or women's); "Normal": the crew's own gear; "My own mix": the first one in the lists
function Show-PackPreview {
    $i = $script:PackBox.SelectedIndex
    if ($i -eq 0) { Show-PreviewName $CrewLook; return }
    $item = [string]$script:PackBox.SelectedItem
    if ($item -eq $Choice) {
        $first = if ($script:MenBox.Items.Count) { $script:MenBox.Items[0] } elseif ($script:WomenBox.Items.Count) { $script:WomenBox.Items[0] } else { $null }
        if ($first) { Show-PreviewNice ([string]$first) }
        return
    }
    $pack = $script:PackList | Where-Object { $_.Label -eq $item } | Select-Object -First 1
    if ($pack) { $k = @($pack.Male) + @($pack.Female) | Select-Object -First 1; if ($k) { Show-PreviewName $k } }
}

# the View box above a preview picture; both boxes (Outfits, Character maker) show the same choice
function Add-ZoomBox($page) {
    $c = New-Object Windows.Forms.ComboBox
    $c.DropDownStyle = 'DropDownList'
    $c.Location = New-Object Drawing.Point 760, 10
    $c.Width = 108
    foreach ($z in $ZoomLabels) { [void]$c.Items.Add($z) }
    $c.SelectedIndex = 0
    $page.Controls.Add($c)
    Set-Tip $c 'Show the whole body, the top half or the face.'
    if (-not $script:ZoomBoxes) { $script:ZoomBoxes = @() }
    $script:ZoomBoxes += $c
    $c.Add_SelectedIndexChanged({ param($s, $e) Set-Zoom $s.SelectedIndex })
    return $c
}
function Set-Zoom($i) {
    if ($script:ZoomSetting) { return }
    $script:ZoomSetting = $true
    $script:PreviewZoom = $ZoomValues[$i]
    foreach ($b in $script:ZoomBoxes) { if ($b.SelectedIndex -ne $i) { $b.SelectedIndex = $i } }
    $script:ZoomSetting = $false
    if ($script:Building) { return }
    if ($script:DesignPage -and $script:Tabs.SelectedTab -eq $script:DesignPage) { Show-DesignPreview }
    elseif ($script:PreviewName) { Show-PreviewName $script:PreviewName }
}

function Turn-Preview($deg) {
    if (-not $script:PreviewName) { return }
    $script:PreviewYaw = ($script:PreviewYaw + $deg + 360) % 360
    Show-PreviewName $script:PreviewName
}

function Update-Preview {
    if (-not $script:PreviewSvc) { return }
    # the character maker's piece lists, once the game files are read
    if ($script:DesignWanted -and -not $script:Catalog -and $script:PreviewSvc.Data) { Initialize-DesignCatalog }
    $shows = $null
    $pic = $script:PreviewSvc.Poll([ref]$shows)
    if ($pic -and $script:PresetWant -and $shows -eq $script:PresetWant) {
        # the Your faction tab's preset picture
        $old = $script:PresetPic.Image
        $script:PresetPic.Image = $pic
        if ($old) { $old.Dispose() }
        $script:PresetShown = $shows; $script:PresetWant = $null
        return
    }
    if ($pic -and $shows -like 'design:*') {
        $old = $script:DesignPic.Image
        $script:DesignPic.Image = $pic
        if ($old) { $old.Dispose() }
        $script:DesignShown = $shows
        if (-not $script:PreviewSvc.Busy) { $script:DesignNote.Text = ($shows -split '\|')[0].Substring(7) }
        return
    }
    if ($pic) {
        $old = $script:PreviewBox.Image
        $script:PreviewBox.Image = $pic
        if ($old) { $old.Dispose() }
        $script:PreviewShown = $shows
        $script:PreviewShownYaw = $script:PreviewYaw
        $script:PreviewShownZoom = $script:PreviewZoom
        if (-not $script:PreviewSvc.Busy) {
            $script:PreviewNote.Text = if ($shows -eq $CrewLook) { "The crew's own gear (one of their looks)" }
                                       elseif ($script:KitByName.ContainsKey($shows)) { $script:KitByName[$shows].Full } else { Get-NiceKit $shows }
        }
    }
    if ($script:PreviewSvc.Error -and -not $script:PreviewSvc.Busy) {
        # (an error that already says "Couldn't draw..." isn't said twice)
        $err = [string]$script:PreviewSvc.Error
        $msg = if ($err -like "Couldn't*") { $err } else { "Couldn't draw this one: $err" }
        $script:PreviewNote.Text = $msg
        if ($script:DesignNote) { $script:DesignNote.Text = $msg }
    }
}

# ---------- character maker ----------
# 10 design outfits in the patch (men 1-5, women 1-5), 13 places each (work\models\Designs.cs). The window keeps each
# design as text ($script:DesignSpecs, the settings file line); "normal" = the design's first look (a crew militia look).
function Get-CurrentDesign {
    if (-not $script:DesignBox -or $script:DesignBox.SelectedIndex -lt 0) { return $null }
    return $script:Edition.Designs[$script:DesignBox.SelectedIndex]
}

function Get-DesignName($dz) {
    $n = '{0} {1}' -f $(if ($dz.Gender -eq 'M') { 'Man' } else { 'Woman' }), $dz.Number
    if ($script:DesignNames -and $script:DesignNames[$dz.Option]) { $n += ' - ' + $script:DesignNames[$dz.Option] }
    return $n
}
function Get-NameOption($dz) { return $dz.Option.Replace('patch_design_', 'patch_designname_') }

# ---- Surprise me: a random design for the current man / woman (odd pieces like swimsuits and mascots left out) ----
$OddPieces = '(?i)swimsuit|bikini|mascot|gown|harness|gimp|bdsm|thong|brief|boxer|zentai|full-body|wetsuit|crab|underpants|party hat|lederhosen|sleeping bag|chain top'
function New-RandomDesign {
    $dz = Get-CurrentDesign
    if (-not $dz -or -not $script:Catalog) { return }
    $rnd = New-Object Random
    $lists = $script:Catalog.BySlot[[char]$dz.Gender]
    $cur = [Designs]::ParseSpec($script:DesignSpecs[$dz.Option])
    # chance that an optional place gets something: hair, beard, vest / jacket, gloves, hat, face item, accessory
    $odds = @{ 2 = 0.9; 3 = 0.4; 5 = 0.4; 8 = 0.15; 9 = 0.4; 10 = 0.25; 11 = 0.25 }
    $c = New-Object 'Designs+Choice[]' 13
    for ($s = 0; $s -lt 13; $s++) {
        if ($s -eq 0 -or [Designs]::Slots[$s].Fixed) { $c[$s] = $cur[$s]; continue }   # keep the body / skin and the weapon holder
        if ($odds.ContainsKey($s) -and $rnd.NextDouble() -gt $odds[$s]) { continue }
        $pool = @($lists[$s] | Where-Object { $_.Label -notmatch $OddPieces -and (-not $script:Thumbs -or $script:Thumbs.CanDraw($_.Key)) })
        if (-not $pool.Count) { $c[$s] = $cur[$s]; continue }
        $it = $pool[$rnd.Next($pool.Count)]
        $ch = New-Object Designs+Choice; $ch.Key = $it.Key; $ch.Model = $it.Models[$rnd.Next($it.Models.Count)]
        $c[$s] = $ch
    }
    $script:DesignSpecs[$dz.Option] = [Designs]::FormatSpec($c)
    Show-DesignRows
}

# ---- Share: a design as a code to copy, or someone's code to load ----
function Open-ShareDialog {
    $dz = Get-CurrentDesign
    if (-not $dz -or -not $script:Catalog) { $script:DesignNote.Text = 'The pieces are still loading - try again in a moment.'; return }
    $code = [Designs]::ToCode([char]$dz.Gender, [string]$script:DesignNames[$dz.Option], [Designs]::ParseSpec($script:DesignSpecs[$dz.Option]))
    $f = New-Object Windows.Forms.Form
    $f.Text = "Share $(Get-DesignName $dz)"
    $f.ClientSize = New-Object Drawing.Size 600, 336
    $f.StartPosition = 'CenterParent'; $f.MinimizeBox = $false; $f.MaximizeBox = $false; $f.FormBorderStyle = 'FixedDialog'
    [void](Add-Label $f "Your code for $(Get-DesignName $dz) - copy it and post it anywhere (Nexus, Discord...):" 10 10 580 $true)
    $mine = New-Object Windows.Forms.TextBox; $mine.Multiline = $true; $mine.ReadOnly = $true; $mine.WordWrap = $true
    $mine.Location = New-Object Drawing.Point 10, 34; $mine.Size = New-Object Drawing.Size 580, 64; $mine.Text = $code
    $f.Controls.Add($mine)
    $copy = New-Object Windows.Forms.Button; $copy.Text = 'Copy'; $copy.Location = New-Object Drawing.Point 10, 104; $copy.Size = New-Object Drawing.Size 100, 26
    $f.Controls.Add($copy)
    [void](Add-Label $f "Paste someone's code to load it into $(Get-DesignName $dz):" 10 148 580 $true)
    $theirs = New-Object Windows.Forms.TextBox; $theirs.Multiline = $true; $theirs.WordWrap = $true
    $theirs.Location = New-Object Drawing.Point 10, 172; $theirs.Size = New-Object Drawing.Size 580, 64
    $f.Controls.Add($theirs)
    $load = New-Object Windows.Forms.Button; $load.Text = 'Load this code'; $load.Location = New-Object Drawing.Point 10, 242; $load.Size = New-Object Drawing.Size 130, 26
    $f.Controls.Add($load)
    $status = Add-Label $f '' 10 276 580 $false 26
    $close = New-Object Windows.Forms.Button; $close.Text = 'Close'; $close.Location = New-Object Drawing.Point 490, 302; $close.Size = New-Object Drawing.Size 100, 26
    $f.Controls.Add($close)
    $script:Share = @{ Form = $f; Mine = $mine; Theirs = $theirs; Status = $status }
    $copy.Add_Click({ try { [Windows.Forms.Clipboard]::SetText($script:Share.Mine.Text); $script:Share.Status.Text = 'Copied. Paste it wherever you like.' } catch { $script:Share.Status.Text = "Couldn't copy - select the code and press Ctrl+C." } })
    $load.Add_Click({ Import-DesignCode $script:Share.Theirs.Text })
    $close.Add_Click({ $script:Share.Form.Close() })
    Set-DarkTheme $f
    $mine.SelectAll()
    if ($NoShow) { $f.Opacity = 0; $f.Show($script:Form) } else { [void]$f.ShowDialog($script:Form) }
}
# a code into the current design: pieces this game doesn't have keep the design's own
function Import-DesignCode($text) {
    $dz = Get-CurrentDesign
    $g = [char]0; $n = ''
    try { $c = [Designs]::FromCode($text, [ref]$g, [ref]$n) } catch { $ex = $_.Exception; while ($ex.InnerException) { $ex = $ex.InnerException }; $script:Share.Status.Text = "Couldn't read it: $($ex.Message)."; return }
    if ([string]$g -ne [string]$dz.Gender) { $script:Share.Status.Text = "That's a $(if ($g -eq 'M') { "man's" } else { "woman's" }) design - pick a $(if ($g -eq 'M') { 'Man' } else { 'Woman' }) design first, then load it."; return }
    $cur = [Designs]::ParseSpec($script:DesignSpecs[$dz.Option])
    $used = 0; $missing = 0
    for ($s = 0; $s -lt 12; $s++) {
        $ch = $c[$s]
        if (-not $ch) { if (-not [Designs]::Slots[$s].Required) { $cur[$s] = $null }; continue }
        $it = $script:Catalog.Find([char]$dz.Gender, $ch.Key)
        if (-not $it -or $it.Slot -ne $s) { $missing++; continue }
        $model = $it.Models[0]; foreach ($mm in $it.Models) { if ($mm -ieq $ch.Model) { $model = $mm } }
        $x = New-Object Designs+Choice; $x.Key = $ch.Key; $x.Model = $model; $cur[$s] = $x; $used++
    }
    $script:DesignSpecs[$dz.Option] = [Designs]::FormatSpec($cur)
    if ($n) {
        $script:DesignNames[$dz.Option] = ($n -replace '[^A-Za-z0-9 \-]', '').Trim()
        $script:NamingDesign = $true; $i = $script:DesignBox.SelectedIndex; if ($i -ge 0) { $script:DesignBox.Items[$i] = Get-DesignName $dz }; $script:NamingDesign = $false
    }
    Show-DesignRows
    $msg = if ($n) { "Loaded '$n': $used pieces." } else { "Loaded: $used pieces." }
    if ($missing) { $msg += " $missing aren't in your game (another version?), so those places kept yours." }
    $script:Share.Status.Text = $msg + ' Use my designs + Save and apply to wear it.'
}

# ---- From an outfit: start a design from any game outfit for this man / woman ----
function Open-OutfitStarter {
    $dz = Get-CurrentDesign
    if (-not $dz -or -not $script:Catalog) { $script:DesignNote.Text = 'The pieces are still loading - try again in a moment.'; return }
    $g = [string]$dz.Gender
    $f = New-Object Windows.Forms.Form
    $f.Text = "Start $(Get-DesignName $dz) from an outfit"
    $f.ClientSize = New-Object Drawing.Size 520, 560
    $f.StartPosition = 'CenterParent'; $f.MinimizeBox = $false; $f.MaximizeBox = $false; $f.FormBorderStyle = 'FixedDialog'
    [void](Add-Label $f "Pick an outfit: its pieces and colours go into $(Get-DesignName $dz)'s rows. Change anything after." 10 10 500 $false 34)
    [void](Add-Label $f 'Group:' 10 50 50 $false)
    $gb = New-Object Windows.Forms.ComboBox; $gb.DropDownStyle = 'DropDownList'; $gb.DropDownHeight = 420; $gb.Location = New-Object Drawing.Point 62, 46; $gb.Width = 250
    [void]$gb.Items.Add($Everything); foreach ($x in (Get-KitGroupList $script:KitRows)) { [void]$gb.Items.Add($x) }; $gb.SelectedIndex = 0
    $f.Controls.Add($gb)
    [void](Add-Label $f 'Search:' 10 78 50 $false)
    $sb = New-Object Windows.Forms.TextBox; $sb.Location = New-Object Drawing.Point 62, 74; $sb.Width = 250
    $f.Controls.Add($sb)
    $lb = New-Object Windows.Forms.ListBox; $lb.Location = New-Object Drawing.Point 10, 104; $lb.Size = New-Object Drawing.Size 500, 404; $lb.HorizontalScrollbar = $true
    $f.Controls.Add($lb)
    $note = Add-Label $f '' 10 512 500 $false 16   # (16 high: clear of the buttons below)
    $ok = New-Object Windows.Forms.Button; $ok.Text = 'Use this outfit'; $ok.Size = New-Object Drawing.Size 130, 26; $ok.Location = New-Object Drawing.Point 270, 530
    $cancel = New-Object Windows.Forms.Button; $cancel.Text = 'Cancel'; $cancel.Size = New-Object Drawing.Size 100, 26; $cancel.Location = New-Object Drawing.Point 410, 530
    $f.Controls.Add($ok); $f.Controls.Add($cancel)
    $state = @{ Rows = @{}; Gender = $g; Form = $f; List = $lb; Group = $gb; Search = $sb; Note = $note }
    $script:Starter = $state
    $fill = {
        $s = $script:Starter
        $words = @(([string]$s.Search.Text).ToLower() -split '\s+' | Where-Object { $_ })
        $grp = [string]$s.Group.SelectedItem; $all = $grp -eq $Everything
        $s.List.BeginUpdate(); $s.List.Items.Clear(); $s.Rows = @{}; $n = 0
        foreach ($row in $script:KitRows) {
            if ($row.Name -like '*CrewCustom.*') { continue }
            if (-not $all -and $row.Group -ne $grp) { continue }
            $sex = if ($row.Sex) { $row.Sex } else { $row.Gender }
            if ($sex -ne $s.Gender) { continue }
            $hit = $true; foreach ($w in $words) { if (-not $row.Search.Contains($w)) { $hit = $false; break } }
            if (-not $hit) { continue }
            $n++; if ($n -gt 500) { continue }
            $text = if ($all) { $row.Full } else { $row.Label }
            $s.Rows[$text] = $row; [void]$s.List.Items.Add($text)
        }
        $s.List.EndUpdate()
        $s.Note.Text = if ($n -gt 500) { "$n found, showing 500 - pick a group or type a word." } else { "$n found" }
    }
    $script:StarterFill = $fill
    $gb.Add_SelectedIndexChanged({ & $script:StarterFill })
    $sb.Add_TextChanged({ & $script:StarterFill })
    $use = {
        $s = $script:Starter
        $text = [string]$s.List.SelectedItem
        if (-not $text -or -not $s.Rows.ContainsKey($text)) { $s.Note.Text = 'Pick an outfit first.'; return }
        $row = $s.Rows[$text]
        $dz = Get-CurrentDesign
        $o = $null
        if (-not $script:PreviewSvc.Data.OutfitsByName.TryGetValue($row.Name, [ref]$o)) { $s.Note.Text = "That outfit isn't in your game files."; return }
        $used = 0
        $c = [Designs]::FromOutfit($script:PreviewSvc.Data, $o, [char]$dz.Gender, $script:Catalog, [Designs]::ParseSpec($script:DesignSpecs[$dz.Option]), [ref]$used)
        if ($used -eq 0) { $s.Note.Text = "None of that outfit's pieces fit the character maker - try another."; return }
        $script:DesignSpecs[$dz.Option] = [Designs]::FormatSpec($c)
        $s.Form.Close()
        Show-DesignRows
        $script:Output.Text = "$(Get-DesignName $dz) now starts from $($row.Full) ($used pieces). Change anything, then Use my designs + Save and apply."
    }
    $script:StarterUse = $use
    $ok.Add_Click({ & $script:StarterUse })
    $lb.Add_DoubleClick({ & $script:StarterUse })
    $cancel.Add_Click({ $script:Starter.Form.Close() })
    & $fill
    Set-DarkTheme $f
    if ($NoShow) { $f.Opacity = 0; $f.Show($script:Form) } else { [void]$f.ShowDialog($script:Form) }
}

function Open-DesignTab {
    $script:DesignWanted = $true
    if (-not (Initialize-Preview)) { $script:DesignNote.Text = $script:PreviewNote.Text; return }
    if ($script:Catalog) { Show-DesignPreview; return }
    $script:DesignNote.Text = "Reading the game's outfits... the first time takes a few seconds."
    if ($script:PreviewSvc.Data) { Initialize-DesignCatalog } else { $script:PreviewSvc.Warm() }
}

function Initialize-DesignCatalog {
    try {
        $script:Catalog = [Designs]::BuildCatalog($script:PreviewSvc.Data)
        # pieces no fixed outfit wears: draw their pictures now (saved), which also finds the ones that can't be drawn
        $ts = Get-ThumbService
        if ($ts) { foreach ($g in 'M', 'F') { foreach ($l in $script:Catalog.BySlot[[char]$g]) { foreach ($it in $l) { if ($it.Uses -eq 0) { $ts.Want("pre|$g", $it.Key, $it.Models[0], $ThumbSize) } } } } }
        foreach ($row in $script:DesignRows) { $row.Piece.Enabled = $true; $row.Colour.Enabled = $true; $row.Pics.Enabled = $true }
        Show-DesignRows
    } catch { $script:DesignWanted = $false; $script:DesignNote.Text = "Character maker not available: $($_.Exception.Message)" }
}

# the colour list of place $s for the chosen piece; picks $model if it's one of them
function Set-DesignColours($s, $model) {
    $row = $script:DesignRows[$s]
    $it = $row.Items[$row.Piece.SelectedIndex]
    $row.Colour.Items.Clear()
    if (-not $it) { $row.Colour.Enabled = $false; return }
    $row.Colour.Enabled = $true
    $pick = 0
    for ($k = 0; $k -lt $it.Models.Count; $k++) {
        [void]$row.Colour.Items.Add("Colour $($k + 1)")
        if ($model -and $it.Models[$k] -eq $model) { $pick = $k }
    }
    $row.Colour.SelectedIndex = $pick
}

# fill the place rows from the current design's text
function Show-DesignRows {
    if ($script:Picker) { $script:Picker.Form.Close() }   # its pictures belong to the old rows
    $dz = Get-CurrentDesign
    if (-not $dz -or -not $script:Catalog) { return }
    $script:Filling = $true
    try {
        if ($script:NameBoxDesign) { $script:NamingDesign = $true; $script:NameBoxDesign.Text = [string]$script:DesignNames[$dz.Option]; $script:NamingDesign = $false }
        $choices = [Designs]::ParseSpec($script:DesignSpecs[$dz.Option])
        $lists = $script:Catalog.BySlot[[char]$dz.Gender]
        for ($s = 0; $s -lt 12; $s++) {      # (place 13, the weapon holder, never changes)
            $row = $script:DesignRows[$s]
            $row.Piece.BeginUpdate(); $row.Piece.Items.Clear()
            $row.Items = New-Object System.Collections.ArrayList
            if (-not [Designs]::Slots[$s].Required) { [void]$row.Piece.Items.Add('(none)'); [void]$row.Items.Add($null) }
            $c = $choices[$s]; $pick = 0
            foreach ($it in $lists[$s]) {
                if ($script:Thumbs -and -not $script:Thumbs.CanDraw($it.Key) -and -not ($c -and $c.Key -eq $it.Key)) { continue }
                [void]$row.Piece.Items.Add($it.Label); [void]$row.Items.Add($it)
            }
            $row.Piece.EndUpdate()
            if ($c) { for ($k = 0; $k -lt $row.Items.Count; $k++) { if ($row.Items[$k] -and $row.Items[$k].Key -eq $c.Key) { $pick = $k; break } } }
            if ($row.Piece.Items.Count) { $row.Piece.SelectedIndex = $pick }
            Set-DesignColours $s $(if ($c) { $c.Model } else { $null })
        }
    } finally { $script:Filling = $false }
    Update-DesignState
    Show-DesignPreview
}

# the rows -> the design's text
function Get-DesignSpec {
    $choices = New-Object 'Designs+Choice[]' 13
    for ($s = 0; $s -lt 12; $s++) {
        $row = $script:DesignRows[$s]
        if ($row.Piece.SelectedIndex -lt 0) { continue }
        $it = $row.Items[$row.Piece.SelectedIndex]
        if (-not $it) { continue }
        $ch = New-Object Designs+Choice
        $ch.Key = $it.Key
        $ch.Model = $it.Models[[Math]::Max(0, $row.Colour.SelectedIndex)]
        $choices[$s] = $ch
    }
    return [Designs]::FormatSpec($choices)
}

function Update-DesignState {
    $dz = Get-CurrentDesign
    if (-not $dz) { return }
    $custom = $script:DesignSpecs[$dz.Option] -ne $dz.Normal
    $script:DesignState.Text = if ($custom) { 'Changed - Save and apply to use it' } else { 'Normal: a crew militia look' }
}

# a place changed: keep the design's text, redraw
function Set-DesignChanged($s, [bool]$pieceChanged) {
    if ($script:Filling) { return }
    $dz = Get-CurrentDesign
    if (-not $dz -or -not $script:Catalog) { return }
    if ($pieceChanged) { $script:Filling = $true; try { Set-DesignColours $s $null } finally { $script:Filling = $false } }
    $script:DesignSpecs[$dz.Option] = Get-DesignSpec
    Update-DesignState
    Show-DesignPreview
}

function Show-DesignPreview {
    $dz = Get-CurrentDesign
    if (-not $dz -or -not $script:Catalog -or -not $script:PreviewSvc) { return }
    $pieces = New-Object System.Collections.ArrayList
    for ($s = 0; $s -lt 12; $s++) {
        $row = $script:DesignRows[$s]
        if ($row.Piece.SelectedIndex -lt 0) { continue }
        $it = $row.Items[$row.Piece.SelectedIndex]
        if (-not $it) { continue }
        $p = New-Object OutfitData+Piece
        $p.PartKey = $it.Key
        $p.Model = $it.Models[[Math]::Max(0, $row.Colour.SelectedIndex)]
        # hats and face items sit on the head bone, fitted like the game does for that piece
        if ([Designs]::Slots[$s].Pinned -and $it.Donor -and $it.Donor.Bone -ne -1) { $p.Bone = $it.Donor.Bone; $p.Scale = $it.Donor.Scale }
        [void]$pieces.Add($p)
    }
    if (-not $script:PreviewZoom) { $script:PreviewZoom = 1.0 }
    $tag = 'design:{0}|{1}|{2}|{3}' -f (Get-DesignName $dz), $script:DesignSpecs[$dz.Option], $script:DesignYaw, $script:PreviewZoom
    $script:PreviewSvc.Zoom = $script:PreviewZoom
    if ($tag -eq $script:DesignShown) { return }
    $script:PreviewSvc.AskPieces($tag, [OutfitData+Piece[]]$pieces.ToArray(), $script:DesignYaw, $PreviewW, $PreviewH)
    $script:DesignNote.Text = "Drawing $(Get-DesignName $dz)..."
}

# ---------- picture picker: every piece of one place as a picture, like a shop ----------
# Pictures are drawn in the background by ThumbService (tool\preview) and saved in %LOCALAPPDATA%\DedSec Crew\piece
# pictures, so the second time they're instant. Clicking a picture puts that piece on (the main preview follows).
$ThumbSize = 112
$ColourSize = 88
function Get-ThumbService {
    if ($script:Thumbs) { return $script:Thumbs }
    if (-not $script:PreviewSvc -or -not $script:PreviewSvc.Index -or -not $script:PreviewSvc.Data) { return $null }
    $base = $env:LOCALAPPDATA; if (-not $base) { $base = [IO.Path]::GetTempPath() }
    $script:Thumbs = New-Object ThumbService($script:PreviewSvc.Index, $script:PreviewSvc.Data, (Join-Path $base 'DedSec Crew\piece pictures'))
    return $script:Thumbs
}
function New-TileImage($text) {
    $b = New-Object Drawing.Bitmap $ThumbSize, $ThumbSize
    $g = [Drawing.Graphics]::FromImage($b); $g.Clear([Drawing.Color]::FromArgb(44, 48, 58))
    $f = New-Object Drawing.Font('Segoe UI', 9)
    $sf = New-Object Drawing.StringFormat; $sf.Alignment = 'Center'; $sf.LineAlignment = 'Center'
    $g.DrawString($text, $f, [Drawing.Brushes]::Gainsboro, (New-Object Drawing.RectangleF 0, 0, $ThumbSize, $ThumbSize), $sf)
    $g.Dispose(); return $b
}
function Show-PickerTiles {
    $p = $script:Picker
    if (-not $p) { return }
    $words = @(([string]$p.Search.Text).ToLower() -split '\s+' | Where-Object { $_ })
    $row = $script:DesignRows[$p.Slot]
    $p.List.BeginUpdate(); $p.List.Items.Clear()
    for ($k = 0; $k -lt $row.Items.Count; $k++) {
        $it = $row.Items[$k]
        if ($it -and $script:Thumbs -and -not $script:Thumbs.CanDraw($it.Key) -and $k -ne $row.Piece.SelectedIndex) { continue }
        $label = if ($it) { $it.Label } else { '(none)' }
        $hit = $true; foreach ($w in $words) { if (-not $label.ToLower().Contains($w)) { $hit = $false; break } }
        if (-not $hit) { continue }
        $lv = New-Object Windows.Forms.ListViewItem $label
        $lv.Tag = $k
        $lv.ImageKey = if (-not $it) { 'none' } elseif ($p.Images.Images.ContainsKey("k$k")) { "k$k" } else { 'wait' }
        [void]$p.List.Items.Add($lv)
        if ($k -eq $row.Piece.SelectedIndex) { $lv.Selected = $true; $lv.Focused = $true }
    }
    $p.List.EndUpdate()
    if ($p.List.SelectedItems.Count) { $p.List.SelectedItems[0].EnsureVisible() }
}
function Show-ColourTiles($k) {
    $p = $script:Picker
    if (-not $p) { return }
    $row = $script:DesignRows[$p.Slot]
    $it = $row.Items[$k]
    $script:Thumbs.Drop("$($p.Gen)|c|")
    $p.ColourFor = $k
    $p.ColList.BeginUpdate(); $p.ColList.Items.Clear()
    if (-not $it) { $p.ColList.EndUpdate(); $p.ColNote.Text = 'Colours: none for "(none)".'; return }
    for ($i = 0; $i -lt $it.Models.Count; $i++) {
        $lv = New-Object Windows.Forms.ListViewItem ("Colour $($i + 1)")
        $lv.Tag = $i
        $lv.ImageKey = if ($p.ColImages.Images.ContainsKey("c$($k)_$i")) { "c$($k)_$i" } else { 'wait' }
        [void]$p.ColList.Items.Add($lv)
        if ($i -eq $row.Colour.SelectedIndex) { $lv.Selected = $true }
        if (-not $p.ColImages.Images.ContainsKey("c$($k)_$i")) { $script:Thumbs.WantFirst("$($p.Gen)|c|$k|$i", $it.Key, $it.Models[$i], $ColourSize) }
    }
    $p.ColList.EndUpdate()
    $p.ColNote.Text = "Colours and prints of $($it.Label): $($it.Models.Count). Click one to use it."
    if ($p.ColList.SelectedItems.Count) { $p.ColList.SelectedItems[0].EnsureVisible() }
}
function Add-PickerImage($list, $key, $file) {
    if ($list.Images.ContainsKey($key)) { return }
    if (-not $file) { $list.Images.Add($key, (New-TileImage 'no picture')); return }
    try { $bytes = [IO.File]::ReadAllBytes($file); $list.Images.Add($key, [Drawing.Image]::FromStream((New-Object IO.MemoryStream(, $bytes)))) }
    catch { $list.Images.Add($key, (New-TileImage 'no picture')) }
}
function Open-PiecePicker($s) {
    $ts = Get-ThumbService
    if (-not $ts -or -not $script:Catalog) { $script:DesignNote.Text = 'The pieces are still loading - try again in a moment.'; return }
    if ($script:Picker) { $script:Picker.Form.Close() }
    $row = $script:DesignRows[$s]
    $zi = if (@(1, 2, 3, 9, 10) -contains $s) { 2 } elseif (@(4, 5) -contains $s) { 1 } else { 0 }
    if ($script:ZoomBoxes -and $script:ZoomBoxes[0].SelectedIndex -ne $zi) { Set-Zoom $zi }
    $f = New-Object Windows.Forms.Form
    $f.Text = "Pick: $($DesignLabels[$s]) ($(Get-DesignName (Get-CurrentDesign)))"
    $f.ClientSize = New-Object Drawing.Size 820, 760
    $f.StartPosition = 'CenterParent'
    $f.MinimizeBox = $false
    $f.Owner = $script:Form
    $f.KeyPreview = $true
    [void](Add-Label $f 'Search:' 10 14 50 $false)
    $sb = New-Object Windows.Forms.TextBox
    $sb.Location = New-Object Drawing.Point 62, 10; $sb.Width = 220
    $f.Controls.Add($sb)
    [void](Add-Label $f 'Click a picture to wear it (the preview in the main window follows). Double-click to wear it and close.' 296 14 520 $false)
    $il = New-Object Windows.Forms.ImageList
    $il.ImageSize = New-Object Drawing.Size $ThumbSize, $ThumbSize
    $il.ColorDepth = 'Depth32Bit'
    $il.Images.Add('wait', (New-TileImage 'drawing...'))
    $il.Images.Add('none', (New-TileImage '(none)'))
    $lvw = New-Object Windows.Forms.ListView
    $lvw.Location = New-Object Drawing.Point 10, 40
    $lvw.Size = New-Object Drawing.Size 800, 410
    $lvw.Anchor = 'Top, Bottom, Left, Right'
    $lvw.View = 'LargeIcon'; $lvw.LargeImageList = $il; $lvw.MultiSelect = $false; $lvw.HideSelection = $false
    $f.Controls.Add($lvw)
    # colours and prints of the selected piece
    $cnote = Add-Label $f 'Click a piece to see its colours here.' 10 458 800 $true
    $cnote.Anchor = 'Bottom, Left, Right'
    $cil = New-Object Windows.Forms.ImageList
    $cil.ImageSize = New-Object Drawing.Size $ColourSize, $ColourSize
    $cil.ColorDepth = 'Depth32Bit'
    $cil.Images.Add('wait', (New-TileImage '...'))
    $clv = New-Object Windows.Forms.ListView
    $clv.Location = New-Object Drawing.Point 10, 480
    $clv.Size = New-Object Drawing.Size 800, 236
    $clv.Anchor = 'Bottom, Left, Right'
    $clv.View = 'LargeIcon'; $clv.LargeImageList = $cil; $clv.MultiSelect = $false; $clv.HideSelection = $false
    $f.Controls.Add($clv)
    $status = Add-Label $f '' 10 728 600 $false
    $status.Anchor = 'Bottom, Left'
    $close = New-Object Windows.Forms.Button
    $close.Text = 'Close'; $close.Size = New-Object Drawing.Size 100, 26; $close.Location = New-Object Drawing.Point 710, 726; $close.Anchor = 'Bottom, Right'
    $close.Add_Click({ $script:Picker.Form.Close() })
    $f.Controls.Add($close)
    $timer = New-Object Windows.Forms.Timer
    $timer.Interval = 100
    $script:Picker = [pscustomobject]@{ Form = $f; List = $lvw; Images = $il; ColList = $clv; ColImages = $cil; ColNote = $cnote; ColourFor = -1
                                        Slot = $s; Search = $sb; Timer = $timer; Status = $status; Asked = 0; Got = 0; Gen = [guid]::NewGuid().ToString('N') }
    $ts.Clear()
    # ask for every piece's picture, in list order (the top ones come first)
    for ($k = 0; $k -lt $row.Items.Count; $k++) {
        $it = $row.Items[$k]
        if (-not $it) { continue }
        $ts.Want("$($script:Picker.Gen)|$k", $it.Key, $it.Models[0], $ThumbSize)
        $script:Picker.Asked++
    }
    $timer.Add_Tick({
        $p = $script:Picker
        if (-not $p) { return }
        $id = $null; $file = $null; $n = 0
        while ($n -lt 40 -and $script:Thumbs.TryGet([ref]$id, [ref]$file)) {
            $n++
            $parts = $id -split '\|'
            if ($parts[0] -ne $p.Gen) { continue }
            if ($parts[1] -eq 'c') {
                $k = [int]$parts[2]; $i = [int]$parts[3]
                Add-PickerImage $p.ColImages "c$($k)_$i" $file
                if ($p.ColourFor -eq $k) { foreach ($lv in $p.ColList.Items) { if ($lv.Tag -eq $i) { $lv.ImageKey = "c$($k)_$i" } } }
                continue
            }
            $p.Got++
            $k = [int]$parts[1]
            Add-PickerImage $p.Images "k$k" $file
            foreach ($lv in $p.List.Items) { if ($lv.Tag -eq $k) { $lv.ImageKey = "k$k" } }
        }
        $p.Status.Text = if ($p.Got -lt $p.Asked) { "Drawing pictures: $($p.Got) of $($p.Asked) (saved for next time)" } else { "$($p.Asked) pieces" }
    })
    $lvw.Add_ItemSelectionChanged({ param($sender, $e)
        if (-not $e.IsSelected) { return }
        $k = [int]$e.Item.Tag
        $r = $script:DesignRows[$script:Picker.Slot]
        if ($r.Piece.SelectedIndex -ne $k) { $r.Piece.SelectedIndex = $k }
        if ($script:Picker.ColourFor -ne $k) { Show-ColourTiles $k }
    })
    $clv.Add_ItemSelectionChanged({ param($sender, $e)
        if (-not $e.IsSelected) { return }
        $i = [int]$e.Item.Tag
        $r = $script:DesignRows[$script:Picker.Slot]
        if ($r.Colour.Enabled -and $i -lt $r.Colour.Items.Count -and $r.Colour.SelectedIndex -ne $i) { $r.Colour.SelectedIndex = $i }
    })
    $lvw.Add_ItemActivate({ $script:Picker.Form.Close() })
    $clv.Add_ItemActivate({ $script:Picker.Form.Close() })
    $sb.Add_TextChanged({ Show-PickerTiles })
    $f.Add_KeyDown({ param($sender, $e) if ($e.KeyCode -eq 'Escape') { $script:Picker.Form.Close() } })
    $f.Add_FormClosed({ if ($script:Picker) { $script:Picker.Timer.Stop(); $script:Picker.Timer.Dispose(); $script:Picker.Images.Dispose(); $script:Picker.ColImages.Dispose() }; if ($script:Thumbs) { $script:Thumbs.Clear() }; $script:Picker = $null })
    Show-PickerTiles
    if ($row.Piece.SelectedIndex -ge 0) { Show-ColourTiles $row.Piece.SelectedIndex }
    $timer.Start()
    Set-DarkTheme $f
    if ($NoShow) { $f.Opacity = 0 }
    $f.Show($script:Form)
}

# ---------- Outfits tab: the results as pictures (whole outfits, top half) ----------
function Open-OutfitPictures {
    if (-not (Initialize-Preview)) { return }
    $ts = Get-ThumbService
    if (-not $ts) { $script:ResultNote.Text = 'The preview is still loading - try again in a moment.'; return }
    if ($script:OPicker) { $script:OPicker.Form.Close() }
    $items = @($script:ResultBox.Items | ForEach-Object { [string]$_ })
    if (-not $items.Count) { $script:ResultNote.Text = 'Nothing to show - pick a group or type a word first.'; return }
    $f = New-Object Windows.Forms.Form
    $f.Text = "Outfits as pictures: $([string]$script:GroupBox.SelectedItem) ($($items.Count))"
    $f.ClientSize = New-Object Drawing.Size 820, 640
    $f.StartPosition = 'CenterParent'; $f.MinimizeBox = $false; $f.Owner = $script:Form; $f.KeyPreview = $true
    [void](Add-Label $f "Click a picture to see it in the preview. Double-click to add it to the men's or women's list (for whoever you're dressing)." 10 12 800 $false)
    $il = New-Object Windows.Forms.ImageList
    $il.ImageSize = New-Object Drawing.Size $ThumbSize, $ThumbSize; $il.ColorDepth = 'Depth32Bit'
    $il.Images.Add('wait', (New-TileImage 'drawing...'))
    $lvw = New-Object Windows.Forms.ListView
    $lvw.Location = New-Object Drawing.Point 10, 36; $lvw.Size = New-Object Drawing.Size 800, 562; $lvw.Anchor = 'Top, Bottom, Left, Right'
    $lvw.View = 'LargeIcon'; $lvw.LargeImageList = $il; $lvw.MultiSelect = $false; $lvw.HideSelection = $false
    $f.Controls.Add($lvw)
    $status = Add-Label $f '' 10 610 600 $false; $status.Anchor = 'Bottom, Left'
    $close = New-Object Windows.Forms.Button; $close.Text = 'Close'; $close.Size = New-Object Drawing.Size 100, 26; $close.Location = New-Object Drawing.Point 710, 606; $close.Anchor = 'Bottom, Right'
    $close.Add_Click({ $script:OPicker.Form.Close() }); $f.Controls.Add($close)
    $timer = New-Object Windows.Forms.Timer; $timer.Interval = 100
    $script:OPicker = [pscustomobject]@{ Form = $f; List = $lvw; Images = $il; Timer = $timer; Status = $status; Asked = 0; Got = 0; Gen = [guid]::NewGuid().ToString('N') }
    $ts.Clear()
    for ($i = 0; $i -lt $items.Count; $i++) {
        $row = $script:ShownRows[$items[$i]]
        $lv = New-Object Windows.Forms.ListViewItem $items[$i]; $lv.Tag = $i; $lv.ImageKey = 'wait'
        [void]$lvw.Items.Add($lv)
        if ($row) { $ts.WantOutfit("$($script:OPicker.Gen)|o|$i", $row.Name, $ThumbSize); $script:OPicker.Asked++ }
    }
    $timer.Add_Tick({
        $p = $script:OPicker; if (-not $p) { return }
        $id = $null; $file = $null; $n = 0
        while ($n -lt 40 -and $script:Thumbs.TryGet([ref]$id, [ref]$file)) {
            $n++
            $parts = $id -split '\|'
            if ($parts[0] -ne $p.Gen -or $parts[1] -ne 'o') { continue }
            $p.Got++
            $i = [int]$parts[2]
            Add-PickerImage $p.Images "o$i" $file
            if ($i -lt $p.List.Items.Count) { $p.List.Items[$i].ImageKey = "o$i" }
        }
        $p.Status.Text = if ($p.Got -lt $p.Asked) { "Drawing pictures: $($p.Got) of $($p.Asked) (saved for next time)" } else { "$($p.Asked) outfits" }
    })
    $lvw.Add_ItemSelectionChanged({ param($sender, $e)
        if (-not $e.IsSelected) { return }
        $text = $e.Item.Text
        $k = $script:ResultBox.Items.IndexOf($text)
        if ($k -ge 0 -and $script:ResultBox.SelectedIndex -ne $k) { $script:ResultBox.SelectedIndex = $k }
    })
    $lvw.Add_ItemActivate({
        $text = $script:OPicker.List.SelectedItems[0].Text
        $row = $script:ShownRows[$text]; if (-not $row) { return }
        $sex = if ($row.Sex) { $row.Sex } elseif ($row.Gender) { $row.Gender } else { 'M' }
        Add-Outfit $sex
        $script:OPicker.Status.Text = "Added to the $(if ($sex -eq 'F') { "women's" } else { "men's" }) list: $text"
    })
    $f.Add_KeyDown({ param($sender, $e) if ($e.KeyCode -eq 'Escape') { $script:OPicker.Form.Close() } })
    $f.Add_FormClosed({ if ($script:OPicker) { $script:OPicker.Timer.Stop(); $script:OPicker.Timer.Dispose(); $script:OPicker.Images.Dispose() }; if ($script:Thumbs) { $script:Thumbs.Clear() }; $script:OPicker = $null })
    $timer.Start()
    Set-DarkTheme $f
    if ($NoShow) { $f.Opacity = 0 }
    $f.Show($script:Form)
}

# put the designs you changed into the Outfits tab's lists, so the crew wear them
function Use-Designs {
    $men = @(); $women = @()
    foreach ($dz in $script:Edition.Designs) {
        if ($script:DesignSpecs[$dz.Option] -eq $dz.Normal) { continue }
        $row = $script:KitByName[$dz.Kit]
        if (-not $row) { continue }
        if ($dz.Gender -eq 'M') { $men += $row.Full } else { $women += $row.Full }
    }
    if (-not $men.Count -and -not $women.Count) { $script:Output.Text = 'Change a design first: the crew only wear designs you changed.'; return }
    $crew = ($script:WhoCurrent -eq '580s')
    if ($men.Count) { $script:MenBox.Items.Clear(); foreach ($m in $men) { [void]$script:MenBox.Items.Add($m) } }
    if ($women.Count -and $script:WomenBox.Enabled) { $script:WomenBox.Items.Clear(); foreach ($w in $women) { [void]$script:WomenBox.Items.Add($w) } }
    if ($crew) { $script:PackBox.SelectedItem = $Choice }
    $who = if ($script:WhoBox) { [string]$script:WhoBox.SelectedItem } else { $CrewWho }
    $script:Output.Text = "Your designs are in the Outfits tab's lists for $who ($($men.Count) men's, $($women.Count) women's). Press Save and apply."
}

# ---------- who the Outfits tab dresses: your crew (580s) or another faction ----------
function Get-FullNames($text) {
    $out = @()
    if (-not $text -or $text -eq $NormalWord) { return $out }
    foreach ($n in ($text -split ',')) { if ($script:KitByName.ContainsKey($n)) { $out += $script:KitByName[$n].Full } }
    return $out
}
function Get-MixNames($items) {
    if (-not $items -or @($items).Count -eq 0) { return $NormalWord }
    return ((@($items) | ForEach-Object { $script:KitByFull[[string]$_].Name }) -join ',')
}
function Save-WhoMix {
    if (-not $script:FactionMix) { return }
    $s = $script:FactionMix[$script:WhoCurrent]
    $s['male'] = @($script:MenBox.Items | ForEach-Object { [string]$_ })
    $s['female'] = @($script:WomenBox.Items | ForEach-Object { [string]$_ })
}
function Test-WhoHasWomen($id) {
    if ($id -eq '580s') { return $true }
    return [bool]($script:FactionOutfitOpts | Where-Object { $_.Faction -eq $id -and $_.Gender -eq 'female' } | Select-Object -First 1)
}
function Show-WhoMix {
    $id = $script:WhoCurrent
    $s = $script:FactionMix[$id]
    $script:MenBox.Items.Clear(); foreach ($m in $s['male']) { [void]$script:MenBox.Items.Add($m) }
    $script:WomenBox.Items.Clear(); foreach ($w in $s['female']) { [void]$script:WomenBox.Items.Add($w) }
    $crew = ($id -eq '580s')
    $script:PackBox.Enabled = $crew
    $script:WomenBox.Enabled = Test-WhoHasWomen $id
    if ($crew) { $script:WhoNote.Text = '' }
    elseif (-not $script:WomenBox.Enabled) { $script:WhoNote.Text = 'Empty lists = their own gear. They have no women in the game.' }
    else { $script:WhoNote.Text = 'Empty lists = their own gear.' }
}
function Switch-Who {
    if ($script:Building -or -not $script:WhoBox) { return }
    Save-WhoMix
    $script:WhoCurrent = $script:WhoIds[$script:WhoBox.SelectedIndex]
    Show-WhoMix
}


# the results list: the chosen group (or everything), men / women, and the optional search words.
# Inside a group it shows the short name ("Armoured gunman, woman 12"); for Everything, group + name.
function Update-Results {
    $words = @(([string]$script:SearchBox.Text).ToLower() -split '\s+' | Where-Object { $_ } | ForEach-Object {
        if ($_ -match '^cops?$') { 'police' } elseif ($_ -match '^580s?$') { 'ghostridaz' } elseif ($_ -match '^tezcas?$') { 't13' } else { $_ }
    })
    $group = [string]$script:GroupBox.SelectedItem
    $all = (-not $group) -or $group -eq $Everything
    $sex = switch ($script:SexBox.SelectedIndex) { 1 { 'M' } 2 { 'F' } default { '' } }
    $box = $script:ResultBox
    $box.BeginUpdate()
    $box.Items.Clear()
    $script:ShownRows = @{}
    $count = 0
    foreach ($row in $script:KitRows) {
        if (-not $all -and $row.Group -ne $group) { continue }
        if ($sex -and $row.Sex -ne $sex) { continue }
        $hit = $true
        foreach ($w in $words) { if (-not $row.Search.Contains($w)) { $hit = $false; break } }
        if (-not $hit) { continue }
        $count++
        if ($count -le 400) {
            $text = if ($all) { $row.Full } else { $row.Label }
            $script:ShownRows[$text] = $row
            [void]$box.Items.Add($text)
        }
    }
    $box.EndUpdate()
    $script:ResultNote.Text = if ($count -gt 400) { "$count found, showing the first 400. Pick a group or type a word to narrow it down." } else { "$count found" }
}

function Add-Outfit($gender) {
    $text = [string]$script:ResultBox.SelectedItem
    if (-not $text -or -not $script:ShownRows.ContainsKey($text)) { return }
    $row = $script:ShownRows[$text]
    $list = if ($gender -eq 'M') { $script:MenBox } else { $script:WomenBox }
    if (-not $list.Enabled) { $script:ResultNote.Text = 'This faction has no women in the game.'; return }
    $wrong = if ($gender -eq 'M') { 'F' } else { 'M' }
    if ($row.Sex -eq $wrong -or ((-not $row.Sex) -and $row.Gender -eq $wrong)) {
        $script:ResultNote.Text = if ($gender -eq 'M') { "That's a women's outfit." } else { "That's a men's outfit." }
        return
    }
    if ($list.Items.Contains($row.Full)) { return }
    if ($list.Items.Count -ge $MixMax) { $script:ResultNote.Text = "That list is full: up to $MixMax outfits."; return }
    [void]$list.Items.Add($row.Full)
    if ($script:WhoCurrent -eq '580s') { $script:PackBox.SelectedItem = $Choice }
}

function Get-MixValue($list) {
    if ($list.Items.Count -eq 0) { return $NormalWord }
    $names = @()
    foreach ($i in $list.Items) { $names += $script:KitByFull[[string]$i].Name }
    return ($names -join ',')
}

function Set-MixList($list, $text) {
    $list.Items.Clear()
    if (-not $text -or $text -eq $NormalWord) { return }
    foreach ($n in ($text -split ',')) {
        if ($script:KitByName.ContainsKey($n)) { [void]$list.Items.Add($script:KitByName[$n].Full) }
    }
}

# ---------- the window's values ----------
function Get-FormValues {
    $v = @{}
    $v['crew_name'] = $script:NameBox.Text.Trim()
    $v['crew_member_name'] = $script:MemberBox.Text.Trim()
    foreach ($k in $script:Plain.Keys) { $v[$k] = Get-PlainValue $script:Plain[$k] }
    foreach ($k in $script:HealthBoxes.Keys) {
        $box = $script:HealthBoxes[$k]
        $v[$k] = [int]$box.Value
    }
    foreach ($k in $script:GunBoxes.Keys) {
        $box = $script:GunBoxes[$k]
        $v[$k] = $box.Tag[$box.SelectedIndex]
    }
    Save-WhoMix
    $pick = [string]$script:PackBox.SelectedItem
    if ($pick -eq $Choice) {
        $v['patch_outfit_pack'] = $NormalWord
        if ($script:FactionMix) {
            $v['patch_outfit_male'] = Get-MixNames $script:FactionMix['580s']['male']
            $v['patch_outfit_female'] = Get-MixNames $script:FactionMix['580s']['female']
        } else {
            $v['patch_outfit_male'] = Get-MixValue $script:MenBox
            $v['patch_outfit_female'] = Get-MixValue $script:WomenBox
        }
    } else {
        $pack = $script:PackList | Where-Object { $_.Label -eq $pick } | Select-Object -First 1
        $v['patch_outfit_pack'] = if ($pack) { $pack.Id } else { $NormalWord }
        $v['patch_outfit_male'] = $NormalWord
        $v['patch_outfit_female'] = $NormalWord
    }
    foreach ($dz in $script:Edition.Designs) {
        $spec = $script:DesignSpecs[$dz.Option]
        $v[$dz.Option] = if (-not $spec -or $spec -eq $dz.Normal) { $NormalWord } else { $spec }
    }
    foreach ($k in $script:FactionBoxes.Keys) { $v[$k] = if ($script:FactionBoxes[$k].Checked) { 'on' } else { 'off' } }
    if ($script:Edition.FProfs.Count) { $v[$AllyNameOption] = if ($script:AllyNameBox.Checked) { 'on' } else { 'off' } }
    if ($script:StatsBoxes.Count) { $v[$AllyStatsOption] = if ($script:StatsBoxes[0].Checked) { 'on' } else { 'off' } }
    foreach ($k in $script:CarBoxes.Keys) { $cb2 = $script:CarBoxes[$k]; $v["patch_car_$k"] = $cb2.Tag[[Math]::Max(0, $cb2.SelectedIndex)] }
    foreach ($dz in $script:Edition.Designs) { $nm = if ($script:DesignNames) { [string]$script:DesignNames[$dz.Option] } else { '' }; $v[(Get-NameOption $dz)] = if ($nm) { $nm } else { $NormalWord } }
    foreach ($opt in $script:FactionOutfitOpts) { $v[$opt.Name] = Get-MixNames $script:FactionMix[$opt.Faction][$opt.Gender] }
    if ($script:KeyBoxes) { foreach ($k in $script:KeyBoxes.Keys) { $cb = $script:KeyBoxes[$k]; if ($cb.Enabled -and $cb.SelectedIndex -ge 0) { $v[$k] = $KeyList[$cb.SelectedIndex] } } }
    # faction editor
    if ($script:FNameBoxes) { foreach ($fid in $script:FNameBoxes.Keys) { $t = $script:FNameBoxes[$fid].Text.Trim(); $v["patch_fname_$fid"] = if ($t) { $t } else { $NormalWord } } }
    if ($script:FHealthBoxes) { foreach ($k in $script:FHealthBoxes.Keys) { $b = $script:FHealthBoxes[$k]; $v[$k] = if ([Math]::Abs([double]$b.Value - [double]$b.Tag) -lt 0.5) { $NormalWord } else { [int]$b.Value } } }
    if ($script:FGunBoxes) { foreach ($k in $script:FGunBoxes.Keys) { $c = $script:FGunBoxes[$k]; $v[$k] = $c.Tag[[Math]::Max(0, $c.SelectedIndex)] } }
    # 2.0: symbols, pop-up names, patrols
    if ($script:SymbolBoxes) { foreach ($fid in $script:SymbolBoxes.Keys) { $v["patch_symbol_$fid"] = $script:SymbolBoxes[$fid].Id } }
    if ($script:PopupBoxes) { foreach ($fid in $script:PopupBoxes.Keys) { $t = $script:PopupBoxes[$fid].Text.Trim(); $v["patch_popup_$fid"] = if ($t) { $t } else { $NormalWord } } }
    if ($script:PatrolBoxes) { foreach ($rg in $script:PatrolBoxes.Keys) { $pc = $script:PatrolBoxes[$rg]; $v["patch_patrol_$rg"] = $pc.Tag[[Math]::Max(0, $pc.SelectedIndex)] } }
    return $v
}

function Test-Name($text) {
    if (-not $text) { return "The crew name can't be empty." }
    if ($text.Length -gt $NameMax) { return "Names can be up to $NameMax letters." }
    if ($text -match '[^\x20-\x7E]') { return "Names can only use plain English letters, numbers and common symbols." }
    return $null
}

function Set-Busy($busy) {
    $script:ApplyButton.Enabled = -not $busy
    $script:NormalButton.Enabled = -not $busy
}

# designs you changed that nobody is set to wear (no outfit list has them)
function Get-UnwornDesigns {
    $out = @()
    Save-WhoMix
    foreach ($dz in $script:Edition.Designs) {
        $spec = $script:DesignSpecs[$dz.Option]
        if (-not $spec -or $spec -eq $dz.Normal) { continue }
        $row = $script:KitByName[$dz.Kit]; if (-not $row) { continue }
        $worn = $false
        if ($script:FactionMix) { foreach ($id in $script:FactionMix.Keys) { foreach ($g in 'male', 'female') { if (@($script:FactionMix[$id][$g]) -contains $row.Full) { $worn = $true } } } }
        else { if ($script:MenBox.Items.Contains($row.Full) -or $script:WomenBox.Items.Contains($row.Full)) { $worn = $true } }
        if (-not $worn) { $out += $dz }
    }
    return $out
}

function Start-Apply {
    # a changed design nobody wears changes nothing in game: offer to put it on the crew (= Use my designs)
    $unworn = @(Get-UnwornDesigns)
    if ($unworn.Count -and -not $NoShow -and -not $Shots) {
        $names = ($unworn | ForEach-Object { Get-DesignName $_ }) -join ', '
        $ans = [Windows.Forms.MessageBox]::Show("You changed $names, but nobody is set to wear them yet, so you won't see them in game.`n`nPut your changed designs on your crew now? (Same as the Use my designs button.)", 'DedSec Crew settings', 'YesNoCancel', 'Question')
        if ($ans -eq 'Cancel') { return }
        if ($ans -eq 'Yes') {
            if ($script:WhoBox -and $script:WhoBox.SelectedIndex -ne 0) { $script:WhoBox.SelectedIndex = 0 }
            Use-Designs
        }
    }
    $v = Get-FormValues
    foreach ($t in @($v['crew_name'], $v['crew_member_name'])) {
        $bad = Test-Name $t
        if ($bad) { $script:Output.Text = $bad; $script:Tabs.SelectedIndex = 0; return }
    }
    foreach ($fid in @($script:FNameBoxes.Keys)) {
        $bad = Test-FName $script:FNameBoxes[$fid].Text.Trim()
        if ($bad) { $script:Output.Text = "$bad ($fid)"; $script:Tabs.SelectedTab = $script:FactionsPage; $script:FactionList.SelectedIndex = [array]::IndexOf($script:FactionIds, $fid); return }
    }
    foreach ($fid in @($script:PopupBoxes.Keys)) {
        $bad = Test-PopupName $script:PopupBoxes[$fid].Text.Trim()
        if ($bad) { $script:Output.Text = "$bad ($fid)"; $script:Tabs.SelectedTab = $script:FactionsPage; $script:FactionList.SelectedIndex = [array]::IndexOf($script:FactionIds, $fid); return }
    }
    # what changes since the last save, to check before it goes into the game
    $changes = @(Get-ChangeLines $script:StartValues $v)
    if ($changes.Count -and -not $NoShow -and -not $Shots) {
        if (-not (Confirm-Changes $changes)) { $script:Output.Text = 'Nothing was saved. Change what you like, then press Save and apply.'; return }
    }
    Save-Values $script:SettingsPath $v
    $script:StartValues = $v
    Set-Busy $true
    $script:Output.Text = 'Saving and applying... this can take about 15 seconds.'
    $script:LogPath = [IO.Path]::GetTempFileName()
    $psi = New-Object Diagnostics.ProcessStartInfo 'powershell.exe'
    $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$Engine`" -GamePath `"$($script:Game)`" -Auto -Elevated -LogFile `"$($script:LogPath)`""
    $psi.UseShellExecute = $false
    $psi.CreateNoWindow = $true
    $script:Job = [Diagnostics.Process]::Start($psi)
    $script:Timer.Start()
}

function Finish-Apply {
    if (-not $script:Job.HasExited) { return }
    $script:Timer.Stop()
    $lines = @(Get-Content -LiteralPath $script:LogPath -Encoding UTF8 -ErrorAction SilentlyContinue)
    Remove-Item -LiteralPath $script:LogPath -Force -ErrorAction SilentlyContinue
    $script:LastApply = $lines   # (for the bug report info)
    $script:Output.Lines = [string[]]$lines
    $script:Output.SelectionStart = $script:Output.Text.Length
    $script:Output.ScrollToCaret()
    Set-Busy $false
}

function Set-AllNormal {
    $script:NameBox.Text = $NormalName
    $script:MemberBox.Text = $NormalMember
    $script:MemberTouched = $false
    foreach ($k in $script:Plain.Keys) { Set-PlainNormal $script:Plain[$k] }
    foreach ($k in $script:HealthBoxes.Keys) { $script:HealthBoxes[$k].Value = $script:HealthBoxes[$k].Tag }
    foreach ($k in $script:GunBoxes.Keys) { $script:GunBoxes[$k].SelectedIndex = 0 }
    $script:PackBox.SelectedIndex = 0
    $script:MenBox.Items.Clear()
    $script:WomenBox.Items.Clear()
    foreach ($k in $script:FactionBoxes.Keys) { $script:FactionBoxes[$k].Checked = [bool]$script:FactionBoxes[$k].Tag }
    $script:AllyNameBox.Checked = $true
    Set-StatsBoxes $false
    foreach ($k in $script:CarBoxes.Keys) { $script:CarBoxes[$k].SelectedIndex = 0 }
    if ($script:FactionMix) {
        foreach ($id in @($script:FactionMix.Keys)) { $script:FactionMix[$id] = @{ male = @(); female = @() } }
        if ($script:WhoBox) { $script:WhoBox.SelectedIndex = 0 }
        $script:WhoCurrent = '580s'; Show-WhoMix
    }
    foreach ($dz in $script:Edition.Designs) { $script:DesignSpecs[$dz.Option] = $dz.Normal }
    Show-DesignRows
    if ($script:KeyBoxes) {
        foreach ($opt in $KeyOptions) { $cb = $script:KeyBoxes[$opt.Name]; if ($cb -and $cb.Enabled) { $cb.SelectedIndex = [array]::IndexOf($KeyList, (Get-KeyNormal $opt $script:Edition)) } }
        Update-KeyNotes
    }
    Set-FactionEditorValues @{}
    Update-FactionList
    $script:Output.Text = 'Everything is back to normal here (your resolution stays). Press Save and apply to use it.'
}

# ---------- your faction: one faction, presets, save / load ----------
# Health and weapons tab: "factions you tick use these too" (one box now; the code still keeps any number of boxes in step)
function Add-StatsBox($page, $y) {
    $cb = New-Object Windows.Forms.CheckBox
    $cb.Text = 'Factions you tick use these too'
    $cb.Location = New-Object Drawing.Point 16, $y
    $cb.Size = New-Object Drawing.Size 840, 24
    $cb.Checked = $script:StatsStart
    Set-Tip $cb 'On: the health and weapons you changed here also go to the same types in every faction you tick on the Factions tab: gunmen to gunmen, enforcers to enforcers. Their Elite units keep their own. Off: they keep their own.'
    $cb.Add_CheckedChanged({ param($s, $e)
        if ($script:SyncingStats) { return }
        $script:SyncingStats = $true
        foreach ($o in $script:StatsBoxes) { if ($o -ne $s) { $o.Checked = $s.Checked } }
        $script:SyncingStats = $false
    })
    $page.Controls.Add($cb)
    $script:StatsBoxes += $cb
}
function Set-StatsBoxes($on) {
    $script:SyncingStats = $true
    foreach ($o in $script:StatsBoxes) { $o.Checked = [bool]$on }
    $script:SyncingStats = $false
}

# settings_data\presets.txt: preset <id> <label> / kind <id> full|looks|gameplay / note <id> <text> / set <id> <setting> = <value>
function Get-Presets {
    $list = New-Object System.Collections.ArrayList
    $by = @{}
    $file = Join-Path $DataDir 'presets.txt'
    if (-not (Test-Path -LiteralPath $file)) { return ,$list }
    foreach ($l in Get-Content -LiteralPath $file -Encoding UTF8) {
        if ($l -match '^preset (\S+) (.+)$') { $p = [pscustomobject]@{ Id = $matches[1]; Label = $matches[2].Trim(); Kind = 'full'; Note = ''; Picture = ''; Values = @{} }; $by[$p.Id] = $p; [void]$list.Add($p) }
        elseif ($l -match '^kind (\S+) (full|looks|gameplay)\s*$' -and $by[$matches[1]]) { $by[$matches[1]].Kind = $matches[2] }
        elseif ($l -match '^note (\S+) (.+)$' -and $by[$matches[1]]) { $by[$matches[1]].Note = $matches[2].Trim() }
        elseif ($l -match '^picture (\S+) (\S+)$' -and $by[$matches[1]]) { $by[$matches[1]].Picture = $matches[2].Trim() }
        elseif ($l -match '^set (\S+) ([a-z0-9_]+) = (.+)$' -and $by[$matches[1]]) { $by[$matches[1]].Values[$matches[2]] = $matches[3].Trim() }
    }
    return ,$list
}

# "pack:<pack id>" in an outfit list = that pack's outfits (men's or women's, up to 10)
function Resolve-PackLists($v) {
    foreach ($k in @($v.Keys)) {
        $t = ([string]$v[$k]).Trim()
        if ($k -notlike 'patch_outfit_*' -or $t -notlike 'pack:*') { continue }
        $pk = $script:PackList | Where-Object { $_.Id -eq $t.Substring(5).ToLower() } | Select-Object -First 1
        $kits = @()
        if ($pk) { $kits = if ($k -like '*_female') { @($pk.Female) } else { @($pk.Male) } }
        $v[$k] = if ($kits.Count) { (@($kits | Select-Object -First $MixMax)) -join ',' } else { $NormalWord }
    }
}

# which settings make up "your faction" (the faction file)
$FactionFileKeys = '^(crew_name|crew_member_name|patch_(faction|car|outfit|design|designname|health|gun|allies|fname|fhealth|fgun|symbol|popup|patrol)_[a-z0-9_]+)$'
$DesignSpecRx = '^(-|[0-9A-F]{16}:[0-9A-F]{16})(;(-|[0-9A-F]{16}:[0-9A-F]{16})){12}$'   # 13 places (13 = weapon holder)

# puts a whole faction into the window: names, allies, cars, outfits, designs, health, weapons. A setting that's
# missing or wrong goes to normal. Nothing is saved until Save and apply.
function Set-FactionValues($v) {
    Resolve-PackLists $v
    $ed = $script:Edition
    $script:Building = $true
    try {
        $nm = ([string]$v['crew_name']).Trim(); if (-not $nm -or $nm -eq $NormalWord -or (Test-Name $nm)) { $nm = $NormalName }
        $mb = ([string]$v['crew_member_name']).Trim(); if (-not $mb -or $mb -eq $NormalWord -or (Test-Name $mb)) { $mb = "$nm Member" }
        $script:MemberTouched = $true
        $script:NameBox.Text = $nm; $script:MemberBox.Text = $mb
        $script:MemberTouched = ($mb -cne "$nm Member")
        foreach ($k in $script:FactionBoxes.Keys) {
            $s = ([string]$v[$k]).Trim().ToLower()
            $script:FactionBoxes[$k].Checked = if ($s -and $s -ne $NormalWord) { Test-On $s } else { [bool]$script:FactionBoxes[$k].Tag }
        }
        foreach ($k in $script:CarBoxes.Keys) { $cb = $script:CarBoxes[$k]; $cb.SelectedIndex = [Math]::Max(0, [array]::IndexOf($cb.Tag, ([string]$v["patch_car_$k"]).Trim().ToLower())) }
        $s = ([string]$v[$AllyNameOption]).Trim().ToLower(); $script:AllyNameBox.Checked = if ($s -and $s -ne $NormalWord) { Test-On $s } else { $true }
        $s = ([string]$v[$AllyStatsOption]).Trim().ToLower(); Set-StatsBoxes ($s -and $s -ne $NormalWord -and (Test-On $s))
        foreach ($k in $script:HealthBoxes.Keys) {
            $b = $script:HealthBoxes[$k]; $n = 0.0
            $ok = [double]::TryParse(([string]$v[$k]).Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)
            $b.Value = if ($ok -and $n -ge $HealthLow -and $n -le $HealthHigh) { [decimal][int]$n } else { [decimal]$b.Tag }
        }
        foreach ($k in $script:GunBoxes.Keys) { $c = $script:GunBoxes[$k]; $c.SelectedIndex = [Math]::Max(0, $c.Tag.IndexOf(([string]$v[$k]).Trim().ToLower())) }
        Set-FactionEditorValues $v
        # outfits: your crew (a look, or its own lists) and each faction's lists
        $crewMen = @(Get-FullNames ([string]$v['patch_outfit_male']) | Select-Object -First $MixMax)
        $crewWomen = @(Get-FullNames ([string]$v['patch_outfit_female']) | Select-Object -First $MixMax)
        if ($script:FactionMix) {
            foreach ($id in @($script:FactionMix.Keys)) { $script:FactionMix[$id] = @{ male = @(); female = @() } }
            $script:FactionMix['580s']['male'] = $crewMen; $script:FactionMix['580s']['female'] = $crewWomen
            foreach ($opt in $script:FactionOutfitOpts) { $script:FactionMix[$opt.Faction][$opt.Gender] = @(Get-FullNames ([string]$v[$opt.Name]) | Select-Object -First $MixMax) }
            Show-WhoMix
        } else {
            $script:MenBox.Items.Clear(); foreach ($m in $crewMen) { [void]$script:MenBox.Items.Add($m) }
            $script:WomenBox.Items.Clear(); foreach ($w in $crewWomen) { [void]$script:WomenBox.Items.Add($w) }
        }
        $packId = ([string]$v['patch_outfit_pack']).Trim().ToLower()
        $pack = $script:PackList | Where-Object { $_.Id -eq $packId } | Select-Object -First 1
        if ($pack) { $script:PackBox.SelectedItem = $pack.Label }
        elseif ($crewMen.Count -or $crewWomen.Count) { $script:PackBox.SelectedItem = $Choice }
        else { $script:PackBox.SelectedIndex = 0 }
        $script:PreviewName = $null   # the Outfits tab shows the new look when it's opened
        # character maker designs and their names
        foreach ($dz in $ed.Designs) {
            $s = ([string]$v[$dz.Option]).Trim().ToUpper()
            $script:DesignSpecs[$dz.Option] = if ($s -match $DesignSpecRx) { $s } else { $dz.Normal }
            $nv = (([string]$v[(Get-NameOption $dz)]) -replace '[^A-Za-z0-9 \-]', '').Trim()
            if ($nv -and $nv -ne $NormalWord) { $script:DesignNames[$dz.Option] = $nv } else { [void]$script:DesignNames.Remove($dz.Option) }
        }
        if ($script:DesignBox) {
            $script:NamingDesign = $true
            for ($i = 0; $i -lt $script:DesignBox.Items.Count; $i++) { $script:DesignBox.Items[$i] = Get-DesignName @($ed.Designs)[$i] }
            $script:NamingDesign = $false
        }
    } finally { $script:Building = $false }
    Show-DesignRows
}

# preset kinds (3.0): which settings a preset puts in (anything of those it doesn't list goes back to normal)
#   full     = the names + looks + gameplay (all presets before 3.0)
#   looks    = outfits, cars and symbol (the names only if the preset lists them)
#   gameplay = ally ticks, who drives the police patrols, crew and enemy patrols (the names only if it lists them)
# Health, weapons, designs, behaviour and radar are never touched by a preset.
$PresetNameKeys  = '^(crew_name|crew_member_name)$'
$PresetLookKeys  = '^patch_(car|outfit|symbol)_[a-z0-9_]+$'
$PresetPlayKeys  = '^(patch_(faction|patrol)_[a-z0-9_]+|(crew|enemy)_patrol(s|_[a-z]+))$'

# Patrols tab, right side (3.0; was under the list on the Factions tab): who drives the city's police patrols,
# San Francisco and Oakland (patch_patrol_<region>; "normal" = police)
function Add-CityPatrols($page, $values) {
    $ed = $script:Edition
    if (-not $ed.Patrols.Count) { return }
    # (x 676+: clear of the "changed (normal: ...)" notes beside the numbers and the faction list, which reach x 704
    # at the enemy faction row and x 664 at the crew rows next to this column)
    $cx = 676; $cw = 186
    [void](Add-Label $page 'City patrols' $cx 56 $cw $true)
    [void](Add-Note $page 'Who drives the police cars that cruise the streets. A faction on your side = friendly (green icons); one you didn''t tick = enemies.' $cx 78 $cw 64)
    $py = 146
    foreach ($rg in $PatrolRegions.Keys) {
        if (-not ($ed.Patrols | Where-Object { $_.Region -eq $rg } | Select-Object -First 1)) { continue }
        [void](Add-Label $page ($PatrolRegions[$rg] -replace ' patrols$', '') $cx $py $cw $false)
        $py += 20
        $pc = New-Object Windows.Forms.ComboBox; $pc.DropDownStyle = 'DropDownList'
        $pc.Location = New-Object Drawing.Point $cx, $py; $pc.Width = $cw
        [void]$pc.Items.Add('Police (normal)'); $tags = @($NormalWord)
        foreach ($f in $ed.Factions) { if ($ed.PUnits.ContainsKey($f.Id)) { [void]$pc.Items.Add($f.Label); $tags += $f.Id } }
        $pc.Tag = $tags
        $cv = ([string]$values["patch_patrol_$rg"]).Trim().ToLower(); $ix = [array]::IndexOf($tags, $cv)
        $pc.SelectedIndex = if ($ix -ge 0) { $ix } else { 0 }
        $page.Controls.Add($pc); $script:PatrolBoxes[$rg] = $pc
        Set-Tip $pc "Who drives the $($PatrolRegions[$rg].ToLower()) (the police cars that cruise the streets, 2 people each). Pick a faction and its cars and people patrol instead: one on your side = friendly patrols with green icons, one you didn't tick = enemy patrols. Police chases, cops at their spots and the wanted level stay police."
        $py += 32
    }
    [void](Add-Note $page 'Police chases and the wanted level stay police. Needs Save and apply with the game closed.' $cx ($py + 4) $cw 48)   # (not taller: its box would cover the end of the "changed (normal: ...)" note of the enemy faction row)
}

# a plain setting (Patrols / Crew behaviour tab) from a preset's text value
function Set-PlainValue($item, $text) {
    $c = $item.Control; $row = $item.Row; $t = ([string]$text).Trim()
    if ($row.Options) { $n = 0; if ([int]::TryParse($t, [ref]$n) -and $n -ge 0 -and $n -lt $row.Options.Count) { $c.SelectedIndex = $n } else { $c.SelectedIndex = [int]$row.Normal } }
    elseif ($c -is [Windows.Forms.CheckBox]) { $c.Checked = Test-On $t }
    else { $c.Value = Get-Number $row @{ $row.Key = $t } }
}

# the window as it was before each preset / surprise (3.0: "Undo preset" steps back through them, newest first)
$script:PresetUndo = New-Object System.Collections.ArrayList
function Save-PresetUndo {
    [void]$script:PresetUndo.Add((Get-FormValues))
    while ($script:PresetUndo.Count -gt 20) { $script:PresetUndo.RemoveAt(0) }
    if ($script:UndoButton) { $script:UndoButton.Enabled = $true }
}
# the whole window back to a set of values from Get-FormValues
function Restore-WindowValues($v) {
    $c = @{}; foreach ($k in $v.Keys) { $c[$k] = $v[$k] }   # (Set-FactionValues changes pack lists in place)
    Set-FactionValues $c
    foreach ($k in @($script:Plain.Keys)) { if ($v.ContainsKey($k)) { Set-PlainValue $script:Plain[$k] $v[$k] } }
}
function Undo-Preset {
    if (-not $script:PresetUndo.Count) { return }
    $v = $script:PresetUndo[$script:PresetUndo.Count - 1]
    $script:PresetUndo.RemoveAt($script:PresetUndo.Count - 1)
    Restore-WindowValues $v
    if ($script:UndoButton) { $script:UndoButton.Enabled = [bool]$script:PresetUndo.Count }
    $more = if ($script:PresetUndo.Count) { ' Press Undo preset again to go back further.' } else { '' }
    $script:Output.Text = "Undone: the window is back to how it was before that preset ($($script:NameBox.Text)).$more Nothing changes in the game until you press Save and apply."
}
# what a preset of this kind leaves alone, and which kind adds it
function Get-PresetHint($kind) {
    switch ($kind) {
        'looks'    { ' Your allies and patrols stay: add a "Gameplay:" preset to change those too.' }
        'gameplay' { ' Your crew''s clothes stay: add a "Looks:" preset for new ones.' }
        default    { '' }
    }
}
# Surprise me: a random "Looks:" preset + a random "Gameplay:" preset (names stay)
function Use-SurprisePreset {
    $looks = @($script:Presets | Where-Object { $_.Kind -eq 'looks' }); $play = @($script:Presets | Where-Object { $_.Kind -eq 'gameplay' })
    if (-not $looks.Count -or -not $play.Count) { return }
    $l = $looks | Get-Random; $g = $play | Get-Random
    Save-PresetUndo
    [void](Apply-Preset $l); [void](Apply-Preset $g)
    $script:PresetBox.SelectedIndex = $script:Presets.IndexOf($l)   # (its note and picture: the look you got)
    $script:Output.Text = "Surprise: ""$($l.Label)"" + ""$($g.Label)"" are in the window. Not your thing? Press Surprise me again, or Undo preset. Look through the tabs, then press Save and apply."
}

function Use-Preset {
    $i = $script:PresetBox.SelectedIndex
    if ($i -lt 0) { return }
    $p = $script:Presets[$i]
    Save-PresetUndo
    [void](Apply-Preset $p)
    $kind = if ($p.Kind) { $p.Kind } else { 'full' }
    $on =@($script:Edition.Factions | Where-Object { $script:FactionBoxes[$_.Option].Checked } | ForEach-Object { $_.Label })
    $what = switch ($kind) { 'looks' { 'looks only' } 'gameplay' { 'gameplay only' } default { 'names, looks and gameplay' } }
    $script:Output.Text = "Preset ""$($p.Label)"" ($what) is in the window: $($script:NameBox.Text), with $($on -join ', ').$(Get-PresetHint $kind) Look through the tabs, then press Save and apply."
}

# puts one preset into the window (by its kind, see above); returns the kind
function Apply-Preset($p) {
    $kind = if ($p.Kind) { $p.Kind } else { 'full' }
    $v = Get-FormValues
    foreach ($k in @($v.Keys)) {
        $drop = switch ($kind) {
            'looks'    { $k -match $PresetLookKeys }
            'gameplay' { $k -match $PresetPlayKeys }
            default    { $k -match $PresetNameKeys -or $k -match $PresetLookKeys -or $k -match $PresetPlayKeys -or $k -eq $AllyNameOption }
        }
        if ($drop) { [void]$v.Remove($k) }
    }
    foreach ($k in $p.Values.Keys) { $v[$k] = $p.Values[$k] }
    Set-FactionValues $v
    # the crew / enemy patrol settings (Patrols tab): the preset's values, or normal for the ones it doesn't list
    if ($kind -ne 'looks') {
        foreach ($k in @($script:Plain.Keys)) {
            if ($k -notmatch $PresetPlayKeys) { continue }
            if ($p.Values.ContainsKey($k)) { Set-PlainValue $script:Plain[$k] $p.Values[$k] } else { Set-PlainNormal $script:Plain[$k] }
        }
    }
    return $kind
}

function Get-FactionFolder {
    $d = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'DedSec Crew factions'
    try { New-Item -ItemType Directory -Force -Path $d | Out-Null } catch { }
    return $d
}

# a faction file: notes, then "setting = value" lines (names, allies, cars, outfits, health, weapons, designs)
function Write-FactionFile($path, $v) {
    $order = @('crew_', 'patch_symbol_', 'patch_allies_', 'patch_faction_', 'patch_patrol_', 'patch_car_', 'patch_outfit_', 'patch_health_', 'patch_gun_', 'patch_design_', 'patch_designname_', 'patch_fname_', 'patch_popup_', 'patch_fhealth_', 'patch_fgun_')
    # (the faction editor's untouched names / health / weapons / symbols / patrols are left out: missing = normal)
    $keys = @($v.Keys | Where-Object { $_ -match $FactionFileKeys -and -not ($_ -match '^patch_(f(name|health|gun)|symbol|popup|patrol)_' -and [string]$v[$_] -eq $NormalWord) } | Sort-Object @{ Expression = { $k = $_; for ($i = $order.Count - 1; $i -ge 0; $i--) { if ($k.StartsWith($order[$i])) { return $i } }; 99 } }, @{ Expression = { $_ } })
    $lines = New-Object Collections.Generic.List[string]
    $lines.Add('# DedSec Crew faction (Watch Dogs 2 mod). To use it: open the DedSec Crew Settings window, Your faction tab,')
    $lines.Add('# "Load a faction...", pick this file, then press "Save and apply".')
    $lines.Add('# Saved ' + (Get-Date -Format 'yyyy-MM-dd') + '. Outfits and designs need the same DedSec Crew version (standalone or for Extended).')
    $lines.Add('')
    foreach ($k in $keys) { $lines.Add("$k = $($v[$k])") }
    [IO.File]::WriteAllLines($path, $lines, (New-Object Text.UTF8Encoding($false)))
}

function Read-FactionFile($path) {
    $raw = Read-Values $path
    $v = @{}
    foreach ($k in $raw.Keys) { if ($k -match $FactionFileKeys) { $v[$k] = $raw[$k] } }
    if (-not $v.Count) { throw "That file has no DedSec Crew faction in it." }
    return $v
}

function Save-Faction {
    $v = Get-FormValues
    $dlg = New-Object Windows.Forms.SaveFileDialog
    $dlg.Title = 'Save your faction'
    $dlg.Filter = 'DedSec Crew faction (*.txt)|*.txt'
    $dlg.InitialDirectory = Get-FactionFolder
    $safe = ([string]$v['crew_name'] -replace '[^A-Za-z0-9 \-]', '').Trim(); if (-not $safe) { $safe = 'My' }
    $dlg.FileName = "$safe faction.txt"
    if ($dlg.ShowDialog() -ne 'OK') { return }
    try { Write-FactionFile $dlg.FileName $v; $script:Output.Text = "Saved your faction to $($dlg.FileName)" }
    catch { $script:Output.Text = "Couldn't save the faction: $($_.Exception.Message)" }
}

function Open-Faction {
    $dlg = New-Object Windows.Forms.OpenFileDialog
    $dlg.Title = 'Load a faction'
    $dlg.Filter = 'DedSec Crew faction (*.txt)|*.txt|All files (*.*)|*.*'
    $dlg.InitialDirectory = Get-FactionFolder
    if ($dlg.ShowDialog() -ne 'OK') { return }
    try { $v = Read-FactionFile $dlg.FileName } catch { $script:Output.Text = "Couldn't load that file: $($_.Exception.Message)"; return }
    Set-FactionValues $v
    $on = @($script:Edition.Factions | Where-Object { $script:FactionBoxes[$_.Option].Checked } | ForEach-Object { $_.Label })
    $script:Output.Text = "Loaded $([IO.Path]::GetFileNameWithoutExtension($dlg.FileName)): $($script:NameBox.Text), with $($on -join ', '). Press Save and apply to use it."
}

# ---------- preset picture (Your faction tab) ----------
# the outfit a preset shows: its "picture" line (an outfit, or pack:<id> = that look's first one), else its crew look,
# else its first men's outfit, else the plain 580s (3.0, the presets' default look), else the crew's own gear
function Get-PresetOutfit($p) {
    $pick = [string]$p.Picture
    if (-not $pick) { $pk = ([string]$p.Values['patch_outfit_pack']).Trim(); if ($pk -and $pk -ne $NormalWord) { $pick = "pack:$pk" } }
    if (-not $pick) { $m = ([string]$p.Values['patch_outfit_male']).Trim(); if ($m -and $m -ne $NormalWord) { $pick = ($m -split ',')[0] } }
    if (-not $pick) { $pick = 'pack:the_580s' }
    if ($pick -like 'pack:*') {
        $pack = $script:PackList | Where-Object { $_.Id -eq $pick.Substring(5).ToLower() } | Select-Object -First 1
        $pick = if ($pack) { @(@($pack.Male) + @($pack.Female))[0] } else { $null }
    }
    if (-not $pick) { $pick = $CrewLook }
    return $pick
}
# asks for the picture of the preset that's picked (the timer waits until the preview is free, then asks)
function Request-PresetPicture {
    if (-not $script:PresetPic -or $script:Building) { return }
    $script:PresetNeeded = $true; $script:PresetTries = 0
    $script:PresetTimer.Start()
}
function Step-PresetPicture {
    if (-not $script:PresetNeeded) { $script:PresetTimer.Stop(); return }
    $i = $script:PresetBox.SelectedIndex
    if ($i -lt 0 -or -not $script:PackList) { $script:PresetNeeded = $false; return }
    $name = Get-PresetOutfit $script:Presets[$i]
    if ($name -eq $script:PresetShown) { $script:PresetNeeded = $false; return }
    if (-not (Initialize-Preview)) { $script:PresetNeeded = $false; return }
    if ($script:PreviewSvc.Busy) { return }   # another picture is being drawn: ask when it's done
    if ($script:PresetTries -ge 3) { $script:PresetNeeded = $false; return }   # can't be drawn: leave it empty
    $script:PresetTries++
    $script:PresetWant = $name
    $script:PreviewSvc.Zoom = 1.0
    $script:PreviewSvc.Ask($name, 195, $PresetPicW, $PresetPicH)
}

# ---------- keys tab ----------
# the note next to each key: another key here or another mod's script uses the same one
function Update-KeyNotes {
    if (-not $script:KeyBoxes) { return }
    $picked = @{}
    foreach ($opt in $KeyOptions) { $cb = $script:KeyBoxes[$opt.Name]; if ($cb -and $cb.Enabled -and $cb.SelectedIndex -ge 0) { $picked[$opt.Name] = $KeyList[$cb.SelectedIndex] } }
    foreach ($opt in $KeyOptions) {
        $note = $script:KeyNotes[$opt.Name]; if (-not $note) { continue }
        $note.ForeColor = $WarnColour
        if (-not $script:KeyBoxes[$opt.Name].Enabled) { $note.Text = "Not installed in your game folder."; continue }
        $k = $picked[$opt.Name]
        $same = @($KeyOptions | Where-Object { $_.Name -ne $opt.Name -and $picked[$_.Name] -eq $k } | ForEach-Object { $_.Label })
        $bits = @()
        if ($same.Count) { $bits += "Same key as: $($same -join ', ')" }
        $other = $script:OtherKeys[([string]$k).ToUpper()]
        if ($other) { $bits += "Also used by $($other -join ', ')" }
        $note.Text = $bits -join '. '
    }
}

# ---------- what Save and apply will change ----------
function Get-SettingLabel($k) {
    $ed = $script:Edition
    if ($k -eq 'crew_name') { return 'Faction name' }
    if ($k -eq 'crew_member_name') { return 'Phone profiler name' }
    if ($script:Plain.ContainsKey($k)) { return $script:Plain[$k].Row.Label }
    $o = $HealthOptions | Where-Object { $_.Name -eq $k } | Select-Object -First 1; if ($o) { return $o.Label }
    $o = $GunOptions | Where-Object { $_.Name -eq $k } | Select-Object -First 1; if ($o) { return "Weapon: $($GunLabels[$o.Slot])" }
    if ($k -eq 'patch_outfit_pack') { return "Your crew's look" }
    if ($k -eq 'patch_outfit_male') { return "Your crew's men's outfits" }
    if ($k -eq 'patch_outfit_female') { return "Your crew's women's outfits" }
    $o = $script:FactionOutfitOpts | Where-Object { $_.Name -eq $k } | Select-Object -First 1; if ($o) { return $o.Label }
    if ($k -like 'patch_car_*') { $f = $ed.Factions | Where-Object { $_.Id -eq $k.Substring(10) } | Select-Object -First 1; if ($f) { return "$($f.Label) car" } }
    $dz = $ed.Designs | Where-Object { $_.Option -eq $k } | Select-Object -First 1; if ($dz) { return "Character maker: $(Get-DesignName $dz)" }
    $dz = $ed.Designs | Where-Object { (Get-NameOption $_) -eq $k } | Select-Object -First 1; if ($dz) { return "Character maker: name of $(Get-DesignName $dz)" }
    if ($k -eq $AllyNameOption) { return 'Ticked factions show your name and the hood' }
    if ($k -eq $AllyStatsOption) { return 'Ticked factions use your health and weapons' }
    $o = $KeyOptions | Where-Object { $_.Name -eq $k } | Select-Object -First 1; if ($o) { return "Key: $($o.Label)" }
    if ($k -match '^patch_(symbol|popup)_([a-z0-9]+)$') {
        $fl = if ($matches[2] -eq '580s') { 'Your faction' } else { ($ed.Factions | Where-Object { $_.Id -eq $matches[2] } | Select-Object -First 1).Label }
        return $(if ($matches[1] -eq 'symbol') { "$fl symbol" } else { "$fl pop-up name" })
    }
    if ($k -match '^patch_patrol_([a-z]+)$') { return $PatrolRegions[$matches[1]] }
    if ($k -match '^patch_f(name|health|gun)_([a-z0-9]+)(?:_(.+))?$') {
        $what = $matches[1]; $fid = $matches[2]; $part = $matches[3]
        $fl = ($ed.Factions | Where-Object { $_.Id -eq $fid } | Select-Object -First 1).Label; if (-not $fl) { $fl = $fid }
        if ($what -eq 'name') { return "$fl phone name" }
        if ($what -eq 'health') { return "$fl health: $(if ($GroupLabels[$part]) { $GroupLabels[$part] } else { $part })" }
        return "$fl weapon: $(if ($GunLabels[$part]) { $GunLabels[$part] } else { $part })"
    }
    return $k
}
function Get-ValueText($k, $val) {
    $s = ([string]$val).Trim()
    if ($script:Plain.ContainsKey($k)) {
        $row = $script:Plain[$k].Row
        if ($row.Options) { return $row.Options[[int]$s] }
        if (-not $row.ContainsKey('Min')) { return $(if (Test-On $s) { 'on' } else { 'off' }) }
        return $s
    }
    if ($k -eq $AllyNameOption -or $k -eq $AllyStatsOption) { return $(if (Test-On $s) { 'on' } else { 'off' }) }
    if ($s -eq $NormalWord -or $s -eq '') { return 'normal' }
    if ($k -eq 'patch_outfit_pack') { $p = $script:PackList | Where-Object { $_.Id -eq $s } | Select-Object -First 1; if ($p) { return $p.Label } }
    if ($k -like 'patch_outfit_*') { $n = @($s -split ',' | Where-Object { $_ }).Count; return $(if ($n -eq 1) { '1 outfit' } else { "$n outfits" }) }
    if ($k -like 'patch_car_*') { if ($s -eq 'own') { return 'their own' }; $p = $script:Edition.VPicks | Where-Object { $_.Id -eq $s } | Select-Object -First 1; if ($p) { return $p.Label } }
    if ($script:Edition.Designs | Where-Object { $_.Option -eq $k }) { return 'your design' }
    if ($k -like 'patch_symbol_*') { $l = Get-SymbolLabel $s; if ($l) { return $l } }
    if ($k -like 'patch_patrol_*') { $f = $script:Edition.Factions | Where-Object { $_.Id -eq $s } | Select-Object -First 1; if ($f) { return $f.Label } }
    if ($KeyOptions | Where-Object { $_.Name -eq $k }) { return (Get-KeyShow $s) }
    return $s
}
# readable lines: what's different between two sets of window values
function Get-ChangeLines($old, $new) {
    $lines = New-Object Collections.Generic.List[string]
    if (-not $old) { return $lines }
    $ed = $script:Edition
    $add = @(); $drop = @()
    foreach ($f in $ed.Factions) {
        $a = Test-On $old[$f.Option]; $b = Test-On $new[$f.Option]
        if ($a -ne $b) { if ($b) { $add += $f.Label } else { $drop += $f.Label } }
    }
    if ($add.Count) { $lines.Add("New allies: $($add -join ', ')") }
    if ($drop.Count) { $lines.Add("No longer allies: $($drop -join ', ')") }
    # names first, then the faction's other parts, then the rest
    $order = @('crew_name', 'crew_member_name', 'patch_allies_', 'patch_car_', 'patch_outfit_', 'patch_health_', 'patch_gun_', 'patch_design_', 'patch_designname_', 'patch_key_')
    $keys = @(@(@($old.Keys) + @($new.Keys) | Sort-Object -Unique) | Sort-Object @{ Expression = { $k = $_; for ($i = $order.Count - 1; $i -ge 0; $i--) { if ($k.StartsWith($order[$i])) { return $i } }; 99 } }, @{ Expression = { $_ } })
    foreach ($k in $keys) {
        if ($ed.Factions | Where-Object { $_.Option -eq $k }) { continue }
        $a = [string]$old[$k]; $b = [string]$new[$k]
        if ($a -ceq $b) { continue }
        $ta = Get-ValueText $k $a; $tb = Get-ValueText $k $b
        $lines.Add($(if ($ta -ceq $tb) { "$(Get-SettingLabel $k): changed" } else { "$(Get-SettingLabel $k): $ta -> $tb" }))
    }
    return $lines
}
# the "here's what will change" box before Save and apply; $true = go ahead
function Confirm-Changes($lines) {
    $f = New-Object Windows.Forms.Form
    $f.Text = 'Save and apply'; $f.ClientSize = New-Object Drawing.Size 600, 400
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.StartPosition = 'CenterParent'
    [void](Add-Label $f "This is what changes in your game ($($lines.Count)):" 14 12 560 $true)
    $t = New-Object Windows.Forms.TextBox
    $t.Multiline = $true; $t.ReadOnly = $true; $t.ScrollBars = 'Vertical'; $t.WordWrap = $true
    $t.Location = New-Object Drawing.Point 14, 38; $t.Size = New-Object Drawing.Size 572, 290
    $t.Lines = [string[]]@($lines | ForEach-Object { "- $_" })
    $f.Controls.Add($t)
    [void](Add-Label $f 'Close the game first. Go back if something here is not what you wanted.' 14 336 572 $false)
    $ok = New-Object Windows.Forms.Button; $ok.Text = 'Save and apply'; $ok.DialogResult = 'OK'
    $ok.Location = New-Object Drawing.Point 456, 362; $ok.Size = New-Object Drawing.Size 130, 28
    $no = New-Object Windows.Forms.Button; $no.Text = 'Go back'; $no.DialogResult = 'Cancel'
    $no.Location = New-Object Drawing.Point 316, 362; $no.Size = New-Object Drawing.Size 130, 28
    $f.Controls.Add($ok); $f.Controls.Add($no)
    $f.AcceptButton = $ok; $f.CancelButton = $no
    Set-DarkTheme $f
    $ok.BackColor = $Theme.AccentDark; $ok.FlatAppearance.BorderColor = $Theme.Accent
    $f.Add_Shown({ $t.SelectionLength = 0; $ok.Focus() })
    $r = $f.ShowDialog($script:Form)
    $f.Dispose()
    return ($r -eq 'OK')
}

# ---------- bug report info ----------
# true if a window value is the normal one (the bug report only lists the others)
function Test-IsNormal($k, $val) {
    $s = ([string]$val).Trim()
    if ($k -eq 'crew_name') { return $s -ceq $NormalName }
    if ($k -eq 'crew_member_name') { return $s -ceq $NormalMember }
    if ($script:Plain.ContainsKey($k)) {
        $row = $script:Plain[$k].Row
        if ($row.Options -or $row.ContainsKey('Min')) { return ([string]$s -eq [string]$row.Normal) }
        return ((Test-On $s) -eq (Test-On $row.Normal))
    }
    if ($script:HealthBoxes.ContainsKey($k)) { return ($s -eq [string]$script:HealthBoxes[$k].Tag) }
    $f = $script:Edition.Factions | Where-Object { $_.Option -eq $k } | Select-Object -First 1
    if ($f) { return ((Test-On $s) -eq ($f.Normal -eq 'on')) }
    if ($k -eq $AllyNameOption) { return (Test-On $s) }
    if ($k -eq $AllyStatsOption) { return -not (Test-On $s) }
    $o = $KeyOptions | Where-Object { $_.Name -eq $k } | Select-Object -First 1
    if ($o) { return ($s -eq (Get-KeyNormal $o $script:Edition)) }
    if ($k -like 'patch_car_*' -and $s -eq 'own') { return $true }
    return ($s -eq $NormalWord -or $s -eq '')
}
# hides the Windows user name and PC name (they can be in folder paths and log lines)
function Hide-Private($text) {
    $t = [string]$text
    foreach ($p in @($env:USERPROFILE, $env:USERNAME, $env:COMPUTERNAME)) {
        if ($p -and $p.Length -ge 3) { $t = [regex]::Replace($t, [regex]::Escape($p), '<hidden>', 'IgnoreCase') }
    }
    return $t
}
function Get-BugReport {
    $ed = $script:Edition; $game = $script:Game
    $o = New-Object Collections.Generic.List[string]
    $o.Add("DedSec Crew bug report info (Settings Tool, $(Get-Date -Format 'yyyy-MM-dd'))")
    $o.Add("Version: DedSec Crew 2.0, $($ed.Name) edition (patch3 recognised)")
    foreach ($s in $OurScripts) {
        $mf = Get-ManifestPath $game $s; $ver = 'NOT installed'
        if (Test-Path -LiteralPath $mf) { $m = [regex]::Match([IO.File]::ReadAllText($mf), '"version"\s*:\s*"([^"]+)"'); $ver = if ($m.Success) { 'v' + $m.Groups[1].Value } else { 'installed' } }
        $o.Add(('{0}: {1}' -f $(if ($s -eq 'dedseccrew') { 'Crew script' } else { 'Faction Radar' }), $ver))
    }
    $sh = Test-Path -LiteralPath (Join-Path $game 'bin\ScriptHook'); $dll = Test-Path -LiteralPath (Join-Path $game 'bin\dinput8.dll')
    $o.Add("ScriptHook: $(if ($sh -and $dll) { 'installed' } elseif ($sh) { 'folder there, but no bin\dinput8.dll' } else { 'NOT installed' })")
    $others = @()
    $dir = Join-Path $game $ScriptsRel
    if (Test-Path -LiteralPath $dir) { foreach ($d in Get-ChildItem -LiteralPath $dir -Directory) { if ($OurScripts -notcontains $d.Name.ToLower()) { $others += $d.Name } } }
    $o.Add("Other ScriptHook scripts: $(if ($others.Count) { $others -join ', ' } else { 'none' })")
    $keys = Get-CurrentKeys $game
    $o.Add('Keys now: ' + (($KeyOptions | ForEach-Object { '{0} {1}' -f $_.Bind, $(if ($keys[$_.Name]) { $keys[$_.Name] } else { '-' }) }) -join ', '))
    $clash = @()
    $ok = Get-OtherKeys $game
    foreach ($opt in $KeyOptions) { $k = [string]$keys[$opt.Name]; if ($k -and $ok[$k.ToUpper()]) { $clash += "$k ($($opt.Bind)) also $($ok[$k.ToUpper()] -join ', ')" } }
    if ($clash.Count) { $o.Add('Key clashes: ' + ($clash -join '; ')) }
    $o.Add("Windows: $([Environment]::OSVersion.VersionString)")
    $o.Add('')
    $o.Add('Settings that are not normal (as last saved):')
    $n = 0
    foreach ($k in ($script:StartValues.Keys | Sort-Object)) {
        if (Test-IsNormal $k $script:StartValues[$k]) { continue }
        $o.Add("  $k = $($script:StartValues[$k])"); $n++
    }
    if (-not $n) { $o.Add('  none - everything is normal') }
    $o.Add('')
    $o.Add('Last Save and apply in this window:')
    if ($script:LastApply) { foreach ($l in $script:LastApply) { if ([string]$l -match '\S') { $o.Add("  $l") } } } else { $o.Add('  not run since the window opened') }
    $o.Add('')
    $log = Join-Path $game 'bin\ScriptHook\ScriptHook.log'
    if (Test-Path -LiteralPath $log) {
        $o.Add("ScriptHook.log (from $((Get-Item -LiteralPath $log).LastWriteTime.ToString('yyyy-MM-dd HH:mm')), newest DedSec Crew and error lines):")
        $hits = @(Get-Content -LiteralPath $log -ErrorAction SilentlyContinue | Where-Object { $_ -match '\[(DedSecCrew|FactionRadar)\]|error|exception|fail' } | Select-Object -Last 30)
        if ($hits.Count) { foreach ($l in $hits) { $o.Add("  $l") } } else { $o.Add('  (no DedSec Crew lines)') }
    } else { $o.Add('ScriptHook.log: none (the game hasn''t run with ScriptHook yet)') }
    return (Hide-Private ($o -join "`r`n"))
}
function Show-BugReport {
    $text = Get-BugReport
    $f = New-Object Windows.Forms.Form
    $f.Text = 'Bug report info'; $f.ClientSize = New-Object Drawing.Size 720, 480
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.StartPosition = 'CenterParent'
    [void](Add-Label $f 'Paste this into your bug report on the Nexus page, with what you did and what went wrong. Your Windows user name and PC name are hidden.' 14 10 690 $false 34)
    $t = New-Object Windows.Forms.TextBox
    $t.Multiline = $true; $t.ReadOnly = $true; $t.ScrollBars = 'Both'; $t.WordWrap = $false
    $t.Font = New-Object Drawing.Font('Consolas', 9)
    $t.Location = New-Object Drawing.Point 14, 48; $t.Size = New-Object Drawing.Size 692, 382
    $t.Text = $text
    $f.Controls.Add($t)
    $copied = Add-Label $f '' 14 446 400 $false
    $cp = New-Object Windows.Forms.Button; $cp.Text = 'Copy'; $cp.Location = New-Object Drawing.Point 436, 442; $cp.Size = New-Object Drawing.Size 130, 28
    $cp.Add_Click({ try { [Windows.Forms.Clipboard]::SetText($text); $copied.Text = 'Copied. Paste it into your bug report.' } catch { $copied.Text = "Couldn't copy: select the text and press Ctrl+C." } }.GetNewClosure())
    $cl = New-Object Windows.Forms.Button; $cl.Text = 'Close'; $cl.DialogResult = 'Cancel'; $cl.Location = New-Object Drawing.Point 576, 442; $cl.Size = New-Object Drawing.Size 130, 28
    $f.Controls.Add($cp); $f.Controls.Add($cl); $f.CancelButton = $cl
    Set-DarkTheme $f
    $cp.BackColor = $Theme.AccentDark; $cp.FlatAppearance.BorderColor = $Theme.Accent
    $f.Add_Shown({ $t.SelectionLength = 0; $cp.Focus() }.GetNewClosure())
    [void]$f.ShowDialog($script:Form)
    $f.Dispose()
}

# ---------- 2.0: faction symbols (picker), pop-up names, patrols ----------
function Get-SymbolImage($id, $size) {
    if (-not $id -or $id -eq $NormalWord) { return $null }
    $p = Join-Path $SymbolDir ("{0}_{1}.png" -f $id, $size)
    if (-not (Test-Path -LiteralPath $p)) { return $null }
    $b = [Drawing.Bitmap]::FromFile($p); $c = New-Object Drawing.Bitmap $b; $b.Dispose(); return $c   # (a copy: the file stays free)
}
function Get-SymbolLabel($id) {
    if (-not $id -or $id -eq $NormalWord) { return $null }
    $s = $script:SymbolList | Where-Object { $_.Id -eq $id } | Select-Object -First 1
    if ($s) { return $s.Label }; return $id
}
# each faction's own (normal) symbol, cut out of the game's icon sheet in patch3 (the sheet with every spot reset to
# normal): its own 48 px spot; your crew's normal = the DedSec hood (where the crew pointer points normally)
function Get-NormalSymbols {
    $out = @{}
    try {
        $ed = $script:Edition
        if (-not $ed.Hash7) { return $out }
        $fat = Join-Path $script:Game 'data_win64\patch3.fat'; $dat = Join-Path $script:Game 'data_win64\patch3.dat'
        $sheet = Read-Entry $dat (Find-Entry $fat $ed.Hash7)
        foreach ($b in $ed.SymBlocks) { [Array]::Copy((Get-HexBytes $b.Hex), 0, $sheet, $b.Offset, 8) }
        Import-SheetTool
        $grey = [SheetTool]::DecodeGrey($sheet); $w = [SheetTool]::Width($sheet)
        $spots = @{}
        foreach ($s in $ed.SymSpots) { if ($s.Size -eq 48 -and -not $spots.ContainsKey($s.Faction)) { $spots[$s.Faction] = @($s.X, $s.Y) } }
        $hood = $ed.SymPoints | Where-Object { $_.File -eq 8 } | Select-Object -First 1
        if ($hood) { $hx = Get-HexBytes $hood.Hood; $spots['580s'] = @(([Math]::Abs([BitConverter]::ToInt32($hx, 0)) / 20 - 1), ([Math]::Abs([BitConverter]::ToInt32($hx, 4)) / 20 - 1)) }
        foreach ($fid in $spots.Keys) {
            $x0 = [int]$spots[$fid][0]; $y0 = [int]$spots[$fid][1]
            $bm = New-Object Drawing.Bitmap 48, 48
            for ($y = 0; $y -lt 48; $y++) { for ($x = 0; $x -lt 48; $x++) { $v = $grey[($y0 + $y) * $w + $x0 + $x]; $bm.SetPixel($x, $y, [Drawing.Color]::FromArgb($v, $v, $v)) } }
            $out[$fid] = $bm
        }
    } catch { }
    return $out
}
# shows a faction's current symbol in its picker (picture + name)
function Set-SymbolChoice($fid, $id) {
    $box = $script:SymbolBoxes[$fid]; if (-not $box) { return }
    if (-not $id -or -not ($script:SymbolList | Where-Object { $_.Id -eq $id })) { $id = $NormalWord }
    $box.Id = $id
    $old = $box.Pic.Image
    $box.Pic.Image = if ($id -eq $NormalWord -and $script:NormalSymbols -and $script:NormalSymbols[$fid]) { New-Object Drawing.Bitmap $script:NormalSymbols[$fid] } else { Get-SymbolImage $id 48 }
    if ($old) { $old.Dispose() }
    $box.Name.Text = if ($id -eq $NormalWord) { $box.NormalText } else { Get-SymbolLabel $id }
    Update-FactionList
}
# the picker on a page: picture, name, Choose... and Normal
function New-SymbolPicker($parent, $x, $y, $fid, $current, $normalText, $who) {
    $pic = New-Object Windows.Forms.PictureBox
    $pic.Location = New-Object Drawing.Point $x, $y; $pic.Size = New-Object Drawing.Size 50, 50
    $pic.BackColor = [Drawing.Color]::Black; $pic.BorderStyle = 'FixedSingle'; $pic.SizeMode = 'CenterImage'
    $parent.Controls.Add($pic)
    $nm = Add-Label $parent '' ($x + 60) ($y + 2) 200 $false
    $b = New-Object Windows.Forms.Button; $b.Text = 'Choose...'; $b.Tag = $fid
    $b.Location = New-Object Drawing.Point ($x + 60), ($y + 24); $b.Size = New-Object Drawing.Size 96, 26
    $b.Add_Click({ param($s, $e) $r = Open-SymbolPicker $s.Tag; if ($r) { Set-SymbolChoice $s.Tag $r } })
    $parent.Controls.Add($b)
    $n = New-Object Windows.Forms.Button; $n.Text = 'Normal'; $n.Tag = $fid
    $n.Location = New-Object Drawing.Point ($x + 162), ($y + 24); $n.Size = New-Object Drawing.Size 80, 26
    $n.Add_Click({ param($s, $e) Set-SymbolChoice $s.Tag $NormalWord })
    $parent.Controls.Add($n)
    $script:SymbolBoxes[$fid] = @{ Pic = $pic; Name = $nm; Id = $NormalWord; NormalText = $normalText }
    Set-Tip $b "Pick $who symbol from $($script:SymbolList.Count) made-up symbols (PMC, militia, rebels, skull gangs, crime, contractors...). It shows on your phone when you profile them and in the gang pop-ups."
    Set-Tip $n "Back to $who normal symbol."
    Set-Tip $pic "$who symbol: on your phone and in the gang pop-ups. Normal: $normalText."
    $cv = ([string]$current).Trim().ToLower()
    Set-SymbolChoice $fid $(if ($cv) { $cv } else { $NormalWord })
}
# the picture grid: every symbol by group; returns the picked id, 'normal', or $null (cancel)
function Open-SymbolPicker($fid) {
    $f = New-Object Windows.Forms.Form
    $label = if ($fid -eq '580s') { 'your crew' } else { ($script:Edition.Factions | Where-Object { $_.Id -eq $fid } | Select-Object -First 1).Label }
    $f.Text = "Symbol for $label"; $f.ClientSize = New-Object Drawing.Size 760, 580
    $f.FormBorderStyle = 'FixedDialog'; $f.MaximizeBox = $false; $f.MinimizeBox = $false; $f.StartPosition = 'CenterParent'
    [void](Add-Label $f "Pick a symbol for $label. It shows on your phone and in the gang pop-ups." 14 10 720 $false)
    $flow = New-Object Windows.Forms.FlowLayoutPanel
    $flow.Location = New-Object Drawing.Point 10, 36; $flow.Size = New-Object Drawing.Size 740, 494; $flow.AutoScroll = $true
    $f.Controls.Add($flow)
    $f.Tag = $null
    $cur = $script:SymbolBoxes[$fid].Id
    $nb = New-Object Windows.Forms.Button; $nb.Text = 'Normal (their own symbol)'; $nb.Size = New-Object Drawing.Size 210, 30; $nb.Tag = $NormalWord
    $nb.Add_Click({ param($s, $e) $s.FindForm().Tag = $s.Tag; $s.FindForm().DialogResult = 'OK' })
    $flow.Controls.Add($nb); $flow.SetFlowBreak($nb, $true)
    foreach ($genre in @($script:SymbolList | ForEach-Object { $_.Genre } | Select-Object -Unique)) {
        $h = New-Object Windows.Forms.Label; $h.Text = $genre; $h.AutoSize = $false; $h.Size = New-Object Drawing.Size 700, 22; $h.Tag = 'accent'
        $h.Font = New-Object Drawing.Font $h.Font, ([Drawing.FontStyle]::Bold)
        $flow.Controls.Add($h); $flow.SetFlowBreak($h, $true)
        $last = $null
        foreach ($s in @($script:SymbolList | Where-Object { $_.Genre -eq $genre })) {
            $b = New-Object Windows.Forms.Button
            $b.Size = New-Object Drawing.Size 112, 92; $b.Tag = $s.Id
            $b.Image = Get-SymbolImage $s.Id 48; $b.Text = $s.Label; $b.TextImageRelation = 'ImageAboveText'; $b.TextAlign = 'BottomCenter'; $b.ImageAlign = 'TopCenter'
            $b.Add_Click({ param($x, $e) $x.FindForm().Tag = $x.Tag; $x.FindForm().DialogResult = 'OK' })
            $flow.Controls.Add($b); $last = $b
            if ($s.Id -eq $cur) { $b.FlatAppearance.BorderSize = 2 }
        }
        if ($last) { $flow.SetFlowBreak($last, $true) }
    }
    $cancel = New-Object Windows.Forms.Button; $cancel.Text = 'Cancel'; $cancel.DialogResult = 'Cancel'
    $cancel.Location = New-Object Drawing.Point 640, 540; $cancel.Size = New-Object Drawing.Size 110, 28
    $f.Controls.Add($cancel); $f.CancelButton = $cancel
    Set-DarkTheme $f
    foreach ($c in $flow.Controls) { if ($c -is [Windows.Forms.Button] -and $c.Tag -eq $cur) { $c.FlatAppearance.BorderColor = $Theme.Accent; $c.FlatAppearance.BorderSize = 2 } }
    $r = $f.ShowDialog($script:Form)
    $pick = $f.Tag
    foreach ($c in $flow.Controls) { if ($c -is [Windows.Forms.Button] -and $c.Image) { $c.Image.Dispose() } }
    $f.Dispose()
    if ($r -eq 'OK') { return $pick }
    return $null
}
function Test-PopupName($text) {
    if (-not $text) { return $null }
    if ($text.Length -gt $PopupMax) { return "Pop-up names can be up to $PopupMax letters." }
    if ($text -match '[^\x20-\x7E]' -or $text -match '[\[\]]') { return "Pop-up names can only use plain English letters, numbers and common symbols (no [ or ])." }
    return $null
}

# ---------- faction editor (Factions tab) ----------
# the weapon dropdown's lines and the names behind them
function Get-WeaponChoices($ed) {
    $labels = New-Object System.Collections.ArrayList; $names = New-Object System.Collections.ArrayList
    foreach ($type in $WeaponOrder) {
        foreach ($w in ($ed.Weapons.Keys | Sort-Object)) {
            $info = $ed.WeaponInfo[$w]
            if (-not $info -or $info.Type -ne $type) { continue }
            $text = "$type - $w"; if ($info.Extras) { $text += "  ($($info.Extras))" }
            [void]$labels.Add($text); [void]$names.Add($w)
        }
    }
    return @{ Labels = $labels; Names = $names }
}
# a weapon dropdown: Normal + every weapon; Tag = the names behind the lines ('normal' first)
function New-WeaponBox($parent, $x, $y, $w, $current, $choices) {
    $c = New-Object Windows.Forms.ComboBox
    $c.DropDownStyle = 'DropDownList'; $c.DropDownHeight = 320
    $c.Location = New-Object Drawing.Point $x, $y; $c.Width = $w; $c.DropDownWidth = 440
    $tag = New-Object System.Collections.ArrayList
    [void]$c.Items.Add('Normal'); [void]$tag.Add($NormalWord)
    for ($i = 0; $i -lt $choices.Labels.Count; $i++) { [void]$c.Items.Add($choices.Labels[$i]); [void]$tag.Add($choices.Names[$i]) }
    $now = ([string]$current).Trim().ToLower()
    if ($now -and $now -ne $NormalWord -and -not $tag.Contains($now)) { [void]$c.Items.Add($now); [void]$tag.Add($now) }
    $c.Tag = $tag
    $c.SelectedIndex = if ($now -and $tag.Contains($now)) { $tag.IndexOf($now) } else { 0 }
    $parent.Controls.Add($c)
    return $c
}
# true if anything of this faction (other than being an ally) is set in the editor
function Test-FactionChanged($fid) {
    $cb = $script:CarBoxes[$fid]; if ($cb -and $cb.SelectedIndex -gt 0) { return $true }
    $nb = $script:FNameBoxes[$fid]; if ($nb -and $nb.Text.Trim()) { return $true }
    $ub = $script:PopupBoxes[$fid]; if ($ub -and $ub.Text.Trim()) { return $true }
    $sb = $script:SymbolBoxes[$fid]; if ($sb -and $sb.Id -ne $NormalWord) { return $true }
    foreach ($k in $script:FHealthBoxes.Keys) { if ($k -like "patch_fhealth_$($fid)_*") { $b = $script:FHealthBoxes[$k]; if ([Math]::Abs([double]$b.Value - [double]$b.Tag) -ge 0.5) { return $true } } }
    foreach ($k in $script:FGunBoxes.Keys) { if ($k -like "patch_fgun_$($fid)_*" -and $script:FGunBoxes[$k].SelectedIndex -gt 0) { return $true } }
    if ($script:FactionMix -and $script:FactionMix.ContainsKey($fid)) { if (@($script:FactionMix[$fid]['male']).Count -or @($script:FactionMix[$fid]['female']).Count) { return $true } }
    return $false
}
# the list on the left: "Bratva - ally, changed"
function Update-FactionList {
    if (-not $script:FactionList -or $script:ListUpdating) { return }
    $script:ListUpdating = $true
    try {
        for ($i = 0; $i -lt $script:FactionIds.Count; $i++) {
            $fid = $script:FactionIds[$i]; $f = $script:Edition.Factions | Where-Object { $_.Id -eq $fid } | Select-Object -First 1
            $bits = @(); if ($script:FactionBoxes[$f.Option].Checked) { $bits += 'ally' }; if (Test-FactionChanged $fid) { $bits += 'changed' }
            $t = $f.Label + $(if ($bits.Count) { '  (' + ($bits -join ', ') + ')' } else { '' })
            if ([string]$script:FactionList.Items[$i] -cne $t) { $script:FactionList.Items[$i] = $t }
        }
    } finally { $script:ListUpdating = $false }
}
function Show-FactionPanel {
    $i = $script:FactionList.SelectedIndex; if ($i -lt 0) { return }
    for ($k = 0; $k -lt $script:FactionPanels.Count; $k++) { $script:FactionPanels[$k].Visible = ($k -eq $i) }
}
# "Dress them...": the Outfits tab with this faction picked under Dress
function Open-DressFor($fid) {
    if (-not $script:WhoBox) { $script:Tabs.SelectedTab = $script:OutfitsPage; return }
    $ix = [array]::IndexOf($script:WhoIds, $fid)
    if ($ix -ge 0) { $script:WhoBox.SelectedIndex = $ix }
    $script:Tabs.SelectedTab = $script:OutfitsPage
}
# the faction editor's names, health and weapons from a set of values (missing or wrong = normal)
function Set-FactionEditorValues($v) {
    foreach ($fid in @($script:FNameBoxes.Keys)) { $t = ([string]$v["patch_fname_$fid"]).Trim(); $script:FNameBoxes[$fid].Text = if ($t -and $t -ne $NormalWord -and -not (Test-FName $t)) { $t } else { '' } }
    foreach ($k in @($script:FHealthBoxes.Keys)) {
        $b = $script:FHealthBoxes[$k]; $n = 0.0
        $ok = [double]::TryParse(([string]$v[$k]).Trim(), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)
        $b.Value = if ($ok -and $n -ge $HealthLow -and $n -le $HealthHigh) { [decimal][int]$n } else { [decimal][Math]::Round([double]$b.Tag) }
    }
    foreach ($k in @($script:FGunBoxes.Keys)) { $c = $script:FGunBoxes[$k]; $c.SelectedIndex = [Math]::Max(0, $c.Tag.IndexOf(([string]$v[$k]).Trim().ToLower())) }
    # 2.0: pop-up names, symbols (your crew's too), patrols
    foreach ($fid in @($script:PopupBoxes.Keys)) { $t = ([string]$v["patch_popup_$fid"]).Trim(); $script:PopupBoxes[$fid].Text = if ($t -and $t -ne $NormalWord -and -not (Test-PopupName $t)) { $t } else { '' } }
    foreach ($fid in @($script:SymbolBoxes.Keys)) { Set-SymbolChoice $fid (([string]$v["patch_symbol_$fid"]).Trim().ToLower()) }
    foreach ($rg in @($script:PatrolBoxes.Keys)) { $pc = $script:PatrolBoxes[$rg]; $pc.SelectedIndex = [Math]::Max(0, [array]::IndexOf($pc.Tag, ([string]$v["patch_patrol_$rg"]).Trim().ToLower())) }
}
function Test-FName($text) {
    if (-not $text) { return $null }
    if ($text.Length -gt $FNameMax) { return "Phone names can be up to $FNameMax letters." }
    if ($text -match '[^\x20-\x7E]' -or $text -match '[\[\]]') { return "Phone names can only use plain English letters, numbers and common symbols (no [ or ])." }
    return $null
}

# ---------- the window ----------
function Build-Form {
    $values = Read-Values $script:SettingsPath
    $ed = $script:Edition
    $script:Building = $true   # no previews while the window is being filled in
    $script:ZoomBoxes = @(); $script:PreviewZoom = 1.0

    $script:Form = New-Object Windows.Forms.Form
    $form = $script:Form
    $form.Text = "DedSec Crew settings ($($ed.Name) version)"
    $form.ClientSize = New-Object Drawing.Size 900, 640
    $form.FormBorderStyle = 'FixedDialog'
    $form.MaximizeBox = $false
    $form.StartPosition = 'CenterScreen'

    $script:Tabs = New-Object DedSecTabs
    $script:Tabs.Location = New-Object Drawing.Point 8, 8
    $script:Tabs.Size = New-Object Drawing.Size 884, 540
    $form.Controls.Add($script:Tabs)
    $script:Plain = @{}
    $script:Tip = New-TipBox   # hover help
    $script:SymbolList = Get-Symbols; $script:SymbolBoxes = @{}; $script:PopupBoxes = @{}; $script:PatrolBoxes = @{}
    $script:NormalSymbols = Get-NormalSymbols

    # ----- your faction: its name, presets, save / load -----
    $page = New-Page 'Your faction'
    $script:FactionHome = $page
    [void](Add-Label $page 'Faction name' 16 14 420 $true)
    [void](Add-Note $page 'In pop-ups, like "Entering DedSec territory".' 16 36 420)
    $script:NameBox = New-Object Windows.Forms.TextBox
    $script:NameBox.Location = New-Object Drawing.Point 16, 60
    $script:NameBox.Width = 320
    $script:NameBox.MaxLength = $NameMax
    $script:NameBox.Text = if ($values['crew_name']) { $values['crew_name'] } else { $NormalName }
    $page.Controls.Add($script:NameBox)

    [void](Add-Label $page 'Phone profiler' 16 104 420 $true)
    [void](Add-Note $page 'What your phone shows on your people.' 16 126 420)
    $script:MemberBox = New-Object Windows.Forms.TextBox
    $script:MemberBox.Location = New-Object Drawing.Point 16, 150
    $script:MemberBox.Width = 320
    $script:MemberBox.MaxLength = $NameMax
    $script:MemberBox.Text = if ($values['crew_member_name']) { $values['crew_member_name'] } else { "$($script:NameBox.Text) Member" }
    $page.Controls.Add($script:MemberBox)
    $script:MemberTouched = ($script:MemberBox.Text -cne "$($script:NameBox.Text) Member")
    # one faction: every ticked faction shows the profiler name with the hood (not just the 580s)
    $script:AllyNameBox = New-Object Windows.Forms.CheckBox
    $script:AllyNameBox.Text = 'Show it on every faction you tick, not just the 580s'
    $script:AllyNameBox.Location = New-Object Drawing.Point 16, 182
    $script:AllyNameBox.Size = New-Object Drawing.Size 420, 24
    $sv = ([string]$values[$AllyNameOption]).Trim().ToLower()
    $script:AllyNameBox.Checked = if ($sv -and $sv -ne $NormalWord) { Test-On $sv } else { $true }
    $page.Controls.Add($script:AllyNameBox)

    $script:NameBox.Add_TextChanged({ if (-not $script:MemberTouched) { $script:Syncing = $true; $script:MemberBox.Text = "$($script:NameBox.Text.Trim()) Member"; $script:Syncing = $false } })
    $script:MemberBox.Add_TextChanged({ if (-not $script:Syncing) { $script:MemberTouched = $true } })
    Set-Tip $script:NameBox "Your faction's name. The mod's pop-ups use it, like ""Entering DedSec territory"" and ""DedSec are defending you"".`nUp to $NameMax letters: plain English letters, numbers and common symbols (not letters like n with a tilde). Mission text still says the 580s, and name changes are English only."
    Set-Tip $script:MemberBox "What your phone shows when you profile one of your people, next to the DedSec hood. It follows the faction name until you change it.`nUp to $NameMax letters, plain English letters, numbers and common symbols."
    Set-Tip $script:AllyNameBox 'On: people from every faction you tick on the Factions tab show this name and the DedSec hood on your phone. Off: they show their own, like "Bratva Gang Member".'

    # 2.0: your faction's symbol (phone + gang pop-ups); normal = the DedSec hood
    if ($ed.SymSpots.Count -and $script:SymbolList.Count) {
        [void](Add-Label $page 'Symbol' 16 222 420 $true)
        [void](Add-Note $page 'On your phone and in the gang pop-ups.' 16 244 420)
        New-SymbolPicker $page 16 268 '580s' $values['patch_symbol_580s'] 'DedSec hood (normal)' "your faction's"
    }

    # right side: presets (with a picture), then save / load the whole faction
    [void](Add-Label $page 'Quick start: presets' 468 14 232 $true)
    [void](Add-Note $page 'Full presets set everything. "Looks:" = only outfits, cars, symbol. "Gameplay:" = only allies, patrols. Use one of each to mix.' 468 36 232 50)
    $script:Presets = Get-Presets   # (an ArrayList; @() around it would wrap it in another list)
    $script:PresetBox = New-Object Windows.Forms.ComboBox
    $script:PresetBox.DropDownStyle = 'DropDownList'
    $script:PresetBox.DropDownHeight = 420
    $script:PresetBox.Location = New-Object Drawing.Point 468, 90
    $script:PresetBox.Width = 232
    foreach ($p in $script:Presets) { [void]$script:PresetBox.Items.Add($p.Label) }
    $page.Controls.Add($script:PresetBox)
    $script:PresetNote = Add-Note $page '' 468 120 232 96
    $script:PresetPic = New-Object Windows.Forms.PictureBox
    $script:PresetPic.Location = New-Object Drawing.Point 712, 14
    $script:PresetPic.Size = New-Object Drawing.Size ($PresetPicW + 2), ($PresetPicH + 2)
    $script:PresetPic.BackColor = [Drawing.Color]::FromArgb(40, 44, 52)
    $script:PresetPic.BorderStyle = 'FixedSingle'
    $page.Controls.Add($script:PresetPic)
    $script:PresetTimer = New-Object Windows.Forms.Timer
    $script:PresetTimer.Interval = 250
    $script:PresetTimer.Add_Tick({ Step-PresetPicture })
    $script:PresetBox.Add_SelectedIndexChanged({
        $i = $script:PresetBox.SelectedIndex; $script:PresetNote.Text = if ($i -ge 0) { $script:Presets[$i].Note } else { '' }
        Request-PresetPicture
    })
    if ($script:Presets.Count) { $script:PresetBox.SelectedIndex = 0 }
    $b = New-Object Windows.Forms.Button
    $b.Text = 'Use this preset'
    $b.Location = New-Object Drawing.Point 468, 224
    $b.Size = New-Object Drawing.Size 232, 26
    $b.Enabled = [bool]$script:Presets.Count
    $b.Add_Click({ Use-Preset })
    $page.Controls.Add($b)
    # 3.0: undo the last preset / surprise, and a random "Looks:" + "Gameplay:" pair
    $script:UndoButton = New-Object Windows.Forms.Button
    $script:UndoButton.Text = 'Undo preset'
    $script:UndoButton.Location = New-Object Drawing.Point 468, 256
    $script:UndoButton.Size = New-Object Drawing.Size 112, 26
    $script:UndoButton.Enabled = $false
    $script:UndoButton.Add_Click({ Undo-Preset })
    $page.Controls.Add($script:UndoButton)
    Set-Tip $script:UndoButton 'Puts the window back to how it was before the last preset or surprise (press again to go back further). Only the window: nothing changes in the game until you press Save and apply.'
    $sb = New-Object Windows.Forms.Button
    $sb.Text = 'Surprise me'
    $sb.Location = New-Object Drawing.Point 588, 256
    $sb.Size = New-Object Drawing.Size 112, 26
    $sb.Enabled = [bool]$script:Presets.Count
    $sb.Add_Click({ Use-SurprisePreset })
    $page.Controls.Add($sb)
    Set-Tip $sb 'A random "Looks:" preset plus a random "Gameplay:" preset: new clothes, cars and symbol, new allies and patrols. Your names stay. Press again for another, or Undo preset.'
    Set-Tip $script:PresetBox 'Ready-made factions. Full presets set everything; "Looks:" presets only change outfits, cars and symbol (your allies and patrols stay); "Gameplay:" presets only change allies and patrols (your looks stay). Use a "Looks:" one and a "Gameplay:" one to mix them. Pick one to see what it does, then press Use this preset.'
    Set-Tip $script:PresetPic 'How this preset''s crew look (one of their outfits).'
    Set-Tip $b 'Puts the preset into this window. Full: names, allies, looks, cars, symbol and patrols. Looks: outfits, cars, symbol. Gameplay: allies, police patrols, crew and enemy patrols. Health, weapons and your designs always stay as they are. Nothing changes in the game until you press Save and apply.'

    [void](Add-Label $page 'Save or share your faction' 468 300 392 $true)
    [void](Add-Note $page 'Your whole faction in one file, to keep or send to a friend.' 468 322 392)
    $b = New-Object Windows.Forms.Button
    $b.Text = 'Save my faction...'
    $b.Location = New-Object Drawing.Point 468, 350
    $b.Size = New-Object Drawing.Size 190, 26
    $b.Add_Click({ Save-Faction })
    $page.Controls.Add($b)
    Set-Tip $b 'Saves your whole faction to one file (in Documents\DedSec Crew factions) to keep or share.'
    $b = New-Object Windows.Forms.Button
    $b.Text = 'Load a faction...'
    $b.Location = New-Object Drawing.Point 670, 350
    $b.Size = New-Object Drawing.Size 190, 26
    $b.Add_Click({ Open-Faction })
    $page.Controls.Add($b)
    Set-Tip $b 'Opens a faction file (yours or a friend''s). It goes into this window; press Save and apply to use it.'

    # ----- factions: which ones are on your side -----
    $script:FactionBoxes = @{}
    $script:CarBoxes = @{}
    $script:FactionOutfitOpts = @(Get-FactionOutfitOptions $ed)
    # Faction editor: the list on the left picks a faction; its page on the right changes it, ally or enemy: on your
    # side or not, its car, what your phone calls them, the health and weapon of each of its types, and its looks.
    $script:FNameBoxes = @{}; $script:FHealthBoxes = @{}; $script:FGunBoxes = @{}
    $script:FactionPanels = @(); $script:FactionIds = @(); $script:FactionList = $null
    if ($ed.Factions.Count) {
        $page = New-Page 'Factions'
        $script:FactionsPage = $page
        $choices = Get-WeaponChoices $ed
        [void](Add-Label $page 'Factions' 16 14 208 $true)
        [void](Add-Note $page 'Pick a faction to change it, on your side or not.' 16 36 210 34)
        $script:FactionList = New-Object Windows.Forms.ListBox
        $script:FactionList.Location = New-Object Drawing.Point 16, 74
        $script:FactionList.Size = New-Object Drawing.Size 208, 200
        $script:FactionList.IntegralHeight = $false
        $page.Controls.Add($script:FactionList)
        Set-Tip $script:FactionList 'Click a faction to change it on the right. (ally) = on your side; (changed) = you changed something about them.'
        $sw = Get-KeyNormal ($KeyOptions | Where-Object { $_.Bind -eq 'switch_ally' }) $ed
        $gk = Add-Note $page "Good to know: untick a faction before its own story missions. In game, $sw switches which faction F2 calls." 16 284 208 70
        Set-Tip $gk "Story missions: regular enemies from a faction you ticked will probably be friendly in that faction's missions.`nCalling: F2 calls the 580s while they're ticked, otherwise the first faction you ticked. $sw switches in game (Keys tab: other keys).`nTheir areas say ""Entering <your faction name> territory""."
        # (3.0: who drives the city's police patrols moved to the Patrols tab, Add-CityPatrols)
        if ($ed.Patrols.Count) { [void](Add-Note $page 'Who drives the city''s police patrols: on the Patrols tab.' 16 360 208 34) }
        foreach ($f in $ed.Factions) {
            $fid = $f.Id
            $script:FactionIds += $fid
            [void]$script:FactionList.Items.Add($f.Label)
            $pn = New-Object Windows.Forms.Panel
            $pn.Location = New-Object Drawing.Point 240, 10; $pn.Size = New-Object Drawing.Size 630, 500; $pn.Visible = $false; $pn.AutoScroll = $true
            $page.Controls.Add($pn)
            $script:FactionPanels += $pn
            [void](Add-Label $pn $f.Label 0 4 400 $true)
            # (everything on a faction page stays left of x 606: pages with many unit types get a scroll bar, and
            # anything under it made a sideways scroll bar too)
            [void](Add-Note $pn ([string]$FactionNotes[$fid]) 0 26 604)
            # on your side
            $cb = New-Object Windows.Forms.CheckBox
            $cb.Text = 'On your side'; $cb.Location = New-Object Drawing.Point 0, 52; $cb.Size = New-Object Drawing.Size 130, 24
            $cb.Tag = ($f.Normal -eq 'on')
            $sv = ([string]$values[$f.Option]).Trim().ToLower()
            $cb.Checked = if ($sv -and $sv -ne $NormalWord) { Test-On $sv } else { [bool]$cb.Tag }
            $cb.Add_CheckedChanged({ Update-FactionList })
            $pn.Controls.Add($cb)
            Set-Tip $cb "Tick to put $($f.Label) on your side: the people who spawn on their turf fight for you, get the crew dot and outline, and your phone shows your faction's name on them. Untick = they're enemies, as in the normal game (everything else on this page still works)."
            $script:FactionBoxes[$f.Option] = $cb
            # the car they drive (ally or enemy)
            if (@($ed.VSlots | Where-Object { $_.Faction -eq $fid }).Count) {
                [void](Add-Note $pn 'Car:' 146 55 34)
                $cc = New-Object Windows.Forms.ComboBox; $cc.DropDownStyle = 'DropDownList'; $cc.DropDownHeight = 420
                $cc.Location = New-Object Drawing.Point 182, 52; $cc.Width = 200
                [void]$cc.Items.Add('Their own'); $tags = @('own')
                foreach ($pk in $ed.VPicks) { [void]$cc.Items.Add($pk.Label); $tags += $pk.Id }
                $cc.Tag = $tags
                $cv = ([string]$values["patch_car_$fid"]).Trim().ToLower(); $ix = [array]::IndexOf($tags, $cv)
                $cc.SelectedIndex = if ($ix -ge 0) { $ix } else { 0 }
                $cc.Add_SelectedIndexChanged({ Update-FactionList })
                $pn.Controls.Add($cc); $script:CarBoxes[$fid] = $cc
                Set-Tip $cc "The car $($f.Label) drive, on your side or not. Their own = the game's normal cars. While they're on your side, their cars show a green icon on the map."
            }
            # looks: the Outfits tab, with this faction picked
            $db = New-Object Windows.Forms.Button
            $db.Text = 'Dress them...'; $db.Location = New-Object Drawing.Point 394, 51; $db.Size = New-Object Drawing.Size 130, 26; $db.Tag = $fid
            $db.Enabled = ($fid -eq '580s') -or [bool]($script:FactionOutfitOpts | Where-Object { $_.Faction -eq $fid })
            $db.Add_Click({ param($s, $e) Open-DressFor $s.Tag })
            $pn.Controls.Add($db)
            Set-Tip $db "Opens the Outfits tab with $($f.Label) picked under Dress: give them any look (empty lists = their own gear)."
            if ($fid -eq '580s') {
                [void](Add-Note $pn 'Your crew. Their name and symbol are on the Your faction tab, their health and weapons on the Health and weapons tab, their looks on the Outfits tab.' 0 92 604 34)
                continue
            }
            # what your phone shows on them
            if ($FNameLines.Contains($fid)) {
                [void](Add-Label $pn 'Phone name:' 0 94 92 $false)
                $nb = New-Object Windows.Forms.TextBox
                $nb.Location = New-Object Drawing.Point 96, 91; $nb.Width = 200; $nb.MaxLength = $FNameMax
                $nv = [string]$values["patch_fname_$fid"]; $nb.Text = if ($nv -and $nv -ne $NormalWord) { $nv } else { '' }
                $nb.Add_TextChanged({ Update-FactionList })
                $pn.Controls.Add($nb); $script:FNameBoxes[$fid] = $nb
                [void](Add-Note $pn "empty = normal: $($FNameNormal[$fid])$(if ($fid -eq 'police') { ' (and ranks)' })" 304 94 300)
                Set-Tip $nb "What your phone shows when you profile one of them while they're not on your side (on your side, with the box on the Your faction tab ticked, they show your faction's name). Up to $FNameMax letters. English text only."
            }
            # 2.0: their name in the gang pop-ups, and their symbol
            if ($PopupLines.Contains($fid)) {
                [void](Add-Label $pn 'Pop-up name:' 0 123 92 $false)
                $ub = New-Object Windows.Forms.TextBox
                $ub.Location = New-Object Drawing.Point 96, 120; $ub.Width = 200; $ub.MaxLength = $PopupMax
                $uv = [string]$values["patch_popup_$fid"]; $ub.Text = if ($uv -and $uv -ne $NormalWord) { $uv } else { '' }
                $ub.Add_TextChanged({ Update-FactionList })
                $pn.Controls.Add($ub); $script:PopupBoxes[$fid] = $ub
                [void](Add-Note $pn "empty = normal: $($PopupNormal[$fid])" 304 123 300)
                Set-Tip $ub "Their name in the gang pop-ups, like ""$($PopupNormal[$fid]) have engaged you in combat"" or ""... are in conflict with ..."". Up to $PopupMax letters. English text only."
            }
            $top = 152
            if (@($ed.SymSpots | Where-Object { $_.Faction -eq $fid }).Count -and $script:SymbolList.Count) {
                [void](Add-Label $pn 'Symbol:' 0 158 92 $false)
                New-SymbolPicker $pn 96 152 $fid $values["patch_symbol_$fid"] 'their own (normal)' (Get-Possessive $f.Label)
                $top = 216
            }
            # each type's health and weapon
            [void](Add-Label $pn 'Health' 0 $top 200 $true)
            [void](Add-Label $pn 'Weapons' 244 $top 200 $true)
            $y = $top + 24
            foreach ($g in ($GroupOrder + @($ed.AHealth | Where-Object { $_.Faction -eq $fid -and $GroupOrder -notcontains $_.Group } | ForEach-Object { $_.Group } | Select-Object -Unique))) {
                $rows = @($ed.AHealth | Where-Object { $_.Faction -eq $fid -and $_.Group -eq $g }); if (-not $rows.Count) { continue }
                $normal = [double]$rows[0].Default
                $name = "patch_fhealth_$($fid)_$g"
                [void](Add-Label $pn $(if ($GroupLabels[$g]) { $GroupLabels[$g] } else { $g }) 8 ($y + 3) 126 $false)
                $b = New-Object Windows.Forms.NumericUpDown
                $b.Minimum = $HealthLow; $b.Maximum = $HealthHigh; $b.Increment = 50
                $b.Location = New-Object Drawing.Point 136, $y; $b.Width = 82; $b.Tag = $normal
                $n = 0.0; $ok = [double]::TryParse(([string]$values[$name]), [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)
                $b.Value = if ($ok -and $n -ge $HealthLow -and $n -le $HealthHigh) { [decimal][int]$n } else { [decimal][Math]::Round($normal) }
                $b.Add_ValueChanged({ Update-FactionList })
                $pn.Controls.Add($b); $script:FHealthBoxes[$name] = $b
                Set-Tip $b "$($f.Label), $(if ($GroupLabels[$g]) { $GroupLabels[$g].ToLower() } else { $g }): how much damage they take before they go down. Normal: $([Math]::Round($normal)). Up to $HealthHigh. This wins over ""Factions you tick use these too""."
                $y += 27
            }
            $y = $top + 24
            foreach ($sl in ($SlotOrder + @($ed.AGuns | Where-Object { $_.Faction -eq $fid -and $SlotOrder -notcontains $_.Slot } | ForEach-Object { $_.Slot } | Select-Object -Unique))) {
                if (-not ($ed.AGuns | Where-Object { $_.Faction -eq $fid -and $_.Slot -eq $sl } | Select-Object -First 1)) { continue }
                $name = "patch_fgun_$($fid)_$sl"
                [void](Add-Label $pn $(if ($GunLabels[$sl]) { $GunLabels[$sl] } else { $sl }) 252 ($y + 3) 150 $false)
                $c = New-WeaponBox $pn 404 $y 200 $values[$name] $choices
                $c.Add_SelectedIndexChanged({ Update-FactionList })
                $script:FGunBoxes[$name] = $c
                Set-PickTip $c "What $(Get-Possessive $f.Label) $(if ($GunLabels[$sl]) { $GunLabels[$sl].ToLower() } else { $sl }) carry. Normal keeps their own. This wins over ""Factions you tick use these too""."
                $y += 27
            }
        }
        $script:FactionList.Add_SelectedIndexChanged({ Show-FactionPanel })
        $script:FactionList.SelectedIndex = 0
    }

    # ----- health and weapons (one tab) -----
    $page = New-Page 'Health and weapons'
    [void](Add-Label $page 'Health' 16 14 360 $true)
    [void](Add-Note $page 'Higher = harder to kill.' 16 36 360)
    $HealthNames = @{ gunman = 'Gunmen'; gunman_armor = 'Armoured gunmen'; marksman = 'Marksmen'; jammer = 'Jammers'; grenadier = 'Grenadiers'; enforcer = 'Enforcers' }
    $script:HealthBoxes = @{}
    $y = 64
    foreach ($opt in $HealthOptions) {
        $normal = [int](@($ed.Spots | Where-Object { $_.Group -eq $opt.Group })[0].Default)
        [void](Add-Label $page $(if ($HealthNames[$opt.Group]) { $HealthNames[$opt.Group] } else { $opt.Label }) 24 ($y + 3) 128 $false)
        $b = New-Object Windows.Forms.NumericUpDown
        $b.Minimum = $HealthLow
        $b.Maximum = $HealthHigh
        $b.Increment = 50
        $b.Location = New-Object Drawing.Point 156, $y
        $b.Width = 80
        $b.Tag = $normal
        $t = [string]$values[$opt.Name]
        $n = 0.0
        $ok = [double]::TryParse($t, [Globalization.NumberStyles]::Float, [Globalization.CultureInfo]::InvariantCulture, [ref]$n)
        $b.Value = if ($ok -and $n -ge $HealthLow -and $n -le $HealthHigh) { [decimal][int]$n } else { [decimal]$normal }
        $page.Controls.Add($b)
        Add-NormalNote $page $b 244 ($y + 3) $normal $normal
        Set-Tip $b "$($opt.Label): how much damage they take before they go down. Normal: $normal. Up to $HealthHigh (close to unkillable)."
        $script:HealthBoxes[$opt.Name] = $b
        $y += 32
    }
    $script:StatsBoxes = @()
    $sv = ([string]$values[$AllyStatsOption]).Trim().ToLower()
    $script:StatsStart = ($sv -and $sv -ne $NormalWord -and (Test-On $sv))

    [void](Add-Label $page 'Weapons' 410 14 450 $true)
    [void](Add-Note $page 'Normal keeps their own. Extras like grenades are in brackets.' 410 36 450)
    $labels = New-Object System.Collections.ArrayList
    $names = New-Object System.Collections.ArrayList
    foreach ($type in $WeaponOrder) {
        foreach ($w in ($ed.Weapons.Keys | Sort-Object)) {
            $info = $ed.WeaponInfo[$w]
            if (-not $info -or $info.Type -ne $type) { continue }
            $text = "$type - $w"
            if ($info.Extras) { $text += "  ($($info.Extras))" }
            [void]$labels.Add($text)
            [void]$names.Add($w)
        }
    }
    $script:GunBoxes = @{}
    $y = 64
    foreach ($opt in $GunOptions) {
        [void](Add-Label $page $GunLabels[$opt.Slot] 410 ($y + 3) 150 $false)
        $c = New-Object Windows.Forms.ComboBox
        $c.DropDownStyle = 'DropDownList'
        $c.DropDownHeight = 320
        $c.Location = New-Object Drawing.Point 562, $y
        $c.Width = 298
        $c.DropDownWidth = 440
        $tag = New-Object System.Collections.ArrayList
        [void]$c.Items.Add('Normal'); [void]$tag.Add($NormalWord)
        foreach ($i in 0..($labels.Count - 1)) { [void]$c.Items.Add($labels[$i]); [void]$tag.Add($names[$i]) }
        $now = ([string]$values[$opt.Name]).ToLower()
        if ($now -and $now -ne $NormalWord -and -not $tag.Contains($now)) { [void]$c.Items.Add($now); [void]$tag.Add($now) }
        $c.Tag = $tag
        $c.SelectedIndex = if ($now -and $tag.Contains($now)) { $tag.IndexOf($now) } else { 0 }
        $page.Controls.Add($c)
        Set-PickTip $c "What $($GunLabels[$opt.Slot].ToLower()) carry. Normal keeps their own weapon. Extras that come with a weapon, like grenades, are in brackets."
        $script:GunBoxes[$opt.Name] = $c
        $y += 32
    }
    # one tick box for both: your changes go to the factions you tick
    if ($ed.AHealth.Count -or $ed.AGuns.Count) { Add-StatsBox $page ($y + 14) }

    # ----- outfits -----
    $page = New-Page 'Outfits'
    $script:WhoBox = $null
    if ($script:FactionOutfitOpts.Count) {
        # who these lists dress: your crew (580s, with looks) or another faction (its own lists)
        [void](Add-Label $page 'Dress:' 16 14 46 $true)
        $script:WhoBox = New-Object Windows.Forms.ComboBox
        $script:WhoBox.DropDownStyle = 'DropDownList'
        $script:WhoBox.Location = New-Object Drawing.Point 64, 10
        $script:WhoBox.Width = 200
        $script:WhoIds = @('580s'); [void]$script:WhoBox.Items.Add($CrewWho)
        foreach ($f in $ed.Factions) {
            if ($f.Id -eq '580s' -or -not ($script:FactionOutfitOpts | Where-Object { $_.Faction -eq $f.Id })) { continue }
            $script:WhoIds += $f.Id; [void]$script:WhoBox.Items.Add($f.Label)
        }
        $page.Controls.Add($script:WhoBox)
        $script:WhoNote = Add-Note $page '' 276 14 360
    } else {
        [void](Add-Label $page 'Pick a look. It covers men and women, and crew stay crew whatever they wear.' 16 14 620 $false)
    }
    $script:PackBox = New-Object Windows.Forms.ComboBox
    $script:PackBox.DropDownStyle = 'DropDownList'
    $script:PackBox.DropDownHeight = 320
    $script:PackBox.Location = New-Object Drawing.Point 16, 38
    $script:PackBox.Width = 320
    [void]$script:PackBox.Items.Add("Normal (the crew's own gear)")
    $script:PackList = @(Get-Packs $ed)
    foreach ($p in $script:PackList) { [void]$script:PackBox.Items.Add($p.Label) }
    [void]$script:PackBox.Items.Add($Choice)
    $page.Controls.Add($script:PackBox)

    $mix = New-Object Windows.Forms.Panel
    $mix.Location = New-Object Drawing.Point 8, 72
    $mix.Size = New-Object Drawing.Size 636, 396
    $page.Controls.Add($mix)
    $script:MixPanel = $mix
    [void](Add-Label $mix 'Or make your own mix' 8 2 148 $true)
    [void](Add-Note $mix '(up to 10 for men and 10 for women)' 160 2 300)
    [void](Add-Label $mix 'Group:' 8 28 50 $false)
    $script:GroupBox = New-Object Windows.Forms.ComboBox
    $script:GroupBox.DropDownStyle = 'DropDownList'
    $script:GroupBox.DropDownHeight = 420
    $script:GroupBox.Location = New-Object Drawing.Point 60, 24
    $script:GroupBox.Width = 248
    $mix.Controls.Add($script:GroupBox)
    [void](Add-Label $mix 'Show:' 8 54 50 $false)
    $script:SexBox = New-Object Windows.Forms.ComboBox
    $script:SexBox.DropDownStyle = 'DropDownList'
    $script:SexBox.Location = New-Object Drawing.Point 60, 50
    $script:SexBox.Width = 130
    foreach ($s in $SexChoices) { [void]$script:SexBox.Items.Add($s) }
    $mix.Controls.Add($script:SexBox)
    $pb = New-Object Windows.Forms.Button
    $pb.Text = 'Pictures'; $pb.Location = New-Object Drawing.Point 200, 49; $pb.Size = New-Object Drawing.Size 108, 24
    $pb.Add_Click({ Open-OutfitPictures })
    $mix.Controls.Add($pb)
    $script:OutfitPicsButton = $pb
    [void](Add-Label $mix 'Search:' 8 80 50 $false)
    $script:SearchBox = New-Object Windows.Forms.TextBox
    $script:SearchBox.Location = New-Object Drawing.Point 60, 76
    $script:SearchBox.Width = 248
    $mix.Controls.Add($script:SearchBox)
    $script:ResultBox = New-Object Windows.Forms.ListBox
    $script:ResultBox.Location = New-Object Drawing.Point 8, 102
    $script:ResultBox.Size = New-Object Drawing.Size 300, 254
    $script:ResultBox.HorizontalScrollbar = $true
    $mix.Controls.Add($script:ResultBox)
    $script:ResultNote = Add-Note $mix '' 8 362 620

    function Add-MixList($title, $gender, $y) {
        [void](Add-Label $script:MixPanel $title 322 $y 300 $true)
        $list = New-Object Windows.Forms.ListBox
        $list.Location = New-Object Drawing.Point 322, ($y + 22)
        $list.Size = New-Object Drawing.Size 300, 108
        $list.HorizontalScrollbar = $true
        $script:MixPanel.Controls.Add($list)
        $add = New-Object Windows.Forms.Button
        $add.Text = 'Add selected'
        $add.Location = New-Object Drawing.Point 322, ($y + 132)
        $add.Size = New-Object Drawing.Size 120, 26
        $add.Tag = $gender
        $add.Add_Click({ param($s, $e) Add-Outfit $s.Tag })
        $script:MixPanel.Controls.Add($add)
        $rem = New-Object Windows.Forms.Button
        $rem.Text = 'Remove'
        $rem.Location = New-Object Drawing.Point 450, ($y + 132)
        $rem.Size = New-Object Drawing.Size 90, 26
        $rem.Tag = $list
        $rem.Add_Click({ param($s, $e) if ($s.Tag.SelectedIndex -ge 0) { $s.Tag.Items.RemoveAt($s.Tag.SelectedIndex) } })
        $script:MixPanel.Controls.Add($rem)
        $list.Add_SelectedIndexChanged({ param($s, $e) if ($s.SelectedItem) { Show-PreviewNice ([string]$s.SelectedItem) } })
        Set-Tip $add 'Adds the outfit picked in the list on the left to this list (up to 10). Each person gets one of them at random.'
        Set-Tip $rem 'Takes the picked outfit out of this list.'
        Set-Tip $list 'Click an outfit to see it in the preview.'
        return $list
    }
    $script:MenBox = Add-MixList "Men's outfits" 'M' 24
    $script:WomenBox = Add-MixList "Women's outfits" 'F' 192

    # the outfits, in groups with readable names (tool\kit_labels.ps1 + KitLabels.cs; the settings file keeps the game's names)
    $script:KitRows = Get-KitRows $ed.Kits
    $script:KitByFull = @{}
    $script:KitByName = @{}
    foreach ($row in $script:KitRows) { $script:KitByFull[$row.Full] = $row; $script:KitByName[$row.Name] = $row }
    [void]$script:GroupBox.Items.Add($Everything)
    foreach ($g in (Get-KitGroupList $script:KitRows)) { [void]$script:GroupBox.Items.Add($g) }
    $script:GroupBox.SelectedIndex = 0
    $script:SexBox.SelectedIndex = 0
    $script:GroupBox.Add_SelectedIndexChanged({ Update-Results })
    $script:SexBox.Add_SelectedIndexChanged({ Update-Results })
    # preview (right side): the outfit you click, drawn from your own game files
    $script:OutfitsPage = $page
    [void](Add-Label $page 'Preview' 656 14 100 $true)
    [void](Add-ZoomBox $page)
    $script:PreviewBox = New-Object Windows.Forms.PictureBox
    $script:PreviewBox.Location = New-Object Drawing.Point 656, 36
    $script:PreviewBox.Size = New-Object Drawing.Size $PreviewW, $PreviewH
    $script:PreviewBox.BackColor = [Drawing.Color]::FromArgb(40, 44, 52)
    $script:PreviewBox.BorderStyle = 'FixedSingle'
    $page.Controls.Add($script:PreviewBox)
    $script:PreviewNote = Add-Note $page 'Click an outfit to see it here.' 656 410 212 32
    $left = New-Object Windows.Forms.Button
    $left.Text = '< Turn'
    $left.Location = New-Object Drawing.Point 656, 444
    $left.Size = New-Object Drawing.Size 102, 24
    $left.Add_Click({ Turn-Preview -45 })
    $page.Controls.Add($left)
    $right = New-Object Windows.Forms.Button
    $right.Text = 'Turn >'
    $right.Location = New-Object Drawing.Point 766, 444
    $right.Size = New-Object Drawing.Size 102, 24
    $right.Add_Click({ Turn-Preview 45 })
    $page.Controls.Add($right)
    $script:ResultBox.Add_SelectedIndexChanged({ if ($script:ResultBox.SelectedItem) { Show-PreviewNice ([string]$script:ResultBox.SelectedItem) } })
    $script:PackBox.Add_SelectedIndexChanged({ Show-PackPreview })
    if ($script:WhoBox) { Set-Tip $script:WhoBox 'Whose outfits you''re setting: your crew (the 580s), or another faction you can dress. Each has its own lists.' }
    Set-Tip $script:PackBox 'A ready-made look that covers men and women. Pick My own mix to choose outfits one by one below.'
    Set-Tip $script:GroupBox 'Shows one group of outfits at a time, like police or a gang.'
    Set-Tip $script:SexBox 'Show men''s outfits, women''s, or both.'
    Set-Tip $script:OutfitPicsButton 'See this group''s outfits as pictures and click one to add it.'
    Set-Tip $script:SearchBox 'Type part of a name, like hoodie or police.'
    Set-Tip $script:ResultBox 'Click an outfit to see it in the preview, then Add selected puts it in a list on the right.'
    Set-Tip $script:PreviewBox 'The outfit you clicked, drawn from your own game files.'
    Set-Tip $left 'Turn the picture.'; Set-Tip $right 'Turn the picture.'
    $script:PreviewTimer = New-Object Windows.Forms.Timer
    $script:PreviewTimer.Interval = 100
    $script:PreviewTimer.Add_Tick({ Update-Preview })

    $script:SearchTimer = New-Object Windows.Forms.Timer
    $script:SearchTimer.Interval = 250
    $script:SearchTimer.Add_Tick({ $script:SearchTimer.Stop(); Update-Results })
    $script:SearchBox.Add_TextChanged({ $script:SearchTimer.Stop(); $script:SearchTimer.Start() })

    Set-MixList $script:MenBox $values['patch_outfit_male']
    Set-MixList $script:WomenBox $values['patch_outfit_female']
    $script:WhoCurrent = '580s'
    $script:FactionMix = $null
    if ($script:WhoBox) {
        $script:FactionMix = @{}
        foreach ($id in $script:WhoIds) { $script:FactionMix[$id] = @{ male = @(); female = @() } }
        $script:FactionMix['580s']['male'] = @(Get-FullNames $values['patch_outfit_male'])
        $script:FactionMix['580s']['female'] = @(Get-FullNames $values['patch_outfit_female'])
        foreach ($opt in $script:FactionOutfitOpts) { $script:FactionMix[$opt.Faction][$opt.Gender] = @(Get-FullNames $values[$opt.Name]) }
        $script:WhoBox.SelectedIndex = 0
        $script:WhoBox.Add_SelectedIndexChanged({ Switch-Who })
        Show-WhoMix
    }
    $packId = ([string]$values['patch_outfit_pack']).ToLower()
    $pack = $script:PackList | Where-Object { $_.Id -eq $packId } | Select-Object -First 1
    if ($pack) { $script:PackBox.SelectedItem = $pack.Label }
    elseif ($script:MenBox.Items.Count -or $script:WomenBox.Items.Count) { $script:PackBox.SelectedItem = $Choice }
    else { $script:PackBox.SelectedIndex = 0 }
    Update-Results

    # ----- character maker -----
    $script:DesignSpecs = @{}
    $script:DesignNames = @{}
    foreach ($dz in $ed.Designs) { $nv = ([string]$values[(Get-NameOption $dz)]) -replace '[^A-Za-z0-9 \-]', ''; if ($nv -and $nv -ne $NormalWord) { $script:DesignNames[$dz.Option] = $nv.Trim() } }
    foreach ($dz in $ed.Designs) {
        $sv = [string]$values[$dz.Option]
        $script:DesignSpecs[$dz.Option] = if ($sv -and $sv -ne $NormalWord) { $sv.ToUpper() } else { $dz.Normal }
    }
    if ($ed.Designs.Count) {
        $page = New-Page 'Character maker'
        $script:DesignPage = $page
        [void](Add-Label $page 'Design:' 16 14 60 $false)
        $script:DesignBox = New-Object Windows.Forms.ComboBox
        $script:DesignBox.DropDownStyle = 'DropDownList'
        $script:DesignBox.Location = New-Object Drawing.Point 80, 10
        $script:DesignBox.Width = 150
        foreach ($dz in $ed.Designs) { [void]$script:DesignBox.Items.Add((Get-DesignName $dz)) }
        $page.Controls.Add($script:DesignBox)
        $b = New-Object Windows.Forms.Button
        $b.Text = 'Back to normal'
        $b.Location = New-Object Drawing.Point 240, 9
        $b.Size = New-Object Drawing.Size 120, 24
        $b.Add_Click({ $dz = Get-CurrentDesign; if ($dz) { $script:DesignSpecs[$dz.Option] = $dz.Normal; Show-DesignRows } })
        $page.Controls.Add($b)
        Set-Tip $script:DesignBox 'Which of your 10 designs you''re changing: men 1-5 and women 1-5.'
        Set-Tip $b 'Puts this design back to its normal look (a crew militia look).'
        $b = New-Object Windows.Forms.Button
        $b.Text = 'Use my designs'
        $b.Location = New-Object Drawing.Point 368, 9
        $b.Size = New-Object Drawing.Size 130, 24
        $b.Add_Click({ Use-Designs })
        $page.Controls.Add($b)
        Set-Tip $b 'Puts your changed designs in your crew''s outfit lists (Outfits tab), so your crew wear them in game.'
        $b = New-Object Windows.Forms.Button
        $b.Text = 'From an outfit...'
        $b.Location = New-Object Drawing.Point 506, 9
        $b.Size = New-Object Drawing.Size 144, 24
        $b.Add_Click({ Open-OutfitStarter })
        $page.Controls.Add($b)
        Set-Tip $b 'Start this design from any outfit in the game, then change the pieces you want.'
        $script:DesignState = Add-Note $page '' 16 40 206
        $b = New-Object Windows.Forms.Button
        $b.Text = 'Share...'
        $b.Location = New-Object Drawing.Point 226, 36
        $b.Size = New-Object Drawing.Size 96, 24
        $b.Add_Click({ Open-ShareDialog })
        $page.Controls.Add($b)
        Set-Tip $b 'Copy this design as a short code to share, or paste a code from someone else.'
        [void](Add-Label $page 'Name:' 330 40 44 $false)
        $script:NameBoxDesign = New-Object Windows.Forms.TextBox
        $script:NameBoxDesign.Location = New-Object Drawing.Point 376, 37; $script:NameBoxDesign.Width = 122; $script:NameBoxDesign.MaxLength = 24
        $script:NameBoxDesign.Add_TextChanged({
            if ($script:Filling -or $script:NamingDesign) { return }
            $dz = Get-CurrentDesign; if (-not $dz) { return }
            $txt = ($script:NameBoxDesign.Text -replace '[^A-Za-z0-9 \-]', '').Trim()
            $script:DesignNames[$dz.Option] = $txt
            $script:NamingDesign = $true
            $i = $script:DesignBox.SelectedIndex; if ($i -ge 0) { $script:DesignBox.Items[$i] = Get-DesignName $dz }
            $script:NamingDesign = $false
        })
        $page.Controls.Add($script:NameBoxDesign)
        $b = New-Object Windows.Forms.Button
        $b.Text = 'Surprise me'
        $b.Location = New-Object Drawing.Point 506, 36
        $b.Size = New-Object Drawing.Size 144, 24
        $b.Add_Click({ New-RandomDesign })
        $page.Controls.Add($b)
        Set-Tip $b 'Makes a random design. Press it again for another one.'
        Set-Tip $script:NameBoxDesign 'A name for this design. Only this window shows it.'
        $script:DesignRows = @()
        $y = 64
        for ($s = 0; $s -lt 12; $s++) {
            [void](Add-Label $page ($DesignLabels[$s] + ':') 16 ($y + 4) 112 $false)
            $pc = New-Object Windows.Forms.ComboBox
            $pc.DropDownStyle = 'DropDownList'; $pc.DropDownHeight = 420
            $pc.Location = New-Object Drawing.Point 130, $y; $pc.Width = 340; $pc.Enabled = $false; $pc.Tag = $s
            $pc.Add_SelectedIndexChanged({ param($sender, $e) Set-DesignChanged $sender.Tag $true })
            $page.Controls.Add($pc)
            $cc = New-Object Windows.Forms.ComboBox
            $cc.DropDownStyle = 'DropDownList'
            $cc.Location = New-Object Drawing.Point 478, $y; $cc.Width = 120; $cc.Enabled = $false; $cc.Tag = $s
            $cc.Add_SelectedIndexChanged({ param($sender, $e) Set-DesignChanged $sender.Tag $false })
            $page.Controls.Add($cc)
            $pb = New-Object Windows.Forms.Button
            $pb.Text = 'Pics'; $pb.Location = New-Object Drawing.Point 604, ($y - 1); $pb.Size = New-Object Drawing.Size 46, 24
            $pb.Enabled = $false; $pb.Tag = $s
            $pb.Add_Click({ param($sender, $e) Open-PiecePicker $sender.Tag })
            $page.Controls.Add($pb)
            Set-Tip $pc "$($DesignLabels[$s]): pick a piece."
            Set-Tip $cc 'The colour versions of this piece.'
            Set-Tip $pb "Pick the $($DesignLabels[$s].ToLower()) from pictures."
            $script:DesignRows += [pscustomobject]@{ Piece = $pc; Colour = $cc; Pics = $pb; Items = (New-Object System.Collections.ArrayList) }
            $y += 31
        }
        [void](Add-Label $page 'Preview' 656 14 100 $true)
    [void](Add-ZoomBox $page)
        $script:DesignPic = New-Object Windows.Forms.PictureBox
        $script:DesignPic.Location = New-Object Drawing.Point 656, 36
        $script:DesignPic.Size = New-Object Drawing.Size $PreviewW, $PreviewH
        $script:DesignPic.BackColor = [Drawing.Color]::FromArgb(40, 44, 52)
        $script:DesignPic.BorderStyle = 'FixedSingle'
        $page.Controls.Add($script:DesignPic)
        $script:DesignNote = Add-Note $page 'Open this tab to load the pieces.' 656 410 212 32
        $script:DesignYaw = 180
        $l = New-Object Windows.Forms.Button
        $l.Text = '< Turn'; $l.Location = New-Object Drawing.Point 656, 444; $l.Size = New-Object Drawing.Size 102, 24
        $l.Add_Click({ $script:DesignYaw = ($script:DesignYaw + 315) % 360; Show-DesignPreview })
        $page.Controls.Add($l)
        $r = New-Object Windows.Forms.Button
        $r.Text = 'Turn >'; $r.Location = New-Object Drawing.Point 766, 444; $r.Size = New-Object Drawing.Size 102, 24
        $r.Add_Click({ $script:DesignYaw = ($script:DesignYaw + 45) % 360; Show-DesignPreview })
        $page.Controls.Add($r)
        Set-Tip $l 'Turn the picture.'; Set-Tip $r 'Turn the picture.'
        Set-Tip $script:DesignPic 'Your design, drawn from your own game files.'
        $script:DesignBox.Add_SelectedIndexChanged({ if (-not $script:NamingDesign) { Show-DesignRows } })
        $script:DesignBox.SelectedIndex = 0
    }

    # ----- behaviour and radar -----
    Add-Rows (New-Page 'Crew behaviour') $BehaviourRows $values 26
    $pp = New-Page 'Patrols'
    Add-Rows $pp $PatrolRows $values
    Add-CityPatrols $pp $values
    Add-Rows (New-Page 'Radar') $RadarRows $values

    # ----- keys: written into the scripts' manifest.json on Save and apply -----
    $page = New-Page 'Keys'
    $script:KeysPage = $page
    [void](Add-Label $page 'Keys' 16 14 600 $true)
    [void](Add-Note $page 'If another mod already uses a key, a note says so. New keys work the next time the game starts.' 16 36 840)
    $script:KeyBoxes = @{}; $script:KeyNotes = @{}
    $script:OtherKeys = Get-OtherKeys $script:Game
    $keysNow = Get-CurrentKeys $script:Game
    $y = 80; $lastScript = ''
    foreach ($opt in $KeyOptions) {
        if ($opt.Script -ne $lastScript) {
            if ($lastScript) { $y += 8 }
            [void](Add-Label $page $(if ($opt.Script -eq 'dedseccrew') { 'Your crew' } else { 'Faction Radar' }) 16 $y 300 $true)
            $y += 26; $lastScript = $opt.Script
        }
        [void](Add-Label $page $opt.Label 24 ($y + 3) 250 $false)
        $c = New-Object Windows.Forms.ComboBox
        $c.DropDownStyle = 'DropDownList'; $c.DropDownHeight = 320
        $c.Location = New-Object Drawing.Point 280, $y; $c.Width = 120
        foreach ($k in $KeyList) { [void]$c.Items.Add((Get-KeyShow $k)) }
        # the settings file says which key; without a line there, the key the script has now
        $kv = Get-KeyName $values[$opt.Name]
        if (-not $kv) { $kv = Get-KeyName $keysNow[$opt.Name] }
        $kn = Get-KeyNormal $opt $ed
        if (-not $kv) { $kv = $kn }
        $c.SelectedIndex = [array]::IndexOf($KeyList, $kv)
        if ($null -eq $keysNow[$opt.Name]) { $c.Enabled = $false }
        $c.Add_SelectedIndexChanged({ Update-KeyNotes })
        $page.Controls.Add($c)
        Add-NormalNote $page $c 410 ($y + 3) ([array]::IndexOf($KeyList, $kn)) (Get-KeyShow $kn) 170
        $script:KeyNotes[$opt.Name] = Add-Label $page '' 586 ($y + 3) 280 $false 34; $script:KeyNotes[$opt.Name].Tag = 'warn'
        $why = if ($kn -ne $opt.Normal) { " (not $($opt.Normal) in this version, because WATCH_DOGS 2 Extended's trainer opens with $($opt.Normal))" } else { '' }
        Set-Tip $c "The key for: $($opt.Label.ToLower()). Normal: $(Get-KeyShow $kn)$why."
        $script:KeyBoxes[$opt.Name] = $c
        $y += 30
    }
    $y += 8
    [void](Add-Label $page 'In game' 16 $y 300 $true)
    $y += 26
    $w = New-Object Windows.Forms.CheckBox
    $wRow = @{ Key = 'welcome_notice'; Label = 'Show your keys in a pop-up once the game has loaded'; Normal = 'true' }
    $w.Text = $wRow.Label
    $w.Location = New-Object Drawing.Point 24, $y
    $w.Width = 520
    $w.Checked = if ($null -eq $values['welcome_notice']) { $true } else { Test-On $values['welcome_notice'] }
    $page.Controls.Add($w)
    $script:Plain['welcome_notice'] = @{ Row = $wRow; Control = $w }
    Set-Tip $w "A short pop-up after the game loads, like ""DedSec ready: F2 call, F3 waves, $(Get-KeyNormal ($KeyOptions | Where-Object { $_.Bind -eq 'switch_ally' }) $ed) switch faction""."
    # 3.0: DedSec Crew pages in the game's own Help (the settings engine writes them with the names)
    $y += 28
    $h = New-Object Windows.Forms.CheckBox
    $hRow = @{ Key = $HelpOption; Label = 'DedSec Crew pages in the game''s Help (pause menu) and loading screen tips'; Normal = 'true' }
    $h.Text = $hRow.Label
    $h.Location = New-Object Drawing.Point 24, $y
    $h.Width = 620; $h.Height = 21
    $h.Checked = if ($null -eq $values[$HelpOption]) { $true } else { Test-On $values[$HelpOption] }
    $page.Controls.Add($h)
    $script:Plain[$HelpOption] = @{ Row = $hRow; Control = $h }
    Set-Tip $h 'Two pages of the game''s Help (pause menu) become "DedSec Crew: Your Faction" and "DedSec Crew: Calls and Patrols", with your faction, allies, keys and patrols. They replace the game''s "Factions: Criminals" and "Enemy Reinforcement Calls" pages. 7 loading screen tips (the online / Ubisoft Club ones) become DedSec Crew tips too, about 1 in 10 loading screens. Off = the game''s own pages and tips. Needs Save and apply with the game closed. If your faction names leave no room in the game''s text, the names win and the pages are skipped.'

    # ----- bottom -----
    $script:Output = New-Object Windows.Forms.TextBox
    $script:Output.Multiline = $true
    $script:Output.ReadOnly = $true
    $script:Output.ScrollBars = 'Vertical'
    $script:Output.Location = New-Object Drawing.Point 8, 554
    $script:Output.Size = New-Object Drawing.Size 884, 42
    $script:Output.Text = 'Hold the mouse over anything for help. When you''re done: close the game, then press Save and apply.'
    $form.Controls.Add($script:Output)

    $script:NormalButton = New-Object Windows.Forms.Button
    $script:NormalButton.Text = 'Back to normal'
    $script:NormalButton.Location = New-Object Drawing.Point 8, 604
    $script:NormalButton.Size = New-Object Drawing.Size 130, 28
    $script:NormalButton.Add_Click({ Set-AllNormal })
    $form.Controls.Add($script:NormalButton)
    Set-Tip $script:NormalButton 'Puts everything in this window back to normal (your screen resolution stays). Nothing changes in the game until Save and apply.'

    $bug = New-Object Windows.Forms.Button
    $bug.Text = 'Bug report info...'
    $bug.Location = New-Object Drawing.Point 146, 604
    $bug.Size = New-Object Drawing.Size 150, 28
    $bug.Add_Click({ try { Show-BugReport } catch { $script:Output.Text = "Couldn't make the bug report info: $($_.Exception.Message)" } })
    $form.Controls.Add($bug)
    Set-Tip $bug 'Makes a short report to paste into a bug report on Nexus: versions, the settings you changed, and the mod''s lines from ScriptHook.log. Your Windows user name is hidden.'

    $script:ApplyButton = New-Object Windows.Forms.Button
    $script:ApplyButton.Text = 'Save and apply'
    $script:ApplyButton.Location = New-Object Drawing.Point 762, 604
    $script:ApplyButton.Size = New-Object Drawing.Size 130, 28
    $script:ApplyButton.Add_Click({ Start-Apply })
    $form.Controls.Add($script:ApplyButton)
    Set-Tip $script:ApplyButton 'Shows what will change, then saves it and writes it into the game. Close the game first.'

    $script:Timer = New-Object Windows.Forms.Timer
    $script:Timer.Interval = 300
    $script:Timer.Add_Tick({ Finish-Apply })

    # the first time the Outfits tab is opened, show the look that's picked now
    $script:Tabs.Add_SelectedIndexChanged({
        if ($script:FactionsPage -and $script:Tabs.SelectedTab -eq $script:FactionsPage) { Save-WhoMix; Update-FactionList }
        if ($script:Tabs.SelectedTab -eq $script:OutfitsPage -and -not $script:PreviewName) { Show-PackPreview }
        if ($script:DesignPage -and $script:Tabs.SelectedTab -eq $script:DesignPage) { Open-DesignTab }
    })
    Set-DarkTheme $form
    # the two main buttons stand out
    $script:ApplyButton.BackColor = $Theme.AccentDark; $script:ApplyButton.FlatAppearance.BorderColor = $Theme.Accent
    Update-KeyNotes   # (after the theme, which sets every label's colour)
    $script:Building = $false
    Update-FactionList
    # what's saved now: Save and apply lists what's different from this
    $script:StartValues = Get-FormValues
    # the preset picture, once the window is on screen
    $form.Add_Shown({ Request-PresetPicture })
}

function Open-Window {
    [Windows.Forms.Application]::EnableVisualStyles()
    $script:Game = Find-Game
    if (-not $script:Game) {
        $pick = New-Object Windows.Forms.FolderBrowserDialog
        $pick.Description = "Couldn't find Watch Dogs 2. Pick your Watch_Dogs2 game folder (the one with bin and data_win64 in it)."
        if ($pick.ShowDialog() -ne 'OK' -or -not (Test-GameFolder $pick.SelectedPath)) { return }
        $script:Game = $pick.SelectedPath
    }
    # remember the folder only when it was found here (a folder passed in, e.g. by a test, is never saved)
    if (-not $GamePath -and -not $NoShow -and -not $Shots) { try { Set-Content -LiteralPath $PathFile -Value $script:Game -Encoding UTF8 } catch { } }

    if (-not (Test-CanWrite $script:Game)) {
        if ($Elevated) { Show-Stop "Still can't write to the game folder, even as admin."; return }
        $a = "-NoProfile -ExecutionPolicy Bypass -STA -WindowStyle Hidden -File `"$WinScript`" -GamePath `"$($script:Game)`" -Elevated"
        try { Start-Process -FilePath 'powershell.exe' -Verb RunAs -ArgumentList $a | Out-Null } catch { Show-Stop 'Windows needs admin permission to change files in the game folder, and it was declined.' }
        return
    }

    $script:SettingsPath = Join-Path $script:Game $SettingsName
    if (-not (Test-Path -LiteralPath $script:SettingsPath)) { Show-Stop "There's no $SettingsName in your game folder. Install DedSec Crew 2.0 first."; return }
    $fat = Join-Path $script:Game 'data_win64\patch3.fat'
    if (-not (Test-Path -LiteralPath $fat)) { Show-Stop "There's no patch3 in data_win64. Install DedSec Crew 2.0 first."; return }
    $script:Edition = Get-Edition $fat
    if (-not $script:Edition) { Show-Stop "The patch3 in data_win64 isn't one this tool knows. It needs DedSec Crew 2.0 (standalone or for Extended)."; return }

    Build-Form
    if ($NoShow) { return }
    if ($Shots) {
        New-Item -ItemType Directory -Force $Shots | Out-Null
        $script:Form.Opacity = 0
        $script:Form.Show()
        # testing: open the Outfits tab first and wait (up to 60 s) for its preview, so the picture shows in the shot
        $script:Tabs.SelectedTab = $script:OutfitsPage
        $waited = [Diagnostics.Stopwatch]::StartNew()
        while (-not $script:PreviewBox.Image -and -not $script:PreviewFailed -and $waited.Elapsed.TotalSeconds -lt 60) {
            [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50
            if ($script:PreviewSvc -and $script:PreviewSvc.Error -and -not $script:PreviewSvc.Busy) { break }
        }
        "preview after {0:N1} s: {1}" -f $waited.Elapsed.TotalSeconds, $script:PreviewNote.Text
        if ($PreviewTest) {
            # testing: group, search, click the first result, then turn it - one extra shot after each step
            if ($GroupTest) { $script:GroupBox.SelectedItem = $GroupTest }
            $script:SexBox.SelectedIndex = $SexTest
            $script:SearchBox.Text = if ($PreviewTest -eq 'nosearch') { '' } else { $PreviewTest }
            Update-Results
            $steps = @(@{ Do = { $script:ResultBox.SelectedIndex = 0 }; Shot = 'outfits_clicked.png' }, @{ Do = { Turn-Preview 90 }; Shot = 'outfits_turned.png' })
            foreach ($st in $steps) {
                $before = $script:PreviewBox.Image
                & $st.Do
                $waited.Restart()
                while (($script:PreviewBox.Image -eq $before -or $script:PreviewSvc.Busy) -and $waited.Elapsed.TotalSeconds -lt 30) { [Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 50 }
                "{0}: {1:N1} s, note: {2}" -f $st.Shot, $waited.Elapsed.TotalSeconds, $script:PreviewNote.Text
                $b = New-Object Drawing.Bitmap $script:Form.Width, $script:Form.Height
                $script:Form.DrawToBitmap($b, (New-Object Drawing.Rectangle 0, 0, $script:Form.Width, $script:Form.Height))
                $b.Save((Join-Path $Shots $st.Shot), [Drawing.Imaging.ImageFormat]::Png); $b.Dispose()
            }
        }
        foreach ($i in 0..($script:Tabs.TabPages.Count - 1)) {
            $script:Tabs.SelectedIndex = $i
            [Windows.Forms.Application]::DoEvents()
            $b = New-Object Drawing.Bitmap $script:Form.Width, $script:Form.Height
            $script:Form.DrawToBitmap($b, (New-Object Drawing.Rectangle 0, 0, $script:Form.Width, $script:Form.Height))
            $b.Save((Join-Path $Shots ("tab{0}.png" -f $i)), [Drawing.Imaging.ImageFormat]::Png)
            $b.Dispose()
        }
        $script:Form.Close()
        return
    }
    [void]$script:Form.ShowDialog()
}

try { Open-Window }
catch {
    if ($NoShow -or $Shots) { throw }
    [void][Windows.Forms.MessageBox]::Show($_.Exception.Message, 'DedSec Crew settings', 'OK', 'Error')
}
