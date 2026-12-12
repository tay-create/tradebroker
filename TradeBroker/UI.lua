-- Configuration panel and on-screen HUD for TradeBroker.
--
-- The panel writes exactly the same TradeBrokerDB fields as the slash
-- commands, so /tb and the UI never disagree. Widgets are created lazily on
-- the first open and each tab is built once; a small refresher updates the
-- dynamic text (channel, counters, lists) when the tab is shown again.
--
-- Layout rules: everything is anchored inside the content panel, edit boxes
-- always have a right anchor (never a fixed width wider than the panel), and
-- long descriptions get their own line so labels never overlap.
local addonName, addon = ...

local L = addon.L

local WIDTH, HEIGHT = 660, 500
local SIDEBAR = 158

-- Usable width inside the content panel: window minus sidebar minus margins.
local CONTENT_RIGHT = 16

local ui = {
    frame = nil,
    content = nil,
    status = nil,
    tabs = {},
    panels = {},
    refreshers = {},
    current = nil,
    sliderCount = 0,
}

local hud = {
    frame = nil,
    dot = nil,
    status = nil,
    today = nil,
    tips = nil,
    last = nil,
}

local tabOrder = { "general", "services", "messages", "sound", "channels", "limits", "stats" }

local tabTitleKeys = {
    general = "uiTabGeneral",
    services = "uiTabServices",
    messages = "uiTabMessages",
    sound = "uiTabSound",
    channels = "uiTabChannels",
    limits = "uiTabLimits",
    stats = "uiTabStats",
}

local updateStatus

-- Small helpers ---------------------------------------------------------------

local function isSecret(value)
    return type(issecretvalue) == "function" and issecretvalue(value) or false
end

local function create(kind, parent, template, name)
    if template then
        local ok, frame = pcall(CreateFrame, kind, name, parent, template)
        if ok and frame then
            return frame
        end
    end
    return CreateFrame(kind, name, parent)
end

local function setShown(frame, shown)
    if frame.SetShown then
        frame:SetShown(shown)
    elseif shown then
        frame:Show()
    else
        frame:Hide()
    end
end

local function makePanel(parent, name, opaque)
    local template = BackdropTemplateMixin and "BackdropTemplate" or nil
    local frame = create("Frame", parent, template, name)
    if frame.SetBackdrop then
        frame:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background",
            edgeFile = "Interface\\DialogFrame\\UI-DialogBox-Border",
            tile = true,
            tileSize = 32,
            edgeSize = 32,
            insets = { left = 11, right = 12, top = 12, bottom = 11 },
        })
        if opaque then
            frame:SetBackdropColor(0.03, 0.03, 0.04, 1)
            frame:SetBackdropBorderColor(0.72, 0.52, 0.25, 0.95)
        else
            frame:SetBackdropColor(0.05, 0.05, 0.06, 0.96)
            frame:SetBackdropBorderColor(0.52, 0.4, 0.2, 0.8)
        end
    end
    return frame
end

local function makeDivider(parent, x, y, right)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    line:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(right or x), y)
    line:SetHeight(1)
    line:SetColorTexture(0.72, 0.52, 0.25, 0.55)
    return line
end

local function label(parent, text, font, x, y, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if width then
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
    end
    fs:SetText(text)
    return fs
end

local function heading(parent, text, y)
    local fs = label(parent, text, "GameFontNormal", 16, y)
    fs:SetTextColor(1, 0.82, 0.35)
    return fs
end

local function hint(parent, text, y)
    local fs = label(parent, text, "GameFontHighlightSmall", 16, y)
    fs:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -CONTENT_RIGHT, y)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    fs:SetTextColor(0.68, 0.66, 0.6)
    return fs
end

local function checkbox(parent, text, get, set, x, y, width)
    local box = create("CheckButton", parent, "UICheckButtonTemplate")
    box:SetSize(24, 24)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if box.SetChecked then
        box:SetChecked(get() and true or false)
    end
    local fs = box:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", box, "RIGHT", 4, 0)
    fs:SetText(text)
    fs:SetJustifyH("LEFT")
    if width then
        fs:SetWidth(width)
    end
    box:SetScript("OnClick", function(self)
        local value = not get()
        if self.SetChecked then
            self:SetChecked(value)
        end
        set(value)
    end)
    box.label = fs
    return box
end

local function button(parent, text, onClick, x, y, width, height)
    local btn = create("Button", parent, "UIPanelButtonTemplate")
    btn:SetSize(width or 140, height or 24)
    btn:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    btn:SetText(text)
    btn:SetScript("OnClick", onClick)
    return btn
