# Groups + readable names for the Settings window's outfit picker. Dot-sourced by DedSecCrewWindow.ps1 (shipped as
# tool\kit_labels.ps1 next to tool\KitLabels.cs); also testable alone: kit_labels.ps1 -Test <settings_data txt>.
# Display only: the settings file keeps the game's own outfit names.
param([string]$Test = '')

# family (the part before the first dot, without W2CH_MOD_) -> group shown in the dropdown, in dropdown order
$KitGroupOrder = [ordered]@{
    'fac_police' = 'Police: SFPD'; 'fac_OPD' = 'Police: Oakland PD'; 'fac_corruptcops' = 'Police: corrupt cops'
    'fac_FBIundercover' = 'FBI (undercover)'
    'fac_AFI' = 'Security: AFI'; 'fac_umeni' = 'Security: Umeni'; 'fac_bodyguards' = 'Security: bodyguards'
    'fac_T13' = 'Gang: Tezcas'; 'fac_ghostridaz' = 'Gang: 580s'; 'fac_auntieshu' = 'Gang: Auntie Shu Boys'
    'fac_bratva' = 'Gang: Bratva'; 'fac_bratva_barefoot' = 'Gang: Bratva'; 'fac_ragnarok' = 'Gang: Sons of Ragnarok'; 'fac_prime8' = 'Gang: Prime 8'
    'fac_dedsec' = 'DedSec: members'
    'nei_Downtown_Wealthy' = 'Rich: downtown SF'; 'nei_Marina' = 'Rich: Marina'; 'nei_Marin_Wealthy' = 'Rich: Marin'
    'nei_Wealthy_Oakland' = 'Rich: Oakland'; 'nei_SiliconValley_Wealthy' = 'Rich: Silicon Valley'
    'nei_Downtown_CongressmanPenthouse' = 'Rich: politicians and guests'; 'nei_Invite' = 'Rich: politicians and guests'
    'nei_Downtown' = 'Area: downtown SF'; 'nei_chinatown' = 'Area: Chinatown'; 'nei_Mission' = 'Area: Mission'
    'nei_Mission_FruitVale' = 'Area: Fruitvale sports fans'; 'nei_castro' = 'Area: Castro'
    'nei_haightashbury' = 'Area: Haight-Ashbury (hippies)'; 'nei_haightashbury_hippiegarden' = 'Area: Haight-Ashbury (hippies)'
    'nei_Ghetto' = 'Area: Oakland streets'; 'nei_Industrial' = 'Area: industrial'; 'nei_Docks' = 'Area: docks'
    'nei_waterfront' = 'Area: waterfront'; 'nei_Alcatraz' = 'Area: Alcatraz'; 'nei_stanford' = 'Area: Stanford students'
    'nei_SwelterSkelter' = 'Area: Swelter Skelter festival'
    'nei_natureBeach' = 'Outdoors: beach'; 'nei_natureRecreational' = 'Outdoors: parks and joggers'; 'nei_naturewilderness' = 'Outdoors: hikers'
    'nei_nudle' = 'Tech: Nudle'; 'nei_Tidis' = 'Tech: Tidis'; 'nei_Blume' = 'Tech: Blume'; 'nei_Galilei' = 'Tech: Galilei'
    'fil_sanfrancisco' = 'Crowds: San Francisco'; 'fil_Oakland' = 'Crowds: Oakland'
    'occ_driver' = 'Jobs: drivers and riders'; 'occ_worker' = 'Jobs: workers'; 'occ_shopkeeper' = 'Jobs: shopkeepers'
    'occ_waiter' = 'Jobs: waiters'; 'occ_receptionist' = 'Jobs: receptionists'; 'occ_prostitute' = 'Jobs: sex workers'
    'nar_mis' = 'Story: mission people'; 'nar_fla' = 'Story: side-story people'; 'nar_iop' = 'Story: side-story people'
    'nar_npc' = 'Story: named characters'; 'nar_poi' = 'Story: named characters'
}
$KitOther = 'Other'
# extra groups made from a family (see KitLabels.cs), placed right after the group named on the left
$KitExtraGroups = [ordered]@{ "DedSec: members" = @('DedSec: your designs', "DedSec: your crew's gear", 'DedSec: protesters') }
# raw text fixes (before splitting words), word fixes (lower case -> shown), words left out
$KitRawFix = [ordered]@{ 'LGBTnight' = 'LGBT_night'; 'BDSMnight' = 'BDSM_night'; 'CrewMilitant' = ''; 'CrewCustom' = ''; 'Oaklandmember' = 'Oakland_member'; 'SFmember' = 'SF_member'; 'Marinmember' = 'Marin_member'; 'Siliconmember' = 'Silicon_Valley_member'; 'Hippiland' = 'Hippieland'; 'Hipsterlo' = 'Hipster_lo'; 'Hipsterhi' = 'Hipster_hi' }
$KitWordFix = [ordered]@{ 'armored' = 'armoured'; 'marskman' = 'marksman'; 'affiliated' = 'member'; 'sf' = 'SF'; 'fbi' = 'FBI'; 'lgbt' = 'LGBT'; 'ctos' = 'ctOS'; 'iop' = 'IOP'; 'vr' = 'VR'; 'bdsm' = 'BDSM'
    'oakland' = 'Oakland'; 'marin' = 'Marin'; 'silicon' = 'Silicon'; 'valley' = 'Valley'; 'stanford' = 'Stanford'; 'chinatown' = 'Chinatown'
    'blume' = 'Blume'; 'nudle' = 'Nudle'; 'tidis' = 'Tidis'; 'galilei' = 'Galilei'; 'london' = 'London'; 'jack' = 'Jack'; 'castro' = 'Castro'; 'marina' = 'Marina' }
