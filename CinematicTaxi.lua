----------------------------------------------------------------------
-- CinematicTaxi v3.5.0
-- Cinematic AFK camera for taxi flights
-- Author: John
----------------------------------------------------------------------
-- UI HIDING STRATEGY:
-- We parent our cinematic frames to WorldFrame (not UIParent).
-- WorldFrame is the 3D world rendering frame and sits outside the
-- UIParent hierarchy. To hide the game UI we simply call
-- UIParent:Hide(). Our WorldFrame-parented overlays are unaffected.
-- This is the same technique used by AFK camera addons.
--
-- The catch: WorldFrame doesn't support SetFrameStrata, so we use
-- SetFrameLevel with high values to layer our frames on top.
----------------------------------------------------------------------

CinematicTaxiDB = CinematicTaxiDB or {}

local CT = {}
CT.version = "3.7.0-beta.1"
_G.CinematicTaxi_CT = CT  -- expose for GUI
CT.isOnTaxi = false
CT.activeCycle = false
CT.debug = false
CT.isFading = false

-- Frame references
CT.overlayParent = nil   -- container frame on WorldFrame
CT.fadeFrame = nil
CT.vignetteFrame = nil
CT.hudFrame = nil
CT.hudDestText = nil
CT.hudTimerText = nil
CT.cancelFrame = nil

-- Flight tracking
CT.flightStart = 0
CT.destination = nil
CT.origin = nil
CT.routeKey = nil
CT.knownDuration = nil
CT.totalYawApplied = 0

-- Auto-resume state
CT.isPaused = false
CT.pauseTimerId = nil
----------------------------------------------------------------------
local DEFAULTS = {
    flightStages = true,
    socialMode = "cinematic",
    socialChat = false,
    journeyLighting = "auto",
    socialAddons = {},
    socialWindows = {},
    reducedMotion = false,
    optionsTheme = "auto",
    settingsButton = false,
    journeyArt = true,
    enabled = true,
    cycleDuration = 20,
    zoomOut = true,
    zoomLevel = 15,
    restoreZoom = true,
    verticalVariation = true,
    fadeEnabled = true,
    fadeDuration = 1.2,
    fadeHoldBlack = 0.8,
    vignette = true,
    vignetteStrength = 0.6,
    hudEnabled = true,
    routeTimes = {},
    journeyRoutes = {},
    -- Timer display: "both", "number", "bar"
    timerMode = "both",
    -- Bar customization (fully customizable)
    bar = {
        -- Scale (100 = default 300x12 bar, spark 16)
        scale = 100,
        -- Fill
        fillR = 0.1, fillG = 0.7, fillB = 0.8, fillA = 1.0,
        fillTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        -- Background
        bgR = 0.02, bgG = 0.1, bgB = 0.12, bgA = 0.7,
        -- Border
        borderEnabled = false,
        borderTexture = "Interface\\CastingBar\\UI-CastingBar-Border",
        -- Spark
        sparkEnabled = true,
        sparkR = 0.3, sparkG = 0.9, sparkB = 1.0, sparkA = 1.0,
        -- Opacity
        barAlpha = 1.0,
    },
    -- Named presets saved by user
    barPresets = {},
    -- Auto-resume cinematic after manual camera interaction
    autoResume = true,
    autoResumeDelay = 5,
}

----------------------------------------------------------------------
-- UTILITY
----------------------------------------------------------------------
local function InitDB()
    if type(CinematicTaxiDB) ~= "table" then CinematicTaxiDB = {} end
    for _, key in ipairs({"bar", "barPresets", "routeTimes", "journeyRoutes", "socialAddons", "socialWindows"}) do
        if CinematicTaxiDB[key] ~= nil and type(CinematicTaxiDB[key]) ~= "table" then
            CinematicTaxiDB[key] = nil
        end
    end
    for k, v in pairs(DEFAULTS) do
        if CinematicTaxiDB[k] == nil then
            if type(v) == "table" then
                -- Deep copy nested tables so DEFAULTS isn't mutated
                CinematicTaxiDB[k] = {}
                for k2, v2 in pairs(v) do
                    CinematicTaxiDB[k][k2] = v2
                end
            else
                CinematicTaxiDB[k] = v
            end
        end
    end
    if not CinematicTaxiDB.routeTimes then
        CinematicTaxiDB.routeTimes = {}
    end
    -- Force fade timing to proven defaults (not user-configurable)
    CinematicTaxiDB.fadeDuration = 1.2
    CinematicTaxiDB.fadeHoldBlack = 0.8
    -- Migrate old width/height to scale if needed
    if CinematicTaxiDB.bar then
        if CinematicTaxiDB.bar.width and not CinematicTaxiDB.bar.scale then
            CinematicTaxiDB.bar.scale = math.floor((CinematicTaxiDB.bar.width / 300) * 100)
        end
        if not CinematicTaxiDB.bar.scale then
            CinematicTaxiDB.bar.scale = 100
        end
    end
    -- Older profiles may have only some of the newer bar settings.
    for _, key in ipairs({"bar", "barPresets", "routeTimes", "journeyRoutes", "socialAddons", "socialWindows"}) do
        if type(CinematicTaxiDB[key]) ~= "table" then
            CinematicTaxiDB[key] = {}
        end
    end
    for key, value in pairs(DEFAULTS.bar) do
        if CinematicTaxiDB.bar[key] == nil then
            CinematicTaxiDB.bar[key] = value
        end
    end
end

local function Debug(msg)
    if CT.debug then
        DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[CT]|r " .. msg)
    end
end

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage("|cff00ccff[CinematicTaxi]|r " .. msg)
end

local function FormatTime(seconds)
    seconds = math.max(math.floor(seconds), 0)
    local m = math.floor(seconds / 60)
    local s = seconds - (m * 60)
    return string.format("%d:%02d", m, s)
end

----------------------------------------------------------------------
-- OVERLAY PARENT
-- A single container frame parented to WorldFrame.
-- All cinematic visuals are children of this frame.
-- WorldFrame sits outside UIParent, so UIParent:Hide() won't
-- affect anything here.
----------------------------------------------------------------------
local function GetOverlayParent()
    if CT.overlayParent then return CT.overlayParent end

    local p = CreateFrame("Frame", "CTOverlayParent", WorldFrame)
    p:SetAllPoints(WorldFrame)
    p:SetFrameLevel(1000)
    p:Hide()
    CT.overlayParent = p
    return p
end

----------------------------------------------------------------------
-- FADE OVERLAY
----------------------------------------------------------------------
local function CreateFadeFrame()
    if CT.fadeFrame then return end
    local parent = GetOverlayParent()

    local f = CreateFrame("Frame", "CTFadeFrame", parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(1010)
    f:EnableMouse(false)

    local tex = f:CreateTexture(nil, "OVERLAY")
    tex:SetAllPoints(f)
    tex:SetColorTexture(0, 0, 0, 1)

    f:SetAlpha(0)
    CT.fadeFrame = f
end

----------------------------------------------------------------------
-- VIGNETTE
----------------------------------------------------------------------
local function CreateVignette()
    if CT.vignetteFrame then return end
    local parent = GetOverlayParent()

    local v = CreateFrame("Frame", "CTVignetteFrame", parent)
    v:SetAllPoints(parent)
    v:SetFrameLevel(1005)
    v:EnableMouse(false)

    local str = CinematicTaxiDB.vignetteStrength or 0.6
    local edgeFrac = 0.18

    -- We need to defer sizing to when the frame is actually shown
    -- because WorldFrame dimensions may not be available at creation
    v:SetScript("OnShow", function(self)
        local w = WorldFrame:GetWidth()
        local h = WorldFrame:GetHeight()
        if w == 0 or h == 0 then return end

        -- Clear old textures if resizing
        -- (only runs once effectively)
        self:SetScript("OnShow", nil)

        local left = self:CreateTexture(nil, "ARTWORK")
        left:SetPoint("TOPLEFT")
        left:SetPoint("BOTTOMLEFT")
        left:SetWidth(w * edgeFrac)
        left:SetColorTexture(0, 0, 0, 1)
        left:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, str), CreateColor(0, 0, 0, 0))

        local right = self:CreateTexture(nil, "ARTWORK")
        right:SetPoint("TOPRIGHT")
        right:SetPoint("BOTTOMRIGHT")
        right:SetWidth(w * edgeFrac)
        right:SetColorTexture(0, 0, 0, 1)
        right:SetGradient("HORIZONTAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, str))

        local top = self:CreateTexture(nil, "ARTWORK")
        top:SetPoint("TOPLEFT")
        top:SetPoint("TOPRIGHT")
        top:SetHeight(h * edgeFrac)
        top:SetColorTexture(0, 0, 0, 1)
        top:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0), CreateColor(0, 0, 0, str * 0.8))

        local bot = self:CreateTexture(nil, "ARTWORK")
        bot:SetPoint("BOTTOMLEFT")
        bot:SetPoint("BOTTOMRIGHT")
        bot:SetHeight(h * edgeFrac)
        bot:SetColorTexture(0, 0, 0, 1)
        bot:SetGradient("VERTICAL", CreateColor(0, 0, 0, str * 0.8), CreateColor(0, 0, 0, 0))
    end)

    v:SetAlpha(0)
    CT.vignetteFrame = v
end