end

-- Edit box anchored on both sides so it can never overflow the panel.
local function edit(parent, y, left, right, get, set, height, multiline)
    local box = create("EditBox", parent, "InputBoxTemplate")
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", left or 16, y)
    box:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -(right or CONTENT_RIGHT), y)
    box:SetHeight(height or 22)
    box:SetAutoFocus(false)
    if multiline and box.SetMultiLine then
        box:SetMultiLine(true)
    end
    box:SetText(get() or "")
    local function commit(self)
        local text = self:GetText() or ""
        if isSecret(text) then
            return
        end
        if multiline then
            -- A whisper cannot contain line breaks.
            text = text:gsub("[\r\n]+", " ")
        end
        set(text)
    end
    box:SetScript("OnEnterPressed", function(self)
        commit(self)
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        commit(self)
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(get() or "")
        self:ClearFocus()
    end)
    return box
end

-- Small fixed-width edit box anchored to the right of its parent.
local function smallEdit(parent, width, get, set, y)
    local box = create("EditBox", parent, "InputBoxTemplate")
    box:SetSize(width or 70, 20)
    box:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -10, y or 2)
    box:SetAutoFocus(false)
    box:SetText(get() or "")
    box:SetScript("OnEnterPressed", function(self)
        local text = self:GetText() or ""
        if not isSecret(text) then
            set(text)
        end
        self:ClearFocus()
    end)
    box:SetScript("OnEditFocusLost", function(self)
        local text = self:GetText() or ""
        if not isSecret(text) then
            set(text)
        end
    end)
    box:SetScript("OnEscapePressed", function(self)
        self:SetText(get() or "")
        self:ClearFocus()
    end)
    return box
end

local function slider(parent, x, y, width, minimum, maximum, step, get, set, format)
    local name = "TradeBrokerSlider" .. ui.sliderCount
    ui.sliderCount = ui.sliderCount + 1
    local s = create("Slider", parent, "OptionsSliderTemplate", name)
    s:SetWidth(width or 220)
    s:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if s.SetMinMaxValues then
        s:SetMinMaxValues(minimum, maximum)
    end
    if s.SetValueStep then
        s:SetValueStep(step)
    end
    if s.SetObeyStepOnDrag then
        s:SetObeyStepOnDrag(true)
    end
    local templateText = _G[name .. "Text"]
    if templateText then
        templateText:Hide()
    end
    local low = _G[name .. "Low"]
    if low then
        low:SetText(tostring(minimum))
    end
    local high = _G[name .. "High"]
    if high then
        high:SetText(tostring(maximum))
    end

    local valueLabel = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valueLabel:SetPoint("LEFT", s, "RIGHT", 10, 0)

    s:SetValue(get())
    valueLabel:SetText(format(get()))

    s:SetScript("OnValueChanged", function(self, value)
        value = math.floor((tonumber(value) or minimum) / step + 0.5) * step
        valueLabel:SetText(format(value))
        if self.updating then
            return
        end
        set(value)
    end)

    s.refresh = function()
        s.updating = true
        s:SetValue(get())
        s.updating = false
        valueLabel:SetText(format(get()))
    end
    return s
end

local function dropdown(parent, x, y, width, options, get, set)
    if type(UIDropDownMenu_Initialize) == "function" then
        local dd = create("Frame", parent, "UIDropDownMenuTemplate")
        dd:SetPoint("TOPLEFT", parent, "TOPLEFT", x - 16, y + 6)
        UIDropDownMenu_SetWidth(dd, width or 130)
        local function currentLabel()
            local value = get()
            for _, option in ipairs(options) do
                if option.value == value then
                    return option.label
                end
            end
            return tostring(value)
        end
        UIDropDownMenu_Initialize(dd, function(_, level)
            for _, option in ipairs(options) do
                local info = UIDropDownMenu_CreateInfo()
                info.text = option.label
                info.value = option.value
                info.checked = get() == option.value
                info.func = function()
                    set(option.value)
                    UIDropDownMenu_SetSelectedValue(dd, option.value)
                    UIDropDownMenu_SetText(dd, option.label)
                end
                UIDropDownMenu_AddButton(info, level)
            end
        end)
        UIDropDownMenu_SetSelectedValue(dd, get())
        UIDropDownMenu_SetText(dd, currentLabel())
        dd.refresh = function()
            UIDropDownMenu_SetSelectedValue(dd, get())
            UIDropDownMenu_SetText(dd, currentLabel())
        end
        return dd
    end

    -- Fallback for clients without the dropdown API: a button cycles options.
    local index = 1
    local btn
    btn = button(parent, "", function()
        index = index % #options + 1
        set(options[index].value)
        btn:SetText(options[index].label)
    end, x, y, width or 130, 22)
    btn:SetText(options[1].label)
    for i, option in ipairs(options) do
        if option.value == get() then
            index = i
            btn:SetText(option.label)
        end
    end
    btn.refresh = function()
        for i, option in ipairs(options) do
            if option.value == get() then
                index = i
                btn:SetText(option.label)
            end
        end
    end
    return btn
