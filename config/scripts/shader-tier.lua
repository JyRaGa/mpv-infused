-- shader-tier.lua: persistent shader quality tier and low-power mode.
-- Ctrl+1 cycles full -> lite -> off; Ctrl+0 selects off; Ctrl+9 toggles low-power.
-- Choices are saved and re-applied on every file, so they are not per-file overrides.

local dir = mp.command_native({"expand-path", "~~/shaders"})
local tiers = {
    full = dir .. "/ArtCNN_C4F16.glsl:" .. dir .. "/CfL_Prediction.glsl",
    lite = dir .. "/ravu-lite-ar-r4.hook:" .. dir .. "/CfL_Prediction_Lite.glsl",
    off  = "",
}
local order = {"full", "lite", "off"}
local tier_state = mp.command_native({"expand-path", "~~/shader-tier.state"})
local power_state = mp.command_native({"expand-path", "~~/shader-lowpower.state"})

local function read_line(path)
    local f = io.open(path, "r")
    if not f then return nil end
    local line = f:read("*l")
    f:close()
    return line
end

local function write_line(path, line)
    local f = io.open(path, "w")
    if f then f:write(line, "\n"); f:close() end
end

local tier = read_line(tier_state)
if not tiers[tier] then tier = "full" end
local lowpower = read_line(power_state) == "on"
local saved_interp, saved_deband

local function apply()
    mp.log("debug", "apply tier " .. tier .. (lowpower and " (low power)" or ""))
    if lowpower then
        mp.set_property("glsl-shaders", "")
        mp.set_property("interpolation", "no")
        mp.set_property("deband", "no")
    else
        mp.set_property("glsl-shaders", tiers[tier])
    end
end

local function cycle()
    for i, t in ipairs(order) do
        if t == tier then
            tier = order[i % #order + 1]
            break
        end
    end
    write_line(tier_state, tier)
    apply()
    mp.osd_message("Shaders: " .. tier .. (lowpower and " (low power)" or ""))
end

local function off()
    tier = "off"
    write_line(tier_state, tier)
    apply()
    mp.osd_message("Shaders: off" .. (lowpower and " (low power)" or ""))
end

local function power()
    if not lowpower then
        saved_interp = mp.get_property("interpolation")
        saved_deband = mp.get_property("deband")
        lowpower = true
        write_line(power_state, "on")
        apply()
        mp.osd_message("Low power: on")
    else
        lowpower = false
        write_line(power_state, "off")
        mp.set_property("interpolation", (saved_interp == nil or saved_interp) and "yes" or "no")
        mp.set_property("deband", (saved_deband == nil or saved_deband) and "yes" or "no")
        apply()
        mp.osd_message("Low power: off")
    end
end

mp.register_event("file-loaded", function()
    saved_interp, saved_deband = nil, nil
    apply()
    -- auto_profiles applies just after file-loaded, so re-assert shortly after
    mp.add_timeout(0.5, apply)
end)
mp.register_event("playback-restart", apply)
-- auto_profiles applies when estimated-vf-fps settles; assert our choice after it
mp.observe_property("estimated-vf-fps", "number", function()
    mp.add_timeout(0.2, apply)
end)

mp.add_key_binding(nil, "cycle", cycle)
mp.add_key_binding(nil, "off", off)
mp.add_key_binding(nil, "power", power)