----------------------------------------------------------------------
-- FLIGHT HUD
----------------------------------------------------------------------
local function CreateHUD()
    if CT.hudFrame then return end
    local parent = GetOverlayParent()

    local hud = CreateFrame("Frame", "CTHudFrame", parent)
    hud:SetFrameLevel(1015)
    hud:SetSize(400, 60)
    hud:SetPoint("TOPLEFT", parent, "TOPLEFT", 30, -30)
    hud:EnableMouse(false)

    local fontPath = "Fonts\\MORPHEUS.TTF"

    local dest = hud:CreateFontString(nil, "OVERLAY")
    dest:SetPoint("TOPLEFT", 0, 0)
    dest:SetFont(fontPath, 24, "OUTLINE")
    dest:SetTextColor(0.9, 0.85, 0.7, 1.0)
    dest:SetShadowColor(0, 0, 0, 0.8)
    dest:SetShadowOffset(2, -2)
    dest:SetText("")
    CT.hudDestText = dest

    -----------------------------------------------------------------
    -- PROGRESS BAR
    -----------------------------------------------------------------
    local barContainer = CreateFrame("Frame", "CTBarContainer", hud)
    barContainer:SetFrameLevel(1016)
    barContainer:SetPoint("TOPLEFT", dest, "BOTTOMLEFT", 0, -8)
    barContainer:EnableMouse(false)
    CT.barContainer = barContainer

    local barBg = barContainer:CreateTexture(nil, "BACKGROUND")
    barBg:SetAllPoints(barContainer)
    CT.barBg = barBg

    local barFill = barContainer:CreateTexture(nil, "ARTWORK")
    barFill:SetPoint("TOPLEFT", barContainer, "TOPLEFT", 1, -1)
    barFill:SetPoint("BOTTOMLEFT", barContainer, "BOTTOMLEFT", 1, 1)
    CT.barFill = barFill

    local barSpark = barContainer:CreateTexture(nil, "OVERLAY")
    barSpark:SetBlendMode("ADD")
    barSpark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    CT.barSpark = barSpark

    -- Wide flash glow behind the spark
    local barSparkGlow = barContainer:CreateTexture(nil, "OVERLAY")
    barSparkGlow:SetBlendMode("ADD")
    barSparkGlow:SetTexture("Interface\\CastingBar\\UI-CastingBar-Flash-Shining")
    CT.barSparkGlow = barSparkGlow

    -- Third layer: a second spark offset slightly for shimmer
    local barSparkShimmer = barContainer:CreateTexture(nil, "OVERLAY")
    barSparkShimmer:SetBlendMode("ADD")
    barSparkShimmer:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    CT.barSparkShimmer = barSparkShimmer

    local barBorder = barContainer:CreateTexture(nil, "OVERLAY", nil, 1)
    barBorder:Hide()
    CT.barBorder = barBorder

    -- Timer text UNDER the bar
    local timer = hud:CreateFontString(nil, "OVERLAY")
    timer:SetPoint("TOPLEFT", barContainer, "BOTTOMLEFT", 2, -4)
    timer:SetFont(fontPath, 18, "OUTLINE")
    timer:SetTextColor(0.8, 0.8, 0.75, 0.9)
    timer:SetShadowColor(0, 0, 0, 0.8)
    timer:SetShadowOffset(1, -1)
    timer:SetText("")
    CT.hudTimerText = timer

    CT.ApplyBarCustom()

    hud:SetAlpha(0)
    CT.hudFrame = hud
end

