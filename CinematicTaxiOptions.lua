----------------------------------------------------------------------
-- CinematicTaxi Options GUI v3.5.0
-- Full settings panel: /ctaxi options
----------------------------------------------------------------------
local optionsFrame = nil
local allElements = {}  -- everything that needs Refresh()

local function GetCT()
    return _G.CinematicTaxi_CT
end

local function GetBar()
    if not CinematicTaxiDB then return {} end
    if not CinematicTaxiDB.bar then CinematicTaxiDB.bar = {} end
    return CinematicTaxiDB.bar
end

local function ApplyBar()
    local ct = GetCT()
    if ct and ct.ApplyBarCustom then ct.ApplyBarCustom() end
end

----------------------------------------------------------------------
-- WIDGET BUILDERS
----------------------------------------------------------------------

local function AddSection(parent, title, anchorTo, yOff)
    local h = parent:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    if anchorTo then
        h:SetPoint("TOPLEFT", anchorTo, "BOTTOMLEFT", 0, yOff or -22)
    else
        h:SetPoint("TOPLEFT", 10, -10)
    end
    h:SetText(title)
    h:SetTextColor(1, 0.82, 0)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -2)
    line:SetSize(550, 1)
    line:SetColorTexture(0.5, 0.45, 0.3, 0.6)
    return h
end

local function AddCheckbox(parent, label, anchor, xOff, yOff, getVal, setVal)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", xOff or 0, yOff or -6)
    local txt = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    txt:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    txt:SetText(label)
    cb:SetScript("OnClick", function(self)
        setVal(self:GetChecked() and true or false)
    end)
    cb.Refresh = function(self) self:SetChecked(getVal() and true or false) end
    table.insert(allElements, cb)
    return cb
end

local function AddSlider(parent, label, anchor, xOff, yOff, lo, hi, step, getVal, setVal)
    local wrap = CreateFrame("Frame", nil, parent)
    wrap:SetSize(260, 50)
    wrap:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", xOff or 0, yOff or -10)

    local lbl = wrap:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lbl:SetPoint("TOPLEFT", 0, 0)

    local valStr = wrap:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    valStr:SetPoint("LEFT", lbl, "RIGHT", 6, 0)
    valStr:SetTextColor(0.6, 0.8, 1)

    local sl = CreateFrame("Slider", nil, wrap, "OptionsSliderTemplate")
    sl:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -6)
    sl:SetSize(240, 16)
    sl:SetMinMaxValues(lo, hi)
    sl:SetValueStep(step)
    sl:SetObeyStepOnDrag(true)

    -- Override the template's min/max text
    if sl.Low then sl.Low:SetText(lo) end
    if sl.High then sl.High:SetText(hi) end
    -- Some Classic templates use Text instead
    if sl.Text then sl.Text:SetText("") end

    local function fmt(v)
        if step < 1 then return string.format("%.2f", v) else return tostring(math.floor(v)) end
    end

    sl:SetScript("OnValueChanged", function(self, v)
        v = math.floor(v / step + 0.5) * step
        valStr:SetText(fmt(v))
        lbl:SetText(label)
        setVal(v)
    end)

    wrap.Refresh = function(self)
        local v = getVal()
        sl:SetValue(v)
        lbl:SetText(label)
        valStr:SetText(fmt(v))
    end

    table.insert(allElements, wrap)
    return wrap
end

-- Shared polling frame for color picker live updates
-- Classic Era's ColorPickerFrame.func is unreliable, so we poll
-- GetColorRGB() every frame while the picker is open.
local cpPollFrame = CreateFrame("Frame")
cpPollFrame:Hide()
local cpPollCallback = nil
local cpPollLastR, cpPollLastG, cpPollLastB = 0, 0, 0

cpPollFrame:SetScript("OnUpdate", function()
    if not ColorPickerFrame:IsShown() then
        cpPollFrame:Hide()
        return
    end
    if not cpPollCallback then return end
    local r, g, b = ColorPickerFrame:GetColorRGB()
    -- Only fire if color actually changed (avoid spam)
    if r ~= cpPollLastR or g ~= cpPollLastG or b ~= cpPollLastB then
        cpPollLastR, cpPollLastG, cpPollLastB = r, g, b
        cpPollCallback(r, g, b)
    end
end)

