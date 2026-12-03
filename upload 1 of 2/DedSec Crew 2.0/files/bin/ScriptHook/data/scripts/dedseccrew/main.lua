--[[
    DedSec Crew v3.0  (part of DedSec Crew)

    CALLING THE CREW
      F2 = send your DedSec crew after the person you're aiming at (standard call).
      F3 = same, but the crew come in WAVES that grow: 2, then 4, then 6, and the last wave repeats.
      (Keys are set in manifest.json.) If the crosshair isn't exactly on someone, it picks the person
      closest to the middle of the screen. It never picks your own crew.
      Uses the game's own chase system (FelonyStartChase / FelonyStartChaseObj, faction slot 10 = your
      crew in this mod; waves = the game's "CustomMob.HighEscalation" preset).

    LOCAL CREW (the crew standing around the city, not the ones you call in) - automatic, no keys
      - They get the game's "Ally.Default.Ally_FullReactions" threat profile, so gang members and cops
        count as enemies and Marcus doesn't (fixes them freezing in fights).
      - Group alert: when any crew member is fighting, locals within ALERT_RADIUS switch to the game's
        "Ally.AlwaysCombat" profile (combat only - no idling or fleeing) until the fight is over.
      - They are also GIVEN A TARGET, like the units that drive in (v1.3). The game can't tell a
        script who someone is fighting, so the enemy is worked out here: anyone who isn't crew, is in
        combat, and is within ENEMY_RADIUS of a fighting crew member (plus the person you last called
        the crew on). Each local gets the enemy closest to them (SendAICmdSetCombatTarget).
      - New in v1.4, DEFEND MARCUS: when Marcus loses health, anyone who isn't crew and is in combat
        within DEFEND_RADIUS of him counts as an attacker for DEFEND_SECONDS, and locals within
        ALERT_RADIUS of Marcus go for them - even if no crew member was fighting yet.

    SETTINGS (v1.5): DedSecCrew_Settings.txt in the main game folder is read once when the script
      starts. A missing file or a bad line just keeps the built-in value below. See C.OPTIONS.
      Lines starting with radar_ belong to Faction Radar, which reads the same file (v1.6).
      Lines starting with patch_ belong to the settings tool (v1.8).

    CREW IN ANY OUTFIT (v2.3): crew are recognised by the DedSec look tag OR by a marker tag in their spawn
      entries (MARK_TAG), so the settings tool can put them in any outfit and they still count as crew.

    CREW BASES (v2.6): the 580s' restricted areas are your crew's bases in this mod. When Marcus walks or
      drives into one, a pop-up says "Entering <crew name> territory" (base_notice in the settings file turns it
      off). The outlines are the game's own (C.BASES, from the city world files); areas close together count
      as one base, and a base only says it again after Marcus has been out of it for BASE_REARM seconds.
      The red restricted-area marker stays (the game draws it).

    ALLY FACTIONS (v2.7): the settings tool can put other factions on your side (patch_faction_<name> = on in
      the settings file: 580s, tezcas, ragnarok, bratva, shuboys, prime8, umeni, police, fbi). Their people carry
      the crew marker, so everything here treats them as crew. F2 / F3 call the 580s while they're ticked,
      otherwise the first ticked faction in that order (its own chase slot, C.FACTION_SLOTS). Base pop-ups cover
      the restricted areas of every ticked faction (C.BASES, f = faction). No faction lines = 580s only, as before.

    F4 (v2.8): with more than one faction ticked, F4 switches which one F2 / F3 call; a pop-up says who
      ("F2 calls: Bratva"). Areas say "Entering <crew name> territory" (was "... base").

    KEYS (v2.9): the keys are in manifest.json (the Settings Tool's Keys tab changes them). The script reads its own
      manifest.json when it starts, so the pop-ups name the real keys ("F5 calls the Bratva"). Once the game has loaded,
      a pop-up shows the keys (welcome_notice in the settings file turns it off).

    CREW PATROLS (v3.0, off unless crew_patrols = true in the settings file): every crew_patrol_every seconds a
      crew car drives through your area, no more than crew_patrol_max at once. How: the game's own chase call (like
      F2, the faction F2 calls) on a STAND-IN person spawned out of sight 60-150 m away, where a pedestrian stands.
      The moment the car is spotted (new crew driving, or heading for the stand-in) the stand-in is removed, so they
      have nobody to chase: they drive in, look around, drive off, and the game cleans them up (tested in Patrol
      Test v0.8-0.9 and 3.0: one call can take 9-45 s or bring nothing; a repeat call brought the car within 1.5-3 s,
      3 times out of 3, so the call is repeated every PATROL_RECALL s until the car shows, up to PATROL_CALLS).
      Paused while you've called the crew (F2/F3) in the last 2 minutes, or the crew are fighting / defending you.
      A pop-up says "<crew name> patrol in the area" when one comes (crew_patrol_notice turns it off).
      Patrol calls use this mod's own chase settings (PATROL_PRESET, in its patch3): like a normal crew call, but the
      cars drive like traffic (Cautious: speed limit, stops at junctions), and once they've arrived they search
      (= cruise) the area for up to 15 minutes instead of 30-60 s, are only removed 1.5 km away (was 500 m) and never
      while you can see them. F2/F3 and the gangs' chases are unchanged.

    ENEMY PATROLS (v3.0, off unless enemy_patrols = true): the same for a faction you pick (enemy_patrol_faction:
      bratva, tezcas, ragnarok, shuboys, prime8, umeni, police, fbi or 580s), every enemy_patrol_every seconds, at most
      enemy_patrol_max cars. Their car is spotted by its people wearing a faction look (C.FACTION_LOOKS). One on your
      side (ticked) = friendly; otherwise they're enemies and fight you when they see you. Pop-up: "The Bratva are
      patrolling nearby" (enemy_patrol_notice). Only one patrol stand-in is out at a time.
      Patrol people are chase units on their stand-in, so in any other fight they stay in their car; the game wouldn't
      let a script change that (tried 5 ways in game, 2026-12-01). BACKUP (crew_patrol_backup / enemy_patrol_backup,
      off normally): a fight near a patrol makes a call whose units do fight, in waves like F3 - a crew patrol calls your
      crew on the closest enemy, an enemy patrol that attacks you calls its faction on you. Once per BACKUP_COOLDOWN s each.
      The stand-in is deleted when the car comes; the car cruises the area until the game cleans it up (never in view).
      While a patrol car is on its way and for PATROL_SETTLE s after it came, its crew are left out of the fight logic
      (no "engaged combat" pop-up from the call itself); after that they're local crew like any other and join fights.

    START-UP CHECK (v2.5): if ScriptHook lacks something this script uses, it writes one line to
      ScriptHook.log ("[DedSecCrew] ... NOT started") and does nothing else. Pop-ups go through C.Notify,
      so a failed pop-up is logged instead of stopping a call.

    Needs: the JamesLurk Edition of NOMAD ScriptHook, plus this mod's patch files (data_win64\patch3.dat
    and patch3.fat) - without them nobody counts as crew. Everything is logged to ScriptHook.log ("[DedSecCrew]").
]]--

local C = {
    -- calling
    FACTION = 10,            -- game faction slot F2/F3 call (set by C.PickFaction from the ticked factions)
    ALLIES = { ["580s"] = true },   -- ticked factions (patch_faction_<id> lines); the 580s unless the file says otherwise
    FACTION_ORDER = { "580s", "tezcas", "ragnarok", "bratva", "shuboys", "prime8", "umeni", "police", "fbi" },
    FACTION_SLOTS = { ["580s"] = 10, tezcas = 6, ragnarok = 15, bratva = 12, shuboys = 9, prime8 = 3, umeni = 11, police = 0, fbi = 1 },
    LEVEL = 0,               -- standard call: chase level 0
    START_ACTION = 2,        -- dispatch mode used by the game's chase calls for a direct send
    WAVES_PRESET = "ChaseLevelParameters.9223372051380491671",   -- CustomMob.HighEscalation (waves 2/4/6)
    AIM_RANGE = 150,         -- metres: how far away a target may be
    AIM_RADIUS_PX = 90,      -- how close to the crosshair (game viewport pixels) a target must be
    AIM_HEIGHT = 1.3,        -- metres above the feet used as the aim point (chest)

    -- local crew
    LOCALS = true,           -- false = leave the local crew alone (calls still work)
    RANGE = 120,             -- metres around Marcus that are looked after
    SCAN_EVERY = 30,         -- game updates between checks (about 2 per second)
    PROFILE_CALM = "NPCOverrideConfig.9223372048779323517",    -- Ally.Default.Ally_FullReactions
    PROFILE_FIGHT = "NPCOverrideConfig.9223372048779323512",   -- Ally.AlwaysCombat
    ALERT_RADIUS = 100,      -- metres: locals this close to a fighting crew member join in
    ENEMY_RADIUS = 40,       -- metres: someone in combat this close to a fighting crew member is an enemy
    RETARGET = 5,            -- seconds before a local that still isn't fighting is told again
    CALL_TARGET_SECONDS = 90, -- the person you called the crew on counts as an enemy for this long
    CALM_AFTER = 20,         -- seconds without crew fighting before locals go back to normal
    ENGAGE_NOTICE = true,    -- show "DedSec have engaged combat" when a fight starts
    DEFEND = true,           -- false = locals don't defend Marcus
    DEFEND_RADIUS = 40,      -- metres: someone in combat this close to Marcus counts as an attacker
    DEFEND_SECONDS = 15,     -- seconds after Marcus last lost health that locals keep defending him
    DEFEND_NOTICE = true,    -- show "DedSec are defending you" when it starts
    CREW_NAME = "DedSec",    -- the name the pop-ups use (crew_name in the settings file)
    CREW_NAME_MAX = 40,      -- longest name accepted
    LOG_SENDS = 12,          -- how many targets to write to the log per fight / defence
    BASE_NOTICE = true,      -- show "Entering <crew name> territory" (base_notice in the settings file)
    FACTION_NAMES = { ["580s"] = "the 580s", tezcas = "the Tezcas", ragnarok = "the Sons of Ragnarok", bratva = "the Bratva",
                      shuboys = "the Auntie Shu Boys", prime8 = "Prime 8", umeni = "Umeni", police = "the police", fbi = "the FBI" },
    BASE_EVERY = 15,         -- game updates between base checks (about 3 per second)
    BASE_REARM = 60,         -- seconds out of a base before its pop-up can show again
    WELCOME_NOTICE = true,   -- show the keys in a pop-up once the game has loaded (welcome_notice in the settings file)
    WELCOME_DELAY = 8,       -- seconds Marcus has to be in the world before that pop-up shows
    KEY_CALL = "F2",         -- the keys, as manifest.json has them (C.ReadKeys); only used in pop-ups
    KEY_WAVES = "F3",
    KEY_SWITCH = "F4",
    KEY_HELP = nil,          -- 3.0: the help key (show_help in manifest.json, normally Home); nil = this manifest has none
    HELP_GAP = 4,            -- seconds before the help key shows its pop-ups again
    KEY_SHOW = { prior = "Page Up", next = "Page Down", multiply = "Numpad *", add = "Numpad +", subtract = "Numpad -",
                 divide = "Numpad /", decimal = "Numpad ." },

    -- crew patrols (v3.0)
    CREW_PATROLS = false,    -- true = crew cars drive through your area now and then (crew_patrols in the settings file)
    CREW_PATROL_EVERY = 60,  -- seconds between patrols (crew_patrol_every)
    CREW_PATROL_MAX = 2,     -- patrol cars out at once (crew_patrol_max)
    CREW_PATROL_NOTICE = true, -- show "DedSec patrol in the area" when one comes (crew_patrol_notice)
    PATROL_EVERY = 20,       -- game updates between patrol checks (about 2 per second)
    PATROL_FIRST = 15,       -- seconds in the world before the first patrol
    PATROL_SPOT_MIN = 60,    -- metres: where the stand-in goes (a pedestrian this far from Marcus...)
    PATROL_SPOT_MAX = 150,   -- ...and no further)
    PATROL_WATCH = 450,      -- metres around Marcus watched for the patrol car
    PATROL_RECALL = 3,       -- seconds between calls while no car has come (v3.0 test: the car came 1.5-3 s after a
                             -- repeat call 3 times out of 3, but up to 45 s or never after a single call)
    PATROL_CALLS = 15,       -- most calls per patrol
    PATROL_GIVE_UP = 60,     -- seconds without a car before giving up (next try in PATROL_RETRY)
    PATROL_RETRY = 60,
    PATROL_BUSY = 120,       -- seconds after an F2/F3 call with no patrols
    PATROL_KEEP = 1200,      -- seconds a patrol car counts as "out" at most (they search the area up to 15 min, v2 data)
    -- the chase settings patrol calls use: this mod's own "DedSecCrew.Patrol" (in its patch3) = the game's SystemicMob.Easy
    -- (what a normal crew call on someone else uses) with Cautious driving (traffic's style: speed limit, stops at
    -- junctions) instead of Moderate. F2/F3 and every gang's chases keep the game's own. (StartVehicleBhv on a chase car
    -- did nothing in game: the chase keeps control.)
    PATROL_PRESET = "ChaseLevelParameters.9223372955648442371",

    -- enemy patrols (v3.0): the same, for a faction you pick (enemy_patrol_faction = index in ENEMY_ORDER, or its name)
    ENEMY_PATROLS = false,       -- enemy_patrols
    ENEMY_PATROL_FACTION = 0,    -- 0 = the Bratva
    ENEMY_PATROL_EVERY = 120,    -- seconds between enemy patrols (enemy_patrol_every)
    ENEMY_PATROL_MAX = 1,        -- enemy patrol cars out at once (enemy_patrol_max)
    ENEMY_PATROL_NOTICE = true,  -- show "The Bratva are patrolling nearby" when one comes (enemy_patrol_notice)
    ENEMY_ORDER = { "bratva", "tezcas", "ragnarok", "shuboys", "prime8", "umeni", "police", "fbi", "580s" },
    PATROL_SETTLE = 30,          -- seconds after a patrol car came before its people count as local crew / enemies near you
    CREW_PATROL_BACKUP = false,  -- crew_patrol_backup: a fight near a crew patrol calls your crew on the enemy (like F2)
    ENEMY_PATROL_BACKUP = false, -- enemy_patrol_backup: an enemy patrol that attacks you calls its faction on you
    BACKUP_RANGE = 50,           -- metres: an enemy patrol fighting this close to Marcus counts as attacking him
    BACKUP_COOLDOWN = 60,        -- seconds between backup calls (each kind)
    lastEnemies = {},            -- the enemies of the last scan (crew patrol backup is called on the closest one)
    PATROL_LATE = 20,            -- seconds after a patrol car came that extra cars from its repeat calls are looked for
    PATROL_LATE_RANGE = 150,     -- ...only this close (m) to that car
    -- VisualStereotype looks of the factions (tags.lib), to spot an enemy patrol car's people
    FACTION_LOOKS = { "Tags.9223372045955453294", "Tags.9223372045955453295", "Tags.9223372045955453296", "Tags.9223372045955453297",
                      "Tags.9223372045955453298", "Tags.9223372050107216530", "Tags.9223372044507346963", "Tags.9223372053624260722",
                      "Tags.9223372046558051703", "Tags.9223372053624258344", "Tags.9223372044507346962" },
                      -- Gang_580s, Gang_Bratva, Gang_AuntieShu, Gang_Tezcas, Gang_Prime8, Gang_Ragnarok, Police, FBI,
                      -- PrivateSecurity (Umeni), Biker, Mobster
    E = { name = "enemy patrol", state = "idle", nextAt = nil, stand = nil, before = {}, seen = {}, cars = {}, mine = {}, count = 0 },
    POPUP_NAMES = {},            -- faction id -> its pop-up name from the settings tool (patch_popup_<id>), if renamed
    P = { name = "patrol", state = "idle", nextAt = nil, stand = nil, before = {}, seen = {}, cars = {}, mine = {}, count = 0 },

    TAG_CATEGORY = "TagCategories.9223372045002306174",   -- VisualStereotype
    CREW_TAG = "Tags.9223372050107293145",                -- Dedsec look (your crew)
    SUPPORTER_TAG = "Tags.9223372045955453294",           -- 580s look (crew supporters, never targeted)
    MARK_CATEGORY = "TagCategories.9223372047924226387",  -- Systems: crew spawn entries carry MARK_TAG, whatever they wear
    MARK_TAG = "Tags.9223372047924228566",                -- Systems.Earbuds_NoCollarLow_NoHiding (no outfit or NPC uses it)

    calls = 0,
    lastCall = nil,          -- time of the last F2/F3 call
    lastTarget = nil,        -- who the last F2/F3 call was on
    ticks = 0,
    people = {},             -- entity id -> { kind = "local" | "called" | "other", friendly, profile, target, targetAt }
    otherScans = 0,
    fighting = false,
    lastFight = nil,
    sent = 0,                -- targets handed out (all fights)
    fightSent = 0,           -- targets handed out in the current fight
    sendErrs = 0,
    logLeft = 0,             -- sends still to be written to the log this fight / defence
    lastHp = nil,            -- Marcus's health at the last check
    lastHurt = nil,          -- when Marcus last lost health
    defending = false,
    defendSent = 0,
    baseIn = nil,            -- base number Marcus is in right now (nil = none)
    baseSeen = {},           -- base number -> when Marcus was last inside it
}
C.P.preset, C.E.preset = C.PATROL_PRESET, C.PATROL_PRESET   -- each patrol stream can fall back to the normal call on its own

local function Log(msg) print("[DedSecCrew] " .. msg) end

-- ===== start-up check (v2.5) =====

-- what this script calls without a safety net; each entry = name, and how to fetch it
C.NEEDS = {
    { "Script", function() return Script end },
    { "ScriptHook.RegisterKeyHandler", function() return ScriptHook.RegisterKeyHandler end },
    { "ScriptHook.ShowNotification", function() return ScriptHook.ShowNotification end },
    { "ScriptHook.GetEntitiesInRange", function() return ScriptHook.GetEntitiesInRange end },
    { "ScriptHook.GetEntityClassName", function() return ScriptHook.GetEntityClassName end },
    { "d3d.GetViewportSize", function() return d3d.GetViewportSize end },
    { "d3d.World2Screen", function() return d3d.World2Screen end },
    { "GetLocalPlayerEntityId", function() return GetLocalPlayerEntityId end },
    { "GetInvalidEntityId", function() return GetInvalidEntityId end },
    { "GetEntityPosition", function() return GetEntityPosition end },
}