end

local function clearLines(frame)
    if type(frame.lines) ~= "table" then
        frame.lines = {}
    end
    for _, line in ipairs(frame.lines) do
        line:Hide()
        line:SetText("")
    end
    frame.lines = {}
end

local function addLine(frame, text, y, font)
    if type(frame.lines) ~= "table" then
        frame.lines = {}
    end
    local fs = frame:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
    fs:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, y)
    fs:SetText(text)
    table.insert(frame.lines, fs)
    return fs
end

-- Tabs ------------------------------------------------------------------------

local builders = {}

local function buildPanel(key)
    local panel = create("Frame", ui.content)
    panel:SetPoint("TOPLEFT", ui.content, "TOPLEFT", 12, -12)
    panel:SetPoint("BOTTOMRIGHT", ui.content, "BOTTOMRIGHT", -12, 12)
    local refresh = builders[key] and builders[key](panel)
    ui.panels[key] = panel
    ui.refreshers[key] = refresh
    return panel
end

local function showTab(key)
    if not ui.frame then
        return
    end
    if not ui.panels[key] then
        buildPanel(key)
    end
    addon.db.ui.tab = key
    ui.current = key
    for k, panel in pairs(ui.panels) do
        setShown(panel, k == key)
    end
    for k, btn in pairs(ui.tabs) do
        if k == key then
            if btn.marker then btn.marker:Show() end
            if btn.text then btn.text:SetTextColor(1, 0.82, 0.35) end
        else
            if btn.marker then btn.marker:Hide() end
            if btn.text then btn.text:SetTextColor(0.85, 0.82, 0.75) end
        end
    end
    if ui.refreshers[key] then
        ui.refreshers[key]()
    end
    updateStatus()
end

-- Status line ---------------------------------------------------------------

updateStatus = function()
    if not ui.status then
        return
    end
    local duty = addon.db.enabled and L.statusOn or L.statusOff
    local dry = addon.db.dryRun and L.statusDry or L.statusLive
    local channel = addon.activeChannelName or L.statusChannelNone
    ui.status:SetText(("%s  |  %s  |  %s"):format(duty, dry, channel))
end

-- General ---------------------------------------------------------------------

builders.general = function(parent)
    local y = -16
    heading(parent, L.uiGeneralHint, y)
    y = y - 22
    hint(parent, L.uiGeneralSubHint, y)
    y = y - 26

    local boxes = {}
    local function row(text, get, set)
        boxes[#boxes + 1] = checkbox(parent, text, get, set, 16, y)
        y = y - 28
    end

    row(L.uiDuty, function() return addon.db.enabled end, function(value)
        addon.db.enabled = value
        addon.RefreshChannels()
        updateStatus()
        addon.RefreshHUD()
    end)
    row(L.uiDry, function() return addon.db.dryRun end, function(value)
        addon.db.dryRun = value
        updateStatus()
        addon.RefreshHUD()
    end)
    row(L.uiInvite, function() return addon.db.invite end, function(value)
        addon.db.invite = value
    end)
    row(L.uiSkipGrouped, function() return addon.db.skipIfGrouped end, function(value)
        addon.db.skipIfGrouped = value
    end)
    row(L.uiTipThanks, function() return addon.db.tipThanks end, function(value)
        addon.db.tipThanks = value
    end)
    row(L.uiShowHud, function() return addon.db.hud end, function(value)
        addon.db.hud = value
        addon.RefreshHUD()
    end)

    y = y - 4
    makeDivider(parent, 16, y, CONTENT_RIGHT)
    y = y - 20
    label(parent, L.uiDefaultPrice, "GameFontNormal", 16, y)
    local price = edit(parent, y - 2, 130, CONTENT_RIGHT + 110, function()
        return addon.db.price or ""
    end, function(text)
        addon.db.price = text ~= "" and text or L.priceDefault
    end)
    local reset = button(parent, L.uiReset, function()
        addon.db.price = L.priceDefault
        price:SetText(addon.db.price)
    end, 0, y, 90)
    reset:ClearAllPoints()
    reset:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -CONTENT_RIGHT, y + 2)

    y = y - 36
    makeDivider(parent, 16, y, CONTENT_RIGHT)
    y = y - 18
    heading(parent, L.uiTestTitle, y)
    y = y - 22
    local testText = edit(parent, y, 16, CONTENT_RIGHT + 110, function()
        return ""
    end, function() end, 20)
    local testButton = button(parent, L.uiTestButton, function()
        addon.RunTest(testText:GetText() or "")
    end, 0, y + 1, 90)
    testButton:ClearAllPoints()
    testButton:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -CONTENT_RIGHT, y + 1)

    return function()
        local values = {
            addon.db.enabled, addon.db.dryRun, addon.db.invite,
            addon.db.skipIfGrouped, addon.db.tipThanks, addon.db.hud,
        }
        for index, box in ipairs(boxes) do
            if box.SetChecked then
                box:SetChecked(values[index] and true or false)
            end
        end
        updateStatus()
    end
