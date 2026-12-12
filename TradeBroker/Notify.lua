-- Alert sound played when a client is found (and optionally on other events).
-- The client API differs across versions: newer clients expose PlaySoundFile,
-- older ones only PlaySound with a path. Both calls are protected so a missing
-- sound file never breaks the addon.
local _, addon = ...

-- Ordered list used by /tb sound list.
addon.soundPresetOrder = { "whisper", "ping", "levelup", "auction", "click" }

addon.soundPresets = {
    whisper = "Sound\\Interface\\iTellMessage.wav",
    ping = "Sound\\Interface\\MapPing.wav",
    levelup = "Sound\\Interface\\LevelUp.wav",
    auction = "Sound\\Interface\\AuctionWindowOpen.wav",
    click = "Sound\\Interface\\igMainMenuOptionCheckBoxOn.wav",
}

function addon.SoundPath()
    local config = addon.db and addon.db.sound or addon.defaults.sound
    local file = config.file
    if type(file) == "string" and file ~= "" then
        return file
    end
    return addon.soundPresets[config.preset or "whisper"] or addon.soundPresets.whisper
end

function addon.SoundPresetName()
    local config = addon.db and addon.db.sound or addon.defaults.sound
    local file = config.file
    if type(file) == "string" and file ~= "" then
        return "custom"
    end
    return config.preset or "whisper"
end

-- force = true plays the sound even when the alert is disabled, so
-- /tb sound test always gives audible feedback.
function addon.PlayAlert(force)
    local config = addon.db and addon.db.sound
    if not force and (not config or config.enabled == false) then
        return false
    end

    local path = addon.SoundPath()
    local played = false

    if type(PlaySoundFile) == "function" then
        played = pcall(PlaySoundFile, path, "Master")
    end
    if not played and type(PlaySound) == "function" then
        played = pcall(PlaySound, path)
    end

    return played and true or false
end
