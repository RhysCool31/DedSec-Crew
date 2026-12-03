--[[
    Faction Radar v2.10  (part of DedSec Crew)
    Marks your DedSec crew so you can tell them apart from enemies:
      - the game's own green outline around each crew member (F7 turns it on/off)
      - a small shaded green ball above their head (smaller and fainter further away,
        orange when they're hurt, red when they're badly hurt)
      - v2.5: the ball follows the head up and down (crouching, cover), using the game's "Head" bone
      - v2.6: the ball stays over the body sideways (no head sway when sprinting), and hides when a
        wall is in the way (F11 turns that on/off)

    Head bone: called exactly like the game's own domino\system\getposition.lua does -
    GetEntityBonePosition(entity, "Head", axis, 0), one axis per call. Only its height is used; sideways
    the ball follows the body position. If the read fails or looks wrong, that frame falls back to the
    old fixed height above the feet.

    Walls: uses the game's own line-of-sight monitor (LineOfSightMonitorEnable + the
    "dominoLineOfSightMonitorLOSAcquired/LOSLost" events, as in domino\system\lineofsightmonitor.lua).
    v2.6 signed up for the events with RegisterMissionEventCallback(..., -1): the game returned no id and
    sent nothing (no mission). v2.7 signs up with the no-mission version RegisterEventCallback(entity, obj,
    method, event), called like domino\system\followpathcomponentmonitor.lua. Until the game says a crew
    member is out of sight, the ball is shown as before.

    Smooth movement: ScriptHook's overlay timer keeps "seconds since Windows started" in a 32-bit float,
    so the longer the PC has been on, the fewer redraws it allows. d3d.SetFrameRate() resets that timer,
    so it's called every update and the overlay redraws on every game update.

    Keys:  F7  = green outline on/off
           F8  = radar on/off
           F9  = only if the dots aren't lined up over heads: cycle screen-scale mode
           F10 = only if the dots look like big wrong blocks: cycle drawing mode
           F11 = hide dots behind walls on/off

    !!! SET YOUR RESOLUTION in DedSecCrew_Settings.txt (main game folder) or the dots will be in the
        wrong place: radar_screen_width / radar_screen_height. Radar lines in that file start with radar_ !!!

    Start-up check (v2.10): if ScriptHook lacks something this script uses, it writes one line to
    ScriptHook.log ("[FactionRadar] ... NOT started") and does nothing else.

    Read-only: it never changes game data. Needs the JamesLurk Edition of NOMAD ScriptHook, plus this
    mod's patch files (they put the crew marker on the crew).
    Notes for modders: ScriptHook's Lua mis-binds variables once a script has more than ~40 top-level
    locals, so extra state lives in the table V below (keep the top-level local count under 40).
]]--

local V = {
    MARK_CATEGORY = "TagCategories.9223372047924226387",  -- Systems: crew spawn entries carry MARK_TAG, whatever they wear
    MARK_TAG = "Tags.9223372047924228566",                -- Systems.Earbuds_NoCollarLow_NoHiding
    SCREEN_W = 1920,     -- your game resolution (these are the built-in values; see V.OPTIONS)
    SCREEN_H = 1080,
    SCAN_RADIUS = 120,   -- metres
    SHOW_DOT = true,     -- dot above head
    DOT_RED = 70,        -- dot colour, 0-255 each
    DOT_GREEN = 230,
    DOT_BLUE = 90,
    OUTLINE_COLOR = 4,   -- 0 white, 1 yellow, 2 red, 3 blue, 4 green, 5 purple, 6 orange, 7 teal
    OVERLAY_FPS = 60,    -- re-applied every update (this is what forces a redraw every update)
    DOT_R_NEAR = 7,      -- dot radius in pixels at NEAR metres or closer
    DOT_R_MIN = 2.5,     -- smallest dot radius (reached at about 63 m)
    DOT_GLOW = 0.25,     -- faint green halo opacity (0 = no halo)
    HEAD_BONE = "Head",  -- bone name as the game's own scripts use it
    HEAD_OFFSET = 0.35,  -- metres above the head bone where the dot sits (GUESS - tune from the log)
    fpsSet = false,
    lastCrewCount = -1,
    bone = { ok = 0, bad = 0, minH = nil, lines = 0 },   -- head-bone read stats for the log
    HIDE_BEHIND_WALLS = true,   -- F11 switches it in game
    los = {},                   -- entity id -> line-of-sight watcher while the crew member is on the list
    losKeep = {},               -- stopped watchers whose game callback could not be removed
    losStats = { started = 0, failed = 0, seen = 0, lost = 0, lines = 0 },
    ticks = 0,                  -- game updates since load (for the log)
}