----------------------------------------------------------------------
-- BAR TEXTURE LIBRARY
-- Built-in WoW textures + SharedMedia/LSM detection
----------------------------------------------------------------------
local BAR_TEXTURES = {
    { name = "Blizzard",       path = "Interface\\TargetingFrame\\UI-StatusBar" },
    { name = "Blizzard Raid",  path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
    { name = "Blizzard Rock",  path = "Interface\\PaperDollInfoFrame\\UI-Character-Skills-Bar" },
    { name = "Blizzard Party", path = "Interface\\TARGETINGFRAME\\UI-TargetingFrame-BarFill" },
    { name = "Solid",          path = "" },  -- solid color, no texture
}

local BORDER_TEXTURES = {
    { name = "None",         path = "" },
    { name = "Cast Bar",     path = "Interface\\CastingBar\\UI-CastingBar-Border" },
    { name = "Cast Bar Small", path = "Interface\\CastingBar\\UI-CastingBar-Border-Small" },
    { name = "Tooltip",      path = "Interface\\Tooltips\\UI-Tooltip-Border" },
}

local SPARK_TEXTURES = {
    { name = "Default Spark",  path = "Interface\\CastingBar\\UI-CastingBar-Spark" },
    { name = "Flash",          path = "Interface\\CastingBar\\UI-CastingBar-Flash-Shining" },
}

-- Scan for LibSharedMedia textures from other addons
local sharedMediaScanned = false
local function ScanSharedMedia()
    if sharedMediaScanned then return end
    if LibStub and LibStub("LibSharedMedia-3.0", true) then
        local LSM = LibStub("LibSharedMedia-3.0")
        local list = LSM:HashTable("statusbar")
        if list then
            for name, path in pairs(list) do
                local found = false
                for _, t in ipairs(BAR_TEXTURES) do
                    if t.path == path then found = true break end
                end
                if not found then
                    table.insert(BAR_TEXTURES, { name = "LSM: " .. name, path = path })
                end
            end
            Debug("Found " .. (#BAR_TEXTURES - 5) .. " SharedMedia textures")
        end
    end
    sharedMediaScanned = true
end

----------------------------------------------------------------------
-- PRESET SYSTEM
----------------------------------------------------------------------
local BUILT_IN_PRESETS = {
    ["Glowing Teal"] = {
        scale = 100,
        fillR = 0.1, fillG = 0.7, fillB = 0.8, fillA = 1.0,
        fillTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        bgR = 0.02, bgG = 0.1, bgB = 0.12, bgA = 0.7,
        borderEnabled = false, borderTexture = "",
        sparkEnabled = true, sparkR = 0.3, sparkG = 0.9, sparkB = 1.0, sparkA = 1.0,
        barAlpha = 1.0,
    },
    ["Gold Parchment"] = {
        scale = 100,
        fillR = 0.9, fillG = 0.75, fillB = 0.3, fillA = 1.0,
        fillTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        bgR = 0.1, bgG = 0.08, bgB = 0.02, bgA = 0.7,
        borderEnabled = false, borderTexture = "",
        sparkEnabled = true, sparkR = 1.0, sparkG = 0.9, sparkB = 0.5, sparkA = 1.0,
        barAlpha = 1.0,
    },
    ["Classic Cast Bar"] = {
        scale = 105,
        fillR = 1.0, fillG = 0.7, fillB = 0.0, fillA = 1.0,
        fillTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        bgR = 0.0, bgG = 0.0, bgB = 0.0, bgA = 0.8,
        borderEnabled = true, borderTexture = "Interface\\CastingBar\\UI-CastingBar-Border",
        sparkEnabled = true, sparkR = 1.0, sparkG = 1.0, sparkB = 1.0, sparkA = 1.0,
        barAlpha = 1.0,
    },
    ["Minimal White"] = {
        scale = 100,
        fillR = 0.85, fillG = 0.85, fillB = 0.85, fillA = 0.9,
        fillTexture = "",
        bgR = 0.15, bgG = 0.15, bgB = 0.15, bgA = 0.5,
        borderEnabled = false, borderTexture = "",
        sparkEnabled = false, sparkR = 1, sparkG = 1, sparkB = 1, sparkA = 1,
        barAlpha = 1.0,
    },
    ["Minimal Thin Teal"] = {
        scale = 75,
        fillR = 0.0, fillG = 0.8, fillB = 0.7, fillA = 1.0,
        fillTexture = "",
        bgR = 0.0, bgG = 0.0, bgB = 0.0, bgA = 0.3,
        borderEnabled = false, borderTexture = "",
        sparkEnabled = false, sparkR = 1, sparkG = 1, sparkB = 1, sparkA = 1,
        barAlpha = 1.0,
    },
    ["Blood Red"] = {
        scale = 95,
        fillR = 0.8, fillG = 0.1, fillB = 0.1, fillA = 1.0,
        fillTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        bgR = 0.15, bgG = 0.0, bgB = 0.0, bgA = 0.7,
        borderEnabled = false, borderTexture = "",
        sparkEnabled = true, sparkR = 1.0, sparkG = 0.3, sparkB = 0.2, sparkA = 1.0,
        barAlpha = 1.0,
    },
    ["Arcane Purple"] = {
        scale = 100,
        fillR = 0.6, fillG = 0.2, fillB = 0.9, fillA = 1.0,
        fillTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        bgR = 0.08, bgG = 0.02, bgB = 0.15, bgA = 0.7,
        borderEnabled = false, borderTexture = "",
        sparkEnabled = true, sparkR = 0.8, sparkG = 0.5, sparkB = 1.0, sparkA = 1.0,
        barAlpha = 1.0,
    },
    ["Fel Green"] = {
        scale = 100,
        fillR = 0.1, fillG = 0.9, fillB = 0.2, fillA = 1.0,
        fillTexture = "Interface\\TargetingFrame\\UI-StatusBar",
        bgR = 0.02, bgG = 0.12, bgB = 0.02, bgA = 0.7,
        borderEnabled = false, borderTexture = "",
        sparkEnabled = true, sparkR = 0.3, sparkG = 1.0, sparkB = 0.4, sparkA = 1.0,
        barAlpha = 1.0,
    },
}

----------------------------------------------------------------------
-- APPLY BAR CUSTOMIZATION
-- Reads from CinematicTaxiDB.bar and applies all properties
----------------------------------------------------------------------
function CT.ApplyBarCustom()
    if not CT.barFill or not CT.barBg or not CT.barSpark or not CT.barContainer then return end
    local b = CinematicTaxiDB.bar
    if not b then return end

    -- Scale-based sizing: scale 100 = default (300x12, spark 16)
    local scale = (b.scale or 100) / 100
    local barW = math.floor(300 * scale)
    local barH = math.max(math.floor(12 * scale), 2)
    local sparkSz = math.max(math.floor(16 * scale), 8)

    -- Container is the full visual unit (border + bar together)
    CT.barContainer:SetSize(barW, barH)

    -- Border
    local hInset = 0  -- horizontal inset for bg/fill when border is active
    if b.borderEnabled and b.borderTexture and b.borderTexture ~= "" then
        CT.barBorder:SetTexture(b.borderTexture)
        CT.barBorder:ClearAllPoints()
        -- Stretch the border art beyond the container; simultaneously inset
        -- bg/fill so they sit inside the visible border frame.
        local stretchX = math.floor(barW * 0.15)
        local stretchY = math.max(math.floor(barH * 2.5), 20)
        CT.barBorder:SetPoint("TOPLEFT", CT.barContainer, "TOPLEFT", -stretchX, stretchY)
        CT.barBorder:SetPoint("BOTTOMRIGHT", CT.barContainer, "BOTTOMRIGHT", stretchX, -stretchY)
        CT.barBorder:Show()
        -- Inset bg/fill to sit inside the visible border endcaps
        hInset = math.max(math.floor(barW * 0.015), 2)
    else
        CT.barBorder:Hide()
    end

    -- Background
    CT.barBg:ClearAllPoints()
    CT.barBg:SetPoint("TOPLEFT", CT.barContainer, "TOPLEFT", hInset, 0)
    CT.barBg:SetPoint("BOTTOMRIGHT", CT.barContainer, "BOTTOMRIGHT", -hInset, 0)
    CT.barBg:SetColorTexture(b.bgR or 0, b.bgG or 0, b.bgB or 0, b.bgA or 0.6)

    -- Fill — inset 1px from bg edges
    CT.barFill:ClearAllPoints()
    CT.barFill:SetPoint("TOPLEFT", CT.barBg, "TOPLEFT", 1, -1)
    CT.barFill:SetPoint("BOTTOMLEFT", CT.barBg, "BOTTOMLEFT", 1, 1)

    -- Apply fill color/texture
    if b.fillTexture and b.fillTexture ~= "" then
        CT.barFill:SetTexture(b.fillTexture)
        CT.barFill:SetVertexColor(b.fillR or 1, b.fillG or 1, b.fillB or 1, b.fillA or 1)
    else
        CT.barFill:SetTexture(nil)
        CT.barFill:SetColorTexture(b.fillR or 1, b.fillG or 1, b.fillB or 1, b.fillA or 1)
    end

    -- Spark + glow + shimmer
    if b.sparkEnabled then
        CT.barSpark:Show()
        CT.barSpark:SetWidth(sparkSz)
        CT.barSpark:SetVertexColor(b.sparkR or 1, b.sparkG or 1, b.sparkB or 1, b.sparkA or 1)
        -- Anchor spark to fill edge once — it auto-follows as fill width changes
        CT.barSpark:ClearAllPoints()
        CT.barSpark:SetPoint("TOP", CT.barFill, "TOPRIGHT", 0, 6)
        CT.barSpark:SetPoint("BOTTOM", CT.barFill, "BOTTOMRIGHT", 0, -6)
        -- Flash glow: anchored once, wider
        if CT.barSparkGlow then
            CT.barSparkGlow:Show()
            CT.barSparkGlow:SetWidth(sparkSz * 4)
            CT.barSparkGlow:SetVertexColor(b.sparkR or 1, b.sparkG or 1, b.sparkB or 1, 0.6)
            CT.barSparkGlow:ClearAllPoints()
            CT.barSparkGlow:SetPoint("TOP", CT.barFill, "TOPRIGHT", 0, 14)
            CT.barSparkGlow:SetPoint("BOTTOM", CT.barFill, "BOTTOMRIGHT", 0, -14)
        end
        -- Shimmer: anchored per-frame in UpdateHUD (jitters horizontally)
        if CT.barSparkShimmer then
            CT.barSparkShimmer:Show()
            CT.barSparkShimmer:SetWidth(sparkSz * 1.5)
            CT.barSparkShimmer:SetVertexColor(1, 1, 1, 0.5)
        end
    else
        CT.barSpark:Hide()
        if CT.barSparkGlow then CT.barSparkGlow:Hide() end
        if CT.barSparkShimmer then CT.barSparkShimmer:Hide() end
    end

    -- Overall alpha
    CT.barContainer:SetAlpha(b.barAlpha or 1.0)
end

-- Load a preset into current bar settings
function CT.LoadPreset(presetName)
    local preset = BUILT_IN_PRESETS[presetName]
    if not preset then
        preset = CinematicTaxiDB.barPresets and CinematicTaxiDB.barPresets[presetName]
    end
    if not preset then
        Print("Preset not found: " .. presetName)
        return false
    end
    -- Deep copy preset into bar settings
    CinematicTaxiDB.bar = {}
    for k, v in pairs(preset) do
        CinematicTaxiDB.bar[k] = v
    end
    CT.ApplyBarCustom()
    Print("Loaded preset: |cffffff00" .. presetName .. "|r")
    return true
end

-- Save current bar settings as a named preset
function CT.SavePreset(presetName)
    if not CinematicTaxiDB.barPresets then
        CinematicTaxiDB.barPresets = {}
    end
    CinematicTaxiDB.barPresets[presetName] = {}
    for k, v in pairs(CinematicTaxiDB.bar) do
        CinematicTaxiDB.barPresets[presetName][k] = v
    end
    Print("Saved preset: |cffffff00" .. presetName .. "|r")
end

----------------------------------------------------------------------
-- UPDATE HUD
----------------------------------------------------------------------
-- Cache to avoid redundant per-frame API calls
local hudLastFillWidth = -1
local hudLastPulseState = 0  -- 0=normal, 1=pulsing
local hudTimerAnchoredToBar = nil  -- tracks current anchor

local function UpdateHUD()
    if not CT.hudFrame or not CT.isOnTaxi then return end

    local elapsed = GetTime() - CT.flightStart
    local mode = CinematicTaxiDB.timerMode or "both"
    local showNumber = (mode == "both" or mode == "number")
    local showBar = (mode == "both" or mode == "bar")
    local b = CinematicTaxiDB.bar or {}

    -- Progress bar
    if showBar and CT.barContainer and CT.barFill then
        CT.barContainer:Show()

        local barWidth = CT.barBg:GetWidth() - 2
        local progress = 0

        if CT.knownDuration and CT.knownDuration > 0 then
            progress = 1.0 - math.min(elapsed / CT.knownDuration, 1.0)
        else
            progress = math.min(elapsed / 600, 1.0)
        end

        local fillWidth = math.max(barWidth * progress, 1)
        -- Only update fill width when it actually changes (integer comparison)
        local fillInt = math.floor(fillWidth)
        if fillInt ~= hudLastFillWidth then
            CT.barFill:SetWidth(fillWidth)
            hudLastFillWidth = fillInt
        end

        -- Spark pulse (alpha-only, no repositioning needed — anchored to barFill)
        if CT.barSpark and CT.barSpark:IsShown() then
            local t = GetTime()
            CT.barSpark:SetAlpha(0.6 + 0.4 * math.sin(t * 4))

            if CT.barSparkGlow and CT.barSparkGlow:IsShown() then
                CT.barSparkGlow:SetAlpha(0.3 + 0.5 * math.sin(t * 2.3))
            end

            if CT.barSparkShimmer and CT.barSparkShimmer:IsShown() then
                -- Shimmer jitter needs repositioning (only 1 texture, and only x offset changes)
                local shimmerOff = math.floor(3 * math.sin(t * 7))
                CT.barSparkShimmer:ClearAllPoints()
                CT.barSparkShimmer:SetPoint("TOP", CT.barFill, "TOPRIGHT", shimmerOff, 4)
                CT.barSparkShimmer:SetPoint("BOTTOM", CT.barFill, "BOTTOMRIGHT", shimmerOff, -4)
                CT.barSparkShimmer:SetAlpha(0.2 + 0.6 * math.abs(math.sin(t * 8.7)))
            end
        end

        -- Fill color: only update when pulse state changes
        local isPulsing = false
        if CT.knownDuration then
            local remaining = CT.knownDuration - elapsed
            if remaining <= 10 and remaining > 0 then
                isPulsing = true
                local pulse = 0.7 + 0.3 * math.sin(GetTime() * 4)
                if b.fillTexture and b.fillTexture ~= "" then
                    CT.barFill:SetVertexColor(
                        (b.fillR or 0.1) * pulse,
                        (b.fillG or 0.7) * pulse,
                        (b.fillB or 0.8) * pulse,
                        b.fillA or 1.0)
                else
                    CT.barFill:SetColorTexture(
                        (b.fillR or 0.1) * pulse,
                        (b.fillG or 0.7) * pulse,
                        (b.fillB or 0.8) * pulse,
                        b.fillA or 1.0)
                end
            end
        end
        -- Reset color only on the transition frame from pulsing to normal
        local newState = isPulsing and 1 or 0
        if hudLastPulseState == 1 and newState == 0 then
            if b.fillTexture and b.fillTexture ~= "" then
                CT.barFill:SetVertexColor(b.fillR or 1, b.fillG or 1, b.fillB or 1, b.fillA or 1)
            else
                CT.barFill:SetColorTexture(b.fillR or 1, b.fillG or 1, b.fillB or 1, b.fillA or 1)
            end
        end
        hudLastPulseState = newState
    elseif CT.barContainer then
        CT.barContainer:Hide()
    end

    -- Number timer
    if showNumber and CT.hudTimerText then
        CT.hudTimerText:Show()
        -- Only reposition anchor when the anchor target changes
        local wantBarAnchor = showBar and CT.barContainer and CT.barContainer:IsShown()
        if hudTimerAnchoredToBar ~= wantBarAnchor then
            CT.hudTimerText:ClearAllPoints()
            if wantBarAnchor then
                CT.hudTimerText:SetPoint("TOPLEFT", CT.barContainer, "BOTTOMLEFT", 2, -4)
            else
                CT.hudTimerText:SetPoint("TOPLEFT", CT.hudDestText, "BOTTOMLEFT", 2, -4)
            end
            hudTimerAnchoredToBar = wantBarAnchor
        end

        if CT.knownDuration then
            local remaining = CT.knownDuration - elapsed
            if remaining < 0 then remaining = 0 end
            CT.hudTimerText:SetText(FormatTime(remaining))

            if remaining <= 10 and remaining > 0 then
                local pulse = 0.5 + 0.5 * math.sin(GetTime() * 4)
                CT.hudTimerText:SetTextColor(0.9, 0.7 + 0.2 * pulse, 0.5, 1.0)
            else
                CT.hudTimerText:SetTextColor(0.8, 0.8, 0.75, 0.9)
            end
        else
            CT.hudTimerText:SetText(FormatTime(elapsed))
        end
    elseif CT.hudTimerText then
        CT.hudTimerText:Hide()
    end
    if _G.CinematicTaxi_Journey then
        _G.CinematicTaxi_Journey.Update(CT, elapsed, showBar)
        -- The illustrated panel owns the timer anchor while enabled.
        if CinematicTaxiDB.journeyArt then hudTimerAnchoredToBar = nil end
    end
end

----------------------------------------------------------------------
-- CANCEL DETECTOR
-- Display style changes do not alter camera scenes, routes or timer settings.
function CT.SetArtStyle(style)
    if style~="classic" and style~="illustrated" then return false end
    CinematicTaxiDB.journeyArt=(style=="illustrated")
    hudTimerAnchoredToBar=nil
    local journey=_G.CinematicTaxi_Journey
    if style=="classic" and journey then
        journey.landing=nil
        if journey.frame then journey.frame:Hide() end
    end
    if CT.isOnTaxi then UpdateHUD() end
    return true
end

----------------------------------------------------------------------
-- CANCEL DETECTOR
-- Parented to WorldFrame overlay so it stays active when UIParent
-- is hidden. Catches right-click and scroll wheel.
----------------------------------------------------------------------
local function CreateCancelDetector()
    if CT.cancelFrame then return end
    local parent = GetOverlayParent()

    local f = CreateFrame("Frame", "CTCancelFrame", parent)
    f:SetAllPoints(parent)
    f:SetFrameLevel(1020)
    f:EnableMouse(true)
    f:EnableMouseWheel(true)

    f:SetScript("OnMouseDown", function(self, button)
        if button == "RightButton" and CT.isOnTaxi then
            if CinematicTaxiDB.autoResume and not CT.isPaused then
                Debug("Right-click — pausing (auto-resume in " .. (CinematicTaxiDB.autoResumeDelay or 5) .. "s)")
                CT.PauseCinematic()
            elseif not CinematicTaxiDB.autoResume then
                Debug("Right-click — cancelling")
                CT.CancelCinematic()
            end
            -- If already paused, right-click does nothing (let them look around)
        end
    end)

    f:SetScript("OnMouseWheel", function(self, delta)
        if CT.isOnTaxi then
            if CinematicTaxiDB.autoResume and not CT.isPaused then
                Debug("Scroll — pausing (auto-resume in " .. (CinematicTaxiDB.autoResumeDelay or 5) .. "s)")
                CT.PauseCinematic()
            elseif CinematicTaxiDB.autoResume and CT.isPaused then
                -- Reset the resume timer on further interaction
                CT.ResetResumeTimer()
            elseif not CinematicTaxiDB.autoResume then
                Debug("Scroll — cancelling")
                CT.CancelCinematic()
            end
        end
    end)

    CT.cancelFrame = f
end

----------------------------------------------------------------------
-- ANIMATION & TIMER ENGINE
-- We use a standalone driver frame (no parent) for OnUpdate ticks.
-- This is CRITICAL: AfterDelay() stops working when UIParent is
-- hidden because its internal AnimationGroup is on UIParent.
-- Our parentless frame always ticks, so we run both animations
-- and delayed callbacks from here.
----------------------------------------------------------------------
local animDriverFrame = CreateFrame("Frame")  -- parentless = always ticks
local activeAnimations = {}
local activeTimers = {}
local timerIdCounter = 0

-- Start/stop the driver based on whether there's work
local function UpdateDriverState()
    if #activeAnimations > 0 or #activeTimers > 0 then
        animDriverFrame:Show()
    else
        animDriverFrame:Hide()
    end
end

-- Schedule a callback after `delay` seconds (C_Timer.After replacement)
local function AfterDelay(delay, callback)
    timerIdCounter = timerIdCounter + 1
    table.insert(activeTimers, {
        id = timerIdCounter,
        remaining = delay,
        callback = callback,
    })
    UpdateDriverState()
    return timerIdCounter
end

-- Cancel a scheduled timer by ID
local function CancelTimer(id)
    for i = #activeTimers, 1, -1 do
        if activeTimers[i].id == id then
            table.remove(activeTimers, i)
            return
        end
    end
end

-- Cancel all timers
local function CancelAllTimers()
    wipe(activeTimers)
    UpdateDriverState()
end

animDriverFrame:Hide()  -- start hidden, only tick when there's work
animDriverFrame:SetScript("OnUpdate", function(self, dt)
    -- Process animations (swap-remove for O(1))
    local i = 1
    while i <= #activeAnimations do
        local anim = activeAnimations[i]
        anim.elapsed = anim.elapsed + dt
        local progress = math.min(anim.elapsed / anim.duration, 1.0)
        local smooth = progress * progress * (3 - 2 * progress)
        local newAlpha = anim.startAlpha + (anim.targetAlpha - anim.startAlpha) * smooth

        anim.frame:SetAlpha(newAlpha)

        if progress >= 1.0 then
            anim.frame:SetAlpha(anim.targetAlpha)
            if anim.targetAlpha == 0 then anim.frame:Hide() end
            local cb = anim.callback
            local n = #activeAnimations
            activeAnimations[i] = activeAnimations[n]
            activeAnimations[n] = nil
            if cb then cb() end
        else
            i = i + 1
        end
    end

    -- Process timers (swap-remove for O(1))
    local j = 1
    while j <= #activeTimers do
        local tmr = activeTimers[j]
        tmr.remaining = tmr.remaining - dt
        if tmr.remaining <= 0 then
            local cb = tmr.callback
            local n = #activeTimers
            activeTimers[j] = activeTimers[n]
            activeTimers[n] = nil
            if cb then cb() end
        else
            j = j + 1
        end
    end

    UpdateDriverState()
end)

local function AnimateAlpha(targetFrame, targetAlpha, duration, callback)
    if not targetFrame then
        if callback then callback() end
        return
    end

    -- Cancel any existing animation on this frame
    for i = #activeAnimations, 1, -1 do
        if activeAnimations[i].frame == targetFrame then
            table.remove(activeAnimations, i)
        end
    end

    targetFrame:Show()

    table.insert(activeAnimations, {
        frame = targetFrame,
        startAlpha = targetFrame:GetAlpha(),
        targetAlpha = targetAlpha,
        duration = duration,
        elapsed = 0,
        callback = callback,
    })
    UpdateDriverState()
end

----------------------------------------------------------------------
-- CAMERA CONTROL
----------------------------------------------------------------------
local function StopAllCameraMovement()
    MoveViewLeftStop()
    MoveViewRightStop()
    MoveViewUpStop()
    MoveViewDownStop()
end

-- Tracked wrapper: accumulates total yaw so we can reverse it on landing
local function TrackedFlipYaw(degrees)
    FlipCameraYaw(degrees)
    CT.totalYawApplied = (CT.totalYawApplied or 0) + degrees
end

----------------------------------------------------------------------
-- FADE TRANSITION
-- While the screen is black we run a fast camera reposition burst
-- for 0.5s using high-speed MoveView, then stop and let the scene's
-- gentler animate() take over when the fade-in reveals the new angle.
----------------------------------------------------------------------
local repositionFrame = nil
local cycleGeneration = 0

local function FadeTransition(scene, onReadyCallback, onCompleteCallback)
    local generation = cycleGeneration
    if not CinematicTaxiDB.fadeEnabled or (_G.CinematicTaxi_Social and _G.CinematicTaxi_Social.active) then
        StopAllCameraMovement()
        scene.reposition()
        -- Start animation immediately, then signal complete
        if onReadyCallback then onReadyCallback() end
        if onCompleteCallback then onCompleteCallback() end
        return
    end

    CT.isFading = true

    -- Dim HUD during fade
    if CT.hudFrame then
        AnimateAlpha(CT.hudFrame, 0.3, CinematicTaxiDB.fadeDuration * 0.5)
    end

    -- STEP 1: Fade to black
    AnimateAlpha(CT.fadeFrame, 1.0, CinematicTaxiDB.fadeDuration, function()
        if generation ~= cycleGeneration or not CT.activeCycle then return end

        -- STEP 2: Screen is fully black — reposition camera INSTANTLY
        StopAllCameraMovement()
        scene.reposition()

        -- STEP 3: Hold black briefly, then start animation WHILE STILL BLACK
        -- This way the camera is already moving smoothly when the fade-in reveals it
        AfterDelay(CinematicTaxiDB.fadeHoldBlack * 0.5, function()
            if generation ~= cycleGeneration or not CT.activeCycle then return end
            StopAllCameraMovement()

            -- Start the scene animation NOW while screen is still black
            CT.isFading = false  -- allow animate() to run
            if onReadyCallback then onReadyCallback() end

            -- Let animation run for a beat before fading in
            AfterDelay(CinematicTaxiDB.fadeHoldBlack * 0.5, function()
                if generation ~= cycleGeneration or not CT.activeCycle then return end
                -- Restore HUD
                if CT.hudFrame and CT.isOnTaxi then
                    AnimateAlpha(CT.hudFrame, 1.0, CinematicTaxiDB.fadeDuration * 0.7)
                end

                -- STEP 4: Fade in — camera is already moving
                AnimateAlpha(CT.fadeFrame, 0, CinematicTaxiDB.fadeDuration, function()
                    if onCompleteCallback then onCompleteCallback() end
                end)
            end)
        end)
    end)
end

----------------------------------------------------------------------
-- CAMERA SCENES
-- reposition(): FlipCameraYaw + zoom ONLY while black. NO PITCH.
-- animate(): horizontal movement only while visible. NO PITCH.
-- Speeds are tuned for 20-second scenes with visible movement.
----------------------------------------------------------------------
local cameraScenes = {
    -- ============ EXTREME CLOSE-UPS ============
    {
        name = "Close Front Pan",
        reposition = function()
            TrackedFlipYaw(170)
            CameraZoomIn(50)
            CameraZoomOut(3)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.04)
        end,
    },
    {
        name = "Close Side Drift",
        reposition = function()
            TrackedFlipYaw(80)
            CameraZoomIn(50)
            CameraZoomOut(3)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.03)
        end,
    },
    {
        name = "Close Orbit Right",
        reposition = function()
            TrackedFlipYaw(-40)
            CameraZoomIn(50)
            CameraZoomOut(4)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.05)
        end,
    },

    -- ============ MEDIUM SHOTS ============
    {
        name = "Medium Front Sweep",
        reposition = function()
            TrackedFlipYaw(180)
            CameraZoomIn(50)
            CameraZoomOut(8)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.04)
        end,
    },
    {
        name = "Medium Left Profile",
        reposition = function()
            TrackedFlipYaw(90)
            CameraZoomIn(50)
            CameraZoomOut(7)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.035)
        end,
    },
    {
        name = "Medium Right Profile",
        reposition = function()
            TrackedFlipYaw(-90)
            CameraZoomIn(50)
            CameraZoomOut(7)
        end,
        animate = function(elapsed, dt)
            MoveViewLeftStart(0.035)
        end,
    },
    {
        name = "Medium Quarter Right",
        reposition = function()
            TrackedFlipYaw(-45)
            CameraZoomIn(50)
            CameraZoomOut(8)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.045)
        end,
    },
    {
        name = "Medium Quarter Left",
        reposition = function()
            TrackedFlipYaw(45)
            CameraZoomIn(50)
            CameraZoomOut(8)
        end,
        animate = function(elapsed, dt)
            MoveViewLeftStart(0.045)
        end,
    },

    -- ============ WIDE SHOTS ============
    {
        name = "Wide Vista Right",
        reposition = function()
            TrackedFlipYaw(-120)
            CameraZoomIn(50)
            CameraZoomOut(22)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.03)
        end,
    },
    {
        name = "Wide Vista Left",
        reposition = function()
            TrackedFlipYaw(120)
            CameraZoomIn(50)
            CameraZoomOut(22)
        end,
        animate = function(elapsed, dt)
            MoveViewLeftStart(0.03)
        end,
    },
    {
        name = "Ultra Wide Behind",
        reposition = function()
            TrackedFlipYaw(10)
            CameraZoomIn(50)
            CameraZoomOut(28)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.02)
        end,
    },
    {
        name = "Wide Front",
        reposition = function()
            TrackedFlipYaw(180)
            CameraZoomIn(50)
            CameraZoomOut(18)
        end,
        animate = function(elapsed, dt)
            MoveViewLeftStart(0.025)
        end,
    },

    -- ============ OVER SHOULDER ============
    {
        name = "Over Shoulder Left",
        reposition = function()
            TrackedFlipYaw(25)
            CameraZoomIn(50)
            CameraZoomOut(4)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.03)
        end,
    },
    {
        name = "Over Shoulder Right",
        reposition = function()
            TrackedFlipYaw(-25)
            CameraZoomIn(50)
            CameraZoomOut(4)
        end,
        animate = function(elapsed, dt)
            MoveViewLeftStart(0.03)
        end,
    },

    -- ============ ZOOM DYNAMICS ============
    {
        name = "Push In From Wide",
        reposition = function()
            TrackedFlipYaw(150)
            CameraZoomIn(50)
            CameraZoomOut(25)
        end,
        animate = function(elapsed, dt)
            if elapsed < 16 then
                CameraZoomIn(0.25)
            end
            MoveViewRightStart(0.02)
        end,
    },
    {
        name = "Pull Back From Close",
        reposition = function()
            TrackedFlipYaw(-150)
            CameraZoomIn(50)
            CameraZoomOut(4)
        end,
        animate = function(elapsed, dt)
            if elapsed < 16 then
                CameraZoomOut(0.35)
            end
            MoveViewLeftStart(0.025)
        end,
    },
    {
        name = "Breathing Zoom",
        reposition = function()
            TrackedFlipYaw(90)
            CameraZoomIn(50)
            CameraZoomOut(10)
        end,
        animate = function(elapsed, dt)
            local breath = math.sin(elapsed * 0.25)
            if breath > 0 then CameraZoomIn(0.12) else CameraZoomOut(0.12) end
            MoveViewRightStart(0.02)
        end,
    },

    -- ============ FAST ORBITS ============
    {
        name = "Fast Wide Orbit",
        reposition = function()
            TrackedFlipYaw(110)
            CameraZoomIn(50)
            CameraZoomOut(14)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.06)
        end,
    },
    {
        name = "Fast Close Orbit",
        reposition = function()
            TrackedFlipYaw(-110)
            CameraZoomIn(50)
            CameraZoomOut(6)
        end,
        animate = function(elapsed, dt)
            MoveViewLeftStart(0.06)
        end,
    },
    {
        name = "Accelerating Orbit",
        reposition = function()
            TrackedFlipYaw(60)
            CameraZoomIn(50)
            CameraZoomOut(10)
        end,
        animate = function(elapsed, dt)
            local speed = 0.02 + elapsed * 0.003
            MoveViewRightStart(math.min(speed, 0.08))
        end,
    },
    {
        name = "Decelerating Orbit",
        reposition = function()
            TrackedFlipYaw(-60)
            CameraZoomIn(50)
            CameraZoomOut(9)
        end,
        animate = function(elapsed, dt)
            local speed = math.max(0.07 - elapsed * 0.003, 0.01)
            MoveViewLeftStart(speed)
        end,
    },

    -- ============ CINEMATIC SPECIALS ============
    {
        name = "Swoop In",
        reposition = function()
            TrackedFlipYaw(-140)
            CameraZoomIn(50)
            CameraZoomOut(25)
        end,
        animate = function(elapsed, dt)
            if elapsed < 10 then
                CameraZoomIn(0.35)
                MoveViewRightStart(0.05)
            else
                MoveViewRightStart(0.03)
            end
        end,
    },
    {
        name = "Reverse Tracking Wide",
        reposition = function()
            TrackedFlipYaw(180)
            CameraZoomIn(50)
            CameraZoomOut(12)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.04)
        end,
    },
    {
        name = "Hero Angle",
        reposition = function()
            TrackedFlipYaw(200)
            CameraZoomIn(50)
            CameraZoomOut(5)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.035)
        end,
    },
    {
        name = "Serene Wide Pan",
        reposition = function()
            TrackedFlipYaw(75)
            CameraZoomIn(50)
            CameraZoomOut(16)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.015)
        end,
    },
    {
        name = "Close Tracking",
        reposition = function()
            TrackedFlipYaw(-20)
            CameraZoomIn(50)
            CameraZoomOut(3)
        end,
        animate = function(elapsed, dt)
            MoveViewRightStart(0.035)
        end,
    },
    {
        name = "Sweeping Behind Wide",
        reposition = function()
            TrackedFlipYaw(5)
            CameraZoomIn(50)
            CameraZoomOut(20)
        end,
        animate = function(elapsed, dt)
            MoveViewLeftStart(0.04)
        end,
    },
}