end

-- Services --------------------------------------------------------------------

builders.services = function(parent)
    heading(parent, L.uiTabServices, -16)
    hint(parent, L.uiServicesHint, -36)
    hint(parent, L.uiServicesPriceHint, -64)

    local header = create("Frame", parent)
    header:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -86)
    header:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -38, -86)
    header:SetHeight(16)
    local nameHeader = label(header, L.uiServicesNameHeader, "GameFontNormalSmall", 30, 0)
    nameHeader:SetTextColor(0.7, 0.68, 0.62)
    local priceHeader = label(header, L.uiServicesPriceHeader, "GameFontNormalSmall", 0, 0)
    priceHeader:ClearAllPoints()
    priceHeader:SetPoint("TOPRIGHT", header, "TOPRIGHT", -14, 0)
    priceHeader:SetTextColor(0.7, 0.68, 0.62)

    local scroll = create("ScrollFrame", parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -104)
    scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -34, 10)

    local content = create("Frame", nil)
    content:SetWidth(420)
    content:SetHeight(#addon.services * 27 + 10)
    scroll:SetScrollChild(content)

    local rows = {}
    local y = -4
    for _, service in ipairs(addon.services) do
        local row = create("Frame", content)
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 6, y)
        row:SetSize(404, 24)

        local box = checkbox(row, addon.ServiceName(service) .. "  |cff7f7f7f(" .. service.id .. ")|r",
            function()
                return addon.IsServiceEnabled(service)
            end,
            function(value)
                addon.ServiceSettings(service.id).enabled = value and nil or false
            end, 0, 0, 260)

        local price
        price = smallEdit(row, 66, function()
            local settings = addon.ServiceSettings(service.id)
            return settings.price or addon.GetPrice(service)
        end, function(text)
            local settings = addon.ServiceSettings(service.id)
            settings.price = text ~= "" and text or nil
        end)

        rows[#rows + 1] = { service = service, box = box, price = price }
        y = y - 27
    end

    return function()
        for _, entry in ipairs(rows) do
            if entry.box.SetChecked then
                entry.box:SetChecked(addon.IsServiceEnabled(entry.service) and true or false)
            end
            local settings = addon.ServiceSettings(entry.service.id)
            entry.price:SetText(settings.price or addon.GetPrice(entry.service))
        end
    end
end

-- Messages --------------------------------------------------------------------

builders.messages = function(parent)
    heading(parent, L.uiOfferMessage, -16)
    hint(parent, L.uiMessagesHint, -36)
    local offer = edit(parent, -68, 16, CONTENT_RIGHT, function()
        return addon.db.message or ""
    end, function(text)
        addon.db.message = text
    end, 44, true)

    heading(parent, L.uiThanksMessage, -124)
    local thanks = edit(parent, -144, 16, CONTENT_RIGHT, function()
        return addon.db.thanksMessage or ""
    end, function(text)
        addon.db.thanksMessage = text
    end, 44, true)

    button(parent, L.uiRestore, function()
        addon.db.message = ""
        addon.db.thanksMessage = L.thanksDefault
        offer:SetText("")
        thanks:SetText(L.thanksDefault)
        if ui.refreshers.messages then ui.refreshers.messages() end
    end, 16, -200, 150)

    hint(parent, L.uiVarsHint, -234)

    makeDivider(parent, 16, -258, CONTENT_RIGHT)
    heading(parent, L.uiPreview, -274)
    local preview = label(parent, "", "GameFontHighlightSmall", 16, -294, 440)
    preview:SetJustifyV("TOP")

    return function()
        offer:SetText(addon.db.message or "")
        thanks:SetText(addon.db.thanksMessage or "")
        local service = addon.servicesByID.mage_water or addon.services[1]
        local short = L.uiPreviewName or "Customer"
        local offerText = addon.BuildMessage(service, short)
        local thanksText = addon.BuildThanksMessage(short, service, 50000)
        preview:SetText(offerText .. "\n\n" .. thanksText)
    end
end

-- Sound -----------------------------------------------------------------------

builders.sound = function(parent)
    heading(parent, L.uiTabSound, -16)
    hint(parent, L.uiSoundHint, -36)
    checkbox(parent, L.uiSoundToggle, function()
        return addon.db.sound.enabled
    end, function(value)
        addon.db.sound.enabled = value
    end, 16, -54)

    label(parent, L.uiSoundPreset, "GameFontNormal", 16, -94)
    local options = {}
    for _, preset in ipairs(addon.soundPresetOrder) do
        options[#options + 1] = { value = preset, label = preset }
    end
    local custom
    local preset = dropdown(parent, 16, -114, 140, options, function()
        return addon.SoundPresetName()
    end, function(value)
        addon.db.sound.preset = value
        addon.db.sound.file = ""
        if custom then
            custom:SetText("")
        end
    end)

    label(parent, L.uiSoundVolume, "GameFontNormal", 210, -94)
    local volume = slider(parent, 210, -118, 190, 0, 100, 10, function()
        return addon.SoundVolume()
    end, function(value)
        addon.db.sound.volume = value
    end, function(value)
        return ("%d%%"):format(value)
    end)
    hint(parent, L.uiSoundVolumeHint, -160)

    button(parent, L.uiSoundTest, function()
        if addon.SoundVolume() == 0 then
            addon.Print(L.soundMuted)
        elseif addon.PlayAlert(true) then
            addon.Print(L.soundTest:format(addon.SoundPresetName(), addon.SoundVolume(), addon.SoundDetail()))
        else
            addon.Print(L.soundUnavailable)
        end
    end, 16, -188, 140)

    makeDivider(parent, 16, -224, CONTENT_RIGHT)
    heading(parent, L.uiSoundCustom, -240)
    hint(parent, L.uiSoundCustomHint, -260)
    custom = edit(parent, -280, 16, CONTENT_RIGHT + 96, function()
        return addon.db.sound.file or ""
    end, function(text)
        addon.db.sound.file = text
    end)
    local clear = button(parent, L.uiSoundClear, function()
        addon.db.sound.file = ""
        custom:SetText("")
    end, 0, -280, 80)
    clear:ClearAllPoints()
    clear:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -CONTENT_RIGHT, -278)

    return function()
        if preset.refresh then preset.refresh() end
        if volume.refresh then volume.refresh() end
        custom:SetText(addon.db.sound.file or "")
    end
end

-- Channels --------------------------------------------------------------------

builders.channels = function(parent)
    heading(parent, L.uiChannelsList, -16)
    hint(parent, L.uiChannelsHint, -36)

    local list = create("Frame", parent)
    list:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -70)
    list:SetSize(440, 210)

    local current = label(parent, "", "GameFontNormal", 16, -292)
    button(parent, L.uiChannelsAuto, function()
        addon.db.channel.forced = nil
        addon.RefreshChannels()
        updateStatus()
        addon.RefreshUI()
    end, 16, -320, 130)
    button(parent, L.uiChannelsRedetect, function()
        addon.RefreshChannels()
        updateStatus()
        addon.RefreshUI()
    end, 158, -320, 140)

    local rows = {}
    local function ensureRow(index)
        local row = rows[index]
        if not row then
            row = create("Frame", list)
            row:SetSize(440, 20)
            row.text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
            row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
            row.text:SetWidth(340)
            row.text:SetJustifyH("LEFT")
            row.use = button(row, L.uiChannelUse, function()
                if row.id then
                    addon.db.channel.forced = row.id
                    addon.RefreshChannels()
                    updateStatus()
                    addon.RefreshUI()
                end
            end, 0, 0, 60, 18)
            row.use:ClearAllPoints()
            row.use:SetPoint("TOPRIGHT", row, "TOPRIGHT", 0, 2)
            rows[index] = row
        end
        return row
    end

    return function()
        addon.RefreshChannels()
        local channels = addon.joinedChannels or {}
        for _, row in ipairs(rows) do
            row:Hide()
        end
        if #channels == 0 then
            local row = ensureRow(1)
            row.id = nil
            row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -4)
            row.text:SetText(L.uiChannelsNone)
            row.use:Hide()
            row:Show()
        else
            for index, channel in ipairs(channels) do
                local row = ensureRow(index)
                row.id = channel.id
                row:SetPoint("TOPLEFT", list, "TOPLEFT", 0, -4 - (index - 1) * 22)
                local forced = addon.db.channel.forced
                local isCurrent = forced ~= nil and tostring(forced) == tostring(channel.id)
                local suffix = channel.trade and ("|cff40c040" .. L.uiChannelsTrade .. "|r") or ""
                row.text:SetText(("%s%d - %s%s"):format(
                    isCurrent and "|cffffcc00> |r" or "  ", tonumber(channel.id) or 0, channel.name, suffix))
                row.use:Show()
                row:Show()
            end
        end
        local forced = addon.db.channel.forced
        current:SetText(L.uiChannelsCurrent:format(forced and tostring(forced) or L.uiChannelsAuto))
    end