$KitDropWords = @('filler', 'dedsec', 'w2ch', 'mod')
$KitLabelsCs = Join-Path $PSScriptRoot 'KitLabels.cs'   # (worked out now, while this file is being loaded)

# rows for every outfit (Name, Group, Label, Full, Sex, Gender, Search), built in C# (fast)
function Get-KitRows($kits) {
    if (-not ([System.Management.Automation.PSTypeName]'KitLabels').Type) { Add-Type -Path $KitLabelsCs }
    $names = [string[]]@($kits.Keys)
    $genders = [string[]]@($names | ForEach-Object { [string]$kits[$_].Gender })
    return [KitLabels]::Build($names, $genders, [string[]]@($KitGroupOrder.Keys), [string[]]@($KitGroupOrder.Values), $KitOther,
        [string[]]@($KitRawFix.Keys), [string[]]@($KitRawFix.Values), [string[]]@($KitWordFix.Keys), [string[]]@($KitWordFix.Values), [string[]]$KitDropWords)
}

# the dropdown's groups, in order, that have at least one outfit
function Get-KitGroupList($rows) {
    $have = @{}; foreach ($r in $rows) { $have[$r.Group] = 1 }
    $list = New-Object System.Collections.ArrayList
    foreach ($g in $KitGroupOrder.Values) {
        if (-not $have[$g] -or $list.Contains($g)) { continue }
        [void]$list.Add($g)
        if ($KitExtraGroups.Contains($g)) { foreach ($x in $KitExtraGroups[$g]) { if ($have[$x]) { [void]$list.Add($x) } } }
    }
    if ($have[$KitOther]) { [void]$list.Add($KitOther) }
    return $list
}

if ($Test) {
    $kits = @{}
    foreach ($l in Get-Content -LiteralPath $Test) { $p = $l -split ' '; if ($p[0] -eq 'kit') { $kits[$p[3]] = @{ Gender = $p[1]; Id = $p[2] } } }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $rows = Get-KitRows $kits
    "{0} outfits labelled in {1:N2} s" -f $rows.Count, $sw.Elapsed.TotalSeconds
    $groups = Get-KitGroupList $rows
    foreach ($g in $groups) { $in = @($rows | Where-Object Group -eq $g); "{0,5}  {1,-34} e.g. {2}" -f $in.Count, $g, (($in | Get-Random -Count ([Math]::Min(3, $in.Count)) -SetSeed 7 | ForEach-Object Label) -join ' | ') }
    "duplicates: " + (($rows | Group-Object Full | Where-Object Count -gt 1).Count) + "; unknown man/woman: " + (@($rows | Where-Object { -not $_.Sex }).Count) + "; groups: $($groups.Count)"
}