local lastSceneIndex = 0
local sceneAnimateFunc = nil
local sceneStartTime = 0
local sceneAnimFrame = nil

local function NextScene()
    local idx
    repeat
        idx = math.random(1, #cameraScenes)
    until idx ~= lastSceneIndex or #cameraScenes == 1
    lastSceneIndex = idx
    return cameraScenes[idx]
end

-- Timings are estimates, never a substitute for actual landing detection.
function CT.GetFlightStage(elapsed, duration, enabled)
    if not enabled then return "cruise", nil end
    local known = type(duration) == "number" and duration > 0 and duration < math.huge
    local departureEnd = known and math.min(8, duration * 0.2) or 8
    if elapsed < departureEnd then return "departure", departureEnd end
    if known then
        local arrivalStart = duration - math.min(12, duration * 0.2)
        if elapsed >= arrivalStart then return "arrival", nil end
        return "cruise", arrivalStart
    end
    return "cruise", nil
end

local departureScene = {
    name = "Departure",
    reposition = function()
        CameraZoomIn(50)
        CameraZoomOut(14)
    end,
    animate = function() MoveViewRightStart(0.015) end,
}
local arrivalScene = {
    name = "Arrival",
    reposition = function()
        if CT.totalYawApplied ~= 0 then TrackedFlipYaw(-CT.totalYawApplied) end
        if CinematicTaxiDB.restoreZoom and CT.savedZoomDist then
            CameraZoomIn(50)
            CameraZoomOut(CT.savedZoomDist)
        end
    end,
    animate = function() end, -- Hold steady until the client confirms landing.
}

local function FlightScene()
    local stage = CT.GetFlightStage(GetTime() - CT.flightStart, CT.knownDuration, CT.stagesEnabled)
    CT.flightStage = stage
    if stage == "departure" then return departureScene end
    if stage == "arrival" then return arrivalScene end
    return NextScene()
end

local function NextSceneDelay()
    local elapsed = GetTime() - CT.flightStart
    local stage, boundary = CT.GetFlightStage(elapsed, CT.knownDuration, CT.stagesEnabled)
    if stage ~= CT.flightStage then return 0.01 end
    if stage == "arrival" then return nil end
    local delay = CinematicTaxiDB.cycleDuration
    if boundary then delay = math.min(delay, math.max(0.01, boundary - elapsed)) end
    return delay
end


local function StartSceneAnimation(scene)
    if not sceneAnimFrame then
        sceneAnimFrame = CreateFrame("Frame")
    end

    sceneAnimateFunc = scene.animate
    sceneStartTime = GetTime()

    sceneAnimFrame:SetScript("OnUpdate", function(self, dt)
        if not CT.isOnTaxi or not CT.activeCycle then
            self:SetScript("OnUpdate", nil)
            return
        end
        if CT.isFading then return end

        local elapsed = GetTime() - sceneStartTime
        sceneAnimateFunc(elapsed, dt)
    end)
end

local function StopSceneAnimation()
    if sceneAnimFrame then
        sceneAnimFrame:SetScript("OnUpdate", nil)
    end
    StopAllCameraMovement()
end

----------------------------------------------------------------------
-- CINEMATIC CYCLE
----------------------------------------------------------------------
local function RunCinematicCycle()
    if not CT.isOnTaxi or not CT.activeCycle then return end

    local generation = cycleGeneration
    local scene = FlightScene()
    Debug("Scene: " .. scene.name)

    StopSceneAnimation()

    FadeTransition(scene,
        -- onReady: animation starts while screen is still black
        function()
            if CT.isOnTaxi and CT.activeCycle and generation == cycleGeneration then
                StartSceneAnimation(scene)
            end
        end,
        -- onComplete: schedule next cycle after fade-in finishes
        function()
            if CT.isOnTaxi and CT.activeCycle and generation == cycleGeneration then
                local delay = NextSceneDelay()
                if delay then
                    AfterDelay(delay, function()
                        if generation == cycleGeneration then RunCinematicCycle() end
                    end)
                end
            end
        end
    )
end

----------------------------------------------------------------------
-- ESC KEY
----------------------------------------------------------------------
local function SetupPanicKey()
    -- UIParent-based panic key (works when UI is visible, e.g. after pause)
    local pk = CreateFrame("Frame", "CTPanicFrame", UIParent)
    pk:SetPropagateKeyboardInput(true)
    pk:SetScript("OnKeyDown", function(self, key)
        if CT.panicFrame2 then self:SetPropagateKeyboardInput(true); return end
        if key == "ESCAPE" and CT.isOnTaxi then
            if _G.CinematicTaxi_GUI and _G.CinematicTaxi_GUI.HandleEscape() then
                self:SetPropagateKeyboardInput(false); return
            end
            if _G.CinematicTaxi_Social and _G.CinematicTaxi_Social.HandleEscape() then
                self:SetPropagateKeyboardInput(true); return
            end
            self:SetPropagateKeyboardInput(false)
            CT.CancelCinematic()
            AfterDelay(0.1, function()
                self:SetPropagateKeyboardInput(true)
            end)
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)

    -- WorldFrame-based panic key (works when UIParent is hidden)
    -- Starts with keyboard DISABLED to avoid stealing input when not needed
    local pk2 = CreateFrame("Frame", "CTPanicFrame2", WorldFrame)
    pk2:SetAllPoints(WorldFrame)
    pk2:SetFrameLevel(2000)
    pk2:EnableKeyboard(false)  -- only enable during cinematic
    pk2:SetPropagateKeyboardInput(true)
    pk2:SetScript("OnKeyDown", function(self, key)
        if key == "ESCAPE" and CT.isOnTaxi then
            if _G.CinematicTaxi_GUI and _G.CinematicTaxi_GUI.HandleEscape() then
                self:SetPropagateKeyboardInput(false); return
            end
            if _G.CinematicTaxi_Social and _G.CinematicTaxi_Social.HandleEscape() then
                self:SetPropagateKeyboardInput(true); return
            end
            self:SetPropagateKeyboardInput(false)
            CT.CancelCinematic()
            AfterDelay(0.1, function()
                self:SetPropagateKeyboardInput(true)
            end)
        else
            self:SetPropagateKeyboardInput(true)
        end
    end)
    CT.panicFrame2 = pk2
end

----------------------------------------------------------------------
-- DESTINATION CAPTURE
----------------------------------------------------------------------
local function SetupTaxiHook()
    hooksecurefunc("TakeTaxiNode", function(nodeIndex)
        CT.routeInterrupted = false
        CT.destination, CT.origin = nil, nil
        CT.routeKey, CT.knownDuration = nil, nil
        local numNodes = NumTaxiNodes()
        if nodeIndex and nodeIndex >= 1 and nodeIndex <= numNodes then
            CT.destination = TaxiNodeName(nodeIndex)
            Debug("Destination: " .. (CT.destination or "?"))
        end

        for i = 1, numNodes do
            if TaxiNodeGetType(i) == "CURRENT" then
                CT.origin = TaxiNodeName(i)
                Debug("Origin: " .. (CT.origin or "?"))
                break
            end
        end

        if CT.origin and CT.destination then
            CT.routeKey = CT.origin .. "::" .. CT.destination
            CT.knownDuration = CinematicTaxiDB.routeTimes[CT.routeKey]
        end
    end)
    if TaxiRequestEarlyLanding then
        hooksecurefunc("TaxiRequestEarlyLanding", function()
            CT.routeInterrupted = true
        end)
    end
end

----------------------------------------------------------------------
-- TIMER
----------------------------------------------------------------------
local timerFrame = nil

local function StartFlightTimer()
    CT.flightStart = GetTime()
    if _G.CinematicTaxi_Journey then _G.CinematicTaxi_Journey.Start(CT) end

    if not timerFrame then
        timerFrame = CreateFrame("Frame")
    end

    timerFrame:SetScript("OnUpdate", function(self, dt)
        if not CT.isOnTaxi then
            self:SetScript("OnUpdate", nil)
            return
        end
        UpdateHUD()
    end)
end

local function StopFlightTimer(completed)
    if timerFrame then
        timerFrame:SetScript("OnUpdate", nil)
    end

    -- Cancellation and the ground preview are not completed routes.
    if completed and not CT.routeInterrupted and CT.routeKey and CT.flightStart > 0 then
        local duration = GetTime() - CT.flightStart
        if duration > 5 then
            CinematicTaxiDB.routeTimes[CT.routeKey] = math.floor(duration)
            Debug("Learned: " .. CT.routeKey .. " = " .. math.floor(duration) .. "s")
        end
    end
end

----------------------------------------------------------------------
-- CINEMATIC START / STOP
----------------------------------------------------------------------
local savedZoom = nil
local savedUIShown = nil

local function RestoreUI()
    if _G.CinematicTaxi_Social then _G.CinematicTaxi_Social.Stop() end
    if savedUIShown == true then UIParent:Show() end
    -- If it was already hidden, this addon does not own its visibility.
    savedUIShown = nil
end

local function StartCinematic()
    cycleGeneration = cycleGeneration + 1
    local generation = cycleGeneration
    CT.stagesEnabled = CinematicTaxiDB.flightStages
    CT.flightStage = nil
    savedUIShown = UIParent:IsShown()
    -- Reset yaw tracking
    CT.totalYawApplied = 0

    -- Reset HUD caches so stale state from previous flights doesn't persist
    hudLastFillWidth = -1
    hudLastPulseState = 0
    hudTimerAnchoredToBar = nil

    -- Create frames if needed
    CreateFadeFrame()
    CreateVignette()
    CreateHUD()
    CreateCancelDetector()

    -- Save zoom state
    savedZoom = tonumber(GetCVar("cameraDistanceMaxZoomFactor")) or 1.0
    CT.savedZoomDist = GetCameraZoom and GetCameraZoom() or 10

    if CinematicTaxiDB.zoomOut then
        SetCVar("cameraDistanceMaxZoomFactor", 2.6)
        CameraZoomOut(CinematicTaxiDB.zoomLevel)
    end

    -- Social mode owns only the UI properties it changes; default stays cinematic.
    local social=_G.CinematicTaxi_Social
    if not social or not social.Start(CT) then UIParent:Hide() end
    if CT.cancelFrame then
        local capture=not (social and social.active)
        CT.cancelFrame:EnableMouse(capture); CT.cancelFrame:EnableMouseWheel(capture)
    end

    -- Enable WorldFrame panic key for ESC during cinematic
    if CT.panicFrame2 then CT.panicFrame2:EnableKeyboard(true) end

    -- Show our overlay system
    CT.overlayParent:Show()

    -- Set HUD text
    if CT.hudDestText then
        CT.hudDestText:SetText(CT.destination and ("Flying to " .. CT.destination) or "Flying...")
    end
    if CT.hudTimerText then
        CT.hudTimerText:SetText(CT.knownDuration and FormatTime(CT.knownDuration) or "0:00")
        CT.hudTimerText:SetTextColor(0.8, 0.8, 0.75, 0.9)
    end

    -- Fade in vignette
    if CinematicTaxiDB.vignette and CT.vignetteFrame then
        CT.vignetteFrame:Show()
        AnimateAlpha(CT.vignetteFrame, 1.0, 2.0)
    end

    -- Fade in HUD
    if CinematicTaxiDB.hudEnabled and CT.hudFrame then
        CT.hudFrame:Show()
        AnimateAlpha(CT.hudFrame, 1.0, 1.5)
    end

    -- Ensure fade frame is visible but transparent
    CT.fadeFrame:Show()
    CT.fadeFrame:SetAlpha(0)

    -- Start flight timer
    StartFlightTimer()

    if _G.CinematicTaxi_GUI then _G.CinematicTaxi_GUI.FlightStarted() end

    -- Begin scene cycle after a short delay
    AfterDelay(2.0, function()
        if CT.isOnTaxi and not CT.isPaused and not CT.optionsHold and generation == cycleGeneration then
            CT.activeCycle = true
            local scene = FlightScene()
            StopAllCameraMovement()
            scene.reposition()
            AfterDelay(0.3, function()
                if not CT.activeCycle or generation ~= cycleGeneration then return end
                StopAllCameraMovement()
                StartSceneAnimation(scene)
            end)
            Debug("Opening: " .. scene.name)

            local delay = NextSceneDelay()
            if delay then
                AfterDelay(delay, function()
                    if generation == cycleGeneration then RunCinematicCycle() end
                end)
            end
        end
    end)
end

local function StopCinematic(completed)
    if _G.CinematicTaxi_Journey then
        _G.CinematicTaxi_Journey.Finish(completed and not CT.isPreview, CT.routeInterrupted, CT.destination)
    end
    cycleGeneration = cycleGeneration + 1
    CT.flightStage = nil
    CT.isPreview = false
    CT.isOnTaxi = false
    CT.activeCycle = false
    CT.isPaused = false
    CT.pauseTimerId = nil
    if _G.CinematicTaxi_GUI then _G.CinematicTaxi_GUI.FlightStopped() end

    StopSceneAnimation()
    StopFlightTimer(completed)

    -- Cancel all pending animations and timers
    wipe(activeAnimations)
    CancelAllTimers()

    -- Hide overlays
    if CT.overlayParent then
        CT.overlayParent:Hide()
    end

    -- RESTORE GAME UI
    RestoreUI()

    -- Disable WorldFrame panic key (stop stealing keyboard input)
    if CT.panicFrame2 then CT.panicFrame2:EnableKeyboard(false) end

    -- Restore zoom CVar
    if CinematicTaxiDB.restoreZoom and savedZoom then
        SetCVar("cameraDistanceMaxZoomFactor", savedZoom)
    end

    -- Restore camera zoom distance
    if CinematicTaxiDB.restoreZoom and CT.savedZoomDist then
        CameraZoomIn(50)
        CameraZoomOut(CT.savedZoomDist)
    end

    -- CRITICAL: Reverse all FlipCameraYaw rotation we applied
    -- This puts the camera back to its original yaw orientation
    if CT.totalYawApplied and CT.totalYawApplied ~= 0 then
        FlipCameraYaw(-CT.totalYawApplied)
    end
    CT.totalYawApplied = 0

    -- Force the camera to re-attach to character facing
    -- This is a known trick: start+stop a view movement to reset
    -- the camera's "free look" state back to "follow character"
    MoveViewRightStart(0)
    MoveViewRightStop()
    MoveViewLeftStart(0)
    MoveViewLeftStop()

    CT.isFading = false

    CT.destination = nil
    CT.origin = nil
    CT.routeKey = nil
    CT.knownDuration = nil
end

local function OnTaxiStart()
    if not CinematicTaxiDB.enabled then return end
    if InCombatLockdown() then return end
    if CT.isOnTaxi then return end
    CT.isOnTaxi = true
    CT.isPreview = false
    Debug("Taxi started")
    StartCinematic()
end

local function OnTaxiEnd()
    if not CT.isOnTaxi then return end
    Debug("Taxi ended")
    StopCinematic(true)
    Print("Camera restored.")
end

-- Control-gained can arrive before UnitOnTaxi changes (or be omitted).
-- Keep this frame outside UIParent so hiding the UI cannot stop cleanup.
local landingWatcher = CreateFrame("Frame", "CTLandingWatcher")
local landingElapsed = 0
landingWatcher:SetScript("OnUpdate", function(self, dt)
    if not CT.isOnTaxi then landingElapsed = 0; return end
    landingElapsed = landingElapsed + dt
    if landingElapsed < 0.25 then return end
    landingElapsed = 0
    if CT.isPreview then
        -- Independent deadline also covers a paused preview.
        if GetTime() - CT.flightStart >= 30 then
            StopCinematic()
            Print("Test complete.")
        end
    elseif not UnitOnTaxi("player") then
        OnTaxiEnd()
    end
end)

function CT.CancelCinematic()
    if not CT.isOnTaxi then return end
    -- Clear any pending resume timer
    if CT.pauseTimerId then
        CancelTimer(CT.pauseTimerId)
        CT.pauseTimerId = nil
    end
    CT.isPaused = false
    Print("Cinematic cancelled.")
    StopCinematic()
end

function CT.PauseCinematic()
    if not CT.isOnTaxi or CT.isPaused then return end
    CT.isPaused = true
    CT.activeCycle = false
    cycleGeneration = cycleGeneration + 1
    wipe(activeAnimations)
    CT.isFading = false
    if CT.fadeFrame then CT.fadeFrame:SetAlpha(0); CT.fadeFrame:Hide() end

    -- Stop the automated camera movement but do NOT cancel all timers
    -- (that would kill the test flight stop timer and other important timers)
    StopSceneAnimation()
    StopAllCameraMovement()

    -- Disable cancel frame mouse capture so user can rotate camera
    if CT.cancelFrame then
        CT.cancelFrame:EnableMouse(false)
        CT.cancelFrame:EnableMouseWheel(false)
    end

    -- Dim the HUD slightly to indicate paused state
    if CT.hudFrame then
        AnimateAlpha(CT.hudFrame, 0.4, 0.5)
    end

    Debug("Paused — user has camera control")

    -- Schedule auto-resume only when enabled; settings can resume explicitly.
    if not CinematicTaxiDB.autoResume then return end
    local delay = CinematicTaxiDB.autoResumeDelay or 5
    CT.pauseTimerId = AfterDelay(delay, function()
        CT.ResumeCinematic()
    end)
end

function CT.ResumeCinematic()
    if not CT.isOnTaxi or not CT.isPaused then return end
    if CT.optionsHold or (_G.CinematicTaxi_Social and _G.CinematicTaxi_Social.InputBusy()) then
        CT.ResetResumeTimer(); return
    end
    CT.isPaused = false
    CT.pauseTimerId = nil

    Debug("Resuming cinematic")

    -- Re-enable cancel frame mouse capture
    if CT.cancelFrame then
        local capture=not (_G.CinematicTaxi_Social and _G.CinematicTaxi_Social.active)
        CT.cancelFrame:EnableMouse(capture)
        CT.cancelFrame:EnableMouseWheel(capture)
    end

    -- Restore HUD brightness
    if CT.hudFrame then
        AnimateAlpha(CT.hudFrame, 1.0, 0.5)
    end

    -- Restart the cinematic cycle
    CT.activeCycle = true
    RunCinematicCycle()
end

function CT.ResetResumeTimer()
    if not CinematicTaxiDB.autoResume then return end
    -- Cancel existing resume timer and set a new one
    if CT.pauseTimerId then
        CancelTimer(CT.pauseTimerId)
    end
    local delay = CinematicTaxiDB.autoResumeDelay or 5
    CT.pauseTimerId = AfterDelay(delay, function()
        CT.ResumeCinematic()
    end)
end

----------------------------------------------------------------------
-- EVENTS
----------------------------------------------------------------------
local eventFrame = CreateFrame("Frame", "CTEventFrame", UIParent)
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_CONTROL_LOST")
eventFrame:RegisterEvent("PLAYER_CONTROL_GAINED")
eventFrame:RegisterEvent("PLAYER_LOGOUT")
eventFrame:RegisterEvent("PLAYER_LEAVING_WORLD")

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local name = ...
        if name == "CinematicTaxi" then
            InitDB()
            SetupPanicKey()
            SetupTaxiHook()
            ScanSharedMedia()
            Print("v" .. CT.version .. " loaded. /ctaxi for help. /ctaxi bar for bar options.")
            local count = 0
            for _ in pairs(CinematicTaxiDB.routeTimes) do count = count + 1 end
            if count > 0 then
                Print(count .. " learned route(s).")
            end
        end

    elseif event == "PLAYER_CONTROL_LOST" then
        AfterDelay(0.5, function()
            if UnitOnTaxi("player") then
                OnTaxiStart()
            end
        end)

    elseif event == "PLAYER_CONTROL_GAINED" then
        if CT.isOnTaxi and not CT.isPreview and not UnitOnTaxi("player") then
            OnTaxiEnd()
        end

    elseif event == "PLAYER_LEAVING_WORLD" then
        -- Loading screens/reconnects make a sample unreliable; do not learn it.
        CT.routeInterrupted = true

    elseif event == "PLAYER_LOGOUT" then
        if CT.isOnTaxi then
            RestoreUI()
        end
    end
end)