-- ===== settings =====
local SCAN_EVERY_FRAMES  = 15
local HEAD_HEIGHT        = 2.0          -- metres above the feet where the dot sits if the head bone can't be read
local NEAR, FAR          = 8, 120       -- metres: biggest at NEAR, faintest at FAR
local ALPHA_FAR          = 140          -- opacity at FAR (255 = solid)
local GREEN = { 70, 230, 90 }
local USE_OUTLINE        = true         -- game's own outline at start (F7 switches it in game)

local TAG_CATEGORY = "TagCategories.9223372045002306174"  -- VisualStereotype
local CREW_TAGS = {
    "Tags.9223372050107293145",  -- VisualStereotype.Dedsec (the crew wear DedSec looks in this mod)
}

-- ===== state =====
local enabled, crew, frameCount, errorsLogged = true, {}, 0, {}
local vpW, vpH
local scaleMode = 1
local SCALE_NAMES = { "auto", "none", "inverse" }
local rectMode = 1                        -- 1 = DrawRect(x, y, w, h), 2 = DrawRect(x1, y1, x2, y2)
local RECT_NAMES = { "x,y,w,h", "x1,y1,x2,y2" }
local rectWorks = nil                     -- nil = not tested yet, false = use text fallback
local outlined = {}                       -- entity id -> true while highlighted
V.outline = USE_OUTLINE

-- ===== settings file (the one the crew script reads too; radar lines start with radar_) =====

-- the game runs from bin\, so the first path is the main game folder
V.SETTINGS_PATHS = { "../DedSecCrew_Settings.txt", "DedSecCrew_Settings.txt" }

-- what the file may change: name = { field in V, lowest, highest } (no limits = on/off)
V.OPTIONS = {
    radar_screen_width = { "SCREEN_W", 640, 7680 },
    radar_screen_height = { "SCREEN_H", 480, 4320 },
    radar_range = { "SCAN_RADIUS", 20, 300 },
    radar_dot = { "SHOW_DOT" },
    radar_dot_size = { "DOT_R_NEAR", 3, 20 },
    radar_dot_red = { "DOT_RED", 0, 255 },
    radar_dot_green = { "DOT_GREEN", 0, 255 },
    radar_dot_blue = { "DOT_BLUE", 0, 255 },
    radar_outline = { "outline" },
    radar_outline_color = { "OUTLINE_COLOR", 0, 7 },
    radar_hide_behind_walls = { "HIDE_BEHIND_WALLS" },
}

-- true if the value was accepted
function V.SetOption(name, value)
    local opt = V.OPTIONS[name]
    if not opt then return false end
    local new
    if opt[2] == nil then
        if value == "true" or value == "on" or value == "yes" then new = true
        elseif value == "false" or value == "off" or value == "no" then new = false
        else return false end
    else
        new = tonumber(value)
        if not new or new < opt[2] or new > opt[3] then return false end
        new = math.floor(new)
    end
    if V[opt[1]] ~= new then
        print("[FactionRadar] setting " .. name .. " = " .. tostring(new) .. " (was " .. tostring(V[opt[1]]) .. ")")
        V[opt[1]] = new
    end
    return true
end

