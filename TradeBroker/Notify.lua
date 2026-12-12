-- Alert sound played when a client is found.
--
-- This client accepts both APIs:
--   PlaySoundFile(path, channel)  - a file shipped with the addon
--   PlaySound(id, channel)        - a numeric SoundKit id
-- The default is a bundled chime, so the alert never depends on a Blizzard
-- path that may not exist in this client build.
local _, addon = ...

addon.alertSoundFile = "Interface/AddOns/TradeBroker/sounds/alert.ogg"

-- Ordered list used by /tb sound list.
addon.soundPresetOrder = { "chime", "bell", "alarm", "auction", "click" }

-- Each preset is either a bundled file or a SoundKit id known to work in this
-- client (the ids below are used by Attune and DBM on Forever).
addon.soundPresets = {
    chime = { file = addon.alertSoundFile },
    bell = { id = 6675 },     -- BellTollTribal
    alarm = { id = 567478 },  -- DBM warning sound
    auction = { id = 5275 },  -- AuctionWindowClose
    click = { id = 856 },     -- IG_MAINMENU_OPTION_CHECKBOX_ON
}

-- Older builds used whisper/ping/levelup names. Map them to the new presets so
-- saved settings keep working after the update.
addon.soundPresetAliases = {
    whisper = "chime",
    ping = "bell",
    levelup = "alarm",
}

function addon.MigrateSound()
    local sound = addon.db and addon.db.sound
    if not sound then
        return
    end
    local preset = sound.preset
    if preset and addon.soundPresetAliases[preset] then
        sound.preset = addon.soundPresetAliases[preset]
    end
    if preset and not addon.soundPresets[sound.preset] and not addon.soundPresetAliases[preset] then
        sound.preset = "chime"
    end
end

function addon.SoundSpec()
    local config = addon.db and addon.db.sound or addon.defaults.sound
    local file = config.file
    if type(file) == "string" and file ~= "" then
        return { file = file, custom = true }
    end
    return addon.soundPresets[config.preset or "chime"] or addon.soundPresets.chime
end

function addon.SoundPresetName()
    local config = addon.db and addon.db.sound or addon.defaults.sound
    local file = config.file
    if type(file) == "string" and file ~= "" then
        return "custom"
    end
    local preset = config.preset or "chime"
    if addon.soundPresetAliases[preset] then
        return addon.soundPresetAliases[preset]
    end
    if not addon.soundPresets[preset] then
        return "chime"
    end
    return preset
end

function addon.SoundDetail()
    local spec = addon.SoundSpec()
    if spec.id then
        return "SoundKit " .. tostring(spec.id)
    end
    return spec.file
end

-- force = true plays the sound even when the alert is disabled, so
-- /tb sound test always gives audible feedback.
function addon.PlayAlert(force)
    local config = addon.db and addon.db.sound
    if not force and (not config or config.enabled == false) then
        return false
    end

    local spec = addon.SoundSpec()

    if spec.id then
        if type(PlaySound) ~= "function" then
            return false
        end
        return pcall(PlaySound, spec.id, "Master")
    end

    if type(PlaySoundFile) ~= "function" then
        return false
    end
    return pcall(PlaySoundFile, spec.file, "Master")
end