end

-- Limits ----------------------------------------------------------------------

builders.limits = function(parent)
    heading(parent, L.uiLimitsTitle, -16)
    hint(parent, L.uiLimitsHint, -36)

    local y = -62
    local function numericRow(text, get, set)
        label(parent, text, "GameFontHighlight", 16, y)
        local box
        box = smallEdit(parent, 70, function()
            return tostring(get())
        end, function(value)
            local number = tonumber(value)
            if number and number > 0 then
                set(math.floor(number))
            else
                box:SetText(tostring(get()))
            end
        end, y + 2)
        y = y - 34
    end

    numericRow(L.uiLimitsPerPlayer, function()
        return addon.db.limits.perPlayerMinutes
    end, function(value)
        addon.db.limits.perPlayerMinutes = value
    end)
    numericRow(L.uiLimitsPerMinute, function()
        return addon.db.limits.perMinute
    end, function(value)
        addon.db.limits.perMinute = value
    end)
    numericRow(L.uiLimitsPerDay, function()
        return addon.db.limits.perDay
    end, function(value)
        addon.db.limits.perDay = value
    end)

    makeDivider(parent, 16, y + 4, CONTENT_RIGHT)
    heading(parent, L.uiBlacklist, y - 16)

    local clearBtn = button(parent, L.uiBlacklistClear, function()
        addon.db.blacklist = {}
        if ui.refreshers.limits then ui.refreshers.limits() end
    end, 0, y - 18, 90)
    clearBtn:ClearAllPoints()
    clearBtn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -CONTENT_RIGHT, y - 18)

    local blacklist = create("Frame", parent)
    blacklist:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, y - 42)
    blacklist:SetSize(440, 90)

    local name = edit(parent, y - 156, 16, 250, function()
        return ""
    end, function() end, 20)

    local addBtn = button(parent, L.uiBlacklistAdd, function()
        local text = name:GetText()
        if text and text ~= "" then
            addon.BlacklistAdd(text)
            name:SetText("")
            if ui.refreshers.limits then ui.refreshers.limits() end
        end
    end, 0, y - 154, 100)
    addBtn:ClearAllPoints()
    addBtn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -116, y - 154)

    local removeBtn = button(parent, L.uiBlacklistRemove, function()
        local text = name:GetText()
        if text and text ~= "" then
            addon.BlacklistRemove(text)
            name:SetText("")
            if ui.refreshers.limits then ui.refreshers.limits() end
        end
    end, 0, y - 154, 100)
    removeBtn:ClearAllPoints()
    removeBtn:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -16, y - 154)

    return function()
        clearLines(blacklist)
        local list = addon.BlacklistList()
        if #list == 0 then
            addLine(blacklist, L.uiBlacklistEmpty, -4)
            return
        end
        for index = 1, math.min(#list, 6) do
            addLine(blacklist, list[index], -4 - (index - 1) * 18)
        end
        if #list > 6 then
            addLine(blacklist, ("... +%d"):format(#list - 6), -4 - 6 * 18)
        end
    end
end

-- Statistics ------------------------------------------------------------------

builders.stats = function(parent)
    heading(parent, L.uiStatsTitle, -16)
    hint(parent, L.uiStatsHint, -36)

    local cards = {}
    local function card(key, x, y)
        local cardFrame = makePanel(parent, nil)
        cardFrame:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        cardFrame:SetSize(210, 48)
        local title = label(cardFrame, L[key], "GameFontHighlightSmall", 10, -7)
        title:SetTextColor(0.7, 0.68, 0.62)
        local value = label(cardFrame, "", "GameFontNormalLarge", 10, -22)
        value:SetTextColor(1, 0.82, 0.35)
        cards[key] = value
    end

    card("uiStatsContacts", 16, -58)
    card("uiStatsAccepted", 234, -58)
    card("uiStatsTrades", 16, -110)
    card("uiStatsTips", 234, -110)
    card("uiStatsToday", 16, -162)

    makeDivider(parent, 16, -220, CONTENT_RIGHT)
    heading(parent, L.uiStatsTop, -236)
    local top = create("Frame", parent)
    top:SetPoint("TOPLEFT", parent, "TOPLEFT", 16, -258)
    top:SetSize(440, 130)

    return function()
        addon.ResetDaily()
        local stats = addon.db.stats
        cards.uiStatsContacts:SetText(tostring(stats.contacts or 0))
        cards.uiStatsAccepted:SetText(tostring(stats.accepted or 0))
        cards.uiStatsTrades:SetText(tostring(stats.trades or 0))
        cards.uiStatsTips:SetText(("%s (%d)"):format(addon.MoneyString(stats.tips or 0), stats.tipCount or 0))
        cards.uiStatsToday:SetText(tostring(stats.dayContacts or 0))

        clearLines(top)
        local sorted = {}
        for id, count in pairs(stats.byService or {}) do
            table.insert(sorted, { id = id, count = count })
        end
        table.sort(sorted, function(left, right)
            if left.count ~= right.count then
                return left.count > right.count
            end
            return left.id < right.id
        end)
        if #sorted == 0 then
            addLine(top, L.uiStatsNone, -4)
            return
        end
        for index = 1, math.min(#sorted, 8) do
            local service = addon.servicesByID[sorted[index].id]
            local name = service and addon.ServiceName(service) or sorted[index].id
            addLine(top, ("%s: %d"):format(name, sorted[index].count), -4 - (index - 1) * 20)
        end
    end
end

-- Window ----------------------------------------------------------------------

local function savePosition(frame)
    if not addon.db.ui then
        addon.db.ui = {}
    end
    local point, _, _, x, y = frame:GetPoint(1)
    addon.db.ui.point = { point = point, x = x, y = y }
end

local function ensureFrame()
    if ui.frame then
        return ui.frame
    end
    local frame = makePanel(UIParent, "TradeBrokerFrame", true)
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("DIALOG")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        savePosition(self)
    end)

    local saved = addon.db.ui and addon.db.ui.point
    if type(saved) == "table" and saved.point then
        frame:SetPoint(saved.point, UIParent, saved.point, saved.x or 0, saved.y or 0)
    else
        frame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    end

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 26, -22)
    title:SetText("TradeBroker")
    title:SetTextColor(1, 0.82, 0.35)

    local version = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    version:SetPoint("LEFT", title, "RIGHT", 8, 0)
    version:SetText(addon.version or "")
    version:SetTextColor(0.7, 0.68, 0.62)

    local close = create("Button", frame, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -6, -6)
    close:SetScript("OnClick", function()
        frame:Hide()
    end)

    makeDivider(frame, 20, -44, 20)

    local sidebar = makePanel(frame, nil, true)
    sidebar:SetPoint("TOPLEFT", frame, "TOPLEFT", 12, -56)
    sidebar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 12, 30)
    sidebar:SetWidth(SIDEBAR - 22)

    for index, key in ipairs(tabOrder) do
        local btn = CreateFrame("Button", nil, sidebar)
        btn:SetSize(116, 26)
        btn:SetPoint("TOPLEFT", sidebar, "TOPLEFT", 8, -14 - (index - 1) * 28)

        local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", btn, "LEFT", 12, 0)
        text:SetText(L[tabTitleKeys[key]])
        text:SetTextColor(0.85, 0.82, 0.75)

        local marker = btn:CreateTexture(nil, "OVERLAY")
        marker:SetSize(3, 18)
        marker:SetPoint("LEFT", btn, "LEFT", -6, 0)
        marker:SetColorTexture(1, 0.8, 0.35)
        marker:Hide()

        btn:SetScript("OnClick", function()
            showTab(key)
        end)
        btn:SetScript("OnEnter", function()
            text:SetTextColor(1, 0.9, 0.6)
        end)
        btn:SetScript("OnLeave", function()
            if ui.current ~= key then
                text:SetTextColor(0.85, 0.82, 0.75)
            end
        end)
        btn.text = text
        btn.marker = marker
        ui.tabs[key] = btn
    end

    ui.content = makePanel(frame, nil, false)
    ui.content:SetPoint("TOPLEFT", frame, "TOPLEFT", SIDEBAR, -56)
    ui.content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -12, 30)

    ui.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 26, 12)
    ui.status:SetTextColor(0.8, 0.78, 0.7)

    frame:SetScript("OnShow", function()
        updateStatus()
        addon.RefreshHUD()
    end)

    if type(UISpecialFrames) == "table" then
        local name = frame:GetName()
        if name then
            table.insert(UISpecialFrames, name)
        end
    end

    ui.frame = frame
    return frame
