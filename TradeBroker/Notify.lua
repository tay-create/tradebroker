-- Alert sound played when a client is found.
--
-- The client has no runtime volume parameter for PlaySoundFile, so volume is
-- implemented as pre-rendered variants of every bundled preset: volume 40 plays
-- sounds/alert_chime_40.ogg, volume 90 plays alert_chime_90.ogg, and so on.
-- Volume 0 means silence.
local _, addon = ...

addon.soundPresetOrder = { "chime", "bell", "alarm", "auction", "click" }

addon.soundPresets = {
    chime = true,
    bell = true,
    alarm = true,
    auction = true,
    click = true,
}

addon.soundVolumeLevels = { 10, 20, 30, 40, 50, 60, 70, 80, 90, 100 }

-- Older builds used whisper/ping/levelup names. Map them to the new presets so
-- saved settings keep working after the update.
addon.soundPresetAliases = {
    whisper = "chime",
    ping = "bell",
    levelup = "alarm",
}

local function clampVolume(value)
    value = tonumber(value) or 100
    if value < 0 then
        value = 0
    elseif value > 100 then
        value = 100
    end
    return math.floor(value + 0.5)
end

function addon.SoundVolume()
    local sound = addon.db and addon.db.sound or addon.defaults.sound
    return clampVolume(sound.volume)
end

-- Files exist in steps of 10, so the configured value is rounded to the
-- nearest step. Volume 0 keeps 0 (silence).
function addon.SoundVolumeStep()
    local volume = addon.SoundVolume()
    if volume <= 0 then
        return 0
    end
    local step = math.floor((volume + 5) / 10) * 10
    if step < 10 then
        step = 10
    elseif step > 100 then
        step = 100
    end
    return step
end

function addon.SoundFileFor(preset, step)
    return ("Interface/AddOns/TradeBroker/sounds/alert_%s_%d.ogg"):format(preset, step)
end

function addon.MigrateSound()
    local sound = addon.db and addon.db.sound
    if not sound then
        return
    end
    local preset = sound.preset
    if preset and addon.soundPresetAliases[preset] then
        sound.preset = addon.soundPresetAliases[preset]
    elseif preset and not addon.soundPresets[sound.preset] then
        sound.preset = "chime"
    end
    sound.volume = clampVolume(sound.volume)
end

function addon.SoundPresetName()
    local sound = addon.db and addon.db.sound or addon.defaults.sound
    local file = sound.file
    if type(file) == "string" and file ~= "" then
        return "custom"
    end
    local preset = sound.preset or "chime"
    if addon.soundPresetAliases[preset] then
        return addon.soundPresetAliases[preset]
    end
    if not addon.soundPresets[preset] then
        return "chime"
    end
    return preset
end

function addon.SoundSpec()
    local sound = addon.db and addon.db.sound or addon.defaults.sound
    local file = sound.file
    if type(file) == "string" and file ~= "" then
        return { file = file, custom = true }
    end
    local preset = addon.SoundPresetName()
    local step = addon.SoundVolumeStep()
    return {
        preset = preset,
        step = step,
        file = addon.SoundFileFor(preset, step),
    }
end

function addon.SoundDetail()
    local spec = addon.SoundSpec()
    return spec.file
end

-- force = true plays the sound even when the alert is disabled, so
-- /tb sound test always gives audible feedback (unless volume is 0).
function addon.PlayAlert(force)
    local sound = addon.db and addon.db.sound
    if not force and (not sound or sound.enabled == false) then
        return false
    end

    local spec = addon.SoundSpec()
    if spec.step == 0 then
        return false
    end

    if type(PlaySoundFile) ~= "function" then
        return false
    end
    return pcall(PlaySoundFile, spec.file, "Master")
end