local function AddColorPicker(parent, label, anchor, xOff, yOff, getR, getG, getB, setRGB)
    local wrap = CreateFrame("Frame", nil, parent)
    wrap:SetSize(200, 24)
    wrap:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", xOff or 0, yOff or -8)

    local btn = CreateFrame("Button", nil, wrap)
    btn:SetSize(24, 24)
    btn:SetPoint("LEFT", 0, 0)

    -- Border around swatch
    local border = btn:CreateTexture(nil, "BACKGROUND")
    border:SetPoint("TOPLEFT", -1, 1)
    border:SetPoint("BOTTOMRIGHT", 1, -1)
    border:SetColorTexture(0.4, 0.4, 0.4, 1)

    local swatch = btn:CreateTexture(nil, "ARTWORK")
    swatch:SetAllPoints(btn)
    btn.swatch = swatch

    local txt = wrap:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    txt:SetPoint("LEFT", btn, "RIGHT", 8, 0)
    txt:SetText(label)

    local function UpdateSwatch()
        swatch:SetColorTexture(getR(), getG(), getB(), 1)
    end

    btn:SetScript("OnClick", function()
        cpPollCallback = nil
        cpPollFrame:Hide()
        ColorPickerFrame:Hide()
        local r, g, b = getR(), getG(), getB()
        local prevR, prevG, prevB = r, g, b

        -- Live update function — called by our poller every frame
        local function ApplyColor(nr, ng, nb)
            setRGB(nr, ng, nb)
            UpdateSwatch()
            ApplyBar()
        end

        -- Forever and modern clients use swatchFunc and no longer expose
        -- SetColorRGB on the outer frame. Detect the API, not the build number.
        if ColorPickerFrame.SetupColorPickerAndShow then
            ColorPickerFrame:SetupColorPickerAndShow({
                r = r, g = g, b = b, hasOpacity = false,
                swatchFunc = function()
                    ApplyColor(ColorPickerFrame:GetColorRGB())
                end,
                cancelFunc = function()
                    ApplyColor(prevR, prevG, prevB)
                end,
            })
            return
        end

        -- Set up polling for live color updates on legacy clients
        cpPollCallback = ApplyColor
        cpPollLastR, cpPollLastG, cpPollLastB = r, g, b

        -- Still set .func/.cancelFunc for the OK/Cancel button clicks
        ColorPickerFrame.hasOpacity = false
        ColorPickerFrame.previousValues = { prevR, prevG, prevB }
        ColorPickerFrame.func = function()
            local nr, ng, nb = ColorPickerFrame:GetColorRGB()
            ApplyColor(nr, ng, nb)
        end
        ColorPickerFrame.opacityFunc = ColorPickerFrame.func
        ColorPickerFrame.cancelFunc = function(restore)
            cpPollCallback = nil  -- stop polling
            cpPollFrame:Hide()
            local prev = restore or ColorPickerFrame.previousValues
            if prev then
                setRGB(prev[1], prev[2], prev[3])
            end
            UpdateSwatch()
            ApplyBar()
        end

        ColorPickerFrame:SetColorRGB(r, g, b)
        ColorPickerFrame:Hide()
        ColorPickerFrame:Show()

        -- Start polling
        cpPollFrame:Show()
    end)

    wrap.Refresh = function(self) UpdateSwatch() end
    table.insert(allElements, wrap)
    return wrap
end