end

function addon.OpenUI()
    if not addon.db then
        addon.InitDB()
    end
    if type(addon.db.ui) ~= "table" then
        addon.db.ui = {}
    end
    if type(CreateFrame) ~= "function" then
        addon.Print(L.uiUnavailable)
        return nil
    end
    local frame = ensureFrame()
    frame:Show()
    showTab(addon.db.ui.tab or "general")
    return frame
end

function addon.CloseUI()
    if ui.frame then
        ui.frame:Hide()
    end
end

function addon.ToggleUI()
    if ui.frame and ui.frame:IsShown() then
        addon.CloseUI()
    else
        addon.OpenUI()
    end
end

-- Called after a slash command so the panel never shows stale values.
function addon.RefreshUI()
    if ui.frame and ui.frame:IsShown() and ui.current then
        local refresh = ui.refreshers[ui.current]
        if refresh then
            refresh()
        end
        updateStatus()
    end
    addon.RefreshHUD()
end

-- On-screen HUD ----------------------------------------------------------------

local function saveHUDPosition(frame)
    if not addon.db.ui then
        addon.db.ui = {}
    end
    local point, _, _, x, y = frame:GetPoint(1)
    addon.db.ui.hudPoint = { point = point, x = x, y = y }
end

local function ensureHUD()
    if hud.frame then
        return hud.frame
    end
    local frame = makePanel(UIParent, "TradeBrokerHUD", true)
    frame:SetSize(230, 76)
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", function(self)
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        saveHUDPosition(self)
    end)
    frame:SetScript("OnMouseUp", function(self, mouseButton)
        if mouseButton == "RightButton" then
            addon.OpenUI()
        end
    end)

    local saved = addon.db.ui and addon.db.ui.hudPoint
    if type(saved) == "table" and saved.point then
        frame:SetPoint(saved.point, UIParent, saved.point, saved.x or 0, saved.y or 0)
    else
        frame:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 40, -140)
    end

    local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    title:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -12)
    title:SetText("TradeBroker")
    title:SetTextColor(1, 0.82, 0.35)

    hud.dot = frame:CreateTexture(nil, "OVERLAY")
    hud.dot:SetSize(8, 8)
    hud.dot:SetPoint("LEFT", title, "RIGHT", 8, 0)
    hud.dot:SetColorTexture(0.4, 0.9, 0.4, 1)

    hud.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hud.status:SetPoint("LEFT", hud.dot, "RIGHT", 6, 0)

    hud.today = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hud.today:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -30)

    hud.tips = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hud.tips:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -46)

    hud.last = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hud.last:SetPoint("TOPLEFT", frame, "TOPLEFT", 16, -62)
    hud.last:SetTextColor(0.7, 0.68, 0.62)

    hud.frame = frame
    return frame
