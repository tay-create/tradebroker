-- Configuration panel for TradeBroker.
--
-- The panel writes exactly the same TradeBrokerDB fields as the slash
-- commands, so /tb and the UI never disagree. Widgets are created lazily on
-- the first open and each tab is built once; a small refresher updates the
-- dynamic text (channel, counters, lists) when the tab is shown again.
local addonName, addon = ...

local L = addon.L

local WIDTH, HEIGHT = 660, 470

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

local tabOrder = { "general", "services", "messages", "sound", "channels", "limits", "stats" }

local updateStatus

local tabTitleKeys = {
    general = "uiTabGeneral",
    services = "uiTabServices",
    messages = "uiTabMessages",
    sound = "uiTabSound",
    channels = "uiTabChannels",
    limits = "uiTabLimits",
    stats = "uiTabStats",
}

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

local function makePanel(parent, name)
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
        frame:SetBackdropColor(0.04, 0.04, 0.05, 0.94)
        frame:SetBackdropBorderColor(0.72, 0.52, 0.25, 0.95)
    end
    return frame
end

local function makeDivider(parent, x, y, width)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetSize(width or 100, 1)
    line:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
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

local function editBox(parent, x, y, width, get, set)
    local box = create("EditBox", parent, "InputBoxTemplate")
    box:SetSize(width or 200, 22)
    box:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    box:SetAutoFocus(false)
    box:SetText(get() or "")
    box:SetScript("OnEnterPressed", function(self)
        local text = self:GetText() or ""
        if not isSecret(text) then
            set(text)
        end
        self:ClearFocus()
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
    s:SetValue(get())
    local text = _G[name .. "Text"]
    if text then
        text:SetText(format(get()))
    end
    local low = _G[name .. "Low"]
    if low then
        low:SetText(tostring(minimum))
    end
    local high = _G[name .. "High"]
    if high then
        high:SetText(tostring(maximum))
    end
    s:SetScript("OnValueChanged", function(self, value)
        value = math.floor((tonumber(value) or minimum) / step + 0.5) * step
        if text then
            text:SetText(format(value))
        end
        if self.updating then
            return
        end
        set(value)
    end)
    s.valueText = text
    s.format = format
    s.refresh = function()
        s.updating = true
        s:SetValue(get())
        s.updating = false
        if text then
            text:SetText(format(get()))
        end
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
    panel:SetPoint("TOPLEFT", ui.content, "TOPLEFT", 14, -14)
    panel:SetPoint("BOTTOMRIGHT", ui.content, "BOTTOMRIGHT", -14, 14)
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
    local boxes = {}

    local function row(text, get, set)
        boxes[#boxes + 1] = checkbox(parent, text, get, set, 18, y, 420)
        y = y - 32
    end

    row(L.uiDuty, function() return addon.db.enabled end, function(value)
        addon.db.enabled = value
        addon.RefreshChannels()
        updateStatus()
    end)
    row(L.uiDry, function() return addon.db.dryRun end, function(value)
        addon.db.dryRun = value
        updateStatus()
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

    y = y - 8
    makeDivider(parent, 18, y, 560)
    y = y - 24
    label(parent, L.uiDefaultPrice, "GameFontNormal", 18, y)
    local price = editBox(parent, 160, y + 4, 180, function()
        return addon.db.price or ""
    end, function(text)
        addon.db.price = text ~= "" and text or L.priceDefault
    end)
    button(parent, L.uiReset, function()
        addon.db.price = L.priceDefault
        price:SetText(addon.db.price)
    end, 350, y, 90)

    return function()
        for index, box in ipairs(boxes) do
            local values = {
                addon.db.enabled, addon.db.dryRun, addon.db.invite,
                addon.db.skipIfGrouped, addon.db.tipThanks,
            }
            if box.SetChecked then
                box:SetChecked(values[index] and true or false)
            end
        end
        updateStatus()
    end
end

-- Services --------------------------------------------------------------------

builders.services = function(parent)
    label(parent, L.uiServicesHint, "GameFontHighlightSmall", 18, -14, 540)

    local scroll = create("ScrollFrame", parent, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", parent, "TOPLEFT", 12, -40)
    scroll:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -38, 12)

    local content = create("Frame", nil)
    content:SetWidth(540)
    content:SetHeight(#addon.services * 28 + 12)
    scroll:SetScrollChild(content)

    local y = -6
    for _, service in ipairs(addon.services) do
        local row = create("Frame", content)
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 6, y)
        row:SetSize(520, 26)

        local box = checkbox(row, addon.ServiceName(service) .. "  |cff7f7f7f(" .. service.id .. ")|r",
            function()
                return addon.IsServiceEnabled(service)
            end,
            function(value)
                addon.ServiceSettings(service.id).enabled = value and nil or false
            end, 0, 1, 300)

        editBox(row, 350, 2, 90, function()
            local settings = addon.ServiceSettings(service.id)
            return settings.price or ""
        end, function(text)
            local settings = addon.ServiceSettings(service.id)
            settings.price = text ~= "" and text or nil
        end)

        y = y - 28
    end

    return function() end
end

-- Messages --------------------------------------------------------------------

builders.messages = function(parent)
    label(parent, L.uiOfferMessage, "GameFontNormal", 18, -16)
    local offer = editBox(parent, 18, -36, 560, function()
        return addon.db.message or ""
    end, function(text)
        addon.db.message = text
    end)

    label(parent, L.uiThanksMessage, "GameFontNormal", 18, -74)
    local thanks = editBox(parent, 18, -94, 560, function()
        return addon.db.thanksMessage or ""
    end, function(text)
        addon.db.thanksMessage = text
    end)

    button(parent, L.uiRestore, function()
        addon.db.message = ""
        addon.db.thanksMessage = L.thanksDefault
        offer:SetText("")
        thanks:SetText(L.thanksDefault)
    end, 18, -128, 150)

    label(parent, L.uiVarsHint, "GameFontHighlightSmall", 18, -164, 560)

    makeDivider(parent, 18, -188, 560)
    label(parent, L.uiPreview, "GameFontNormal", 18, -204)
    local preview = label(parent, "", "GameFontHighlightSmall", 18, -224, 560)
    preview:SetJustifyV("TOP")

    local function refreshPreview()
        local service = addon.servicesByID.mage_water or addon.services[1]
        local short = L.uiPreviewName or "Customer"
        local offerText = addon.BuildMessage(service, short)
        local thanksText = addon.BuildThanksMessage(short, service, 50000)
        preview:SetText(offerText .. "\n" .. thanksText)
    end

    return function()
        offer:SetText(addon.db.message or "")
        thanks:SetText(addon.db.thanksMessage or "")
        refreshPreview()
    end
end

-- Sound -----------------------------------------------------------------------

builders.sound = function(parent)
    checkbox(parent, L.uiSoundEnabled, function()
        return addon.db.sound.enabled
    end, function(value)
        addon.db.sound.enabled = value
    end, 18, -16, 400)

    label(parent, L.uiSoundPreset, "GameFontNormal", 18, -52)
    local options = {}
    for _, preset in ipairs(addon.soundPresetOrder) do
        options[#options + 1] = { value = preset, label = preset }
    end
    local custom
    local preset = dropdown(parent, 18, -72, 140, options, function()
        return addon.SoundPresetName()
    end, function(value)
        addon.db.sound.preset = value
        addon.db.sound.file = ""
        if custom then
            custom:SetText("")
        end
    end)

    label(parent, L.uiSoundVolume, "GameFontNormal", 200, -52)
    local volume = slider(parent, 200, -76, 220, 0, 100, 10, function()
        return addon.SoundVolume()
    end, function(value)
        addon.db.sound.volume = value
    end, function(value)
        return ("%d%%"):format(value)
    end)

    button(parent, L.uiSoundTest, function()
        if addon.SoundVolume() == 0 then
            addon.Print(L.soundMuted)
        elseif addon.PlayAlert(true) then
            addon.Print(L.soundTest:format(addon.SoundPresetName(), addon.SoundVolume(), addon.SoundDetail()))
        else
            addon.Print(L.soundUnavailable)
        end
    end, 18, -122, 140)

    label(parent, L.uiSoundCustom, "GameFontNormal", 18, -162)
    custom = editBox(parent, 18, -182, 420, function()
        return addon.db.sound.file or ""
    end, function(text)
        addon.db.sound.file = text
    end)
    button(parent, L.uiSoundClear, function()
        addon.db.sound.file = ""
        custom:SetText("")
    end, 448, -182, 80)

    return function()
        if preset.refresh then preset.refresh() end
        if volume.refresh then volume.refresh() end
        custom:SetText(addon.db.sound.file or "")
    end
end

-- Channels --------------------------------------------------------------------

builders.channels = function(parent)
    label(parent, L.uiChannelsList, "GameFontNormal", 18, -16)
    local list = create("Frame", parent)
    list:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, -38)
    list:SetSize(560, 190)

    label(parent, L.uiChannelsForced, "GameFontNormal", 18, -240)
    local forced = editBox(parent, 18, -260, 180, function()
        return addon.db.channel.forced and tostring(addon.db.channel.forced) or ""
    end, function(text)
        if text == "" then
            addon.db.channel.forced = nil
        else
            addon.db.channel.forced = tonumber(text) or text
        end
        addon.RefreshChannels()
        updateStatus()
    end)

    button(parent, L.uiChannelsRedetect, function()
        addon.RefreshChannels()
        if ui.refreshers.channels then ui.refreshers.channels() end
        updateStatus()
    end, 210, -260, 140)
    button(parent, L.uiChannelsAuto, function()
        addon.db.channel.forced = nil
        forced:SetText("")
        addon.RefreshChannels()
        if ui.refreshers.channels then ui.refreshers.channels() end
        updateStatus()
    end, 358, -260, 140)

    return function()
        addon.RefreshChannels()
        clearLines(list)
        local channels = addon.joinedChannels or {}
        if #channels == 0 then
            addLine(list, L.uiChannelsNone, -4)
            return
        end
        for index, channel in ipairs(channels) do
            local suffix = channel.trade and ("|cff40c040" .. L.uiChannelsTrade .. "|r") or ""
            addLine(list, ("%d - %s%s"):format(tonumber(channel.id) or 0, channel.name, suffix), -4 - (index - 1) * 18)
        end
    end
end

-- Limits ----------------------------------------------------------------------

builders.limits = function(parent)
    local function numericRow(text, x, y, get, set, width)
        label(parent, text, "GameFontNormal", x, y)
        local box
        box = editBox(parent, x, y - 20, width or 90, function()
            return tostring(get())
        end, function(value)
            local number = tonumber(value)
            if number and number > 0 then
                set(math.floor(number))
            else
                box:SetText(tostring(get()))
            end
        end)
        return box
    end

    numericRow(L.uiLimitsPerPlayer, 18, -16, function()
        return addon.db.limits.perPlayerMinutes
    end, function(value)
        addon.db.limits.perPlayerMinutes = value
    end)
    numericRow(L.uiLimitsPerMinute, 150, -16, function()
        return addon.db.limits.perMinute
    end, function(value)
        addon.db.limits.perMinute = value
    end)
    numericRow(L.uiLimitsPerDay, 282, -16, function()
        return addon.db.limits.perDay
    end, function(value)
        addon.db.limits.perDay = value
    end)

    makeDivider(parent, 18, -92, 560)
    label(parent, L.uiBlacklist, "GameFontNormal", 18, -108)

    local blacklist = create("Frame", parent)
    blacklist:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, -130)
    blacklist:SetSize(560, 120)

    local name = editBox(parent, 18, -262, 180, function()
        return ""
    end, function() end)

    button(parent, L.uiBlacklistAdd, function()
        local text = name:GetText()
        if text and text ~= "" then
            addon.BlacklistAdd(text)
            name:SetText("")
            if ui.refreshers.limits then ui.refreshers.limits() end
        end
    end, 210, -262, 100)
    button(parent, L.uiBlacklistRemove, function()
        local text = name:GetText()
        if text and text ~= "" then
            addon.BlacklistRemove(text)
            name:SetText("")
            if ui.refreshers.limits then ui.refreshers.limits() end
        end
    end, 318, -262, 100)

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
    local lines = {}
    local y = -18
    local function row(key)
        label(parent, L[key], "GameFontNormal", 18, y)
        lines[key] = label(parent, "", "GameFontHighlight", 220, y)
        y = y - 26
    end

    row("uiStatsContacts")
    row("uiStatsAccepted")
    row("uiStatsTrades")
    row("uiStatsTips")
    row("uiStatsToday")

    makeDivider(parent, 18, y - 6, 560)
    label(parent, L.uiStatsTop, "GameFontNormal", 18, y - 24)
    local top = create("Frame", parent)
    top:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, y - 46)
    top:SetSize(560, 160)

    return function()
        addon.ResetDaily()
        local stats = addon.db.stats
        lines.uiStatsContacts:SetText(tostring(stats.contacts or 0))
        lines.uiStatsAccepted:SetText(tostring(stats.accepted or 0))
        lines.uiStatsTrades:SetText(tostring(stats.trades or 0))
        lines.uiStatsTips:SetText(("%s (%d)"):format(addon.MoneyString(stats.tips or 0), stats.tipCount or 0))
        lines.uiStatsToday:SetText(tostring(stats.dayContacts or 0))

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
        for index = 1, math.min(#sorted, 6) do
            local service = addon.servicesByID[sorted[index].id]
            local name = service and addon.ServiceName(service) or sorted[index].id
            addLine(top, ("%s: %d"):format(name, sorted[index].count), -4 - (index - 1) * 18)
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
    local frame = makePanel(UIParent, "TradeBrokerFrame")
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

    makeDivider(frame, 20, -44, WIDTH - 40)

    for index, key in ipairs(tabOrder) do
        local btn = CreateFrame("Button", nil, frame)
        btn:SetSize(120, 26)
        btn:SetPoint("TOPLEFT", frame, "TOPLEFT", 28, -62 - (index - 1) * 30)

        local text = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", btn, "LEFT", 10, 0)
        text:SetText(L[tabTitleKeys[key]])
        text:SetTextColor(0.85, 0.82, 0.75)

        local marker = btn:CreateTexture(nil, "OVERLAY")
        marker:SetSize(3, 18)
        marker:SetPoint("LEFT", btn, "LEFT", -8, 0)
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

    ui.content = makePanel(frame)
    ui.content:SetPoint("TOPLEFT", frame, "TOPLEFT", 158, -56)
    ui.content:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -14, 34)

    ui.status = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    ui.status:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 26, 16)
    ui.status:SetTextColor(0.8, 0.78, 0.7)

    frame:SetScript("OnShow", function()
        updateStatus()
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
end