function V.LoadSettings()
    local f, path
    for _, p in ipairs(V.SETTINGS_PATHS) do
        local ok, h = pcall(io.open, p, "r")
        if ok and h then f, path = h, p; break end
    end
    if not f then
        print("[FactionRadar] no settings file found - using the built-in values")
        return
    end
    local used, ignored = 0, 0
    for line in f:lines() do
        local name, value = string.match(line, "^%s*([%w_]+)%s*=%s*([^#%s]+)")
        if name and string.sub(string.lower(name), 1, 6) == "radar_" then
            if V.SetOption(string.lower(name), string.lower(value)) then
                used = used + 1
            else
                ignored = ignored + 1
                print("[FactionRadar] settings: ignored line: " .. line)
            end
        end
    end
    f:close()
    GREEN[1], GREEN[2], GREEN[3] = V.DOT_RED, V.DOT_GREEN, V.DOT_BLUE
    print(string.format("[FactionRadar] settings read from %s: %d used, %d ignored", path, used, ignored))
end

local function LogOnce(key, msg)
    if not errorsLogged[key] then errorsLogged[key] = true; print("[FactionRadar] " .. msg) end
end

-- ===== start-up check (v2.10) =====

-- what this script calls without a safety net; each entry = name, and how to fetch it
V.NEEDS = {
    { "Script", function() return Script end },
    { "ScriptHook.RegisterKeyHandler", function() return ScriptHook.RegisterKeyHandler end },
    { "ScriptHook.ShowNotification", function() return ScriptHook.ShowNotification end },
    { "ScriptHook.GetEntitiesInRange", function() return ScriptHook.GetEntitiesInRange end },
    { "ScriptHook.GetEntityClassName", function() return ScriptHook.GetEntityClassName end },
    { "d3d.World2Screen", function() return d3d.World2Screen end },
    { "d3d.DrawRect", function() return d3d.DrawRect end },
    { "d3d.DrawText", function() return d3d.DrawText end },
    { "d3d.SetColor", function() return d3d.SetColor end },
    { "GetLocalPlayerEntityId", function() return GetLocalPlayerEntityId end },
    { "GetInvalidEntityId", function() return GetInvalidEntityId end },
    { "GetEntityPosition", function() return GetEntityPosition end },
}