end

function addon.RefreshHUD()
    if not addon.db then
        return
    end
    if not addon.db.hud then
        if hud.frame then
            hud.frame:Hide()
        end
        return
    end
    local frame = ensureHUD()
    frame:Show()

    if addon.db.enabled then
        hud.dot:SetColorTexture(0.4, 0.9, 0.4, 1)
        hud.status:SetText(addon.db.dryRun and L.uiHudDutyDry or L.uiHudDutyLive)
    else
        hud.dot:SetColorTexture(0.8, 0.35, 0.3, 1)
        hud.status:SetText(L.uiHudDutyOff)
    end

    addon.ResetDaily()
    local stats = addon.db.stats
    hud.today:SetText(L.uiHudToday:format(stats.dayContacts or 0, addon.db.limits.perDay or 200))
    hud.tips:SetText(L.uiHudTips:format(addon.MoneyString(stats.tips or 0)))
    local last = addon.hudLastService or L.uiHudNone
    if #last > 32 then
        last = last:sub(1, 29) .. "..."
    end
    hud.last:SetText(L.uiHudLast:format(last))
end

function addon.ToggleHUD(value)
    if type(value) ~= "boolean" then
        value = not addon.db.hud
    end
    addon.db.hud = value
    addon.Print(value and L.uiHudOn or L.uiHudOff)
    addon.RefreshHUD()
end
