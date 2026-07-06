------------------------------------------------------------------------
-- Lights Dimmer
--
-- Fades linked lights in when a detection zone is occupied, and back out
-- when it (and every other presence zone) is empty. WHAT TO LINK: any
-- number of LightUnits, one or more DetectionZoneUnits, and (recommended)
-- one ManualSwitch used for a clean shutdown pulse - see WIRING NOTE
-- below. Everything is auto-detected by class at boot; slot names/order
-- don't matter.
--
-- Detection zones whose in-game NAME contains NDetTag (case-insensitive,
-- default "ndet") are treated as SUPPRESSION zones instead of presence
-- zones: occupying one dims the lights even while a presence zone is
-- still occupied (e.g. a pilot seat inside a room whose main zone still
-- reads the room as occupied), but does NOT power the board off - only
-- an empty PRESENCE zone does that. With exactly one zone total, this
-- name check is skipped entirely and it's just treated as presence.
--
-- WIRING NOTE (external circuit, not part of this script):
-- This PB does not control its own power directly, so it can't just be
-- powered by the detection zone(s) - the instant presence drops the PB
-- would lose power before it ever got to run the fade-out. Expected
-- setup is a latch built from a counter: a presence signal INCREMENTS
-- the counter, keeping this PB powered even after the signal itself
-- stops (e.g. players briefly leaving the zone). This script then
-- activates the linked ManualSwitch for PulseTime_s once it decides to
-- shut down - wire that switch to DECREMENT/RESET the same counter back
-- to 0, cutting the PB's actual power. Only after that pulse does this
-- script call unit.exit() itself.
------------------------------------------------------------------------

Steps = 50 --export: number of fade steps, off to on
DimTime_s = 4 --export: fade duration in seconds, off to on
PollPeriod_s = 1 --export: how often to poll the detectors for presence
NDetTag = "ndet" --export: substring marking a detection zone as a suppression zone
PulseTime_s = 0.3 --export: how long the shutdown switch stays activated
R = 2.4 --export: target light color R
G = 2.2 --export: target light color G
B = 2.0 --export: target light color B
HideWidget = true --export
if HideWidget then unit.hideWidget() end

local StepDelay = DimTime_s / Steps
local tag = NDetTag:lower()

-- Auto-detect every LightUnit, DetectionZoneUnit, and the shutdown-pulse
-- ManualSwitch linked to this unit, any slot, no slot names required.
local lights = {}
local detectors = {}
local shutdownSwitch = nil
for _, slot in pairs(unit) do
    if type(slot) == "table" and slot.getClass then
        local ok, cls = pcall(slot.getClass)
        if ok and cls == "LightUnit" then
            lights[#lights + 1] = slot
        elseif ok and cls == "DetectionZoneUnit" then
            detectors[#detectors + 1] = slot
        elseif ok and cls == "ManualSwitch" and not shutdownSwitch then
            shutdownSwitch = slot
        end
    end
end

-- Classify by name (getName(), not slot name) only when there is more
-- than one zone to tell apart - with a single zone there's nothing to
-- distinguish it from, so skip it and just treat it as presence.
local presenceDetectors = {}
local suppressDetectors = {}
if #detectors == 1 then
    presenceDetectors[1] = detectors[1]
elseif #detectors > 1 then
    for _, d in ipairs(detectors) do
        local okName, name = pcall(d.getName)
        name = (okName and name or ""):lower()
        if name:find(tag, 1, true) then
            suppressDetectors[#suppressDetectors + 1] = d
        else
            presenceDetectors[#presenceDetectors + 1] = d
        end
    end
end

if #detectors == 0 then
    system.print("[DIMMER] WARNING: NO DETECTION ZONES FOUND")
end
if not shutdownSwitch then
    system.print("[DIMMER] WARNING: NO SHUTDOWN SWITCH FOUND")
end
system.print(string.format("[Dimmer] %d light(s), %d presence detector(s), %d suppression detector(s), shutdown switch %s",
    #lights, #presenceDetectors, #suppressDetectors, shutdownSwitch and "OK" or "MISSING"))

local function applyLevel(level)
    local r, g, b = level * R / Steps, level * G / Steps, level * B / Steps
    for _, light in ipairs(lights) do
        pcall(light.setColor, r, g, b)
    end
end

-- level/target count in fade steps (0..Steps). The fadeTick timer is the
-- ONLY thing that ever moves level, and the ONLY place that triggers
-- shutdown - and only when it lands on target==0 AND exitWhenDark is
-- true. exitWhenDark is false whenever target==0 was caused by a
-- suppression zone: lights go dark, but the board only powers off once
-- every presence zone is empty.
local level = 0
local target = Steps
local exitWhenDark = false
applyLevel(level)
unit.setTimer("fadeTick", StepDelay)
unit.setTimer("presencePoll", PollPeriod_s)

unit:onEvent("onTimer", function(self, timerTag)
    if timerTag == "fadeTick" then
        if level < target then level = level + 1
        elseif level > target then level = level - 1
        end
        applyLevel(level)
        if level == target then
            unit.stopTimer("fadeTick")
            if target == 0 and exitWhenDark then
                -- Pulse the shutdown switch (see WIRING NOTE above) so the
                -- external counter latch cuts our actual power; only exit
                -- ourselves right away if there's no switch to wait on.
                if shutdownSwitch then
                    pcall(shutdownSwitch.activate)
                    unit.setTimer("shutdownPulse", PulseTime_s)
                else
                    unit.exit()
                end
            end
        end

    elseif timerTag == "presencePoll" then
        local anyPresence = false
        for _, d in ipairs(presenceDetectors) do
            local ok, occ = pcall(d.getPlayers)
            if ok and occ and #occ > 0 then anyPresence = true; break end
        end

        local anySuppressed = false
        for _, d in ipairs(suppressDetectors) do
            local ok, occ = pcall(d.getPlayers)
            if ok and occ and #occ > 0 then anySuppressed = true; break end
        end

        exitWhenDark = not anyPresence
        target = (anyPresence and not anySuppressed) and Steps or 0
        if level ~= target then unit.setTimer("fadeTick", StepDelay) end

    elseif timerTag == "shutdownPulse" then
        if shutdownSwitch then pcall(shutdownSwitch.deactivate) end
        unit.exit()
    end
end)