-- names from V.NEEDS that this ScriptHook doesn't have
function V.Missing()
    local list = {}
    for _, n in ipairs(V.NEEDS) do
        local ok, v = pcall(n[2])
        if not ok or v == nil then list[#list + 1] = n[1] end
    end
    return list
end

-- a pop-up that can't break a key if it fails
function V.Notify(msg)
    local ok, err = pcall(function() ScriptHook.ShowNotification(msg) end)
    if not ok then LogOnce("notify", "pop-up failed: " .. tostring(err)) end
end

local function Scale()
    if not vpW then
        local ok, w, h = pcall(d3d.GetViewportSize)
        if ok and type(w) == "number" and w > 0 then vpW, vpH = w, h else vpW, vpH = V.SCREEN_W, V.SCREEN_H end
        print(string.format("[FactionRadar] viewport %dx%d, screen %dx%d", vpW, vpH, V.SCREEN_W, V.SCREEN_H))
    end
    if scaleMode == 1 then return V.SCREEN_W / vpW, V.SCREEN_H / vpH end
    if scaleMode == 2 then return 1, 1 end
    return vpW / V.SCREEN_W, vpH / V.SCREEN_H
end

local function IsCrew(e)
    for _, tag in ipairs(CREW_TAGS) do
        local ok, r = pcall(EntityHasTag, e, TAG_CATEGORY, tag)
        if ok and (r == 1 or r == true) then return true end
    end
    local ok, r = pcall(EntityHasTag, e, V.MARK_CATEGORY, V.MARK_TAG)
    return ok and (r == 1 or r == true)
end

local function IsDead(e)
    local ok, hp = pcall(GetPawnHealthPercentage, e)
    return ok and type(hp) == "number" and hp <= 0
end

-- keep the game outline on exactly the current crew list (none while the outline is switched off)
local function SyncOutlines(list)
    local want = {}
    if V.outline then for _, e in ipairs(list) do want[e] = true end end
    for e in pairs(outlined) do
        if not want[e] then pcall(StopEntityHighlight, e); outlined[e] = nil end
    end
    for e in pairs(want) do
        if not outlined[e] then
            local ok, err = pcall(StartEntityHighlight, e, V.OUTLINE_COLOR)
            if ok then outlined[e] = true else LogOnce("outline", "StartEntityHighlight failed: " .. tostring(err)) end
        end
    end
end

-- ===== walls: one game line-of-sight monitor per crew member =====
-- The game calls the watcher's methods back by name; like ScriptHook's timer.lua, the table needs _type.
V.Los = {}
V.Los.__index = V.Los
V.Los._type = V.Los

function V.Los:Event_LOSAcquired(event) V.LosEvent(self, true) end
function V.Los:Event_LOSLost(event) V.LosEvent(self, false) end

function V.LosEvent(w, seen)
    w.seen = seen
    local s = V.losStats
    if seen then s.seen = s.seen + 1 else s.lost = s.lost + 1 end
    if s.lines < 12 then
        s.lines = s.lines + 1
        print(string.format("[FactionRadar] wall check: crew %s %s (%d updates after watching started)",
            tostring(w.e), seen and "IN SIGHT" or "OUT OF SIGHT", V.ticks - w.t0))
    end
end

function V.LosStart(e)
    local w = setmetatable({ e = e, t0 = V.ticks }, V.Los)   -- w.seen: nil = no news yet (ball shown)
    V.los[e] = w
    local ok, err = pcall(function()
        local scs = CScriptCallbackSystem_GetInstance()
        w.idA = scs:RegisterEventCallback(e, w, "Event_LOSAcquired", "dominoLineOfSightMonitorLOSAcquired")
        w.idL = scs:RegisterEventCallback(e, w, "Event_LOSLost", "dominoLineOfSightMonitorLOSLost")
        LineOfSightMonitorEnable(1, e)
    end)
    local s = V.losStats
    if ok then
        s.started = s.started + 1
        if s.started == 1 then print("[FactionRadar] wall check started (callback ids " .. tostring(w.idA) .. ", " .. tostring(w.idL) .. ")") end
    else
        s.failed = s.failed + 1
        LogOnce("losstart", "wall check could NOT start (balls always shown): " .. tostring(err))
    end
end

function V.LosStop(e)
    local w = V.los[e]
    if not w then return end
    V.los[e] = nil
    pcall(LineOfSightMonitorEnable, 0, e)
    local ok, scs = pcall(CScriptCallbackSystem_GetInstance)
    local okA, okL = not w.idA, not w.idL
    if ok and scs then
        if w.idA then okA = pcall(scs.RemoveCallback, scs, e, w.idA) end
        if w.idL then okL = pcall(scs.RemoveCallback, scs, e, w.idL) end
    end
    -- if the game still holds a callback, keep the watcher alive so it never calls into freed data
    if not (okA and okL) then V.losKeep[#V.losKeep + 1] = w; LogOnce("losstop", "wall check: a callback could not be removed") end
end

-- keep a watcher on exactly the current crew list (none while wall hiding is switched off)
function V.SyncLos(list)
    local want = {}
    if V.HIDE_BEHIND_WALLS then for _, e in ipairs(list) do want[e] = true end end
    for e in pairs(V.los) do
        if not want[e] then V.LosStop(e) end
    end
    for e in pairs(want) do
        if not V.los[e] then V.LosStart(e) end
    end
end

local function Scan()
    if not enabled then return end
    local player = GetLocalPlayerEntityId()
    if player == nil or player == GetInvalidEntityId() then return end
    local ok, err = pcall(function()
        local px, py, pz = GetEntityPosition(player, 0), GetEntityPosition(player, 1), GetEntityPosition(player, 2)
        local list = ScriptHook.GetEntitiesInRange(px, py, pz, V.SCAN_RADIUS)
        local found = {}
        if type(list) == "table" then
            for _, e in pairs(list) do
                local okc, cls = pcall(ScriptHook.GetEntityClassName, e)
                if okc and cls == "CPawnEntity" and e ~= player and IsCrew(e) and not IsDead(e) then found[#found + 1] = e end
            end
        end
        crew = found
        SyncOutlines(found)
        V.SyncLos(found)
        if #found ~= V.lastCrewCount then
            V.lastCrewCount = #found
            local s = V.losStats
            print(string.format("[FactionRadar] crew nearby: %d (head bone ok %d, failed %d; wall check started %d, failed %d, in-sight %d, out-of-sight %d)",
                #found, V.bone.ok, V.bone.bad, s.started, s.failed, s.seen, s.lost))
        end
    end)
    if not ok then LogOnce("scan", "scan error: " .. tostring(err)) end
end

-- one filled rectangle in the current rect mode
local function Rect(x, y, w, h)
    if rectMode == 1 then d3d.DrawRect(x, y, w, h) else d3d.DrawRect(x, y, x + w, y + h) end
end

-- fallback marker if DrawRect doesn't work: outlined "V"
local function TextMarker(cx, tipY, alpha)
    d3d.SetColor(0, 0, 0, math.floor(alpha * 0.85))
    d3d.DrawText(cx - 5, tipY - 15, "V"); d3d.DrawText(cx - 3, tipY - 15, "V")
    d3d.DrawText(cx - 4, tipY - 16, "V"); d3d.DrawText(cx - 4, tipY - 14, "V")
    d3d.SetColor(GREEN[1], GREEN[2], GREEN[3], alpha)
    d3d.DrawText(cx - 4, tipY - 15, "V")
end

-- opacity from distance to the player
function V.Alpha(dist)
    local t = math.min(1, math.max(0, (dist - NEAR) / (FAR - NEAR)))
    return math.floor(255 + (ALPHA_FAR - 255) * t)
end

function V.SetOverlayFps()
    local ok = pcall(d3d.SetFrameRate, V.OVERLAY_FPS)
    local okg, now = pcall(d3d.GetFrameRate)
    print("[FactionRadar] overlay frame rate -> " .. tostring(okg and now or "?") .. (ok and "" or " (SetFrameRate failed)"))
end

-- every update: re-apply the frame rate, which makes ScriptHook redraw on the next update
function V.Tick()
    pcall(d3d.SetFrameRate, V.OVERLAY_FPS)
end

-- health as 0..1 (nil if unknown); the game gives 0..1, values over 1 are treated as percent
function V.HealthFrac(e)
    local ok, hp = pcall(GetPawnHealthPercentage, e)
    if not ok or type(hp) ~= "number" then return nil end
    if hp > 1.0001 then hp = hp / 100 end
    return math.max(0, math.min(1, hp))
end

-- filled circle of radius r around (cx, cy), built from 1-pixel rows
function V.Disc(cx, cy, r)
    for row = math.floor(cy - r), math.ceil(cy + r) - 1 do
        local dy = row + 0.5 - cy
        if dy * dy < r * r then
            local hw = math.sqrt(r * r - dy * dy)
            local x0 = math.floor(cx - hw + 0.5)
            local w = math.floor(cx + hw + 0.5) - x0
            if w > 0 then Rect(x0, row, w, 1) end
        end
    end
end

-- dot radius from distance: DOT_R_NEAR up to NEAR metres, then shrinks with the square root of distance
function V.DotRadius(dist)
    return math.max(V.DOT_R_MIN, math.min(V.DOT_R_NEAR, V.DOT_R_NEAR * math.sqrt(NEAR / math.max(dist, 0.1))))
end

-- the dot: faint halo, dark ring, then a lit ball - stacked discs, each smaller, brighter and nudged
-- toward the light (up-left), plus a glint. A ball looks the same from every side.
function V.Dot(cx, cy, r, alpha, col)
    if V.DOT_GLOW > 0 then
        d3d.SetColor(col[1], col[2], col[3], math.floor(alpha * V.DOT_GLOW))
        V.Disc(cx, cy, r + math.max(1.5, r * 0.45))
    end
    d3d.SetColor(0, 0, 0, math.floor(alpha * 0.85))
    V.Disc(cx, cy, r + 1.3)
    local steps = r >= 5 and 5 or 3
    for i = 0, steps - 1 do
        local k = 1 - i / steps                      -- disc size: 1 .. 1/steps of the ball
        local f = 0.55 + 0.7 * (1 - k)               -- brightness: 0.55 at the rim .. about 1.1 on the lit side
        local off = r * (1 - k) * 0.38
        d3d.SetColor(math.min(255, math.floor(col[1] * f)), math.min(255, math.floor(col[2] * f)),
            math.min(255, math.floor(col[3] * f)), alpha)
        V.Disc(cx - off, cy - off, r * k)
    end
    if r >= 4 then
        d3d.SetColor(255, 255, 255, math.floor(alpha * 0.8))
        V.Disc(cx - r * 0.36, cy - r * 0.4, r * 0.18)
    end
end

-- the Head bone's world position, or nil + reason if the read fails or doesn't look like a head
function V.HeadPos(e, x, y, z)
    local bx = GetEntityBonePosition(e, V.HEAD_BONE, 0, 0)
    local by = GetEntityBonePosition(e, V.HEAD_BONE, 1, 0)
    local bz = GetEntityBonePosition(e, V.HEAD_BONE, 2, 0)
    if type(bx) ~= "number" or type(by) ~= "number" or type(bz) ~= "number" then
        return nil, "returned " .. tostring(bx) .. ", " .. tostring(by) .. ", " .. tostring(bz)
    end
    if bx ~= bx or by ~= by or bz ~= bz then return nil, "returned NaN" end
    local h, side = bz - z, math.sqrt((bx - x) * (bx - x) + (by - y) * (by - y))
    if h < -0.5 or h > 2.5 or side > 2 then
        return nil, string.format("looks wrong: %.2f, %.2f, %.2f = %.2f m above feet, %.2f m sideways", bx, by, bz, h, side)
    end
    return bx, by, bz
end

-- dot anchor: over the body (x, y), just above the head bone's height, or the old fixed height above
-- the feet; logs what happens
function V.Anchor(e, x, y, z)
    local ok, bx, by, bz = pcall(V.HeadPos, e, x, y, z)
    local b = V.bone
    if ok and bx then
        b.ok = b.ok + 1
        local h = bz - z
        if b.ok == 1 then print(string.format("[FactionRadar] head bone WORKS: head is %.2f m above feet", h)) end
        if (not b.minH or h < b.minH - 0.15) and b.lines < 12 then
            b.minH, b.lines = h, b.lines + 1
            if b.ok > 1 then print(string.format("[FactionRadar] head bone: lowest so far %.2f m above feet", h)) end
        end
        return x, y, bz + V.HEAD_OFFSET   -- v2.6: sideways from the body, not the head (no sprint sway)
    end
    b.bad = b.bad + 1
    LogOnce("bone", "head bone read FAILED (using fixed height): " .. tostring(ok and by or bx))
    return x, y, z + HEAD_HEIGHT
end

-- draw one crew member's dot
function V.DrawOne(e, sxScale, syScale, px, py, pz)
    if V.HIDE_BEHIND_WALLS and V.los[e] and V.los[e].seen == false then return end   -- game says: wall in the way
    local x, y, z = GetEntityPosition(e, 0), GetEntityPosition(e, 1), GetEntityPosition(e, 2)
    local ax, ay, az = V.Anchor(e, x, y, z)
    local onScreen, sx, sy = d3d.World2Screen(ax, ay, az)
    if not (onScreen and type(sx) == "number" and type(sy) == "number") then return end
    sx, sy = sx * sxScale, sy * syScale
    if sx ~= sx or sy ~= sy or math.abs(sx) > 10000 or math.abs(sy) > 10000 then return end
    sx, sy = math.floor(sx + 0.5), math.floor(sy + 0.5)
    local dx, dy, dz = x - px, y - py, z - pz
    local dist = math.sqrt(dx * dx + dy * dy + dz * dz)
    local alpha = V.Alpha(dist)
    if not rectWorks then TextMarker(sx, sy, alpha); return end
    local col, frac = GREEN, V.HealthFrac(e)
    if frac and frac <= 0.25 then col = { 230, 60, 50 } elseif frac and frac <= 0.5 then col = { 240, 170, 40 } end
    local r = V.DotRadius(dist)
    V.Dot(sx, sy - r - 1, r, alpha, col)   -- bottom of the dot sits on the point above the head
end

function V.RenderAll()
    if not enabled or not V.SHOW_DOT or #crew == 0 then return end
    local sxScale, syScale = Scale()
    if rectWorks == nil then
        local ok, err = pcall(d3d.DrawRect, -50, -50, 1, 1)
        rectWorks = ok and true or false
        print("[FactionRadar] DrawRect " .. (ok and "works" or ("failed: " .. tostring(err) .. " -> using text marker")))
    end
    local player = GetLocalPlayerEntityId()
    local px, py, pz = GetEntityPosition(player, 0), GetEntityPosition(player, 1), GetEntityPosition(player, 2)
    for _, e in ipairs(crew) do
        local ok, err = pcall(V.DrawOne, e, sxScale, syScale, px, py, pz)
        if not ok then LogOnce("draw", "draw error: " .. tostring(err)) end
    end
end

V.missing = V.Missing()

if #V.missing > 0 then
    print("[FactionRadar] v2.10 NOT started: this ScriptHook has no " .. table.concat(V.missing, ", ")
        .. " - Faction Radar needs the JamesLurk Edition of NOMAD ScriptHook")
else
    local script = Script()

    function script:OnLoad()
        local okS, errS = pcall(V.LoadSettings)
        if not okS then print("[FactionRadar] settings file could not be read: " .. tostring(errS)) end
        print("[FactionRadar] v2.10 loaded, start-up check OK - head height, body sideways, hide behind walls via RegisterEventCallback (F7 outline, F8 on/off, F9 scale, F10 draw mode, F11 walls; screen " .. V.SCREEN_W .. "x" .. V.SCREEN_H .. ")")
    end

    function script:OnUpdate()
        if not V.fpsSet then V.fpsSet = true; V.SetOverlayFps() end
        V.Tick()
        V.ticks = V.ticks + 1
        frameCount = frameCount + 1
        if frameCount >= SCAN_EVERY_FRAMES then frameCount = 0; Scan() end
    end

    function script:OnRender()
        local ok, err = pcall(V.RenderAll)
        if not ok then LogOnce("render", "render error: " .. tostring(err)) end
    end

    function script:InitCallbacks() end
    function script:OnUnload() crew = {}; SyncOutlines({}); V.SyncLos({}) end

    ScriptHook.RegisterKeyHandler("outline", function()
        V.outline = not V.outline
        SyncOutlines(enabled and crew or {})
        print("[FactionRadar] outline: " .. (V.outline and "on" or "off"))
        V.Notify("Crew outline " .. (V.outline and "ON" or "OFF"))
    end)

    ScriptHook.RegisterKeyHandler("toggle", function()
        enabled = not enabled
        if not enabled then crew = {}; SyncOutlines({}); V.SyncLos({}) end
        V.Notify("Faction Radar " .. (enabled and "ON" or "OFF"))
    end)

    ScriptHook.RegisterKeyHandler("walls", function()
        V.HIDE_BEHIND_WALLS = not V.HIDE_BEHIND_WALLS
        V.SyncLos(enabled and crew or {})
        print("[FactionRadar] hide behind walls: " .. (V.HIDE_BEHIND_WALLS and "on" or "off"))
        V.Notify("Hide behind walls " .. (V.HIDE_BEHIND_WALLS and "ON" or "OFF"))
    end)

    ScriptHook.RegisterKeyHandler("scale", function()
        scaleMode = scaleMode % 3 + 1
        print("[FactionRadar] scale mode: " .. SCALE_NAMES[scaleMode])
        V.Notify("Radar scale: " .. SCALE_NAMES[scaleMode])
    end)

    ScriptHook.RegisterKeyHandler("rect", function()
        rectMode = rectMode % 2 + 1
        print("[FactionRadar] draw mode: " .. RECT_NAMES[rectMode])
        V.Notify("Radar draw mode: " .. RECT_NAMES[rectMode])
    end)
end