----------------------------------------------------------------------
-- SLASH COMMANDS
----------------------------------------------------------------------
SLASH_CINEMATICTAXI1 = "/ctaxi"
SLASH_CINEMATICTAXI2 = "/cinematictaxi"

SlashCmdList["CINEMATICTAXI"] = function(msg)
    msg = msg:lower():trim()

    if msg == "" or msg == "help" then
        Print("v" .. CT.version .. " Commands:")
        print("  |cffffff00/ctaxi options|r      - Open settings GUI")
        print("  |cffffff00/ctaxi toggle|r       - Enable/disable")
        print("  |cffffff00/ctaxi fade|r         - Toggle fade transitions")
        print("  |cffffff00/ctaxi vignette|r     - Toggle vignette")
        print("  |cffffff00/ctaxi hud|r          - Toggle flight HUD")
        print("  |cffffff00/ctaxi timer|r        - Cycle: both > number > bar")
        print("  |cffffff00/ctaxi bar|r          - Bar customization (slash)")
        print("  |cffffff00/ctaxi zoom|r         - Toggle zoom out")
        print("  |cffffff00/ctaxi speed <n>|r    - Scene duration (2-30s)")
        print("  |cffffff00/ctaxi autoresume|r   - Toggle auto-resume after interaction")
        print("  |cffffff00/ctaxi routes|r       - Show learned routes")
        print("  |cffffff00/ctaxi clearroutes|r  - Reset route data")
        print("  |cffffff00/ctaxi debug|r        - Debug output")
        print("  |cffffff00/ctaxi test|r         - 30-sec test flight")
        print("  |cffffff00/ctaxi status|r       - Current settings")
        print("  Cancel: |cffffff00ESC|r (always exits) / |cffffff00Right-click|r / |cffffff00Scroll|r (pause or cancel)")

    elseif msg == "options" or msg == "config" or msg == "settings" then
        if _G.CinematicTaxi_GUI then
            -- Clear the chat input so "/ctaxi options" text goes away
            local editBox = ChatFrame1EditBox or _G["ChatFrame1EditBox"]
            if editBox then
                editBox:SetText("")
                if ChatEdit_DeactivateChat then
                    ChatEdit_DeactivateChat(editBox)
                else
                    editBox:ClearFocus()
                end
            end
            _G.CinematicTaxi_GUI.Toggle()
        else
            Print("Options GUI not loaded.")
        end

    elseif msg == "toggle" then
        CinematicTaxiDB.enabled = not CinematicTaxiDB.enabled
        if not CinematicTaxiDB.enabled then CT.CancelCinematic() end
        Print(CinematicTaxiDB.enabled and "|cff00ff00Enabled|r" or "|cffff0000Disabled|r")

    elseif msg == "fade" then
        CinematicTaxiDB.fadeEnabled = not CinematicTaxiDB.fadeEnabled
        Print("Fade: " .. (CinematicTaxiDB.fadeEnabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"))

    elseif msg == "vignette" then
        CinematicTaxiDB.vignette = not CinematicTaxiDB.vignette
        Print("Vignette: " .. (CinematicTaxiDB.vignette and "|cff00ff00ON|r" or "|cffff0000OFF|r"))

    elseif msg == "hud" then
        CinematicTaxiDB.hudEnabled = not CinematicTaxiDB.hudEnabled
        Print("HUD: " .. (CinematicTaxiDB.hudEnabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"))

    elseif msg == "zoom" then
        CinematicTaxiDB.zoomOut = not CinematicTaxiDB.zoomOut
        Print("Zoom: " .. (CinematicTaxiDB.zoomOut and "|cff00ff00ON|r" or "|cffff0000OFF|r"))

    elseif msg == "vertical" then
        CinematicTaxiDB.verticalVariation = not CinematicTaxiDB.verticalVariation
        Print("Vertical: " .. (CinematicTaxiDB.verticalVariation and "|cff00ff00ON|r" or "|cffff0000OFF|r"))

    elseif msg:find("^speed") then
        local val = tonumber(msg:match("speed%s+(%d+%.?%d*)"))
        if val and val >= 2 and val <= 30 then
            CinematicTaxiDB.cycleDuration = val
            Print("Scene duration: " .. val .. "s")
        else
            Print("Usage: /ctaxi speed <2-30>")
        end

    elseif msg == "autoresume" then
        CinematicTaxiDB.autoResume = not CinematicTaxiDB.autoResume
        Print("Auto-resume: " .. (CinematicTaxiDB.autoResume and "|cff00ff00ON|r (camera resumes after " .. (CinematicTaxiDB.autoResumeDelay or 5) .. "s)" or "|cffff0000OFF|r (right-click/scroll cancels)"))

    elseif msg == "routes" then
        Print("Learned routes:")
        local count = 0
        for route, dur in pairs(CinematicTaxiDB.routeTimes) do
            local o, d = route:match("^(.+)::(.+)$")
            if o and d then
                print("  " .. o .. " -> " .. d .. ": " .. FormatTime(dur))
                count = count + 1
            end
        end
        if count == 0 then print("  (none yet)") end

    elseif msg == "clearroutes" then
        CinematicTaxiDB.routeTimes = {}
        CinematicTaxiDB.journeyRoutes = {}
        Print("Routes cleared.")

    elseif msg == "debug" then
        CT.debug = not CT.debug
        Print("Debug: " .. (CT.debug and "|cff00ff00ON|r" or "|cffff0000OFF|r"))

    elseif msg == "test" or msg == "test fillers" or msg:match("^test zone ") then
        if InCombatLockdown() or UnitOnTaxi("player") then
            Print("Run the preview on the ground, outside combat.")
            return
        end
        if CT.isOnTaxi then
            Print("Already in cinematic mode.")
            return
        end

        local previewZone = msg:match("^test zone (.+)$")
        if previewZone then
            local j = _G.CinematicTaxi_Journey
            local theme = j and j.Theme(previewZone) or 0
            if theme == 0 then Print("No artwork pack for that zone. Use /ctaxi test zone Stormwind"); return end
            previewZone = j.registry[theme].name
        end
        CT.journeyPreviewZone = previewZone
        Print("Starting 30-second test flight...")
        CT.isOnTaxi = true
        CT.isPreview = true
        CT.journeyPreviewFillers = msg == "test fillers"
        CT.destination = "Ironforge"
        CT.origin = "Stormwind"
        CT.routeKey = "Stormwind::Ironforge"
        CT.knownDuration = 30 -- Preview all three stages without saving a route.

        StartCinematic()

        AfterDelay(30, function()
            if CT.isOnTaxi then
                StopCinematic()
                Print("Test complete.")
            end
        end)

    elseif msg:match("^light%s+") then
        if _G.CinematicTaxi_Journey then _G.CinematicTaxi_Journey.SetLighting(msg:match("^light%s+(%S+)")) end

    elseif msg:match("^art%s+") then
        local style=msg:match("^art%s+(%S+)")
        if CT.SetArtStyle(style) then Print("Flight display: "..style)
        else Print("Use /ctaxi art classic or /ctaxi art illustrated") end

    elseif msg == "journey" then
        if _G.CinematicTaxi_Journey then _G.CinematicTaxi_Journey.Report() end

    elseif msg == "status" then
        Print("v" .. CT.version)
        local version, build, _, interface = GetBuildInfo()
        print("  Client: " .. tostring(version) .. " build " .. tostring(build) .. " interface " .. tostring(interface))
        print("  Enabled: " .. tostring(CinematicTaxiDB.enabled))
        print("  Fade: " .. tostring(CinematicTaxiDB.fadeEnabled) .. " (" .. CinematicTaxiDB.fadeDuration .. "s)")
        print("  Vignette: " .. tostring(CinematicTaxiDB.vignette))
        print("  HUD: " .. tostring(CinematicTaxiDB.hudEnabled))
        print("  Timer mode: " .. (CinematicTaxiDB.timerMode or "both"))
        print("  Art style: " .. (CinematicTaxiDB.journeyArt and "illustrated" or "classic"))
        print("  Zoom: " .. tostring(CinematicTaxiDB.zoomOut))
        print("  Scene: " .. CinematicTaxiDB.cycleDuration .. "s")
        local b = CinematicTaxiDB.bar or {}
        print("  Bar: scale " .. (b.scale or 100) .. "%%"
            .. " fill(" .. string.format("%.1f,%.1f,%.1f", b.fillR or 0, b.fillG or 0, b.fillB or 0) .. ")"
            .. " spark:" .. tostring(b.sparkEnabled) .. " border:" .. tostring(b.borderEnabled))
        local c = 0
        for _ in pairs(CinematicTaxiDB.routeTimes) do c = c + 1 end
        print("  Routes: " .. c)

    elseif msg == "timer" then
        local modes = { "both", "number", "bar" }
        local cur = CinematicTaxiDB.timerMode or "both"
        local idx = 1
        for i, m in ipairs(modes) do
            if m == cur then idx = i break end
        end
        local nxt = modes[(idx % #modes) + 1]
        CinematicTaxiDB.timerMode = nxt
        Print("Timer display: |cffffff00" .. nxt .. "|r")

    -- ==================== BAR CUSTOMIZATION ====================
    elseif msg == "bar" or msg == "bar help" then
        Print("Bar customization:")
        print("  |cffffff00/ctaxi bar color R G B|r    - Fill color (0-1 each)")
        print("  |cffffff00/ctaxi bar alpha <n>|r      - Fill opacity (0-1)")
        print("  |cffffff00/ctaxi bar bg R G B A|r     - Background RGBA")
        print("  |cffffff00/ctaxi bar size <n>|r       - Scale (50-200, default 100)")
        print("  |cffffff00/ctaxi bar texture|r        - Cycle fill textures")
        print("  |cffffff00/ctaxi bar textures|r       - List all available textures")
        print("  |cffffff00/ctaxi bar spark|r          - Toggle spark on/off")
        print("  |cffffff00/ctaxi bar sparkcolor R G B|r - Spark color")
        print("  |cffffff00/ctaxi bar border|r         - Cycle border styles")
        print("  |cffffff00/ctaxi bar opacity <n>|r    - Overall bar alpha (0-1)")
        print("  |cffffff00/ctaxi bar preset <name>|r  - Load a preset")
        print("  |cffffff00/ctaxi bar save <name>|r    - Save current as preset")
        print("  |cffffff00/ctaxi bar presets|r        - List all presets")
        print("  |cffffff00/ctaxi bar reset|r          - Reset to default (Glowing Teal)")

    elseif msg:find("^bar ") then
        local subcmd = msg:sub(5)
        local b = CinematicTaxiDB.bar
        if not b then
            CinematicTaxiDB.bar = {}
            b = CinematicTaxiDB.bar
        end

        if subcmd:find("^color") then
            local r, g, bb = subcmd:match("color%s+([%d%.]+)%s+([%d%.]+)%s+([%d%.]+)")
            r, g, bb = tonumber(r), tonumber(g), tonumber(bb)
            if r and g and bb then
                b.fillR, b.fillG, b.fillB = math.min(r,1), math.min(g,1), math.min(bb,1)
                CT.ApplyBarCustom()
                Print(string.format("Fill color: |cffffff00%.2f %.2f %.2f|r", b.fillR, b.fillG, b.fillB))
            else
                Print("Usage: /ctaxi bar color 0.1 0.7 0.8")
            end

        elseif subcmd:find("^alpha") then
            local a = tonumber(subcmd:match("alpha%s+([%d%.]+)"))
            if a then
                b.fillA = math.min(math.max(a, 0), 1)
                CT.ApplyBarCustom()
                Print("Fill alpha: |cffffff00" .. b.fillA .. "|r")
            else
                Print("Usage: /ctaxi bar alpha 0.8")
            end

        elseif subcmd:find("^bg") then
            local r, g, bb, a = subcmd:match("bg%s+([%d%.]+)%s+([%d%.]+)%s+([%d%.]+)%s*([%d%.]*)")
            r, g, bb = tonumber(r), tonumber(g), tonumber(bb)
            a = tonumber(a) or 0.7
            if r and g and bb then
                b.bgR, b.bgG, b.bgB, b.bgA = math.min(r,1), math.min(g,1), math.min(bb,1), math.min(a,1)
                CT.ApplyBarCustom()
                Print(string.format("Background: |cffffff00%.2f %.2f %.2f %.2f|r", b.bgR, b.bgG, b.bgB, b.bgA))
            else
                Print("Usage: /ctaxi bar bg 0.02 0.1 0.12 0.7")
            end

        elseif subcmd:find("^size") then
            local s = tonumber(subcmd:match("size%s+(%d+)"))
            if s and s >= 50 and s <= 200 then
                b.scale = s
                CT.ApplyBarCustom()
                Print("Bar scale: |cffffff00" .. s .. "%%|r")
            else
                Print("Usage: /ctaxi bar size 100 (scale 50-200, default 100)")
            end

        elseif subcmd == "texture" then
            ScanSharedMedia()
            local curTex = b.fillTexture or ""
            local idx = 1
            for i, t in ipairs(BAR_TEXTURES) do
                if t.path == curTex then idx = i break end
            end
            local nxt = BAR_TEXTURES[(idx % #BAR_TEXTURES) + 1]
            b.fillTexture = nxt.path
            CT.ApplyBarCustom()
            Print("Texture: |cffffff00" .. nxt.name .. "|r")

        elseif subcmd == "textures" then
            ScanSharedMedia()
            Print("Available bar textures (" .. #BAR_TEXTURES .. "):")
            for i, t in ipairs(BAR_TEXTURES) do
                local cur = (t.path == (b.fillTexture or "")) and " |cff00ff00<active>|r" or ""
                print("  " .. i .. ". " .. t.name .. cur)
            end

        elseif subcmd == "spark" then
            b.sparkEnabled = not b.sparkEnabled
            CT.ApplyBarCustom()
            Print("Spark: " .. (b.sparkEnabled and "|cff00ff00ON|r" or "|cffff0000OFF|r"))

        elseif subcmd:find("^sparkcolor") then
            local r, g, bb = subcmd:match("sparkcolor%s+([%d%.]+)%s+([%d%.]+)%s+([%d%.]+)")
            r, g, bb = tonumber(r), tonumber(g), tonumber(bb)
            if r and g and bb then
                b.sparkR, b.sparkG, b.sparkB = math.min(r,1), math.min(g,1), math.min(bb,1)
                CT.ApplyBarCustom()
                Print(string.format("Spark color: |cffffff00%.2f %.2f %.2f|r", b.sparkR, b.sparkG, b.sparkB))
            else
                Print("Usage: /ctaxi bar sparkcolor 0.3 0.9 1.0")
            end

        elseif subcmd == "border" then
            local curBorder = b.borderTexture or ""
            local idx = 1
            for i, t in ipairs(BORDER_TEXTURES) do
                if t.path == curBorder then idx = i break end
            end
            local nxt = BORDER_TEXTURES[(idx % #BORDER_TEXTURES) + 1]
            b.borderTexture = nxt.path
            b.borderEnabled = (nxt.path ~= "")
            CT.ApplyBarCustom()
            Print("Border: |cffffff00" .. nxt.name .. "|r")

        elseif subcmd:find("^opacity") then
            local a = tonumber(subcmd:match("opacity%s+([%d%.]+)"))
            if a then
                b.barAlpha = math.min(math.max(a, 0), 1)
                CT.ApplyBarCustom()
                Print("Bar opacity: |cffffff00" .. b.barAlpha .. "|r")
            else
                Print("Usage: /ctaxi bar opacity 0.8")
            end

        elseif subcmd:find("^preset ") then
            local name = subcmd:match("preset%s+(.+)")
            if name then
                CT.LoadPreset(name)
            end

        elseif subcmd:find("^save ") then
            local name = subcmd:match("save%s+(.+)")
            if name and name ~= "" then
                CT.SavePreset(name)
            else
                Print("Usage: /ctaxi bar save MyPreset")
            end

        elseif subcmd == "presets" then
            Print("Built-in presets:")
            for name, _ in pairs(BUILT_IN_PRESETS) do
                print("  |cffffff00" .. name .. "|r")
            end
            if CinematicTaxiDB.barPresets then
                local count = 0
                for name, _ in pairs(CinematicTaxiDB.barPresets) do
                    if count == 0 then Print("Your presets:") end
                    print("  |cff00ccff" .. name .. "|r")
                    count = count + 1
                end
                if count == 0 then
                    print("  (no custom presets saved)")
                end
            end

        elseif subcmd == "reset" then
            CT.LoadPreset("Glowing Teal")
            Print("Bar reset to default.")

        else
            Print("Unknown bar command. Type |cffffff00/ctaxi bar|r for options.")
        end

    else
        Print("Unknown. /ctaxi help")
    end
end

-- Settings UI uses the same defaults and media registry as the slash commands.
CT.SettingsDefaults = DEFAULTS
function CT.GetBarTextures() ScanSharedMedia(); return BAR_TEXTURES end
CT.BuiltInPresets = BUILT_IN_PRESETS
BINDING_HEADER_CINEMATICTAXI = "CinematicTaxi"
BINDING_NAME_CINEMATICTAXI_OPTIONS = "Open travel settings"
BINDING_NAME_CINEMATICTAXI_STOP = "Stop cinematic"