local function AddDropdown(parent, label, anchor, xOff, yOff, options, getVal, setVal)
    local wrap = CreateFrame("Frame", nil, parent)
    wrap:SetSize(280, 48)
    wrap:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", xOff or 0, yOff or -8)

    local lbl = wrap:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    lbl:SetPoint("TOPLEFT", 0, 0)
    lbl:SetText(label)

    local btn = CreateFrame("Button", nil, wrap)
    btn:SetSize(240, 22)
    btn:SetPoint("TOPLEFT", lbl, "BOTTOMLEFT", 0, -4)

    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)

    -- Border (compatible with both Classic and Retail backdrop systems)
    local bdr = CreateFrame("Frame", nil, btn, BackdropTemplateMixin and "BackdropTemplate" or nil)
    bdr:SetAllPoints()
    if bdr.SetBackdrop then
        bdr:SetBackdrop({ edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", edgeSize = 12 })
        bdr:SetBackdropBorderColor(0.4, 0.4, 0.4, 0.8)
    end

    local btnTxt = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    btnTxt:SetPoint("LEFT", 8, 0)
    btnTxt:SetJustifyH("LEFT")
    btnTxt:SetWidth(200)

    local arrow = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    arrow:SetPoint("RIGHT", -8, 0)
    arrow:SetText("\226\150\182")  -- ▶

    btn:SetScript("OnClick", function()
        local cur = getVal()
        local idx = 1
        for i, o in ipairs(options) do
            if o.value == cur then idx = i break end
        end
        local nxt = options[(idx % #options) + 1]
        setVal(nxt.value)
        btnTxt:SetText(nxt.label)
        ApplyBar()
    end)

    btn:SetScript("OnEnter", function(self)
        bg:SetColorTexture(0.2, 0.2, 0.2, 0.9)
    end)
    btn:SetScript("OnLeave", function(self)
        bg:SetColorTexture(0.12, 0.12, 0.12, 0.9)
    end)

    wrap.Refresh = function(self)
        local cur = getVal()
        for _, o in ipairs(options) do
            if o.value == cur then btnTxt:SetText(o.label) return end
        end
        btnTxt:SetText("Unknown")
    end

    table.insert(allElements, wrap)
    return wrap
end

----------------------------------------------------------------------
-- PRESET BUTTONS
----------------------------------------------------------------------
local PRESET_NAMES = {
    "Glowing Teal", "Gold Parchment", "Classic Cast Bar", "Minimal White",
    "Minimal Thin Teal", "Blood Red", "Arcane Purple", "Fel Green",
}

----------------------------------------------------------------------
-- BUILD
----------------------------------------------------------------------
local function BuildOptionsFrame()
    if optionsFrame then return optionsFrame end
    allElements = {}

    local f = CreateFrame("Frame", "CTOptionsFrame", UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(600, 700)
    f:SetPoint("CENTER")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)

    -- Title
    local title = f:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOP", 0, -6)
    title:SetText("CinematicTaxi Options")

    -- Close on ESC
    table.insert(UISpecialFrames, "CTOptionsFrame")

    -- Scroll
    local scroll = CreateFrame("ScrollFrame", "CTOptionsScroll", f, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 12, -32)
    scroll:SetPoint("BOTTOMRIGHT", -32, 50)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(540, 1600)
    scroll:SetScrollChild(content)

    -- ================================================================
    -- GENERAL
    -- ================================================================
    local sec1 = AddSection(content, "General")

    local cbEnabled = AddCheckbox(content, "Addon Enabled", sec1, 0, -8,
        function() return CinematicTaxiDB.enabled end,
        function(v)
            CinematicTaxiDB.enabled = v
            local ct = GetCT()
            if not v and ct then ct.CancelCinematic() end
        end)

    local cbStages = AddCheckbox(content, "Departure / Cruise / Arrival (Next Flight)", cbEnabled, 0, -2,
        function() return CinematicTaxiDB.flightStages end,
        function(v) CinematicTaxiDB.flightStages = v end)

    local cbJourney = AddDropdown(content, "Flight Display Style", cbStages, 0, -6,
        {{value="classic",label="Classic - Simple Timer"},
         {value="illustrated",label="Illustrated - Animated Zone Art"}},
        function() return CinematicTaxiDB.journeyArt and "illustrated" or "classic" end,
        function(v)
            local ct=GetCT()
            if ct and ct.SetArtStyle then ct.SetArtStyle(v)
            else CinematicTaxiDB.journeyArt=(v=="illustrated") end
        end)

    local cbFade = AddCheckbox(content, "Fade Transitions Between Scenes", cbJourney, 0, -2,
        function() return CinematicTaxiDB.fadeEnabled end,
        function(v) CinematicTaxiDB.fadeEnabled = v end)

    local cbVig = AddCheckbox(content, "Vignette (Edge Darkening)", cbFade, 0, -2,
        function() return CinematicTaxiDB.vignette end,
        function(v) CinematicTaxiDB.vignette = v end)

    local cbHUD = AddCheckbox(content, "Show Flight HUD (Destination + Timer)", cbVig, 0, -2,
        function() return CinematicTaxiDB.hudEnabled end,
        function(v) CinematicTaxiDB.hudEnabled = v end)

    local cbZoom = AddCheckbox(content, "Zoom Out on Taxi Start", cbHUD, 0, -2,
        function() return CinematicTaxiDB.zoomOut end,
        function(v) CinematicTaxiDB.zoomOut = v end)

    local cbAutoResume = AddCheckbox(content, "Auto-Resume After Camera Interaction", cbZoom, 0, -2,
        function() return CinematicTaxiDB.autoResume end,
        function(v) CinematicTaxiDB.autoResume = v end)

    local slScene = AddSlider(content, "Scene Duration (sec)", cbAutoResume, 0, -8,
        2, 30, 1,
        function() return CinematicTaxiDB.cycleDuration or 20 end,
        function(v) CinematicTaxiDB.cycleDuration = v end)

    local ddTimer = AddDropdown(content, "Timer Display Mode", slScene, 0, -8,
        {
            { label = "Bar + Number", value = "both" },
            { label = "Number Only", value = "number" },
            { label = "Bar Only", value = "bar" },
        },
        function() return CinematicTaxiDB.timerMode or "both" end,
        function(v) CinematicTaxiDB.timerMode = v end)

    -- ================================================================
    -- PROGRESS BAR
    -- ================================================================
    local sec2 = AddSection(content, "Progress Bar", ddTimer, -22)

    local slBarScale = AddSlider(content, "Bar Scale", sec2, 0, -10,
        50, 200, 5,
        function() return GetBar().scale or 100 end,
        function(v) GetBar().scale = v; ApplyBar() end)

    local slBarA = AddSlider(content, "Overall Opacity", slBarScale, 0, -8,
        0, 1, 0.05,
        function() return GetBar().barAlpha or 1.0 end,
        function(v) GetBar().barAlpha = v; ApplyBar() end)

    -- Fill
    local cpFill = AddColorPicker(content, "Fill Color", slBarA, 0, -10,
        function() return GetBar().fillR or 0.1 end,
        function() return GetBar().fillG or 0.7 end,
        function() return GetBar().fillB or 0.8 end,
        function(r, g, b)
            local bar = GetBar()
            bar.fillR, bar.fillG, bar.fillB = r, g, b
            ApplyBar()
        end)

    local slFillA = AddSlider(content, "Fill Opacity", cpFill, 0, -6,
        0, 1, 0.05,
        function() return GetBar().fillA or 1.0 end,
        function(v) GetBar().fillA = v; ApplyBar() end)

    local ddTex = AddDropdown(content, "Fill Texture", slFillA, 0, -6,
        {
            { label = "Blizzard Status Bar", value = "Interface\\TargetingFrame\\UI-StatusBar" },
            { label = "Blizzard Raid Bar", value = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
            { label = "Blizzard Rock", value = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
            { label = "Blizzard Party", value = "Interface\\TARGETINGFRAME\\UI-TargetingFrame-BarFill" },
            { label = "Solid Color (no texture)", value = "" },
        },
        function() return GetBar().fillTexture or "" end,
        function(v) GetBar().fillTexture = v; ApplyBar() end)

    -- Background
    local cpBg = AddColorPicker(content, "Background Color", ddTex, 0, -10,
        function() return GetBar().bgR or 0.02 end,
        function() return GetBar().bgG or 0.1 end,
        function() return GetBar().bgB or 0.12 end,
        function(r, g, b)
            local bar = GetBar()
            bar.bgR, bar.bgG, bar.bgB = r, g, b
            ApplyBar()
        end)

    local slBgA = AddSlider(content, "Background Opacity", cpBg, 0, -6,
        0, 1, 0.05,
        function() return GetBar().bgA or 0.7 end,
        function(v) GetBar().bgA = v; ApplyBar() end)

    -- ================================================================
    -- SPARK
    -- ================================================================
    local sec3 = AddSection(content, "Spark / Glow", slBgA, -22)

    local cbSpark = AddCheckbox(content, "Show Spark at Bar Edge", sec3, 0, -8,
        function() return GetBar().sparkEnabled end,
        function(v) GetBar().sparkEnabled = v; ApplyBar() end)

    local cpSpark = AddColorPicker(content, "Spark Color", cbSpark, 0, -6,
        function() return GetBar().sparkR or 0.3 end,
        function() return GetBar().sparkG or 0.9 end,
        function() return GetBar().sparkB or 1.0 end,
        function(r, g, b)
            local bar = GetBar()
            bar.sparkR, bar.sparkG, bar.sparkB = r, g, b
            ApplyBar()
        end)

    -- ================================================================
    -- BORDER
    -- ================================================================
    local sec4 = AddSection(content, "Border", cpSpark, -22)

    local cbBorder = AddCheckbox(content, "Show Border", sec4, 0, -8,
        function() return GetBar().borderEnabled end,
        function(v) GetBar().borderEnabled = v; ApplyBar() end)

    local ddBorder = AddDropdown(content, "Border Style", cbBorder, 0, -4,
        {
            { label = "None", value = "" },
            { label = "Cast Bar Border", value = "Interface\\CastingBar\\UI-CastingBar-Border" },
            { label = "Cast Bar Small", value = "Interface\\CastingBar\\UI-CastingBar-Border-Small" },
            { label = "Tooltip Border", value = "Interface\\Tooltips\\UI-Tooltip-Border" },
        },
        function() return GetBar().borderTexture or "" end,
        function(v)
            local bar = GetBar()
            bar.borderTexture = v
            bar.borderEnabled = (v ~= "")
            -- Also refresh the border checkbox
            if cbBorder and cbBorder.Refresh then cbBorder:Refresh() end
        end)

    -- ================================================================
    -- PRESETS
    -- ================================================================
    local sec5 = AddSection(content, "Presets", ddBorder, -22)

    -- Grid of preset buttons
    local prevBtn = nil
    local rowStart = nil
    for i, name in ipairs(PRESET_NAMES) do
        local btn = CreateFrame("Button", nil, content, "UIPanelButtonTemplate")
        btn:SetSize(125, 24)
        btn:SetText(name)

        local col = (i - 1) % 4
        if col == 0 then
            if rowStart then
                btn:SetPoint("TOPLEFT", rowStart, "BOTTOMLEFT", 0, -4)
            else
                btn:SetPoint("TOPLEFT", sec5, "BOTTOMLEFT", 0, -10)
            end
            rowStart = btn
        else
            btn:SetPoint("LEFT", prevBtn, "RIGHT", 4, 0)
        end

        btn:SetScript("OnClick", function()
            local ct = GetCT()
            if ct and ct.LoadPreset then
                ct.LoadPreset(name)
                -- Refresh all GUI elements
                for _, el in ipairs(allElements) do
                    if el.Refresh then el:Refresh() end
                end
            end
        end)

        prevBtn = btn
    end

    -- Save preset row
    local saveRow = CreateFrame("Frame", nil, content)
    saveRow:SetSize(540, 30)
    saveRow:SetPoint("TOPLEFT", rowStart, "BOTTOMLEFT", 0, -14)

    local saveLbl = saveRow:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    saveLbl:SetPoint("LEFT", 0, 0)
    saveLbl:SetText("Save as preset:")

    local saveBox = CreateFrame("EditBox", nil, saveRow, "InputBoxTemplate")
    saveBox:SetSize(160, 22)
    saveBox:SetPoint("LEFT", saveLbl, "RIGHT", 8, 0)
    saveBox:SetAutoFocus(false)
    saveBox:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    saveBox:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)

    local saveBtn = CreateFrame("Button", nil, saveRow, "UIPanelButtonTemplate")
    saveBtn:SetSize(60, 24)
    saveBtn:SetPoint("LEFT", saveBox, "RIGHT", 6, 0)
    saveBtn:SetText("Save")

    local saveConfirm = saveRow:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    saveConfirm:SetPoint("LEFT", saveBtn, "RIGHT", 8, 0)
    saveConfirm:SetText("")
    saveConfirm:SetTextColor(0.2, 1, 0.2)

    saveBtn:SetScript("OnClick", function()
        local name = saveBox:GetText():trim()
        if name ~= "" then
            local ct = GetCT()
            if ct and ct.SavePreset then
                ct.SavePreset(name)
                saveBox:SetText("")
                saveBox:ClearFocus()
                saveConfirm:SetText("Saved!")
                -- Use OnUpdate fade instead of C_Timer (safer in Classic)
                local fadeTimer = CreateFrame("Frame")
                local el = 0
                fadeTimer:SetScript("OnUpdate", function(self, dt)
                    el = el + dt
                    if el > 2 then
                        saveConfirm:SetText("")
                        self:SetScript("OnUpdate", nil)
                    end
                end)
                -- Rebuild user preset buttons
                RebuildUserPresets()
            end
        end
    end)

    -- ================================================================
    -- USER PRESETS (dynamically rebuilt)
    -- ================================================================
    local userPresetContainer = CreateFrame("Frame", nil, content)
    userPresetContainer:SetSize(540, 10)
    userPresetContainer:SetPoint("TOPLEFT", saveRow, "BOTTOMLEFT", 0, -10)

    local userPresetHeader = userPresetContainer:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    userPresetHeader:SetPoint("TOPLEFT", 0, 0)
    userPresetHeader:SetText("Your Saved Presets:")
    userPresetHeader:SetTextColor(0.6, 0.8, 1)
    userPresetHeader:Hide()

    local userPresetButtons = {}

    function RebuildUserPresets()
        -- Clear old buttons
        for _, b in ipairs(userPresetButtons) do
            b:Hide()
            b:SetParent(nil)
        end
        wipe(userPresetButtons)

        local presets = CinematicTaxiDB.barPresets
        if not presets then
            userPresetHeader:Hide()
            userPresetContainer:SetHeight(10)
            return
        end

        -- Collect and sort names
        local names = {}
        for n in pairs(presets) do
            table.insert(names, n)
        end
        table.sort(names)

        if #names == 0 then
            userPresetHeader:Hide()
            userPresetContainer:SetHeight(10)
            return
        end

        userPresetHeader:Show()
        local prevRow = userPresetHeader
        for i, pname in ipairs(names) do
            local row = CreateFrame("Frame", nil, userPresetContainer)
            row:SetSize(540, 26)
            row:SetPoint("TOPLEFT", prevRow, "BOTTOMLEFT", 0, -4)

            local loadBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            loadBtn:SetSize(160, 24)
            loadBtn:SetPoint("LEFT", 0, 0)
            loadBtn:SetText(pname)
            loadBtn:SetScript("OnClick", function()
                local ct = GetCT()
                if ct and ct.LoadPreset then
                    ct.LoadPreset(pname)
                    for _, el in ipairs(allElements) do
                        if el.Refresh then el:Refresh() end
                    end
                end
            end)

            local delBtn = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
            delBtn:SetSize(60, 24)
            delBtn:SetPoint("LEFT", loadBtn, "RIGHT", 4, 0)
            delBtn:SetText("Delete")
            delBtn:SetScript("OnClick", function()
                if CinematicTaxiDB.barPresets then
                    CinematicTaxiDB.barPresets[pname] = nil
                end
                RebuildUserPresets()
            end)

            table.insert(userPresetButtons, row)
            prevRow = row
        end

        userPresetContainer:SetHeight(20 + (#names * 30))
    end

    -- Initial build
    RebuildUserPresets()

    -- ================================================================
    -- BOTTOM SAVE BUTTON (apply all + confirmation)
    -- ================================================================
    local bottomSave = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
    bottomSave:SetSize(160, 30)
    bottomSave:SetPoint("BOTTOM", f, "BOTTOM", 0, 14)
    bottomSave:SetText("Save Settings")

    local bottomConfirm = f:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    bottomConfirm:SetPoint("LEFT", bottomSave, "RIGHT", 10, 0)
    bottomConfirm:SetText("")
    bottomConfirm:SetTextColor(0.2, 1, 0.2)

    -- Reusable timer frame for save confirmation fade
    local saveFadeFrame = CreateFrame("Frame")
    saveFadeFrame:Hide()
    local saveFadeElapsed = 0

    saveFadeFrame:SetScript("OnUpdate", function(self, dt)
        saveFadeElapsed = saveFadeElapsed + dt
        if saveFadeElapsed > 2 then
            local alpha = 1 - ((saveFadeElapsed - 2) / 1)
            if alpha <= 0 then
                bottomConfirm:SetText("")
                bottomConfirm:SetAlpha(1)
                self:Hide()
            else
                bottomConfirm:SetAlpha(alpha)
            end
        end
    end)

    bottomSave:SetScript("OnClick", function()
        ApplyBar()
        bottomConfirm:SetText("Settings Saved!")
        bottomConfirm:SetAlpha(1)
        saveFadeElapsed = 0
        saveFadeFrame:Show()
    end)

    f:Hide()
    optionsFrame = f
    return f
end

----------------------------------------------------------------------
-- PUBLIC API
----------------------------------------------------------------------
local CT_GUI = {}

function CT_GUI.Refresh()
    if not optionsFrame then return end
    for _, el in ipairs(allElements) do
        if el.Refresh then el:Refresh() end
    end
end

function CT_GUI.Toggle()
    local f = BuildOptionsFrame()
    if f:IsShown() then
        f:Hide()
    else
        CT_GUI.Refresh()
        f:Show()
    end
end

_G.CinematicTaxi_GUI = CT_GUI