-- names from C.NEEDS that this ScriptHook doesn't have
function C.Missing()
    local list = {}
    for _, n in ipairs(C.NEEDS) do
        local ok, v = pcall(n[2])
        if not ok or v == nil then list[#list + 1] = n[1] end
    end
    return list
end

-- a pop-up that can't stop anything else if it fails (the first failure is logged)
function C.Notify(msg)
    local ok, err = pcall(function() ScriptHook.ShowNotification(msg) end)
    if not ok and not C.notifyErr then
        C.notifyErr = true
        Log("pop-up failed: " .. tostring(err))
    end
end

-- ===== settings file =====

-- the game runs from bin\, so the first path is the main game folder
C.SETTINGS_PATHS = { "../DedSecCrew_Settings.txt", "DedSecCrew_Settings.txt" }

-- what the file may change: name = { lowest, highest }, or true for on/off (the value lives in C.NAME)
C.OPTIONS = {
    aim_range = { 10, 500 },
    aim_radius_px = { 10, 400 },
    locals = true,
    range = { 20, 300 },
    alert_radius = { 5, 300 },
    enemy_radius = { 5, 200 },
    retarget = { 1, 60 },
    call_target_seconds = { 5, 600 },
    calm_after = { 5, 300 },
    engage_notice = true,
    defend = true,
    defend_radius = { 5, 200 },
    defend_seconds = { 1, 120 },
    defend_notice = true,
    base_notice = true,
    welcome_notice = true,
    crew_patrols = true,
    crew_patrol_every = { 10, 600 },
    crew_patrol_max = { 1, 5 },
    crew_patrol_notice = true,
    enemy_patrols = true,
    enemy_patrol_faction = { 0, 8 },
    enemy_patrol_every = { 10, 600 },
    enemy_patrol_max = { 1, 5 },
    enemy_patrol_notice = true,
    crew_patrol_backup = true,
    enemy_patrol_backup = true,
}

-- true if the value was accepted
function C.SetOption(name, value)
    local limits = C.OPTIONS[name]
    if not limits then return false end
    local field = string.upper(name)
    local new
    if limits == true then
        if value == "true" or value == "on" or value == "yes" then new = true
        elseif value == "false" or value == "off" or value == "no" then new = false
        else return false end
    else
        new = tonumber(value)
        if not new or new < limits[1] or new > limits[2] then return false end
    end
    if C[field] ~= new then
        Log("setting " .. name .. " = " .. tostring(new) .. " (was " .. tostring(C[field]) .. ")")
        C[field] = new
    end
    return true
end

function C.LoadSettings()
    local f, path
    for _, p in ipairs(C.SETTINGS_PATHS) do
        local ok, h = pcall(io.open, p, "r")
        if ok and h then f, path = h, p; break end
    end
    if not f then
        Log("no settings file found - using the built-in values")
        return
    end
    local used, ignored = 0, 0
    for line in f:lines() do
        local name = string.match(line, "^%s*([%w_]+)%s*=")
        local value = string.match(line, "^%s*[%w_]+%s*=%s*([^#%s]+)")
        local lower = name and string.lower(name)
        local prefix = lower and string.sub(lower, 1, 6)
        if lower == "crew_name" then
            -- free text: spaces and capitals stay, and # isn't a note here
            local text = string.match(line, "=%s*(.-)%s*$")
            if text and #text > 0 and #text <= C.CREW_NAME_MAX then
                if text ~= C.CREW_NAME then Log("setting crew_name = " .. text) end
                C.CREW_NAME = text
                used = used + 1
            else
                ignored = ignored + 1
                Log("settings: ignored line: " .. line)
            end
        elseif lower == "crew_member_name" then
            used = used + 1      -- only the settings tool uses this one
        elseif lower and string.sub(lower, 1, 12) == "patch_popup_" then
            -- a faction's pop-up name from the settings tool ("Terror"): the enemy patrol pop-up uses it too
            local text = string.match(line, "=%s*(.-)%s*$")
            if text and #text > 0 and string.lower(text) ~= "normal" then C.POPUP_NAMES[string.sub(lower, 13)] = text end
            used = used + 1
        elseif lower == "enemy_patrol_faction" and value and C.EnemyIndex(value) then
            C.ENEMY_PATROL_FACTION = C.EnemyIndex(value)   -- a faction name ("bratva"); a number goes the normal way below
            used = used + 1
        elseif value and string.sub(lower, 1, 14) == "patch_faction_" then
            -- which factions are on your side (written by the settings tool)
            local id, v = string.sub(lower, 15), string.lower(value)
            if C.FACTION_SLOTS[id] == nil then
                ignored = ignored + 1; Log("settings: ignored line: " .. line)
            elseif v == "on" or v == "true" or v == "yes" then C.ALLIES[id] = true; used = used + 1
            elseif v == "off" or v == "false" or v == "no" then C.ALLIES[id] = nil; used = used + 1
            elseif v == "normal" then used = used + 1
            else ignored = ignored + 1; Log("settings: ignored line: " .. line) end
        elseif value and prefix ~= "radar_" and prefix ~= "patch_" then
            if C.SetOption(lower, string.lower(value)) then
                used = used + 1
            else
                ignored = ignored + 1
                Log("settings: ignored line: " .. line)
            end
        end
    end
    f:close()
    Log(string.format("settings read from %s: %d used, %d ignored", path, used, ignored))
end

-- the chase slot F2/F3 use: the first ticked faction in FACTION_ORDER (nil = nobody to call)
function C.PickFaction()
    C.FACTION, C.CALL_FACTION = nil, nil
    local names = {}
    for _, id in ipairs(C.FACTION_ORDER) do
        if C.ALLIES[id] then
            names[#names + 1] = id
            if C.FACTION == nil then C.FACTION, C.CALL_FACTION = C.FACTION_SLOTS[id], id end
        end
    end
    C.allyList = (#names > 0) and table.concat(names, ", ") or "none"
end

-- F4: the next ticked faction (in FACTION_ORDER, round) becomes the one F2 / F3 call
function C.NextFaction()
    local ticked = {}
    for _, id in ipairs(C.FACTION_ORDER) do if C.ALLIES[id] then ticked[#ticked + 1] = id end end
    if #ticked == 0 then C.Notify(C.CREW_NAME .. ": no ally faction ticked in the settings"); return end
    local at = 1
    for i, id in ipairs(ticked) do if id == C.CALL_FACTION then at = i % #ticked + 1 end end
    C.CALL_FACTION = ticked[at]; C.FACTION = C.FACTION_SLOTS[C.CALL_FACTION]
    local name = C.FACTION_NAMES[C.CALL_FACTION] or C.CALL_FACTION
    if #ticked == 1 then C.Notify(C.KEY_CALL .. " calls " .. name .. " (the only faction ticked)")
    else C.Notify(C.KEY_CALL .. " calls " .. name) end
    Log("switch key: calls now go to " .. C.CALL_FACTION .. " (slot " .. tostring(C.FACTION) .. ")")
end

-- ===== keys (v2.9) =====

-- the game runs from bin\, so the first path is this script's own manifest.json
C.MANIFEST_PATHS = { "ScriptHook/data/scripts/dedseccrew/manifest.json", "bin/ScriptHook/data/scripts/dedseccrew/manifest.json" }

-- a key the way a player calls it ("Prior" -> "Page Up", "Numpad5" -> "Numpad 5")
function C.KeyShow(k)
    local low = string.lower(tostring(k))
    if C.KEY_SHOW[low] then return C.KEY_SHOW[low] end
    local n = string.match(low, "^numpad(%d)$")
    if n then return "Numpad " .. n end
    return tostring(k)
end

-- reads the keys from manifest.json (if it can't, the pop-ups say F2 / F3 / F4)
function C.ReadKeys()
    local f
    for _, p in ipairs(C.MANIFEST_PATHS) do
        local ok, h = pcall(io.open, p, "r")
        if ok and h then f = h; break end
    end
    if not f then Log("manifest.json not found - pop-ups say F2 / F3 / F4"); return end
    local text = f:read("*a") or ""
    f:close()
    local call = string.match(text, '"call_crew"%s*:%s*"([^"]+)"')
    local waves = string.match(text, '"call_waves"%s*:%s*"([^"]+)"')
    local switch = string.match(text, '"switch_ally"%s*:%s*"([^"]+)"')
    local help = string.match(text, '"show_help"%s*:%s*"([^"]+)"')
    if call then C.KEY_CALL = C.KeyShow(call) end
    if waves then C.KEY_WAVES = C.KeyShow(waves) end
    if switch then C.KEY_SWITCH = C.KeyShow(switch) end
    if help then C.KEY_HELP = C.KeyShow(help) end
end

-- 3.0 help key: what's on, in up to 3 pop-ups (keys / allies / patrols). The game's own Help (pause menu) has
-- two DedSec Crew pages too, written by the Settings window.
function C.ShowHelp()
    local now = C.Now()
    if C.helpAt and now - C.helpAt < C.HELP_GAP then return end
    C.helpAt = now
    local who = C.FACTION_NAMES[C.CALL_FACTION or ""] or C.CALL_FACTION or "nobody"
    local keys = C.KEY_CALL .. " call " .. who .. ", " .. C.KEY_WAVES .. " waves"
    if C.TickedCount() > 1 then keys = keys .. ", " .. C.KEY_SWITCH .. " switch faction" end
    local allies = {}
    for _, id in ipairs(C.FACTION_ORDER) do if C.ALLIES[id] then allies[#allies + 1] = C.POPUP_NAMES[id] or C.FACTION_NAMES[id] or id end end
    -- (whole numbers: the settings come in as 4-byte floats and would print as "20.000000")
    local function n(v) return string.format("%d", math.floor((tonumber(v) or 0) + 0.5)) end
    local crew = C.CREW_PATROLS and ("crew every " .. n(C.CREW_PATROL_EVERY) .. " s") or "crew off"
    local enemy = "enemy off"
    if C.ENEMY_PATROLS then
        local id = C.EnemyFaction()
        enemy = tostring(C.POPUP_NAMES[id] or C.FACTION_NAMES[id] or id) .. " every " .. n(C.ENEMY_PATROL_EVERY) .. " s"
    end
    local backup = (C.CREW_PATROL_BACKUP or C.ENEMY_PATROL_BACKUP) and ", backup on" or ""
    C.Notify(C.CREW_NAME .. ": " .. keys)
    C.Notify("On your side: " .. (#allies > 0 and table.concat(allies, ", ") or "nobody"))
    C.Notify("Patrols: " .. crew .. ", " .. enemy .. backup)
    Log("help key: pop-ups shown (calls go to " .. tostring(C.CALL_FACTION) .. ", crew patrols " .. crew .. ", enemy patrols " .. enemy .. backup .. ")")
end

-- (The game's own TIP box can't be shown from a script: no call for it, and giving its Help items with
-- ScriptHook.AddInventoryItem - even ones never given before - shows nothing. Tested 2026-12-02/03.)

-- how many factions are ticked
function C.TickedCount()
    local n = 0
    for _, id in ipairs(C.FACTION_ORDER) do if C.ALLIES[id] then n = n + 1 end end
    return n
end

-- once the game has loaded: one pop-up with the keys
function C.CheckWelcome()
    if C.welcomeDone then return end
    local me = GetLocalPlayerEntityId()
    if me == nil or me == GetInvalidEntityId() then C.welcomeSeen = nil; return end
    local now = C.Now()
    if not C.welcomeSeen then C.welcomeSeen = now; return end
    if now - C.welcomeSeen < C.WELCOME_DELAY then return end
    C.welcomeDone = true
    local msg = C.CREW_NAME .. " ready: " .. C.KEY_CALL .. " call, " .. C.KEY_WAVES .. " waves"
    if C.TickedCount() > 1 then msg = msg .. ", " .. C.KEY_SWITCH .. " switch faction" end
    if C.KEY_HELP then msg = msg .. ", " .. C.KEY_HELP .. " help" end
    C.Notify(msg)
    Log("welcome pop-up: " .. msg)
end

-- seconds since the script started (os.clock if the game allows it, else counted updates)
function C.Now()
    local ok, t = pcall(os.clock)
    if ok and type(t) == "number" then return t end
    return C.ticks / 40
end

function C.HasTag(e, tag)
    local ok, r = pcall(EntityHasTag, e, C.TAG_CATEGORY, tag)
    return ok and (r == 1 or r == true)
end

function C.HasMark(e)
    local ok, r = pcall(EntityHasTag, e, C.MARK_CATEGORY, C.MARK_TAG)
    return ok and (r == 1 or r == true)
end

function C.IsCrew(e) return C.HasTag(e, C.CREW_TAG) or C.HasMark(e) end

function C.IsFriendly(e) return C.IsCrew(e) or (C.ALLIES["580s"] == true and C.HasTag(e, C.SUPPORTER_TAG)) end

function C.IsAlive(e)
    local ok, hp = pcall(GetPawnHealthPercentage, e)
    return not (ok and type(hp) == "number" and hp <= 0)
end

function C.AIState(e)
    local ok, s = pcall(GetAIState, e)
    return ok and tostring(s) or "?"
end

function C.InCar(e)
    local ok, v = pcall(IsEntityInVehicle, e)
    return ok and (v == 1 or v == true)
end

function C.Pos(e) return GetEntityPosition(e, 0), GetEntityPosition(e, 1), GetEntityPosition(e, 2) end

function C.Dist(a, b)
    local ax, ay, az = C.Pos(a)
    local bx, by, bz = C.Pos(b)
    return math.sqrt((ax - bx) * (ax - bx) + (ay - by) * (ay - by) + (az - bz) * (az - bz))
end

-- the entry of list closest to e (and no further than maxD), or nil
function C.Closest(e, list, maxD)
    local best, bestD = nil, maxD or math.huge
    for _, o in ipairs(list) do
        if o ~= e then
            local ok, d = pcall(C.Dist, e, o)
            if ok and d <= bestD then best, bestD = o, d end
        end
    end
    return best
end

-- ===== calling =====

-- a living person who isn't Marcus or the crew
function C.IsTarget(e, player)
    if e == nil or e == 0 or e == player or e == GetInvalidEntityId() then return false end
    local ok, cls = pcall(ScriptHook.GetEntityClassName, e)
    return ok and cls == "CPawnEntity" and C.IsAlive(e) and not C.IsFriendly(e)
end

function C.ClosestToCrosshair(player)
    local px, py, pz = C.Pos(player)
    local vw, vh = d3d.GetViewportSize()
    local cx, cy = vw / 2, vh / 2
    local list = ScriptHook.GetEntitiesInRange(px, py, pz, C.AIM_RANGE)
    local best, bestPx = nil, C.AIM_RADIUS_PX
    if type(list) ~= "table" then return nil end
    for _, e in pairs(list) do
        if C.IsTarget(e, player) then
            local x, y, z = C.Pos(e)
            local on, sx, sy = d3d.World2Screen(x, y, z + C.AIM_HEIGHT)
            if on and type(sx) == "number" and type(sy) == "number" then
                local d = math.sqrt((sx - cx) * (sx - cx) + (sy - cy) * (sy - cy))
                if d < bestPx then best, bestPx = e, d end
            end
        end
    end
    return best
end

function C.FindTarget(player)
    local ok, hit = pcall(GetReticleHitEntity)
    if ok and C.IsTarget(hit, player) then return hit, "crosshair" end
    local okA, picked = pcall(C.ClosestToCrosshair, player)
    if okA and picked then return picked, "nearest to crosshair" end
    if not okA then Log("aim error: " .. tostring(picked)) end
    return nil
end

-- waves = false: standard call (F2); waves = true: growing waves (F3)
function C.Call(waves)
    local player = GetLocalPlayerEntityId()
    if player == nil or player == GetInvalidEntityId() then return end
    if C.FACTION == nil then
        C.Notify(C.CREW_NAME .. ": no ally faction to call - tick one in the settings")
        Log("call: no ally factions ticked")
        return
    end
    local target, how = C.FindTarget(player)
    if not target then
        C.Notify(C.CREW_NAME .. ": nobody to send the crew after - aim at someone")
        Log("call: no target near the crosshair")
        return
    end
    local ok, r
    if waves then
        ok, r = pcall(FelonyStartChaseObj, target, C.FACTION, C.WAVES_PRESET, C.START_ACTION)
    else
        ok, r = pcall(FelonyStartChase, target, C.FACTION, C.LEVEL, C.START_ACTION)
    end
    C.calls = C.calls + 1
    local dist = "?"
    pcall(function() dist = string.format("%.0fm", C.Dist(player, target)) end)
    Log(string.format("call #%d (%s): target %s (%s, %s) -> %s %s", C.calls, waves and "waves" or "standard",
        tostring(target), how, dist, ok and "ok" or "ERROR", tostring(r)))
    if ok then
        C.lastCall, C.lastTarget = C.Now(), target
        C.Notify(C.CREW_NAME .. (waves and " crew incoming in waves" or " crew are on their way"))
    else
        C.Notify(C.CREW_NAME .. ": the call failed (see ScriptHook.log)")
    end
end

-- ===== local crew =====

-- give a local crew member a threat profile ("calm" or "fight"), replacing the one it had from us
function C.SetProfile(e, rec, which)
    if rec.profile == which then return end
    if rec.profile then pcall(UnAssignNPCOverrideConfig, e) end
    local ok, r = pcall(AssignNPCOverrideConfig, e, which == "fight" and C.PROFILE_FIGHT or C.PROFILE_CALM)
    if ok then rec.profile = which end
    if not ok and not C.profileErr then
        C.profileErr = true
        Log("AssignNPCOverrideConfig failed: " .. tostring(r))
    end
end

-- first look at a person: crew already fighting or in a car is a called unit, other crew a local
function C.Classify(e)
    if not C.IsCrew(e) then return { kind = "other", friendly = C.HasTag(e, C.SUPPORTER_TAG) } end
    local ai = C.AIState(e)
    if ai == "Combat" or ai == "FallbackToUnspawn" or C.InCar(e) then return { kind = "called" } end
    return { kind = "local" }
end

-- who the crew are fighting: the person last called on, plus non-crew in combat near a crew fighter
function C.FindEnemies(fighters, others, now)
    local enemies = {}
    local t = C.lastTarget
    if t and C.lastCall and now - C.lastCall <= C.CALL_TARGET_SECONDS and C.IsAlive(t) then
        enemies[1] = t
    else
        t = nil
    end
    for _, o in ipairs(others) do
        if o ~= t and C.AIState(o) == "Combat" and C.Closest(o, fighters, C.ENEMY_RADIUS) then
            enemies[#enemies + 1] = o
        end
    end
    return enemies
end

-- who is attacking Marcus: non-crew in combat within DEFEND_RADIUS of him
function C.FindAttackers(player, others)
    local list = {}
    for _, o in ipairs(others) do
        if C.AIState(o) == "Combat" then
            local ok, d = pcall(C.Dist, o, player)
            if ok and d <= C.DEFEND_RADIUS then list[#list + 1] = o end
        end
    end
    return list
end

-- remember when Marcus last lost health
function C.CheckMarcus(player, now)
    local ok, hp = pcall(GetPawnHealthPercentage, player)
    if not ok or type(hp) ~= "number" then
        if not C.hpErr then C.hpErr = true; Log("can't read Marcus's health: " .. tostring(hp)) end
        return
    end
    if C.lastHp == nil then Log("Marcus's health reads as " .. tostring(hp)) end
    if C.lastHp and hp < C.lastHp - 0.001 then C.lastHurt = now end
    C.lastHp = hp
end

-- tell a local crew member to fight someone (SendAICmdSetCombatTarget(npc, target), confirmed in v1.3)
function C.GiveTarget(e, rec, enemy, now, why)
    local ok, r = pcall(SendAICmdSetCombatTarget, e, enemy)
    rec.target, rec.targetAt = enemy, now
    C.sent = C.sent + 1
    if why == "defend" then C.defendSent = C.defendSent + 1 else C.fightSent = C.fightSent + 1 end
    if not ok then C.sendErrs = C.sendErrs + 1 end
    if C.logLeft > 0 or (not ok and C.sendErrs <= 5) then
        C.logLeft = C.logLeft - 1
        Log(string.format("told local %s (%s) to fight %s (%s, %s) -> %s %s", tostring(e), C.AIState(e),
            tostring(enemy), C.AIState(enemy), why, ok and "ok" or "ERROR", tostring(r)))
    end
end

function C.Scan()
    local player = GetLocalPlayerEntityId()
    if player == nil or player == GetInvalidEntityId() then return end
    local px, py, pz = C.Pos(player)
    local list = ScriptHook.GetEntitiesInRange(px, py, pz, C.RANGE)
    if type(list) ~= "table" then return end
    C.otherScans = C.otherScans + 1
    if C.otherScans % 60 == 0 then          -- look at non-crew people again now and then (ids get reused)
        for e, rec in pairs(C.people) do if rec.kind == "other" then C.people[e] = nil end end
    end

    local locals, fighters, others = {}, {}, {}
    local tnow = C.Now()
    for _, e in pairs(list) do
        if e ~= player and e ~= C.P.stand and e ~= C.E.stand then
            local okc, cls = pcall(ScriptHook.GetEntityClassName, e)
            if okc and cls == "CPawnEntity" then
                local rec = C.people[e]
                if not rec then
                    rec = C.Classify(e)
                    -- crew turning up while a patrol car is on its way may be that car: left alone until it's known (v3.0)
                    if rec.kind ~= "other" and C.PatrolWindow(tnow) then rec.patrolUntil = C.P.windowEnd end
                    C.people[e] = rec
                    if rec.kind ~= "other" then Log("new " .. rec.kind .. " crew " .. tostring(e) .. (rec.patrolUntil and " (maybe patrol)" or "")) end
                end
                -- crew patrol people: left alone while their car is on its way and for PATROL_SETTLE s after it came (no
                -- "engaged combat" pop-up from the call itself); after that they're local crew like any other (join fights)
                local mineAt = C.P.mine[e]
                local skip = (mineAt and tnow - mineAt < C.PATROL_SETTLE) or (not mineAt and rec.patrolUntil ~= nil and tnow <= rec.patrolUntil)
                if C.IsAlive(e) and not skip then
                    if rec.kind ~= "other" then
                        if C.AIState(e) == "Combat" then fighters[#fighters + 1] = e end
                        if rec.kind == "local" or mineAt then locals[#locals + 1] = { e = e, rec = rec, patrol = mineAt ~= nil } end
                    elseif not rec.friendly then
                        others[#others + 1] = e
                    end
                end
            end
        end
    end

    local now = C.Now()
    C.CheckMarcus(player, now)

    local enemies = {}
    if #fighters > 0 then
        enemies = C.FindEnemies(fighters, others, now)
        if not C.fighting then
            C.fighting = true
            C.fightSent = 0
            C.logLeft = C.LOG_SENDS
            Log(string.format("fight: %d crew fighting, %d locals around, %d enemies found", #fighters, #locals, #enemies))
            if C.ENGAGE_NOTICE then C.Notify(C.CREW_NAME .. " have engaged combat") end
        end
        C.lastFight = now
    elseif C.fighting and now - (C.lastFight or now) > C.CALM_AFTER then
        C.fighting = false
        Log("fight over: " .. C.fightSent .. " targets handed out, locals back to normal")
    end

    -- defend Marcus: attackers join the enemy list while he keeps getting hurt
    local isAttacker = {}
    if C.DEFEND and C.lastHurt and now - C.lastHurt <= C.DEFEND_SECONDS then
        local attackers = C.FindAttackers(player, others)
        local known = {}
        for _, en in ipairs(enemies) do known[en] = true end
        for _, a in ipairs(attackers) do
            isAttacker[a] = true
            if not known[a] then enemies[#enemies + 1] = a end
            -- an enemy patrol hurting Marcus (for enemy_patrol_backup, C.PatrolBackup, v3.0)
            if C.E.mine[a] then C.E.hitAt = now end
        end
        if not C.defending and #attackers > 0 then
            C.defending = true
            C.defendSent = 0
            C.logLeft = C.LOG_SENDS
            Log(string.format("defend: Marcus under attack, %d attackers, %d locals around", #attackers, #locals))
            if C.DEFEND_NOTICE then C.Notify(C.CREW_NAME .. " are defending you") end
        end
    elseif C.defending then
        C.defending = false
        Log("defend over: " .. C.defendSent .. " targets handed out")
    end
    C.lastEnemies = enemies   -- crew patrol backup is called on the closest of these (C.PatrolBackup)

    for _, l in ipairs(locals) do
        local near = C.fighting and C.Closest(l.e, fighters, C.ALERT_RADIUS) ~= nil
        if not near and C.defending then
            local okd, d = pcall(C.Dist, l.e, player)
            near = okd and d <= C.ALERT_RADIUS
        end
        local busy = C.fighting or C.defending
        -- crew patrol people (v3.0): the fight-only profile (no fleeing) and a target in any fight, even if the game
        -- already calls them "in combat" (they sat in the car)
        if l.patrol and busy then near = true end
        C.SetProfile(l.e, l.rec, near and "fight" or (l.rec.profile == "fight" and busy and "fight" or "calm"))
        if near and #enemies > 0 and (l.patrol or C.AIState(l.e) ~= "Combat") then
            local enemy = C.Closest(l.e, enemies)
            if enemy and (l.rec.target ~= enemy or now - (l.rec.targetAt or 0) > C.RETARGET) then
                C.GiveTarget(l.e, l.rec, enemy, now, isAttacker[enemy] and "defend" or "crew fight")
            end
        end
    end
end

-- ===== crew patrols + enemy patrols (v3.0) =====
-- Two patrol streams, the same machinery: C.P = crew patrols (the faction F2 calls), C.E = enemy patrols (the faction
-- picked in enemy_patrol_faction). Only one stand-in is out at a time.

-- an entity's map position, or nil once it's gone
function C.PatrolXY(e)
    local ok, x, y = pcall(function() return GetEntityPosition(e, 0), GetEntityPosition(e, 1) end)
    if ok and type(x) == "number" and type(y) == "number" and (x ~= 0 or y ~= 0) then return x, y end
    return nil
end

function C.D2(x1, y1, x2, y2) return math.sqrt((x1 - x2) * (x1 - x2) + (y1 - y2) * (y1 - y2)) end

-- true while new crew may be the crew patrol car on its way (the scan leaves them alone then)
function C.PatrolWindow(now) return C.P.windowEnd ~= nil and now <= C.P.windowEnd end

-- the faction an enemy patrol comes from: its id ("bratva"...) and chase slot
function C.EnemyFaction()
    local id = C.ENEMY_ORDER[(C.ENEMY_PATROL_FACTION or 0) + 1]
    return id, id and C.FACTION_SLOTS[id]
end

-- "bratva" / "Bratva" / "2" -> the index enemy_patrol_faction uses (0 = first in ENEMY_ORDER), or nil
function C.EnemyIndex(v)
    local low = string.lower(tostring(v))
    for i, id in ipairs(C.ENEMY_ORDER) do if id == low then return i - 1 end end
    return nil
end

-- what each stream needs: on/off, chase slot, how often, how many, who its people are, its pop-up
function C.StreamOn(s) if s == C.P then return C.CREW_PATROLS end; return C.ENEMY_PATROLS end
function C.StreamSlot(s) if s == C.P then return C.FACTION end; local _, slot = C.EnemyFaction(); return slot end
function C.StreamEvery(s) if s == C.P then return C.CREW_PATROL_EVERY end; return C.ENEMY_PATROL_EVERY end
function C.StreamMax(s) if s == C.P then return C.CREW_PATROL_MAX end; return C.ENEMY_PATROL_MAX end
function C.StreamUnit(s, e) if s == C.P then return C.IsCrew(e) end; return C.HasFactionLook(e) end
function C.StreamNotice(s)
    if s == C.P then
        if C.CREW_PATROL_NOTICE then C.Notify(C.CREW_NAME .. " patrol in the area") end
    elseif C.ENEMY_PATROL_NOTICE then
        local id = C.EnemyFaction()
        local name = C.POPUP_NAMES[id] or C.FACTION_NAMES[id] or tostring(id)
        C.Notify(string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2) .. " are patrolling nearby")
    end
end

-- anyone wearing a faction's look (enemy patrol cars: the faction may wear another faction's outfits in this mod)
function C.HasFactionLook(e)
    if C.IsCrew(e) then return true end
    for _, t in ipairs(C.FACTION_LOOKS) do if C.HasTag(e, t) then return true end end
    return false
end

-- why no patrol right now (nil = fine)
function C.PatrolBusy(s, now)
    local other = (s == C.P) and C.E or C.P
    if other.state == "waiting" then return "another patrol is on its way" end
    if s == C.P then
        if C.lastCall and now - C.lastCall < C.PATROL_BUSY then return "you called the crew" end
        if C.fighting then return "the crew are fighting" end
        if C.defending then return "the crew are defending you" end
    end
    return nil
end

-- seconds between patrols, give or take a fifth
function C.PatrolGap(s)
    local ok, r = pcall(math.random)
    local f = (ok and type(r) == "number") and (0.8 + 0.4 * r) or 1
    return C.StreamEvery(s) * f
end

-- patrol cars still out: one of their people still in the world near Marcus, and not older than PATROL_KEEP
function C.PatrolCarsOut(s, now, px, py)
    local n = 0
    for i = #s.cars, 1, -1 do
        local car = s.cars[i]
        local here = false
        if now - car.at <= C.PATROL_KEEP then
            for _, e in ipairs(car.members) do
                local x, y = C.PatrolXY(e)
                if x and C.D2(x, y, px, py) < 1000 then here = true; break end
            end
        end
        if here then
            if not car.late then n = n + 1 end   -- extra cars from repeat calls don't count towards the maximum
        else
            Log(string.format("%s %s: gone, %.0f s after it came", s.name, tostring(car.n), now - car.at))
            for _, e in ipairs(car.members) do s.mine[e] = nil end
            table.remove(s.cars, i)
        end
    end
    return n
end

-- where the stand-in goes: a pedestrian PATROL_SPOT_MIN-MAX m away, off screen if there is one (else 100 m+)
function C.PatrolSpot(player, px, py, pz)
    local list = ScriptHook.GetEntitiesInRange(px, py, pz, C.PATROL_SPOT_MAX)
    if type(list) ~= "table" then return nil end
    local hidden, shown
    for _, e in pairs(list) do
        if e ~= player then
            local okc, cls = pcall(ScriptHook.GetEntityClassName, e)
            if okc and cls == "CPawnEntity" and not C.HasFactionLook(e) and C.IsAlive(e) and C.AIState(e) ~= "Combat" then
                local x, y, z = C.Pos(e)
                local d = C.D2(x, y, px, py)
                if d >= C.PATROL_SPOT_MIN then
                    local okw, on = pcall(d3d.World2Screen, x, y, z + 1)
                    if okw and not on then hidden = hidden or e
                    elseif d >= 100 then shown = shown or e end
                end
            end
        end
    end
    return hidden or shown, hidden ~= nil
end

function C.PatrolRemoveStand(s)
    if s.stand then pcall(RemoveEntity, s.stand); s.stand = nil end
end

-- everything patrols left in the world: the stand-ins out now (script unload / switched off)
function C.PatrolCleanUp()
    for _, s in ipairs({ C.P, C.E }) do C.PatrolRemoveStand(s) end
end

-- the patrol call on the stand-in: the mod's calm patrol chase settings (falls back to a normal call if that fails)
function C.PatrolCall(s, target)
    local slot = C.StreamSlot(s)
    if s.preset then
        local ok, r = pcall(FelonyStartChaseObj, target, slot, s.preset, C.START_ACTION)
        if ok then return true, r, "calm" end
        Log(s.name .. ": calm call failed (" .. tostring(r) .. "), using the normal call from now on")
        s.preset = nil
    end
    local ok, r = pcall(FelonyStartChase, target, slot, C.LEVEL, C.START_ACTION)
    return ok, r, "normal"
end

-- no car this time: clean up, try again in PATROL_RETRY
function C.PatrolStop(s, why, now)
    C.PatrolRemoveStand(s)
    s.state, s.nextAt = "idle", now + C.PATROL_RETRY
    if s == C.P then s.windowEnd = now end
    Log(s.name .. " " .. s.count .. ": " .. why)
    -- 3 calm patrols in a row with no car: the game may not know the mod's patrol settings (patch3 missing?)
    if s.preset then
        s.misses = (s.misses or 0) + 1
        if s.misses >= 3 then s.preset = nil; Log(s.name .. ": 3 calm patrols got no car - using the normal call from now on") end
    end
end

-- a stand-in where a pedestrian is, and the faction called on it
function C.PatrolStart(s, now, player, px, py, pz)
    local spot, hidden = C.PatrolSpot(player, px, py, pz)
    if not spot then s.nextAt = now + 20; return end
    local x, y, z = C.Pos(spot)
    local hash = ScriptHook.GetArchetypeHashByEntityId(spot)
    local kit = ScriptHook.GetGraphicKitModelByEntityId(spot)
    local e = ScriptHook.SpawnEntityFromArchetypeHash(hash, x + 1.5, y, z)
    if e == nil or e == 0 or e == GetInvalidEntityId() then
        Log(s.name .. ": stand-in spawn failed"); s.nextAt = now + C.PATROL_RETRY; return
    end
    if kit ~= nil and kit ~= GetInvalidEntityId() then pcall(ScriptHook.SetEntityGraphicKitModel, e, kit) end
    -- this stream's people around now; the car = its people who turn up after this
    s.before, s.seen = {}, {}
    for _, o in pairs(ScriptHook.GetEntitiesInRange(px, py, pz, C.PATROL_WATCH) or {}) do
        local okc, cls = pcall(ScriptHook.GetEntityClassName, o)
        if okc and cls == "CPawnEntity" and C.StreamUnit(s, o) then s.before[o] = true end
    end
    s.stand, s.sx, s.sy = e, x + 1.5, y
    s.state, s.callAt, s.lastCallAt, s.calls = "waiting", now, now, 1
    if s == C.P then s.windowEnd = now + C.PATROL_GIVE_UP + 15 end
    s.count = s.count + 1
    local ok, r, how = C.PatrolCall(s, e)
    Log(string.format("%s %d: stand-in %.0f m away (%s), %s call (slot %s) -> %s %s", s.name, s.count, C.D2(x, y, px, py),
        hidden and "off screen" or "on screen", how, tostring(C.StreamSlot(s)), ok and "ok" or "ERROR", tostring(r)))
    if not ok then C.PatrolStop(s, "call failed", now) end
end

-- while the stand-in is out: the car = new people of this stream driving (7 m/s+) or 30 m+ closer to the stand-in, plus
-- new ones within 6 m of them (same car). Calls again every PATROL_RECALL s (up to PATROL_CALLS), gives up after PATROL_GIVE_UP s.
function C.PatrolWatch(s, now, px, py, pz)
    local found = {}
    for _, e in pairs(ScriptHook.GetEntitiesInRange(px, py, pz, C.PATROL_WATCH) or {}) do
        if not s.before[e] and e ~= s.stand then
            local okc, cls = pcall(ScriptHook.GetEntityClassName, e)
            if okc and cls == "CPawnEntity" and C.StreamUnit(s, e) then
                local x, y = C.PatrolXY(e)
                if x then
                    local toStand = C.D2(x, y, s.sx, s.sy)
                    local m = s.seen[e]
                    if not m then s.seen[e] = { x = x, y = y, t = now, d0 = toStand }
                    else
                        local dt = now - m.t
                        local speed = dt > 0 and C.D2(x, y, m.x, m.y) / dt or 0
                        if speed >= 7 or m.d0 - toStand >= 30 then found[#found + 1] = { e = e, x = x, y = y } end
                        m.x, m.y, m.t = x, y, now
                    end
                end
            end
        end
    end
    if #found == 0 then
        if now - s.callAt > C.PATROL_GIVE_UP then
            C.PatrolStop(s, string.format("no car came in %d s (%d calls)", C.PATROL_GIVE_UP, s.calls), now)
        elseif s.calls < C.PATROL_CALLS and now - s.lastCallAt >= C.PATROL_RECALL then
            s.calls, s.lastCallAt = s.calls + 1, now
            local ok, r = C.PatrolCall(s, s.stand)
            if not ok then Log(s.name .. " " .. s.count .. ": call " .. s.calls .. " -> ERROR " .. tostring(r)) end
        end
        return
    end
    local members, has = {}, {}
    for _, f in ipairs(found) do members[#members + 1] = f.e; has[f.e] = true end
    for e, m in pairs(s.seen) do
        if not has[e] then
            for _, f in ipairs(found) do
                if C.D2(m.x, m.y, f.x, f.y) < 6 then members[#members + 1] = e; has[e] = true; break end
            end
        end
    end
    for _, e in ipairs(members) do s.mine[e] = now end   -- when they came (the scan leaves crew patrol people alone for PATROL_SETTLE s)
    local car = { n = s.count, members = members, at = now, x = found[1].x, y = found[1].y }
    s.cars[#s.cars + 1] = car
    s.lateCar = car   -- extra cars are only looked for near this one (PatrolLate)
    s.misses = 0
    C.PatrolRemoveStand(s)
    s.state, s.nextAt, s.lateUntil = "idle", now + C.PatrolGap(s), now + C.PATROL_LATE
    if s == C.P then s.windowEnd = now + 30 end
    Log(string.format("%s %d: car came %.0f s after the first call, %.1f s after call %d (%d people), stand-in removed; next in %.0f s",
        s.name, s.count, now - s.callAt, now - s.lastCallAt, s.calls, #members, s.nextAt - now))
    C.StreamNotice(s)
end

-- one stream's turn
function C.PatrolStream(s, now, player, px, py, pz)
    if not s.nextAt then
        s.nextAt = now + C.PATROL_FIRST + (s == C.E and 20 or 0)
        if s == C.E then
            local id, slot = C.EnemyFaction()
            Log(string.format("enemy patrols: %s (slot %s), first one in %d s, then every %d s (max %d cars)", tostring(id), tostring(slot),
                s.nextAt - now, C.ENEMY_PATROL_EVERY, C.ENEMY_PATROL_MAX))
        else
            Log(string.format("crew patrols: first one in %d s, then every %d s (max %d cars)", C.PATROL_FIRST, C.CREW_PATROL_EVERY, C.CREW_PATROL_MAX))
        end
        return
    end
    local busy = C.PatrolBusy(s, now)
    if s.state == "waiting" then
        if busy and s == C.P and busy ~= "another patrol is on its way" then C.PatrolStop(s, "stopped, " .. busy, now); return end
        if now - s.callAt > C.PATROL_GIVE_UP + 10 then C.PatrolStop(s, "no car (timed out)", now); return end
        C.PatrolWatch(s, now, px, py, pz)
        return
    end
    if s.lateUntil and now <= s.lateUntil then C.PatrolLate(s, now, px, py, pz) end
    if now < s.nextAt or C.StreamSlot(s) == nil then return end
    if busy or C.PatrolCarsOut(s, now, px, py) >= C.StreamMax(s) then s.nextAt = now + 15; return end
    C.PatrolStart(s, now, player, px, py, pz)
end

-- Patrol backup (v3.0, crew_patrol_backup / enemy_patrol_backup, both off normally). Patrol people are chase units on
-- their stand-in and stay in their car in any other fight (5 ways to change that failed in game: a chase on you,
-- UnassignVehicleSeat, RemoveSquadAgent, locking the car, FelonyAddScriptedAgent). So a fight near a patrol makes a CALL
-- instead, whose units do fight:
--   crew patrol within ALERT_RADIUS m of you while your crew fight or defend you -> your crew called on the enemy
--   closest to it (exactly like F2: FelonyStartChase(enemy, C.FACTION, LEVEL, START_ACTION));
--   enemy patrol that hurts you or fights within BACKUP_RANGE m of you -> its faction called on YOU (a real gang chase).
-- Once per BACKUP_COOLDOWN s each. Backup comes in WAVES like F3 (C.WAVES_PRESET, CustomMob.HighEscalation: 2, 4, 6...).
-- the backup call: in waves (FelonyStartChaseObj with WAVES_PRESET, as F3); a normal call if that fails
function C.BackupCall(target, slot)
    local ok, r = pcall(FelonyStartChaseObj, target, slot, C.WAVES_PRESET, C.START_ACTION)
    if ok then return ok, "waves " .. tostring(r) end
    Log("backup: waves call failed (" .. tostring(r) .. "), normal call instead")
    return pcall(FelonyStartChase, target, slot, C.LEVEL, C.START_ACTION)
end

function C.PatrolBackup(now, px, py)
    if C.CREW_PATROL_BACKUP and C.FACTION and (C.fighting or C.defending) and #C.lastEnemies > 0
        and now - (C.P.backupAt or -999) >= C.BACKUP_COOLDOWN then
        for _, car in ipairs(C.P.cars) do
            local lead
            for _, e in ipairs(car.members) do
                local x, y = C.PatrolXY(e)
                if x and C.D2(x, y, px, py) <= C.ALERT_RADIUS then lead = e; break end
            end
            local enemy = lead and C.Closest(lead, C.lastEnemies)
            if enemy and C.IsAlive(enemy) then
                C.P.backupAt = now
                local ok, r = C.BackupCall(enemy, C.FACTION)
                if ok then C.lastCall, C.lastTarget = now, enemy end   -- like F2: local crew go for that enemy too
                Log(string.format("patrol %s: fight nearby - backup called on %s -> %s %s", tostring(car.n), tostring(enemy), ok and "ok" or "ERROR", tostring(r)))
                if ok then C.Notify(C.CREW_NAME .. " patrol called for backup") end
                break
            end
        end
    end
    if C.ENEMY_PATROL_BACKUP and now - (C.E.backupAt or -999) >= C.BACKUP_COOLDOWN then
        local id, slot = C.EnemyFaction()
        if slot == nil or C.ALLIES[id] then return end
        local hit = C.E.hitAt and now - C.E.hitAt <= 10
        for _, car in ipairs(C.E.cars) do
            local attacking = false
            for _, e in ipairs(car.members) do
                local x, y = C.PatrolXY(e)
                if x then
                    local d = C.D2(x, y, px, py)
                    if (hit and d <= C.BACKUP_RANGE + 30) or (d <= C.BACKUP_RANGE and C.IsAlive(e) and C.AIState(e) == "Combat") then attacking = true; break end
                end
            end
            if attacking then
                C.E.backupAt = now
                local ok, r = C.BackupCall(GetLocalPlayerEntityId(), slot)
                Log(string.format("enemy patrol %s: attacked you - %s backup called on you -> %s %s", tostring(car.n), tostring(id), ok and "ok" or "ERROR", tostring(r)))
                if ok then
                    local name = C.POPUP_NAMES[id] or C.FACTION_NAMES[id] or tostring(id)
                    C.Notify(string.upper(string.sub(name, 1, 1)) .. string.sub(name, 2) .. " patrol called for backup")
                end
                break
            end
        end
    end
end

-- extra cars a patrol's repeat calls brought, for PATROL_LATE s after the first: new people of the stream driving
-- (7 m/s+) within PATROL_LATE_RANGE m of the first car (where it came or where its people are now - repeat calls
-- send their cars to the same spot), plus new ones within 6 m of them. Other cars of that faction (a chase, F2/F3,
-- the city) are left alone. They're tracked like the first car (but don't count towards the maximum).
function C.NearLateCar(s, x, y)
    local car = s.lateCar
    if not car then return false end
    if car.x and C.D2(x, y, car.x, car.y) <= C.PATROL_LATE_RANGE then return true end
    for _, e in ipairs(car.members) do
        local mx, my = C.PatrolXY(e)
        if mx and C.D2(x, y, mx, my) <= C.PATROL_LATE_RANGE then return true end
    end
    return false
end

function C.PatrolLate(s, now, px, py, pz)
    if not s.lateCar then return end
    local found = {}
    for _, e in pairs(ScriptHook.GetEntitiesInRange(px, py, pz, C.PATROL_WATCH) or {}) do
        if not s.before[e] and not s.mine[e] then
            local okc, cls = pcall(ScriptHook.GetEntityClassName, e)
            if okc and cls == "CPawnEntity" and C.StreamUnit(s, e) then
                local x, y = C.PatrolXY(e)
                if x then
                    local m = s.seen[e]
                    if not m then s.seen[e] = { x = x, y = y, t = now, d0 = 0 }
                    else
                        local dt = now - m.t
                        if dt > 0 and C.D2(x, y, m.x, m.y) / dt >= 7 and C.NearLateCar(s, x, y) then found[#found + 1] = { e = e, x = x, y = y } end
                        m.x, m.y, m.t = x, y, now
                    end
                end
            end
        end
    end
    if #found == 0 then return end
    local members, has = {}, {}
    for _, f in ipairs(found) do members[#members + 1] = f.e; has[f.e] = true end
    for e, m in pairs(s.seen) do
        if not has[e] and not s.mine[e] then
            for _, f in ipairs(found) do if C.D2(m.x, m.y, f.x, f.y) < 6 then members[#members + 1] = e; has[e] = true; break end end
        end
    end
    for _, e in ipairs(members) do s.mine[e] = now end
    s.cars[#s.cars + 1] = { n = s.count .. "+", members = members, at = now, late = true }
    Log(string.format("%s %d: an extra car came too (%d people) - tracked", s.name, s.count, #members))
end

-- every PATROL_EVERY game updates while crew or enemy patrols are on
function C.Patrol()
    local player = GetLocalPlayerEntityId()
    if player == nil or player == GetInvalidEntityId() then return end
    local px, py, pz = C.Pos(player)
    if type(px) ~= "number" or type(py) ~= "number" then return end
    local now = C.Now()
    for _, s in ipairs({ C.P, C.E }) do
        if C.StreamOn(s) then C.PatrolStream(s, now, player, px, py, pz) end
    end
    if (C.CREW_PATROL_BACKUP or C.ENEMY_PATROL_BACKUP) and (#C.P.cars > 0 or #C.E.cars > 0) then C.PatrolBackup(now, px, py) end
end

-- ===== crew bases (v2.6; every ticked faction since v2.7) =====

-- Faction bases: outlines of the free-roam restricted areas of every ally faction (f = faction), from the city
-- world files, grouped per faction into bases (areas with centres within 120 m). Made by work\factions\export_faction_bases.ps1.
-- Each entry: b = base number, f = faction, n = the area's name in the game files, then x1, y1, x2, y2, ... in game metres.
C.BASES = {
    { b = 1, f = "580s", n = "AIAgentZone_373", -2867.2, 280.2, -2876.3, 280.0, -2877.1, 312.3, -2867.7, 312.8 },
    { b = 1, f = "580s", n = "AIAgentZone_359", -2852.2, 499.1, -2852.8, 509.4, -2834.5, 509.5, -2833.6, 487.1, -2852.3, 486.9 },
    { b = 1, f = "580s", n = "AIAgentZone_365", -2830.9, 414.8, -2851.1, 415.1, -2851.7, 439.7, -2832.0, 439.3 },
    { b = 1, f = "580s", n = "AIAgentZone_371", -2812.0, 217.1, -2783.7, 219.2, -2781.7, 198.9, -2810.0, 195.8 },
    { b = 1, f = "580s", n = "AIAgentZone_360", -2776.2, 652.7, -2774.7, 651.8, -2773.4, 650.7, -2772.3, 649.3, -2771.3, 647.7, -2770.5, 645.9, -2769.8, 643.1, -2769.7, 640.4, -2770.4, 637.2, -2771.3, 635.1, -2772.5, 633.0, -2774.2, 631.2, -2775.5, 630.1, -2776.3, 628.9, -2776.8, 627.1, -2784.1, 627.5, -2785.9, 627.4, -2788.0, 628.3, -2788.4, 629.3, -2789.7, 630.6, -2791.7, 632.5, -2792.6, 633.7, -2793.4, 635.4, -2794.1, 637.3, -2794.6, 639.9, -2794.9, 642.0, -2794.7, 643.9, -2794.1, 646.1, -2793.1, 648.3, -2791.8, 650.1, -2790.5, 651.4, -2788.3, 652.8, -2786.6, 653.5, -2783.9, 654.0, -2781.2, 654.0, -2778.1, 653.5 },
    { b = 1, f = "580s", n = "AIAgentZone_363", -2759.2, 541.2, -2788.2, 539.8, -2787.7, 531.9, -2793.7, 531.6, -2794.5, 545.3, -2759.6, 548.0 },
    { b = 1, f = "580s", n = "AIAgentZone_361", -2755.2, 471.8, -2771.8, 470.6, -2774.0, 471.2, -2775.1, 495.7, -2756.7, 496.8 },
    { b = 1, f = "580s", n = "AIAgentZone_366", -2732.1, 422.2, -2722.6, 422.7, -2722.3, 417.3, -2731.9, 416.8 },
    { b = 1, f = "580s", n = "AIAgentZone_211", -2728.9, 99.7, -2726.5, 108.5, -2715.0, 105.7, -2719.9, 85.3, -2731.6, 87.9 },
    { b = 1, f = "580s", n = "AIAgentZone_370", -2702.2, 317.2, -2700.1, 289.4, -2715.9, 288.2, -2718.0, 315.9 },
    { b = 1, f = "580s", n = "AIAgentZone_368", -2707.2, 155.2, -2698.9, 155.7, -2701.6, 144.7, -2707.5, 146.2, -2707.2, 147.4, -2708.4, 147.7 },
    { b = 1, f = "580s", n = "AIAgentZone_190", -2699.2, 621.6, -2691.5, 621.6, -2691.2, 605.8, -2719.2, 605.1, -2719.9, 640.9, -2699.2, 641.1 },
    { b = 1, f = "580s", n = "AIAgentZone_189", -2642.7, 699.0, -2643.7, 698.9, -2643.7, 692.9, -2649.6, 693.0, -2649.7, 690.1, -2652.7, 690.1, -2652.7, 691.3, -2658.7, 691.5, -2658.7, 689.8, -2664.8, 689.5, -2664.9, 693.6, -2672.6, 693.3, -2679.4, 692.8, -2699.6, 692.4, -2699.9, 732.3, -2672.7, 732.8, -2673.0, 742.8, -2668.9, 742.9, -2669.0, 745.1, -2666.1, 745.2, -2666.0, 741.0, -2653.4, 740.2, -2653.3, 739.0, -2644.2, 739.0, -2644.2, 735.2, -2641.2, 735.3, -2641.2, 723.5, -2643.1, 723.5 },
    { b = 1, f = "580s", n = "AIAgentZone_362", -2657.4, 468.6, -2657.4, 467.7, -2652.8, 467.7, -2652.8, 471.7, -2637.4, 471.7, -2637.4, 459.7, -2631.3, 459.7, -2631.3, 452.4, -2645.1, 455.4, -2645.9, 452.2, -2654.2, 453.9, -2655.9, 445.5, -2656.9, 441.6, -2657.9, 442.1, -2658.1, 442.9, -2658.4, 444.8, -2659.6, 454.2, -2659.9, 462.4, -2659.7, 468.6 },
    { b = 1, f = "580s", n = "AIAgentZone_358", -2631.4, 537.3, -2651.6, 538.4, -2651.1, 544.1, -2631.3, 544.2 },
    { b = 1, f = "580s", n = "AIAgentZone_364", -2627.7, 622.6, -2648.4, 621.7, -2648.5, 630.0, -2628.1, 630.6 },
    { b = 1, f = "580s", n = "AIAgentZone_369", -2626.0, 136.6, -2640.2, 135.0, -2641.2, 143.4, -2638.9, 143.6, -2639.7, 150.2, -2627.6, 151.6 },
    { b = 1, f = "580s", n = "AIAgentZone_200", -2596.0, 204.0, -2599.6, 203.7, -2598.6, 190.1, -2609.2, 189.3, -2609.4, 191.4, -2618.9, 190.7, -2622.0, 193.4, -2622.7, 201.9, -2639.7, 200.6, -2637.9, 209.0, -2637.2, 209.0, -2635.9, 215.5, -2604.2, 219.2, -2605.1, 227.8, -2605.4, 227.7, -2605.6, 229.5, -2597.9, 230.1 },
    { b = 1, f = "580s", n = "AIAgentZone_199", -2580.6, 355.0, -2604.5, 359.5, -2600.6, 378.5, -2586.7, 375.9, -2586.6, 376.7, -2576.7, 374.8 },
    { b = 1, f = "580s", n = "AIAgentZone_217", -2560.6, 26.2, -2560.6, 24.4, -2561.3, 23.1, -2562.5, 22.5, -2562.8, 22.1, -2586.0, 21.0, -2589.0, 20.8, -2603.8, 20.0, -2603.8, 20.3, -2614.3, 19.8, -2615.5, 44.3, -2605.1, 44.7, -2590.4, 45.5, -2590.2, 41.4, -2578.6, 42.0, -2578.3, 36.2, -2571.3, 36.6, -2571.4, 37.2, -2561.8, 38.1, -2561.4, 34.3, -2560.4, 33.4, -2560.2, 31.4, -2561.0, 30.5 },
    { b = 1, f = "580s", n = "AIAgentZone_372", -2556.2, 283.6, -2562.8, 283.1, -2561.6, 266.6, -2556.3, 267.0, -2555.2, 257.4, -2570.9, 257.5, -2573.6, 295.8, -2577.1, 295.7, -2578.1, 308.5, -2561.4, 310.2, -2560.3, 295.8, -2563.9, 295.5, -2563.4, 286.9, -2556.5, 287.4 },
    { b = 1, f = "580s", n = "AIAgentZone_201", -2537.1, 162.1, -2526.2, 162.9, -2524.1, 129.3, -2527.0, 128.8, -2530.7, 126.3, -2534.7, 126.0 },
    { b = 1, f = "580s", n = "AIAgentZone_227", -2525.3, -9.8, -2514.3, -9.1, -2514.3, -12.3, -2513.3, -12.3, -2513.3, -18.4, -2514.3, -18.4, -2514.4, -25.4, -2517.1, -25.4, -2517.1, -24.8, -2524.8, -24.8 },
    { b = 2, f = "580s", n = "AIAgentZone_231", -2739.1, -340.0, -2751.9, -340.8, -2752.5, -334.5, -2753.3, -334.5, -2753.5, -331.8, -2752.7, -331.7, -2752.9, -329.2, -2752.0, -329.3, -2751.1, -311.1, -2741.0, -310.4, -2740.2, -321.9, -2738.3, -321.8, -2737.9, -330.1, -2739.6, -330.2 },
    { b = 3, f = "580s", n = "AIAgentZone_165", -2715.7, -893.3, -2706.7, -858.6, -2675.1, -866.5, -2676.6, -871.9, -2675.8, -872.1, -2678.0, -880.4, -2675.4, -887.9, -2676.8, -895.7 },
    { b = 4, f = "580s", n = "AIAgentZone_226", -2498.3, -147.4, -2498.3, -152.8, -2522.1, -152.9, -2522.1, -151.5, -2518.1, -147.1 },
    { b = 5, f = "580s", n = "AIAgentZone_164", -2463.4, -954.8, -2464.5, -955.7, -2456.4, -965.7, -2465.7, -973.2, -2466.0, -972.7, -2476.6, -981.0, -2484.2, -971.3, -2486.0, -972.8, -2487.1, -971.5, -2484.5, -969.4, -2489.8, -962.7, -2493.5, -965.6, -2501.2, -955.5, -2500.9, -955.2, -2511.5, -939.9, -2506.4, -936.3, -2515.0, -923.1, -2518.6, -925.4, -2529.8, -908.1, -2511.3, -896.1, -2511.6, -895.5, -2507.7, -893.0, -2496.7, -910.6, -2497.5, -911.1, -2496.6, -912.4, -2495.6, -912.7, -2494.8, -914.0, -2494.7, -915.1, -2494.3, -915.8, -2493.2, -916.0, -2492.6, -917.3, -2492.6, -918.4, -2492.2, -919.1, -2491.1, -919.4, -2490.4, -920.6, -2490.4, -921.7, -2488.4, -924.8, -2487.6, -924.2, -2478.4, -937.2, -2478.2, -937.1 },
    { b = 6, f = "580s", n = "AIAgentZone_206", -2461.7, -1195.7, -2488.8, -1169.5, -2481.0, -1161.1, -2474.7, -1167.1, -2473.9, -1166.3, -2461.5, -1177.4, -2459.5, -1175.2, -2456.4, -1177.9, -2451.0, -1171.9, -2444.2, -1177.7, -2457.4, -1191.3 },
    { b = 7, f = "580s", n = "AIAgentZone_183", -2417.7, 1785.2, -2421.5, 1780.5, -2429.6, 1770.6, -2438.1, 1770.2, -2445.9, 1773.6, -2451.6, 1772.1, -2458.5, 1771.0, -2462.8, 1767.6, -2467.6, 1771.2, -2481.5, 1788.6, -2500.0, 1818.7, -2481.6, 1836.3, -2429.6, 1828.4, -2415.8, 1813.2, -2421.4, 1807.3, -2418.7, 1803.2, -2419.0, 1798.9, -2417.8, 1794.9 },
    { b = 8, f = "580s", n = "AIAgentZone_410", -2386.8, -1049.7, -2426.0, -1081.2, -2460.2, -1039.1, -2420.9, -1007.6 },
    { b = 9, f = "580s", n = "AIAgentZone_218", -2377.5, 85.6, -2397.0, 79.9, -2409.5, 76.8, -2425.4, 73.4, -2446.8, 82.6, -2440.3, 85.1, -2417.0, 89.3, -2391.4, 91.2, -2378.5, 91.9 },
    { b = 10, f = "580s", n = "AIAgentZone_162", -2370.2, -719.8, -2362.5, -717.1, -2354.8, -736.2, -2359.4, -738.0, -2349.5, -762.3, -2370.4, -771.2, -2371.3, -769.2, -2371.9, -769.5, -2373.1, -766.7, -2372.4, -766.5, -2372.8, -765.5, -2373.4, -765.8, -2374.6, -763.1, -2374.0, -762.8, -2374.4, -761.9, -2375.1, -762.1, -2376.3, -759.4, -2375.6, -759.1, -2377.4, -754.7, -2378.5, -755.1, -2380.1, -751.2, -2380.7, -749.2, -2381.6, -747.2, -2386.6, -735.5, -2380.0, -732.9, -2381.7, -728.6, -2380.5, -728.1, -2382.1, -724.4 },
    { b = 11, f = "580s", n = "AIAgentZone_202", -2347.0, 309.7, -2406.7, 363.6, -2404.5, 366.2, -2399.6, 368.2, -2397.6, 370.6, -2393.0, 368.9, -2387.6, 365.3, -2383.7, 362.7, -2380.0, 359.8, -2374.7, 355.3, -2370.2, 351.1, -2359.6, 341.2, -2345.4, 328.8, -2339.3, 323.2, -2337.2, 320.6, -2341.4, 315.9 },
    { b = 12, f = "580s", n = "AIAgentZone_217", -2262.0, -1207.9, -2269.4, -1216.1, -2278.4, -1207.9, -2284.5, -1200.1, -2283.6, -1196.1, -2280.7, -1193.3, -2281.0, -1193.0, -2278.7, -1190.9 },
    { b = 13, f = "580s", n = "AIAgentZone_220", -2119.9, -52.1, -2133.0, -43.0, -2121.2, -26.0, -2114.7, -30.7, -2097.9, -6.7, -2091.6, -11.1 },
    { b = 14, f = "580s", n = "AIAgentZone_171", -2060.4, -1412.1, -2053.4, -1409.4, -2051.3, -1414.4, -2053.0, -1415.1, -2049.6, -1423.2, -2064.7, -1428.9, -2066.5, -1430.8, -2069.4, -1432.0, -2071.1, -1427.0, -2072.7, -1419.0, -2076.1, -1411.4, -2062.8, -1405.9 },
    { b = 14, f = "580s", n = "AIAgentZone_386", -2011.2, -1531.4, -2018.9, -1533.7, -2030.8, -1533.0, -2040.8, -1526.8, -2044.9, -1515.7, -2021.8, -1506.4 },
    { b = 14, f = "580s", n = "AIAgentZone_486", -1997.0, -1380.4, -2020.9, -1389.5, -2022.2, -1386.4, -2010.0, -1381.3, -2010.3, -1380.4, -2009.1, -1379.9, -2008.7, -1380.8, -2004.3, -1378.9, -2005.0, -1377.3, -2001.7, -1375.9, -2002.2, -1374.8, -2001.8, -1374.6, -2002.3, -1373.3, -2000.6, -1371.9 },
    { b = 14, f = "580s", n = "AIAgentZone_382", -1954.5, -1605.4, -1954.4, -1612.9, -1972.2, -1618.8, -1977.5, -1608.3, -1971.5, -1605.4, -1957.4, -1599.9 },
    { b = 14, f = "580s", n = "AIAgentZone_381", -1943.1, -1434.4, -1955.1, -1438.9, -1984.1, -1450.7, -1983.9, -1451.2, -1992.9, -1454.9, -1976.2, -1495.0, -1974.3, -1494.2, -1968.1, -1509.7, -1923.3, -1490.8, -1927.5, -1480.8, -1929.7, -1473.8 },
    { b = 14, f = "580s", n = "AIAgentZone_385", -1849.1, -1551.7, -1869.1, -1560.2, -1889.3, -1512.3, -1874.5, -1506.0, -1870.6, -1504.9, -1863.6, -1520.1, -1862.6, -1519.7, -1860.1, -1525.1, -1861.1, -1525.6, -1858.8, -1530.6, -1858.0, -1530.2, -1856.7, -1532.9, -1857.6, -1533.3, -1855.3, -1538.3, -1854.3, -1537.9, -1851.7, -1543.2, -1852.8, -1543.7 },
    { b = 15, f = "580s", n = "AIAgentZone_166", -2024.9, -760.6, -2024.6, -761.1, -2023.9, -760.8, -1996.0, -826.7, -2034.1, -842.2, -2061.6, -775.1, -2051.6, -771.0, -2050.5, -772.2 },
    { b = 16, f = "580s", n = "AIAgentZone_195", -2013.4, -1196.4, -2009.9, -1194.9, -2012.4, -1188.9, -1983.5, -1176.6, -1976.5, -1174.7, -1969.3, -1171.5, -1967.4, -1177.4, -1969.4, -1193.2, -1971.5, -1194.1, -1975.3, -1202.5, -2005.3, -1215.3 },
    { b = 17, f = "580s", n = "AIAgentZone_388", -1786.8, -1617.1, -1781.4, -1616.1, -1778.6, -1630.3, -1777.4, -1630.0, -1775.9, -1637.3, -1777.4, -1637.6, -1774.2, -1653.4, -1779.3, -1654.4, -1777.6, -1662.9, -1793.7, -1665.8, -1802.9, -1618.9, -1802.1, -1618.7, -1803.8, -1610.3, -1788.8, -1607.2 },
    { b = 17, f = "580s", n = "AIAgentZone_214", -1707.6, -1680.2, -1706.2, -1678.5, -1700.5, -1680.5, -1695.2, -1682.8, -1691.1, -1684.2, -1698.3, -1713.7, -1714.5, -1710.5, -1715.0, -1709.0, -1714.6, -1707.1, -1709.8, -1683.6 },
    { b = 18, f = "580s", n = "AIAgentZone_FZ1_MB", -450.7, 620.5, -450.4, 565.4, -495.8, 565.9, -495.4, 620.4 },
    { b = 19, f = "580s", n = "ForbiddenZone_SVFO_14_508Gang", -161.3, 1356.5, -160.4, 1352.6, -193.2, 1344.9, -188.1, 1323.4, -113.5, 1342.0, -118.5, 1366.3 },
    { b = 20, f = "580s", n = "ForbiddenZone_SVFO_13_508Gang", 62.5, 1478.9, 61.4, 1475.5, 106.0, 1420.4, 109.7, 1420.2, 135.5, 1427.8, 156.1, 1445.3, 159.8, 1456.0, 148.8, 1477.3, 118.2, 1518.6 },
    { b = 21, f = "580s", n = "AIAgentZone_133", 177.0, 624.4, 176.8, 629.7, 174.2, 633.1, 161.7, 649.9, 165.1, 663.7, 149.6, 663.1, 144.5, 662.8, 140.8, 661.6, 132.1, 654.9, 140.1, 645.2, 163.8, 614.2 },
    { b = 22, f = "580s", n = "AIAgentZone_271", 635.6, 604.7, 644.0, 611.2, 654.4, 598.2, 645.8, 591.4 },
    { b = 23, f = "tezcas", n = "AIAgentZone_374", -2781.2, 122.4, -2784.3, 122.4, -2784.3, 117.7, -2787.4, 117.6, -2787.2, 110.2, -2776.0, 110.2, -2776.0, 91.6, -2782.9, 91.6, -2783.0, 71.7, -2792.6, 71.7, -2792.6, 72.5, -2835.9, 72.5, -2835.8, 110.2, -2834.2, 110.2, -2834.2, 117.7, -2839.3, 117.7, -2839.5, 137.1, -2836.5, 137.2, -2836.8, 152.1, -2803.8, 152.2, -2803.7, 154.1, -2781.2, 154.1 },
    { b = 24, f = "tezcas", n = "AIAgentZone_375", -2700.0, 383.8, -2700.4, 389.1, -2697.0, 389.4, -2696.7, 383.9, -2684.4, 385.0, -2683.1, 363.7, -2704.1, 362.4, -2704.6, 367.7, -2716.0, 366.6, -2717.5, 382.3 },
    { b = 25, f = "tezcas", n = "AIAgentZone_161", -2329.4, 621.7, -2331.8, 619.4, -2338.1, 612.3, -2340.4, 610.0, -2346.8, 602.8, -2349.1, 600.6, -2351.3, 598.2, -2360.0, 588.6, -2362.2, 591.0, -2369.4, 597.5, -2371.6, 599.8, -2378.8, 606.2, -2381.1, 608.4, -2390.5, 617.2, -2392.7, 619.4, -2395.5, 621.2, -2397.8, 623.4, -2395.7, 625.8, -2395.1, 627.3, -2394.1, 628.9, -2391.7, 632.0, -2378.7, 646.3, -2375.5, 647.4, -2373.5, 649.8, -2371.2, 652.2, -2369.1, 654.5, -2366.9, 656.8, -2364.8, 659.3, -2362.6, 656.9, -2353.0, 648.2, -2350.5, 646.1, -2345.7, 641.8, -2344.0, 640.1, -2336.7, 632.7, -2327.2, 624.2 },
    { b = 26, f = "tezcas", n = "AIAgentZone_203", -2365.4, 403.6, -2362.3, 406.9, -2363.2, 407.6, -2361.1, 409.8, -2360.4, 409.1, -2359.2, 410.4, -2359.8, 410.9, -2358.7, 412.0, -2358.2, 411.6, -2357.1, 412.7, -2358.3, 413.8, -2355.1, 417.3, -2337.3, 401.2, -2348.0, 389.1, -2351.5, 391.4, -2356.2, 395.4 },
    { b = 27, f = "tezcas", n = "AIAgentZone_397", -2157.6, 6.5, -2170.7, 15.7, -2185.8, -6.3, -2210.3, 10.9, -2197.0, 30.3, -2199.2, 31.8, -2200.3, 30.1, -2207.9, 35.4, -2206.8, 37.0, -2209.0, 38.6, -2205.4, 43.9, -2192.4, 34.7, -2185.8, 44.5, -2188.8, 46.7, -2179.6, 60.2, -2142.8, 34.4, -2144.9, 31.1, -2141.9, 28.8 },
    { b = 28, f = "tezcas", n = "AIAgentZone_170", -2051.5, 493.0, -2057.5, 498.3, -2050.3, 506.5, -2050.6, 508.6, -2056.6, 514.0, -2058.9, 514.1, -2065.8, 506.4, -2071.3, 511.2, -2063.8, 519.4, -2064.3, 521.4, -2067.4, 524.4, -2062.3, 530.0, -2030.6, 501.9, -2036.0, 495.9, -2041.8, 501.2, -2043.9, 501.3 },
    { b = 29, f = "tezcas", n = "AIAgentZone_169", -1927.3, -1131.3, -1932.2, -1130.6, -1937.2, -1130.5, -1941.6, -1130.3, -1941.6, -1110.5, -1933.5, -1109.9, -1927.1, -1109.9, -1927.1, -1109.6, -1903.0, -1109.3, -1902.8, -1123.6, -1905.4, -1124.8, -1911.7, -1126.5, -1917.1, -1126.9 },
    { b = 30, f = "tezcas", n = "AIAgentZone_178", -1817.2, -996.1, -1817.3, -1048.0, -1841.2, -1048.1, -1841.2, -996.1 },
    { b = 31, f = "tezcas", n = "AIAgentZone_180", -1797.1, -796.6, -1817.1, -796.4, -1817.1, -720.1, -1797.1, -720.1 },
    { b = 32, f = "tezcas", n = "AIAgentZone_409", -1776.0, -1156.3, -1775.9, -1169.2, -1777.9, -1169.2, -1778.0, -1176.6, -1775.9, -1176.6, -1776.0, -1192.7, -1776.8, -1193.2, -1777.9, -1193.6, -1779.2, -1193.6, -1821.3, -1193.6, -1821.1, -1113.4, -1780.5, -1112.7, -1778.7, -1113.8, -1777.5, -1115.3, -1776.6, -1117.1 },
    { b = 33, f = "tezcas", n = "AIAgentZone_173", -1737.5, -1434.6, -1724.0, -1449.3, -1740.4, -1462.9, -1759.9, -1465.5, -1774.2, -1462.8, -1784.5, -1452.5, -1785.5, -1450.6, -1776.6, -1446.3, -1782.1, -1435.5, -1778.6, -1433.7, -1782.5, -1426.0, -1793.8, -1431.8, -1797.1, -1425.1, -1787.9, -1420.5, -1783.9, -1419.8, -1780.0, -1417.9, -1776.8, -1415.6, -1774.9, -1418.3, -1760.2, -1406.1 },
    { b = 34, f = "tezcas", n = "AIAgentZone_437", -1633.0, -665.3, -1657.1, -665.0, -1657.1, -653.7, -1668.8, -653.6, -1669.0, -628.4, -1632.8, -628.0 },
    { b = 35, f = "tezcas", n = "AIAgentZone_174", -1605.0, -1558.4, -1608.4, -1552.1, -1612.9, -1545.2, -1615.5, -1543.1, -1620.1, -1536.2, -1604.0, -1524.0, -1600.7, -1521.1, -1584.6, -1510.5, -1570.4, -1499.5, -1527.1, -1467.0, -1521.4, -1462.7, -1512.9, -1456.1, -1502.1, -1470.8, -1495.7, -1480.3, -1483.3, -1496.9, -1555.0, -1550.4, -1570.2, -1561.7, -1594.6, -1576.0 },
    { b = 36, f = "tezcas", n = "AIAgentZone_356", -214.4, 443.2, -225.5, 455.8, -231.8, 450.3, -244.9, 467.0, -182.2, 520.3, -142.2, 476.9, -144.4, 474.7, -139.3, 468.3, -179.8, 432.0, -176.6, 427.0, -198.4, 409.3, -221.3, 436.7 },
    { b = 37, f = "tezcas", n = "AIAgentZone_FZ2_SP", 32.9, 935.4, 43.3, 944.2, 48.7, 948.8, 45.7, 952.7, 39.9, 948.2, 37.4, 951.4, 27.2, 942.6 },
    { b = 38, f = "tezcas", n = "AIAgentZone_FZ1_SP", 37.7, 834.9, 38.6, 823.0, 37.8, 818.6, 44.3, 817.8, 49.5, 820.4, 49.9, 825.8, 43.8, 837.0 },
    { b = 39, f = "tezcas", n = "AIAgentZone_FZ5_MB", 234.6, 955.1, 226.4, 949.0, 233.8, 939.4, 242.0, 946.0 },
    { b = 40, f = "tezcas", n = "AIAgentZone_355", 356.9, 1132.1, 348.0, 1141.4, 337.6, 1132.5, 315.4, 1160.0, 320.8, 1169.1, 296.6, 1180.2, 291.8, 1200.1, 307.1, 1214.1, 324.3, 1230.3, 326.3, 1230.5, 386.1, 1178.2, 387.2, 1174.1, 378.8, 1159.5, 371.8, 1149.4 },
    { b = 40, f = "tezcas", n = "AIAgentZone_FZ7_MB", 345.6, 1061.4, 352.3, 1054.2, 366.7, 1065.2, 360.7, 1074.5 },
    { b = 41, f = "tezcas", n = "AIAgentZone_17", 840.9, 1249.2, 823.1, 1236.1, 808.1, 1256.3, 812.5, 1259.6, 816.6, 1262.1, 826.1, 1269.3 },
    { b = 42, f = "tezcas", n = "AIAgentZone_34", 902.3, 1141.1, 915.8, 1151.2, 923.0, 1141.6, 926.8, 1144.7, 937.4, 1130.3, 919.7, 1117.0 },
    { b = 43, f = "tezcas", n = "AIAgentZone_30", 986.2, 1024.0, 999.1, 1033.8, 1022.6, 1002.2, 1009.9, 992.5 },
    { b = 44, f = "tezcas", n = "AIAgentZone_243", 1595.7, 797.9, 1606.0, 798.0, 1604.8, 805.5, 1602.1, 805.2, 1602.0, 807.0, 1598.7, 807.1, 1598.3, 801.7, 1596.0, 801.8 },
    { b = 45, f = "tezcas", n = "AIAgentZone_270", 1849.7, 777.8, 1852.6, 778.7, 1853.0, 788.9, 1838.2, 788.7, 1837.6, 770.5, 1833.6, 770.3, 1833.6, 765.1, 1841.3, 765.5, 1841.0, 771.9, 1849.7, 772.0 },
    { b = 46, f = "ragnarok", n = "AIAgentZone_197", -2691.2, 495.9, -2703.6, 495.1, -2710.9, 494.7, -2714.3, 495.1, -2716.1, 495.0, -2716.6, 508.6, -2717.8, 526.3, -2704.4, 526.5, -2704.4, 526.1, -2698.1, 526.3, -2698.0, 521.7, -2695.3, 521.9, -2696.1, 520.3, -2692.0, 518.3 },
    { b = 47, f = "ragnarok", n = "AIAgentZone_328", -1002.7, -866.5, -1003.2, -862.5, -994.8, -860.8, -994.0, -864.9 },
    { b = 48, f = "ragnarok", n = "AIAgentZone_238", -530.4, 2924.8, -573.9, 2961.1, -566.7, 2971.6, -550.6, 2959.1, -549.0, 2962.1, -538.8, 2954.1, -546.0, 2945.5, -536.4, 2937.5, -533.5, 2941.0, -523.6, 2933.5 },
    { b = 49, f = "ragnarok", n = "AIAgentZone_240", -317.6, 3023.3, -307.1, 3014.2, -298.2, 3027.1, -299.4, 3028.1, -294.1, 3034.0, -296.6, 3036.2, -295.8, 3037.2, -301.2, 3041.6 },
    { b = 50, f = "ragnarok", n = "AIAgentZone_237", -205.8, 3277.3, -209.6, 3250.6, -227.8, 3253.1, -223.9, 3279.8 },
    { b = 51, f = "ragnarok", n = "ForbiddenZone_SVS03_GangHideout", 22.1, 3201.6, 15.9, 3200.8, 7.3, 3201.1, 2.5, 3202.6, -4.8, 3205.8, -11.8, 3210.3, -18.2, 3216.2, -25.2, 3221.6, -19.4, 3228.3, -2.5, 3247.7, 16.1, 3231.0, 12.7, 3227.0, 9.9, 3221.9, 16.6, 3216.4, 22.8, 3222.7, 33.0, 3214.1 },
    { b = 52, f = "ragnarok", n = "SVPA_FZ_02_AIAgentZone_284", 120.8, 2574.3, 133.9, 2589.8, 133.2, 2589.9, 141.4, 2599.4, 146.5, 2594.9, 149.5, 2598.8, 144.4, 2603.1, 158.8, 2620.2, 152.8, 2625.3, 148.5, 2620.5, 113.4, 2580.5 },
    { b = 53, f = "ragnarok", n = "AIAgentZone_279", 140.5, 2836.9, 145.7, 2846.5, 156.2, 2845.0, 163.4, 2838.4, 157.9, 2828.6, 148.4, 2830.4 },
    { b = 54, f = "ragnarok", n = "SVPA_01_Canal_FZ", 504.0, 2735.0, 516.1, 2726.1, 520.7, 2732.1, 527.9, 2726.5, 535.3, 2736.0, 528.2, 2741.8, 535.4, 2752.4, 529.8, 2756.7, 532.4, 2759.9, 535.1, 2758.0, 540.0, 2764.8, 532.7, 2769.9, 540.6, 2780.1, 537.4, 2782.6, 528.8, 2771.5, 517.7, 2780.1, 491.3, 2798.2, 477.1, 2780.2, 449.3, 2744.7, 456.9, 2738.8, 464.4, 2733.0, 466.9, 2736.0, 490.9, 2717.2 },
    { b = 55, f = "ragnarok", n = "AIAgentZone_238", 584.9, 2057.6, 582.0, 2033.9, 578.8, 2015.4, 588.0, 1998.5, 610.8, 1980.5, 635.6, 1984.8, 634.2, 2003.3, 645.8, 2016.1, 648.8, 2062.8 },
    { b = 56, f = "ragnarok", n = "SVSM_FZ_04", 773.4, 2333.4, 760.0, 2329.8, 751.9, 2336.2, 750.5, 2348.0, 755.3, 2353.2, 762.4, 2357.5, 773.2, 2354.8, 775.4, 2346.3 },
    { b = 57, f = "ragnarok", n = "AIAgentZone_256", 850.9, -3248.2, 847.2, -3243.3, 827.9, -3246.8, 809.9, -3253.1, 805.7, -3228.5, 811.6, -3222.8, 828.4, -3226.1, 828.5, -3223.0, 833.6, -3217.4, 836.0, -3218.5, 843.5, -3212.9, 856.0, -3205.7, 873.8, -3210.4, 884.4, -3223.2, 875.4, -3249.6, 863.6, -3245.8 },
    { b = 58, f = "ragnarok", n = "SVSM_W_04_FobiddenZone_01", 1045.0, 2796.7, 1036.1, 2798.3, 1028.9, 2797.1, 1029.9, 2781.8, 1036.8, 2779.4, 1044.4, 2783.1 },
    { b = 59, f = "ragnarok", n = "SVSM_W_01_ForbiddenZone", 1300.7, 2522.6, 1302.4, 2532.4, 1299.0, 2536.2, 1299.0, 2549.9, 1270.1, 2549.9, 1270.2, 2515.2, 1277.8, 2513.5, 1300.5, 2516.8 },
    { b = 60, f = "ragnarok", n = "AIAgentZone_245", 1689.1, -2720.9, 1696.3, -2724.9, 1688.4, -2739.1, 1681.3, -2735.2, 1667.0, -2760.7, 1663.4, -2758.7, 1663.5, -2758.5, 1662.9, -2756.2, 1654.0, -2751.2, 1655.9, -2747.7, 1665.0, -2752.8, 1667.0, -2752.1, 1671.7, -2743.8, 1671.1, -2741.6, 1662.1, -2736.6, 1664.1, -2733.1, 1673.1, -2738.1, 1675.1, -2737.6, 1678.1, -2732.3, 1677.5, -2730.1, 1668.5, -2725.1, 1670.5, -2721.5, 1679.6, -2726.6, 1681.6, -2726.0, 1687.3, -2715.6, 1690.8, -2717.6 },
    { b = 61, f = "ragnarok", n = "SVP_FZ_03", 1774.1, 2593.7, 1761.4, 2599.7, 1760.3, 2610.4, 1767.1, 2617.4, 1775.8, 2622.6, 1783.7, 2624.8, 1799.7, 2626.5, 1809.0, 2607.6, 1808.9, 2591.7, 1808.4, 2589.7, 1805.1, 2587.0, 1786.7, 2581.2 },
    { b = 62, f = "ragnarok", n = "AIAgentZone_160", 1990.4, -2722.1, 2000.9, -2724.2, 1999.8, -2730.9, 1999.3, -2734.5, 1998.0, -2739.8, 1993.1, -2739.3, 1988.1, -2738.8, 1983.8, -2738.1, 1978.5, -2737.5, 1978.0, -2739.2, 1977.8, -2743.1, 1976.8, -2747.9, 1976.5, -2750.1, 1964.6, -2750.9, 1952.3, -2754.0, 1949.5, -2754.8, 1945.5, -2754.0, 1937.8, -2751.1, 1935.6, -2742.2, 1934.4, -2737.4, 1933.1, -2732.7, 1931.4, -2720.5, 1931.9, -2716.3, 1932.5, -2712.1, 1933.5, -2707.9, 1944.9, -2707.2, 1948.6, -2709.7, 1951.6, -2704.6, 1963.2, -2705.6, 1974.9, -2707.3, 1986.3, -2710.1 },
    { b = 63, f = "ragnarok", n = "AIAgentZone_334", 1966.6, -2316.4, 1959.4, -2319.7, 1952.3, -2304.3, 1959.4, -2301.0, 1950.4, -2281.7, 1964.8, -2275.0, 1966.8, -2279.3, 1973.8, -2276.0, 1980.6, -2290.6, 1979.0, -2291.3, 1980.2, -2293.7, 1978.0, -2294.7, 1989.0, -2318.2, 1985.7, -2319.7, 1986.1, -2320.6, 1982.7, -2322.3, 1982.2, -2321.3, 1980.5, -2322.2, 1982.0, -2325.4, 1979.2, -2326.6, 1977.8, -2323.4, 1976.3, -2324.1, 1972.8, -2316.5, 1967.8, -2318.8 },
    { b = 64, f = "ragnarok", n = "AIAgentZone_480", 2312.3, -2469.0, 2340.0, -2476.4, 2337.6, -2485.3, 2310.0, -2477.9 },
    { b = 65, f = "ragnarok", n = "AIAgentZone_244", 2464.9, -2780.2, 2469.0, -2780.3, 2472.1, -2783.4, 2486.4, -2773.2, 2502.2, -2785.0, 2510.9, -2799.7, 2508.8, -2802.4, 2505.8, -2807.6, 2499.7, -2811.3, 2488.6, -2813.5, 2472.4, -2814.6, 2469.5, -2812.9, 2464.9, -2812.9, 2461.0, -2812.4, 2452.9, -2810.8, 2445.5, -2807.3, 2442.1, -2807.0, 2438.5, -2805.0, 2437.7, -2805.7, 2435.2, -2803.1, 2431.2, -2792.5, 2433.3, -2789.0, 2441.1, -2784.2 },
    { b = 66, f = "bratva", n = "AIAgentZone_176", -1879.0, -2008.6, -1880.5, -2016.9, -1883.2, -2026.8, -1885.4, -2032.1, -1886.0, -2034.1, -1889.8, -2041.3, -1898.3, -2055.5, -1911.6, -2049.3, -1915.9, -2047.3, -1917.0, -2031.1, -1915.6, -2020.5, -1912.0, -2010.4, -1902.9, -1996.8, -1894.4, -1987.5, -1881.6, -1992.0, -1880.0, -1995.9, -1879.1, -2000.2, -1878.6, -2004.2 },
    { b = 67, f = "bratva", n = "AIAgentZone_218", -1674.2, -2290.8, -1691.0, -2293.9, -1700.0, -2253.4, -1697.2, -2250.0, -1684.6, -2245.6 },
    { b = 68, f = "bratva", n = "AIAgentZone_509", -168.1, 1192.3, -232.0, 1189.2, -241.5, 1193.3, -246.5, 1197.6, -249.2, 1245.2, -244.8, 1254.0, -239.0, 1256.4, -233.1, 1256.8, -227.1, 1257.4, -217.3, 1260.6, -201.9, 1264.6, -188.9, 1267.1, -186.9, 1258.5, -172.4, 1262.0 },
    { b = 69, f = "bratva", n = "AIAgentZone_262", 274.5, -2102.8, 256.2, -2085.4, 256.1, -2077.0, 259.9, -2076.4, 263.2, -2076.6, 270.1, -2081.7, 272.5, -2083.2, 274.8, -2080.0, 285.2, -2087.4 },
    { b = 70, f = "bratva", n = "AIAgentZone_271", 413.3, -2130.4, 407.1, -2135.8, 411.9, -2141.2, 406.0, -2146.1, 387.2, -2143.4, 380.7, -2142.6, 379.2, -2150.0, 374.9, -2149.3, 372.3, -2160.3, 362.5, -2158.3, 363.4, -2154.0, 365.4, -2154.4, 369.0, -2137.4, 345.3, -2132.7, 348.9, -2121.8, 357.4, -2123.6, 356.7, -2126.9, 369.6, -2129.3, 369.9, -2127.9, 384.2, -2130.7, 384.6, -2129.2, 390.6, -2128.0, 402.0, -2117.6 },
    { b = 71, f = "bratva", n = "AIAgentZone_207", 643.5, -3153.8, 644.4, -3153.4, 657.5, -3180.5, 659.8, -3185.4, 661.9, -3184.5, 665.5, -3192.1, 663.9, -3193.7, 639.3, -3205.3, 635.3, -3203.8, 630.6, -3193.8, 624.6, -3196.4, 621.1, -3189.2, 618.3, -3190.6, 609.8, -3172.2, 610.1, -3171.9, 602.4, -3155.0, 601.6, -3152.4, 601.1, -3149.5, 605.0, -3147.7, 606.8, -3148.9, 610.4, -3147.1, 610.7, -3145.0, 613.6, -3143.7, 617.2, -3145.8, 622.0, -3143.6, 622.7, -3139.7, 626.5, -3137.9, 627.8, -3140.6, 635.5, -3137.0 },
    { b = 72, f = "bratva", n = "AIAgentZone_260", 815.3, -3076.9, 817.4, -3074.2, 810.5, -3067.9, 807.6, -3053.7, 793.4, -3052.0, 791.9, -3064.0, 793.2, -3076.1, 796.2, -3075.8, 802.5, -3081.1, 801.6, -3082.1, 803.1, -3086.1, 809.8, -3091.1, 814.5, -3085.1, 810.9, -3082.4 },
    { b = 72, f = "bratva", n = "AIAgentZone_208", 924.7, -3033.7, 919.5, -3036.3, 916.6, -3036.9, 909.0, -3036.6, 902.5, -3040.5, 895.0, -3026.3, 894.2, -3027.0, 891.0, -3021.0, 891.9, -3020.6, 873.6, -2986.3, 893.9, -2975.7 },
    { b = 73, f = "bratva", n = "AIAgentZone_296", 1150.2, -2704.4, 1150.2, -2715.8, 1150.1, -2720.7, 1149.7, -2725.5, 1110.2, -2724.6, 1110.8, -2710.8, 1111.8, -2705.2, 1113.0, -2701.8, 1114.1, -2699.5, 1115.4, -2697.4, 1117.0, -2695.5, 1119.2, -2693.5, 1121.6, -2691.9, 1125.6, -2690.2, 1129.6, -2689.5, 1133.7, -2689.5, 1137.2, -2690.2, 1139.7, -2691.1, 1142.1, -2692.3, 1144.1, -2693.6, 1145.8, -2695.1, 1147.9, -2697.9, 1149.2, -2701.2 },
    { b = 74, f = "bratva", n = "RedZone_Yacht_ForbiddenZone", 1238.7, -1714.9, 1231.0, -1688.0, 1231.0, -1640.0, 1238.7, -1620.0, 1301.0, -1550.0, 1341.0, -1550.0, 1402.7, -1620.0, 1411.0, -1640.0, 1411.0, -1688.0, 1402.7, -1714.9, 1397.2, -1738.6, 1386.5, -1764.2, 1326.9, -1828.9, 1317.4, -1828.9, 1257.7, -1764.2, 1244.1, -1738.6 },
    { b = 75, f = "bratva", n = "AIAgentZone_85", 1327.0, 1680.1, 1338.0, 1677.7, 1340.0, 1693.7, 1311.3, 1700.0, 1307.6, 1683.9 },
    { b = 76, f = "bratva", n = "AIAgentZone_135", 1600.6, 1629.1, 1589.4, 1635.3, 1582.6, 1635.5, 1576.0, 1631.9, 1553.2, 1606.0, 1583.0, 1580.7, 1615.2, 1615.8 },
    { b = 77, f = "bratva", n = "AIAgentZone_134", 1675.8, 1711.2, 1686.8, 1711.8, 1694.7, 1712.4, 1692.6, 1739.2, 1653.1, 1736.4, 1654.3, 1710.2 },
    { b = 78, f = "bratva", n = "AIAgentZone_93", 1767.4, -732.5, 1751.8, -765.2, 1688.7, -756.1, 1684.3, -755.2, 1685.3, -719.2 },
    { b = 79, f = "bratva", n = "AIAgentZone_128", 1737.1, 52.2, 1744.7, 60.0, 1751.1, 68.5, 1748.0, 71.5, 1744.0, 74.2, 1730.3, 56.6 },
    { b = 80, f = "bratva", n = "AIAgentZone_76", 2055.1, 772.8, 2050.6, 779.3, 2050.4, 794.2, 2055.4, 794.5, 2055.6, 798.2, 2057.3, 798.4, 2056.6, 808.7, 2069.8, 808.7, 2069.7, 772.6 },
    { b = 81, f = "bratva", n = "AIAgentZone_133", 2166.1, -357.9, 2172.1, -330.9, 2148.8, -325.7, 2142.9, -351.5 },
    { b = 82, f = "bratva", n = "AIAgentZone_88", 2218.0, -716.0, 2196.1, -705.7, 2211.2, -677.2, 2224.5, -651.8, 2244.4, -659.9, 2232.8, -685.7 },
    { b = 83, f = "bratva", n = "AIAgentZone_291", 2261.1, 329.2, 2233.8, 329.5, 2233.8, 312.9, 2261.3, 313.0 },
    { b = 84, f = "bratva", n = "AIAgentZone_235", 2356.8, 1442.6, 2352.1, 1442.8, 2353.4, 1400.0, 2358.1, 1399.0, 2367.7, 1414.6, 2366.9, 1429.3 },
    { b = 85, f = "bratva", n = "AIAgentZone_275", 2377.7, 81.4, 2383.6, 52.0, 2387.1, 35.5, 2393.9, 37.4, 2391.7, 46.4, 2392.6, 55.6, 2399.5, 69.4, 2400.6, 75.3, 2398.4, 87.2 },
    { b = 86, f = "shuboys", n = "AIAgentZone_294", 106.5, -606.1, 25.9, -676.2, 46.8, -700.3, 127.4, -630.4 },
    { b = 87, f = "shuboys", n = "AIAgentZone_67", 292.8, -575.1, 293.7, -597.4, 314.7, -596.1, 313.3, -574.1 },
    { b = 88, f = "shuboys", n = "AIAgentZone_196", 556.2, 146.0, 541.9, 145.8, 541.7, 163.6, 556.1, 163.7 },
    { b = 89, f = "shuboys", n = "AIAgentZone_69", 623.1, -1046.2, 641.8, -1040.7, 648.8, -1063.8, 630.2, -1069.6 },
    { b = 90, f = "shuboys", n = "AIAgentZone_54", 625.1, -428.6, 656.4, -428.2, 656.6, -442.4, 649.8, -442.4, 625.0, -442.2 },
    { b = 90, f = "shuboys", n = "AIAgentZone_292", 727.7, -332.4, 705.1, -332.2, 705.2, -344.7, 708.2, -344.8, 708.3, -353.3, 709.4, -353.4, 709.6, -363.7, 725.7, -363.9, 725.8, -359.2, 727.7, -359.2 },
    { b = 91, f = "shuboys", n = "AIAgentZone_269", 684.6, 348.0, 674.9, 348.0, 674.8, 358.2, 684.6, 358.4 },
    { b = 92, f = "shuboys", n = "AIAgentZone_276", 711.5, -782.5, 712.8, -807.0, 728.7, -806.1, 728.8, -811.3, 737.6, -810.9, 737.1, -805.3, 761.2, -804.4, 760.3, -779.4 },
    { b = 93, f = "shuboys", n = "AIAgentZone_75", 868.2, -312.6, 867.4, -321.6, 857.9, -321.3, 857.8, -310.6 },
    { b = 94, f = "shuboys", n = "AIAgentZone_80", 871.3, -577.2, 870.5, -552.2, 879.8, -552.4, 880.2, -559.6, 901.3, -559.1, 901.6, -576.7 },
    { b = 95, f = "shuboys", n = "AIAgentZone_354", 969.1, -151.1, 932.9, -151.0, 932.9, -142.8, 935.6, -142.7, 935.3, -134.3, 942.3, -134.3, 942.3, -130.4, 936.7, -130.5, 936.4, -114.4, 933.5, -114.3, 933.6, -103.7, 932.5, -103.7, 932.1, -95.6, 942.9, -95.1, 947.2, -95.3, 947.6, -92.0, 963.8, -92.4, 979.6, -92.4, 980.6, -136.0, 969.3, -136.0 },
    { b = 95, f = "shuboys", n = "AIAgentZone_98", 959.8, -211.9, 959.6, -189.5, 982.8, -189.1, 982.8, -212.0 },
    { b = 96, f = "shuboys", n = "AIAgentZone_351", 956.8, -955.5, 954.8, -949.0, 962.6, -949.0, 963.0, -943.3, 958.9, -942.7, 959.6, -927.8, 953.3, -926.8, 953.5, -902.9, 952.0, -902.4, 954.2, -882.5, 967.3, -883.2, 967.3, -888.1, 1029.3, -891.9, 1032.4, -916.5, 1031.5, -932.0, 998.7, -930.0, 996.5, -957.8 },
    { b = 97, f = "shuboys", n = "AIAgentZone_95", 1086.5, -320.2, 1086.4, -343.6, 1056.6, -343.1, 1056.8, -334.4, 1059.4, -334.3, 1059.4, -325.5, 1070.7, -325.5, 1070.7, -320.3 },
    { b = 98, f = "shuboys", n = "AIAgentZone_97", 1198.4, -131.9, 1156.9, -132.1, 1157.0, -119.0, 1198.7, -119.6 },
    { b = 99, f = "shuboys", n = "AIAgentZone_92", 1304.7, -405.7, 1304.7, -422.1, 1329.2, -422.1, 1329.2, -405.2 },
    { b = 100, f = "shuboys", n = "AIAgentZone_108", 1410.7, 85.8, 1443.0, 86.1, 1443.4, 67.1, 1437.6, 67.2, 1437.6, 64.9, 1430.8, 64.8, 1430.8, 73.9, 1410.6, 73.6 },
    { b = 101, f = "shuboys", n = "AIAgentZone_99", 1428.5, -136.9, 1428.6, -108.0, 1448.9, -108.2, 1448.8, -120.1, 1453.4, -120.0, 1453.4, -128.2, 1449.3, -128.3, 1449.3, -137.1 },
    { b = 102, f = "shuboys", n = "AIAgentZone_91", 1459.4, -409.3, 1459.5, -424.0, 1451.6, -424.1, 1450.7, -421.7, 1442.7, -421.8, 1442.6, -392.9, 1452.7, -392.9, 1452.4, -409.3 },
    { b = 103, f = "prime8", n = "AIAgentZone_195", 2175.6, -2475.8, 2168.1, -2497.6, 2135.8, -2497.1, 2123.8, -2490.2, 2116.1, -2483.5, 2111.1, -2470.7, 2107.2, -2463.7, 2096.5, -2448.8, 2096.9, -2427.2, 2105.5, -2415.1, 2117.4, -2407.0, 2131.0, -2409.6, 2144.2, -2411.5, 2154.1, -2413.2, 2159.6, -2413.4, 2165.1, -2415.0, 2174.1, -2419.4, 2185.4, -2428.2, 2188.7, -2437.7, 2190.3, -2448.1, 2189.3, -2457.1 },
    { b = 104, f = "umeni", n = "AIAgentZone_229", -2764.8, -103.6, -2790.1, -103.6, -2790.1, -73.8, -2758.9, -73.8, -2758.9, -83.6, -2764.8, -83.7 },
    { b = 105, f = "umeni", n = "AIAgentZone_398", -2688.1, 1291.2, -2682.8, 1272.1, -2686.6, 1245.8, -2689.8, 1231.3, -2694.1, 1219.4, -2707.2, 1205.0, -2743.8, 1201.8, -2752.2, 1206.6, -2779.6, 1207.3, -2800.1, 1225.7, -2801.4, 1255.5, -2797.9, 1277.5, -2769.8, 1294.6, -2719.5, 1302.7, -2717.4, 1295.7, -2712.6, 1296.3, -2697.7, 1302.3 },
    { b = 106, f = "umeni", n = "AIAgentZone_161", -2708.8, -563.9, -2712.7, -564.9, -2720.3, -567.2, -2726.8, -568.8, -2731.3, -552.2, -2732.2, -552.4, -2733.0, -549.6, -2732.1, -549.3, -2733.4, -544.6, -2741.0, -546.6, -2744.1, -534.3, -2745.1, -534.6, -2745.6, -532.4, -2744.6, -532.1, -2746.8, -523.7, -2734.0, -519.5, -2713.8, -512.7, -2711.4, -519.9, -2717.8, -521.8, -2713.0, -537.8, -2710.9, -537.2, -2707.5, -548.7, -2696.4, -545.2, -2692.9, -556.7, -2701.8, -559.8, -2701.3, -561.5 },
    { b = 107, f = "umeni", n = "AIAgentZone_205", -2590.2, -1008.0, -2587.0, -1005.7, -2590.3, -1001.1, -2586.5, -998.3, -2591.1, -993.6, -2588.1, -990.9, -2588.8, -990.1, -2581.3, -983.2, -2586.5, -977.6, -2574.2, -966.2, -2558.6, -983.1, -2553.3, -990.1, -2583.0, -1017.9 },
    { b = 108, f = "umeni", n = "AIAgentZone_215", -2568.4, -712.5, -2545.3, -702.7, -2539.7, -716.0, -2562.7, -725.8 },
    { b = 109, f = "umeni", n = "AIAgentZone_211", -2527.3, -387.3, -2528.3, -390.9, -2526.3, -392.8, -2527.6, -396.4, -2538.9, -393.1, -2537.8, -389.3, -2542.2, -388.0, -2543.3, -391.8, -2551.0, -389.6, -2552.3, -389.2, -2555.3, -388.9, -2556.6, -388.5, -2554.0, -379.5 },
    { b = 110, f = "umeni", n = "AIAgentZone_396", -2496.3, 364.5, -2535.4, 365.0, -2535.7, 398.6, -2521.6, 398.7, -2521.6, 400.7, -2514.9, 400.7, -2514.9, 398.8, -2496.3, 398.9 },
    { b = 111, f = "umeni", n = "AIAgentZone_185", -2438.5, 1049.8, -2443.8, 1036.0, -2451.0, 1014.5, -2475.7, 1014.3, -2495.0, 1014.1, -2495.8, 1023.3, -2492.6, 1035.1, -2484.3, 1064.9, -2472.8, 1061.4, -2460.0, 1060.7, -2457.9, 1060.1, -2458.8, 1057.6, -2450.7, 1055.0 },
    { b = 112, f = "umeni", n = "AIAgentZone_223", -2368.7, -205.0, -2379.6, -209.4, -2388.9, -207.0, -2389.5, -206.4, -2389.2, -206.0, -2395.9, -199.8, -2392.6, -196.0, -2385.6, -201.9, -2383.0, -198.8, -2379.9, -201.3, -2376.9, -197.7, -2384.3, -191.6, -2380.4, -186.6, -2373.0, -192.8, -2369.9, -189.2, -2373.0, -186.6, -2370.6, -183.6, -2368.6, -185.2, -2356.2, -195.4 },
    { b = 113, f = "umeni", n = "AIAgentZone_255", -2349.6, -52.6, -2360.2, -45.2, -2367.5, -55.7, -2376.9, -49.1, -2380.2, -31.7, -2368.2, -15.4, -2326.9, -43.8, -2331.6, -50.6, -2342.7, -42.9 },
    { b = 114, f = "umeni", n = "AIAgentZone_172", -2304.7, -1404.2, -2303.1, -1395.9, -2300.1, -1388.6, -2292.6, -1385.8, -2273.1, -1382.4, -2268.8, -1388.4, -2264.3, -1394.5, -2273.2, -1416.5, -2293.0, -1420.0 },
    { b = 115, f = "umeni", n = "AIAgentZone_163", -2231.3, -500.2, -2231.0, -507.1, -2263.6, -503.4, -2262.4, -491.7, -2258.8, -492.0, -2257.3, -474.0, -2256.4, -473.5, -2255.0, -444.6, -2225.7, -446.2 },
    { b = 116, f = "umeni", n = "AIAgentZone_169", -2201.0, 466.5, -2228.0, 436.7, -2247.2, 454.0, -2259.4, 440.5, -2277.3, 456.8, -2265.3, 470.2, -2266.8, 471.5, -2239.9, 501.5 },
    { b = 117, f = "umeni", n = "AIAgentZone_207", -2178.5, -1128.3, -2185.1, -1131.1, -2182.1, -1138.2, -2186.0, -1139.9, -2190.6, -1142.4, -2198.4, -1145.7, -2203.5, -1133.8, -2205.7, -1134.8, -2211.8, -1120.4, -2204.4, -1117.3, -2204.7, -1116.8, -2197.1, -1113.4, -2198.7, -1109.3, -2188.3, -1104.9 },
    { b = 118, f = "umeni", n = "AIAgentZone_168", -2064.5, -1195.1, -2063.7, -1194.7, -2062.4, -1197.9, -2063.3, -1198.3, -2062.3, -1200.7, -2060.5, -1199.9, -2058.5, -1204.9, -2060.3, -1205.7, -2055.6, -1217.4, -2053.8, -1216.7, -2051.7, -1221.6, -2053.6, -1222.4, -2052.6, -1224.7, -2051.7, -1224.4, -2050.4, -1227.6, -2051.3, -1227.9, -2050.3, -1230.5, -2064.3, -1235.9, -2075.7, -1207.9, -2106.1, -1220.1, -2106.7, -1218.6, -2111.4, -1220.6, -2115.1, -1211.9, -2115.5, -1212.1, -2116.1, -1210.6, -2115.7, -1210.4, -2117.4, -1206.4, -2117.8, -1206.6, -2118.5, -1205.1, -2118.1, -1204.9, -2122.1, -1195.4, -2122.5, -1195.5, -2123.2, -1194.0, -2122.8, -1193.8, -2123.9, -1191.1, -2121.8, -1190.3, -2122.6, -1188.4, -2104.6, -1180.8, -2103.2, -1183.3, -2103.4, -1183.4, -2101.4, -1188.2, -2103.8, -1189.2, -2102.0, -1193.4, -2099.7, -1192.5, -2096.8, -1199.7, -2099.1, -1200.7, -2097.4, -1205.0, -2095.1, -1204.0, -2094.9, -1204.3, -2079.5, -1198.1, -2079.7, -1197.5, -2080.6, -1197.9, -2081.9, -1194.8, -2081.0, -1194.4, -2082.7, -1190.1, -2084.6, -1190.9, -2086.6, -1185.9, -2084.7, -1185.1, -2086.5, -1180.9, -2087.4, -1181.3, -2088.7, -1178.1, -2087.7, -1177.7, -2087.9, -1177.3, -2073.9, -1171.7, -2073.6, -1172.4, -2072.7, -1172.0, -2071.4, -1175.2, -2072.3, -1175.6, -2070.6, -1179.8, -2068.8, -1179.1, -2066.8, -1184.1, -2068.6, -1184.8, -2066.9, -1189.1, -2066.0, -1188.7, -2064.7, -1191.9, -2065.6, -1192.3 },
    { b = 119, f = "umeni", n = "AIAgentZone_180", -2068.6, 122.2, -2104.5, 154.5, -2094.7, 165.3, -2078.2, 150.5, -2077.5, 151.2, -2074.7, 148.7, -2075.4, 147.9, -2058.9, 133.0 },
    { b = 120, f = "umeni", n = "AIAgentZone_249", -1220.3, 3244.4, -1239.8, 3257.4, -1242.3, 3253.7, -1245.7, 3256.0, -1256.9, 3239.2, -1268.7, 3247.1, -1246.1, 3280.6, -1211.7, 3257.4 },
    { b = 121, f = "umeni", n = "AIAgentZone_210", -955.4, -878.7, -977.5, -899.8, -986.2, -891.8, -995.2, -884.0, -1003.2, -873.0, -1009.4, -864.4, -1014.0, -851.7, -1006.8, -842.2, -976.0, -837.4 },
    { b = 122, f = "umeni", n = "AIAgentZone_508", -935.9, 2932.2, -942.2, 2946.3, -953.7, 2941.5, -962.1, 2960.0, -1002.3, 2944.1, -996.5, 2927.9, -1006.3, 2923.5, -998.5, 2904.7 },
    { b = 123, f = "umeni", n = "AIAgentZone_352", -409.9, 318.1, -401.6, 319.5, -395.8, 287.6, -443.4, 279.5, -450.5, 321.7, -469.1, 318.6, -474.0, 346.3, -466.7, 347.9, -468.6, 358.3, -416.4, 367.7, -414.5, 358.8, -409.2, 329.1, -414.1, 328.3, -415.4, 336.0, -426.8, 333.8, -425.5, 326.1, -427.5, 325.6, -425.7, 315.3, -417.3, 316.8, -416.6, 313.1, -409.4, 314.3 },
    { b = 124, f = "umeni", n = "ForbiddenZone_SVFO_06", -365.2, 2590.1, -316.0, 2548.8, -294.5, 2574.3, -343.7, 2615.7 },
    { b = 125, f = "umeni", n = "AIAgentZone_47", -219.3, -176.4, -267.5, -199.3, -260.2, -214.4, -211.6, -191.4 },
    { b = 126, f = "umeni", n = "AIAgentZone_483", -187.4, 161.7, -222.1, 201.7, -223.7, 200.3, -244.3, 224.1, -290.0, 184.1, -269.2, 160.8, -270.8, 159.4, -236.4, 119.4, -225.8, 128.6, -231.2, 134.5, -199.0, 162.5, -193.7, 156.2 },
    { b = 127, f = "umeni", n = "AIAgentZone_FZ2_MB", -217.5, 547.6, -208.3, 536.9, -220.8, 526.4, -244.1, 551.8, -234.9, 559.1, -229.9, 562.8 },
    { b = 128, f = "umeni", n = "ForbiddenZone_SVFO_8", -220.8, 1402.4, -221.6, 1416.3, -225.6, 1415.8, -225.8, 1434.8, -246.6, 1433.8, -246.7, 1440.9, -226.5, 1440.0, -218.8, 1440.1, -219.9, 1455.5, -207.4, 1456.1, -208.3, 1488.8, -162.0, 1490.2, -161.3, 1486.6, -139.4, 1489.1, -130.0, 1408.8, -160.3, 1406.9, -160.4, 1413.0, -170.3, 1412.7, -169.9, 1404.2 },
    { b = 129, f = "umeni", n = "AIAgentZone_FZ1_ATT", -79.2, 1054.9, -98.7, 1038.5, -122.5, 1061.9, -98.9, 1080.3 },
    { b = 130, f = "umeni", n = "AIAgentZone_441", -49.4, 2633.6, -62.3, 2643.5, -73.0, 2631.6, -60.0, 2621.1 },
    { b = 131, f = "umeni", n = "ForbiddenZone_SVFO_7_WanderZone", -21.6, 1490.2, -47.3, 1467.1, -44.3, 1422.3, -42.0, 1419.3, 11.3, 1461.7, -1.4, 1478.2, 11.4, 1487.9, -2.9, 1506.2 },
    { b = 132, f = "umeni", n = "AIAgentZone_341", 53.8, 1062.0, 39.5, 1079.1, 27.8, 1069.5, 32.7, 1063.3, 22.7, 1054.8, 32.4, 1043.7 },
    { b = 133, f = "umeni", n = "AIAgentZone_155", 144.2, 96.7, 124.4, 80.2, 121.7, 83.1, 112.0, 74.7, 93.2, 96.1, 122.8, 122.4 },
    { b = 134, f = "umeni", n = "AIAgentZone_FZ4_MB", 105.6, 743.8, 100.5, 749.9, 123.3, 769.3, 136.9, 780.5, 142.1, 774.3, 157.5, 755.2, 141.7, 743.1, 109.9, 717.4, 101.9, 727.2, 108.2, 732.3, 101.5, 740.3 },
    { b = 135, f = "umeni", n = "AIAgentZone_72", 262.9, -861.1, 294.2, -863.3, 291.9, -886.1, 287.6, -886.1, 285.0, -890.3, 284.7, -892.3, 279.4, -891.3, 275.2, -890.2, 272.7, -889.8, 263.0, -886.4, 258.9, -882.6, 259.5, -876.8, 260.1, -872.1, 260.6, -868.9, 262.8, -865.1 },
    { b = 136, f = "umeni", n = "AIAgentZone_FZ8_MB", 272.0, 1138.4, 269.5, 1142.7, 281.3, 1152.1, 289.8, 1142.5, 277.4, 1132.1 },
    { b = 137, f = "umeni", n = "AIAgentZone_443", 319.5, -3317.1, 334.6, -3317.2, 334.6, -3368.3, 310.3, -3368.5, 310.3, -3369.4, 279.8, -3369.5, 275.5, -3365.4, 275.4, -3348.6, 293.9, -3348.7, 293.9, -3310.3, 294.9, -3310.3, 294.8, -3304.3, 310.8, -3304.2, 310.9, -3303.3, 319.5, -3303.3 },
    { b = 138, f = "umeni", n = "AIAgentZone_253", 358.1, 3292.7, 273.8, 3292.8, 273.7, 3345.9, 352.0, 3345.9, 352.2, 3341.9, 358.1, 3342.0 },
    { b = 139, f = "umeni", n = "AIAgentZone_392", 337.2, -81.5, 337.9, -65.1, 323.1, -64.8, 322.9, -81.2 },
    { b = 140, f = "umeni", n = "AIAgentZone_60", 347.0, -330.1, 347.6, -346.1, 361.7, -345.6, 361.5, -350.6, 355.7, -350.9, 355.8, -359.1, 361.6, -359.0, 361.8, -364.9, 313.4, -364.7, 312.2, -332.7, 336.5, -331.8, 337.0, -330.4 },
    { b = 141, f = "umeni", n = "AIAgentZone_334", 364.7, 2803.6, 382.1, 2815.4, 360.8, 2836.1, 348.1, 2820.8, 353.9, 2816.0, 360.6, 2823.9, 367.0, 2818.4, 359.1, 2809.1 },
    { b = 142, f = "umeni", n = "AIAgentZone_272", 459.9, 715.8, 434.2, 695.3, 425.1, 707.0, 422.5, 710.4, 420.4, 708.5, 416.8, 713.0, 415.3, 714.9, 413.7, 716.4, 412.0, 718.6, 420.1, 724.9, 417.3, 728.4, 422.0, 731.9, 421.3, 732.9, 436.4, 745.0, 434.3, 748.0, 448.0, 758.7, 443.3, 764.7, 449.5, 769.4, 463.6, 751.7, 443.8, 735.6 },
    { b = 143, f = "umeni", n = "AIAgentZone_41", 445.0, 574.8, 458.7, 585.7, 452.0, 594.2, 437.7, 583.2 },
    { b = 144, f = "umeni", n = "AIAgentZone_56", 504.1, -335.4, 504.2, -329.4, 515.0, -329.3, 515.0, -336.3, 524.8, -336.2, 524.9, -345.6, 515.0, -345.8, 515.0, -353.9, 500.1, -353.6, 500.0, -335.8 },
    { b = 145, f = "umeni", n = "AIAgentZone_110", 558.1, 1227.4, 566.1, 1218.0, 592.8, 1240.7, 583.6, 1251.2, 590.1, 1256.9, 579.8, 1269.9, 567.6, 1260.2, 566.3, 1261.7, 543.1, 1243.2, 546.5, 1238.9, 524.0, 1221.1, 534.9, 1207.7 },
    { b = 146, f = "umeni", n = "SVSM_FZ_06", 637.9, 2624.0, 598.6, 2595.8, 582.3, 2591.1, 566.1, 2590.2, 547.2, 2590.1, 546.3, 2598.8, 556.3, 2619.8, 598.8, 2676.1, 618.8, 2654.7, 636.9, 2628.3 },
    { b = 147, f = "umeni", n = "SVSM_FZ_05", 592.9, 2531.7, 551.7, 2518.8, 552.4, 2494.6, 567.3, 2490.8, 581.9, 2485.9, 610.7, 2475.3, 612.3, 2479.0, 604.2, 2482.0, 609.0, 2493.2, 612.1, 2503.9 },
    { b = 148, f = "umeni", n = "SVSM_FZ_07", 783.0, 2648.7, 789.3, 2617.6, 756.1, 2604.2, 747.6, 2640.9, 756.6, 2643.4, 755.4, 2650.1, 761.4, 2651.0, 761.1, 2652.1, 767.1, 2653.0, 766.9, 2654.1, 773.4, 2655.1, 773.7, 2654.2, 777.5, 2654.8, 779.0, 2648.0 },
    { b = 149, f = "umeni", n = "AIAgentZone_100", 807.2, -42.0, 791.7, -42.1, 791.2, -25.1, 807.1, -25.2, 810.7, -29.5, 836.6, -29.5, 836.1, -37.6, 810.7, -37.6 },
    { b = 150, f = "umeni", n = "AIAgentZone_114", 861.0, -779.0, 861.0, -757.0, 884.0, -757.0, 884.0, -779.0 },
    { b = 151, f = "umeni", n = "AIAgentZone_429", 956.6, 180.7, 983.0, 181.1, 983.0, 144.5, 956.3, 144.5, 956.0, 156.7, 951.3, 156.7, 951.3, 169.0, 956.6, 169.0 },
    { b = 152, f = "umeni", n = "AIAgentZone_79", 1029.7, -646.6, 1023.4, -659.4, 1012.3, -659.6, 1011.0, -618.8, 1020.9, -618.4, 1035.1, -616.9, 1035.6, -625.6, 1027.0, -645.3 },
    { b = 153, f = "umeni", n = "AIAgentZone_350", 1071.9, 2166.4, 1065.6, 2168.3, 1066.9, 2173.9, 1023.7, 2186.3, 1020.9, 2176.9, 1004.3, 2180.9, 990.6, 2129.3, 1039.2, 2115.5, 1040.6, 2127.7, 1060.6, 2122.8 },
    { b = 154, f = "umeni", n = "SVP_FZ_02", 1193.5, 3121.4, 1175.3, 3096.9, 1169.4, 3043.0, 1151.2, 3022.0, 1137.2, 3008.7, 1122.3, 3000.9, 1098.3, 2991.4, 1079.5, 3036.6, 1013.7, 3057.8, 970.2, 3092.7, 998.9, 3143.8, 1076.4, 3154.4, 1122.4, 3148.1 },
    { b = 155, f = "umeni", n = "AIAgentZone_101", 1086.9, -42.0, 1116.1, -42.1, 1116.4, -17.9, 1087.2, -18.0 },
    { b = 156, f = "umeni", n = "SVSM_FZ_01", 1256.2, 2755.9, 1266.7, 2751.0, 1270.8, 2757.9, 1276.2, 2759.9, 1279.3, 2758.5, 1318.9, 2772.7, 1315.9, 2780.5, 1330.9, 2786.4, 1326.8, 2797.9, 1343.9, 2803.2, 1335.5, 2827.0, 1320.0, 2833.9, 1318.5, 2837.9, 1276.0, 2857.9, 1270.5, 2846.5, 1264.4, 2848.9, 1261.0, 2842.0, 1253.7, 2845.4, 1249.1, 2834.9, 1246.3, 2836.7, 1235.3, 2813.9, 1222.6, 2791.1 },
    { b = 157, f = "umeni", n = "AIAgentZone_353", 1278.9, 1481.8, 1278.5, 1489.4, 1266.8, 1489.4, 1266.7, 1510.3, 1268.2, 1510.5, 1268.0, 1530.1, 1334.5, 1530.4, 1335.0, 1516.0, 1342.3, 1516.2, 1342.7, 1481.1 },
    { b = 158, f = "umeni", n = "AIAgentZone_241", 1293.1, 2158.6, 1294.0, 2141.7, 1299.6, 2141.6, 1301.2, 2126.5, 1321.8, 2127.9, 1321.2, 2135.3, 1334.2, 2137.6, 1332.0, 2154.9, 1324.9, 2159.9 },
    { b = 159, f = "umeni", n = "AIAgentZone_501", 1317.9, 652.6, 1336.0, 652.6, 1335.8, 644.5, 1329.3, 644.6, 1329.2, 624.2, 1318.0, 624.3 },
    { b = 160, f = "umeni", n = "AIAgentZone_439", 1444.6, -2821.2, 1428.5, -2821.1, 1428.4, -2837.0, 1417.9, -2837.2, 1417.9, -2860.9, 1384.0, -2861.0, 1384.0, -2854.5, 1368.5, -2854.5, 1368.4, -2787.6, 1404.8, -2787.7, 1404.8, -2779.2, 1414.1, -2779.2, 1414.1, -2782.6, 1427.0, -2782.6, 1427.1, -2773.9, 1435.7, -2774.0, 1435.5, -2786.6, 1433.4, -2786.7, 1433.3, -2793.3, 1444.5, -2793.1 },
    { b = 161, f = "umeni", n = "AIAgentZone_507", 1503.6, 1485.2, 1493.9, 1506.3, 1487.8, 1507.5, 1477.7, 1508.3, 1468.6, 1497.3, 1456.5, 1488.7, 1458.4, 1481.4, 1448.9, 1474.2, 1454.6, 1461.0, 1446.3, 1457.3, 1455.6, 1438.1, 1475.2, 1450.9, 1492.8, 1459.8, 1511.9, 1467.8 },
    { b = 162, f = "umeni", n = "AIAgentZone_180", 1495.6, 243.4, 1468.9, 243.5, 1468.2, 263.8, 1466.0, 263.9, 1466.0, 284.8, 1495.8, 284.1 },
    { b = 163, f = "umeni", n = "AIAgentZone_351", 1543.2, 1329.5, 1523.5, 1309.9, 1531.4, 1302.0, 1525.4, 1295.7, 1535.6, 1285.3, 1541.2, 1291.6, 1540.9, 1279.8, 1559.0, 1279.8, 1557.8, 1291.1, 1569.2, 1302.8, 1555.0, 1317.4 },
    { b = 164, f = "umeni", n = "AIAgentZone_481", 1666.2, -3137.6, 1653.6, -3145.2, 1635.5, -3142.6, 1620.4, -3133.9, 1615.7, -3128.7, 1615.9, -3122.9, 1615.2, -3121.0, 1614.7, -3119.0, 1615.2, -3113.3, 1666.4, -3118.7, 1666.1, -3120.6 },
    { b = 165, f = "umeni", n = "AIAgentZone_438", 1658.6, -2888.8, 1620.6, -2889.1, 1620.6, -2866.7, 1653.9, -2866.7, 1653.8, -2866.0, 1663.4, -2866.1, 1663.4, -2868.6, 1658.7, -2868.6 },
    { b = 166, f = "police", n = "AIAgentZone_408", -2145.9, -561.8, -2146.6, -564.7, -2155.1, -566.9, -2157.3, -564.7, -2167.8, -554.4, -2178.9, -545.6, -2186.2, -540.5, -2185.5, -533.7, -2144.1, -536.2 },
    { b = 167, f = "police", n = "AIAgentZone_208", -1954.3, -603.0, -1962.9, -602.8, -1987.0, -599.5, -1986.8, -593.7, -1986.4, -590.1, -1986.1, -578.5, -1985.0, -570.0, -1984.8, -561.0, -1971.4, -562.1, -1971.4, -561.0, -1954.4, -562.5 },
    { b = 168, f = "police", n = "AIAgentZone_250", 23.2, 3039.5, 45.1, 3065.8, 6.5, 3096.8, -14.9, 3073.3 },
    { b = 169, f = "police", n = "SVPA_FZ_05", 214.6, 2489.8, 205.5, 2498.2, 201.6, 2492.0, 216.9, 2479.7, 253.6, 2524.8, 246.7, 2530.5, 244.5, 2527.8, 234.6, 2536.0, 220.3, 2518.6, 228.4, 2511.9, 220.0, 2501.9, 222.7, 2499.6 },
    { b = 170, f = "police", n = "AIAgentZone_245", 345.6, 367.8, 334.4, 381.7, 357.0, 400.4, 368.0, 385.4 },
    { b = 171, f = "police", n = "AIAgentZone_195", 846.0, 824.7, 868.2, 794.1, 851.0, 781.7, 828.8, 811.8 },
    { b = 172, f = "police", n = "SVSM_FZ_02", 1001.2, 2620.5, 998.9, 2624.4, 994.9, 2621.9, 996.0, 2620.2, 989.7, 2616.4, 988.7, 2618.0, 984.8, 2615.6, 985.7, 2614.1, 979.1, 2609.7, 980.1, 2607.9, 970.2, 2601.6, 969.1, 2603.5, 964.5, 2600.7, 974.4, 2581.6, 988.5, 2557.1, 1036.5, 2586.7, 1024.2, 2608.8, 1022.5, 2607.7, 1011.4, 2627.0 },
}

-- work out each area's box once, so most checks are quick
function C.PrepareBases()
    for _, a in ipairs(C.BASES) do
        a.minX, a.maxX, a.minY, a.maxY = math.huge, -math.huge, math.huge, -math.huge
        for i = 1, #a - 1, 2 do
            a.minX = math.min(a.minX, a[i]); a.maxX = math.max(a.maxX, a[i])
            a.minY = math.min(a.minY, a[i + 1]); a.maxY = math.max(a.maxY, a[i + 1])
        end
    end
    C.basesReady = true
end

-- true if (x, y) is inside area a's outline (seen from above)
function C.InArea(a, x, y)
    if x < a.minX or x > a.maxX or y < a.minY or y > a.maxY then return false end
    local inside, n = false, #a
    local jx, jy = a[n - 1], a[n]
    for i = 1, n - 1, 2 do
        local ix, iy = a[i], a[i + 1]
        if (iy > y) ~= (jy > y) and x < (jx - ix) * (y - iy) / (jy - iy) + ix then inside = not inside end
        jx, jy = ix, iy
    end
    return inside
end

-- pop-up when Marcus walks into a base he hasn't been in for BASE_REARM seconds
function C.CheckBase()
    if not C.basesReady then C.PrepareBases() end
    local player = GetLocalPlayerEntityId()
    if player == nil or player == GetInvalidEntityId() then return end
    local x, y = GetEntityPosition(player, 0), GetEntityPosition(player, 1)
    if type(x) ~= "number" or type(y) ~= "number" then return end
    local area
    for _, a in ipairs(C.BASES) do
        if C.ALLIES[a.f] and C.InArea(a, x, y) then area = a; break end
    end
    local now = C.Now()
    local b = area and area.b
    if b and b ~= C.baseIn then
        local last = C.baseSeen[b]
        if not last or now - last > C.BASE_REARM then
            Log(string.format("entered crew base %d (%s, %s) at %.0f, %.0f", b, area.f, area.n, x, y))
            C.Notify("Entering " .. C.CREW_NAME .. " territory")
        end
    end
    if b then C.baseSeen[b] = now end
    C.baseIn = b
end

-- put every local we touched back to the game's normal
function C.ResetLocals()
    local n = 0
    for e, rec in pairs(C.people) do
        if rec.profile then pcall(UnAssignNPCOverrideConfig, e); rec.profile = nil; n = n + 1 end
    end
    Log("reset " .. n .. " local crew to the game's normal")
end

C.missing = C.Missing()

if #C.missing > 0 then
    Log("v3.0 NOT started: this ScriptHook has no " .. table.concat(C.missing, ", ")
        .. " - DedSec Crew needs the JamesLurk Edition of NOMAD ScriptHook")
else
    local script = Script()

    function script:OnLoad()
        local okS, errS = pcall(C.LoadSettings)
        if not okS then Log("settings file could not be read: " .. tostring(errS)) end
        local okF, errF = pcall(C.PickFaction)
        if not okF then Log("faction pick failed: " .. tostring(errF)); C.FACTION = 10; C.allyList = "580s" end
        local okK, errK = pcall(C.ReadKeys)
        if not okK then Log("keys could not be read: " .. tostring(errK)) end
        Log("v3.0 loaded, start-up check OK - allies: " .. tostring(C.allyList) .. ", calls go to " .. tostring(C.CALL_FACTION)
            .. " (slot " .. tostring(C.FACTION) .. "), keys: " .. C.KEY_CALL .. " call, " .. C.KEY_WAVES .. " waves, "
            .. C.KEY_SWITCH .. " switch faction, welcome pop-up " .. (C.WELCOME_NOTICE and "ON" or "OFF")
            .. ", local crew " .. (C.LOCALS and "ON" or "OFF")
            .. ", defend Marcus " .. (C.DEFEND and "ON" or "OFF")
            .. ", base pop-up " .. (C.BASE_NOTICE and "ON" or "OFF") .. " (" .. #C.BASES .. " areas)"
            .. ", crew patrols " .. (C.CREW_PATROLS and ("ON (every " .. C.CREW_PATROL_EVERY .. " s, max " .. C.CREW_PATROL_MAX .. ")") or "OFF")
            .. ", enemy patrols " .. (C.ENEMY_PATROLS and ("ON (" .. tostring(C.ENEMY_ORDER[(C.ENEMY_PATROL_FACTION or 0) + 1]) .. ", every "
                .. C.ENEMY_PATROL_EVERY .. " s, max " .. C.ENEMY_PATROL_MAX .. ")") or "OFF")
            .. ", patrol backup: crew " .. (C.CREW_PATROL_BACKUP and "ON" or "OFF") .. ", enemy " .. (C.ENEMY_PATROL_BACKUP and "ON" or "OFF")
            .. " (FelonyStartChase=" .. type(FelonyStartChase) .. ", FelonyStartChaseObj=" .. type(FelonyStartChaseObj)
            .. ", AssignNPCOverrideConfig=" .. type(AssignNPCOverrideConfig)
            .. ", SendAICmdSetCombatTarget=" .. type(SendAICmdSetCombatTarget) .. ")"
            .. ", help key " .. tostring(C.KEY_HELP or "none"))
    end

    function script:OnUpdate()
        C.ticks = C.ticks + 1
        if C.LOCALS and C.ticks % C.SCAN_EVERY == 0 then
            local ok, err = pcall(C.Scan)
            if not ok and not C.scanErr then C.scanErr = true; Log("scan error: " .. tostring(err)) end
        end
        if C.BASE_NOTICE and C.ticks % C.BASE_EVERY == 0 then
            local okB, errB = pcall(C.CheckBase)
            if not okB and not C.baseErr then C.baseErr = true; Log("base check error: " .. tostring(errB)) end
        end
        if C.WELCOME_NOTICE and not C.welcomeDone and C.ticks % C.BASE_EVERY == 0 then
            local okW, errW = pcall(C.CheckWelcome)
            if not okW then C.welcomeDone = true; Log("welcome pop-up error: " .. tostring(errW)) end
        end
        if (C.CREW_PATROLS or C.ENEMY_PATROLS) and C.ticks % C.PATROL_EVERY == 0 then
            local okP, errP = pcall(C.Patrol)
            if not okP then
                C.patrolErrs = (C.patrolErrs or 0) + 1
                if C.patrolErrs <= 3 then Log("patrol error: " .. tostring(errP)) end
                if C.patrolErrs >= 20 then
                    C.CREW_PATROLS, C.ENEMY_PATROLS = false, false
                    pcall(C.PatrolCleanUp)
                    Log("crew and enemy patrols switched off after 20 errors")
                end
            end
        end
    end

    function script:OnRender() end
    function script:InitCallbacks() end
    function script:OnUnload() pcall(C.ResetLocals); pcall(C.PatrolCleanUp) end

    ScriptHook.RegisterKeyHandler("call_crew", function()
        local ok, err = pcall(C.Call, false)
        if not ok then Log("error: " .. tostring(err)) end
    end)

    ScriptHook.RegisterKeyHandler("switch_ally", function()
        local ok, err = pcall(C.NextFaction)
        if not ok then Log("error: " .. tostring(err)) end
    end)

    ScriptHook.RegisterKeyHandler("call_waves", function()
        local ok, err = pcall(C.Call, true)
        if not ok then Log("error: " .. tostring(err)) end
    end)

    -- 3.0 help key, registered like the keys above (a first try registered it through pcall directly, and it
    -- never fired in game - ScriptHook may tie a handler to the script that calls it). An older manifest.json
    -- without show_help just never fires it.
    local okH, resH = pcall(function()
        return ScriptHook.RegisterKeyHandler("show_help", function()
            Log("help key pressed")
            local ok, err = pcall(C.ShowHelp)
            if not ok then Log("help key error: " .. tostring(err)) end
        end)
    end)
    Log("help key handler: " .. (okH and ("registered (" .. tostring(resH) .. ")") or ("NOT registered: " .. tostring(resH))))
end
