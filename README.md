# DedSec Crew 2.0 - source code

Source code of **DedSec Crew 2.0**, a Watch Dogs 2 mod: https://www.nexusmods.com/watchdogs2/mods/392

Every file in the three 2.0 downloads on Nexus is here, byte for byte, **except Watch Dogs 2 game data**
(see [What is not here](#what-is-not-here)). There are no .exe or .dll files anywhere in the mod.

## What's here

| Folder / file | What it is |
|---|---|
| `DedSec Crew Settings Tool/` | The Settings Tool (in all three downloads). `DedSec Crew Settings.bat` opens the settings window (`DedSecCrewWindow.ps1`). `Apply DedSec Crew Settings.bat` runs only the apply step (`DedSecCrewSettings.ps1`). `tool/` = C# source the scripts compile when they start. `settings_data/` = text tables: presets, outfit packs, symbols, and where each setting sits in the mod's game data for each edition. `symbols/` = the mod's own faction symbol pictures. |
| `DedSec Crew 2.0/` | The standalone download: installer (`Install DedSec Crew.bat` starts `DedSecCrew.ps1`), `files.sha256` (SHA-256 of every file it installs), the default settings file, and the two ScriptHook Lua scripts in `files/bin/ScriptHook/data/scripts/`. |
| `DedSec Crew 2.0 for Extended/` | The download for players of WATCH_DOGS 2 Extended 2.5.0.0: installer (`Install DedSec Crew for Extended.bat` starts `DedSecCrewExtended.ps1`), its C# helpers in `tool/`, `merge/merge.txt` (the game files it combines, with the SHA-256 each result must have), the default settings file and the same Lua scripts. |
| `DedSec Crew 2.0 (manual install)/` | Only its README. The rest of that download is the standalone `files/` folder plus the Settings Tool. |
| `check_against_nexus_zip.ps1` | Read-only check that a Nexus download matches this source. |

## How to build

There is nothing to compile ahead of time. Every part runs straight from the text files here:

- **.bat files** are one line each: they start Windows PowerShell with the .ps1 script next to them
  (`powershell.exe -NoProfile -ExecutionPolicy Bypass -File ...`).
- **.ps1 files** are Windows PowerShell 5.1 scripts (built into Windows 10 and 11).
- **.cs files** are C# source. The .ps1 scripts compile them with PowerShell's `Add-Type` each time they
  start, using the C# compiler of .NET Framework 4.x (also built into Windows). Nothing compiled is shipped
  with the mod or saved next to it.
- **.lua files** run inside the game through ScriptHook (JamesLurk Edition of NOMAD ScriptHook).

To run it you need Windows 10 or 11, Watch Dogs 2 (PC), ScriptHook for the in-game scripts and, for the
Extended version, WATCH_DOGS 2 Extended 2.5.0.0.

### Putting a download together from this source

The game data files are only in the Nexus downloads, so take them from there:

1. Download this repository (**Code > Download ZIP**) and unzip it.
2. Standalone: copy `DedSec Crew Settings Tool` into `DedSec Crew 2.0`, then copy `files/data_win64/patch3.fat`
   and `patch3.dat` from the Nexus download into `DedSec Crew 2.0/files/data_win64/`.
3. Extended: copy `DedSec Crew Settings Tool` into `DedSec Crew 2.0 for Extended`, then copy the `.file` and
   `.dscd` files from the Nexus download's `merge/` folder into `DedSec Crew 2.0 for Extended/merge/`.
4. Run the installer `.bat` in that folder, as the mod's README says.

### Checking a Nexus download against this source

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\check_against_nexus_zip.ps1 -Zip "C:\path\to\DedSec Crew 2.0.zip"
```

It only reads. Each file in the zip is either identical to this source, game data, or listed as a problem.
All three 2.0 downloads give "No other files".

## What is not here

Watch Dogs 2 game data. It contains no program code: the game only reads it as data.

- `files/data_win64/patch3.fat` and `patch3.dat` (standalone and manual downloads): the game's patch archive
  with DedSec Crew's data edits, built only from the game's own files plus the mod's changes.
- `merge/*.file` and `merge/*.dscd` (Extended download): `.file` = DedSec Crew's own versions of game files;
  `.dscd` = "recipes" (byte changes) that `tool/Delta.cs` applies to the player's own Extended files.
  `merge/merge.txt` names each one and the SHA-256 the installer requires of the result. No Extended files
  are shipped.

## What the scripts do on your PC

- **No internet**: nothing is downloaded or sent anywhere.
- **Finding the game**: reads Steam's install path from the registry (`HKCU\Software\Valve\Steam`, read only)
  and Steam's library list, or asks the player. The chosen path is saved in `game_path.txt` next to the script.
- **Admin rights**: only asked for (Windows' own Yes/No prompt) when the game folder can't be written without
  them, for example Steam in Program Files.
- **Files it writes**:
  - in the game folder: the Lua scripts (`bin/ScriptHook/data/scripts/dedseccrew` and `factionradar`),
    `data_win64/patch3.fat` and `patch3.dat`, `DedSecCrew_Settings.txt`, and backups in `DedSecCrew_backup/`;
  - the standalone installer first copies every game file it replaces into `backups/` next to it;
  - `%LOCALAPPDATA%\DedSec Crew\`: small preview pictures for the character maker;
  - `Documents\DedSec Crew factions\`: only when the player saves a faction to share;
  - temporary files in `%TEMP%`, removed afterwards.
- **Other programs**: the settings window runs `DedSecCrewSettings.ps1` in a second PowerShell to apply
  settings, and the installers can open the Settings Tool at the end if the player says yes. Nothing else.
- **Reads**: the game's own archives (read only, for outfit previews and names) and
  `bin/ScriptHook/ScriptHook.log` (for the "Bug report info" button).

## Credits

- NOMAD ScriptHook - NOMAD Group; ScriptHook JamesLurk Edition - JamesLurk
- Gibbed Disrupt tools (zlib license): the patch archive layout used by `FatTool.cs`
- watch-dogs-loc-tool by ahmet-celik (zlib license): basis of the game text reader in `LocTool.cs`
- Ideas and testing: RhysCool
- Scripts and tools built with Claude (AI assistance)
