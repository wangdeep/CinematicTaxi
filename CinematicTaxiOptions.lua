----------------------------------------------------------------------
-- CinematicTaxi themed travel settings
-- Full settings panel: /ctaxi options
----------------------------------------------------------------------
local optionsFrame = nil
local buildingFrame, buildFailure
local dropdownMenus = {}
local escape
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
    if CinematicTaxi_Themes then CinematicTaxi_Themes.Font(h,true) end
    h:SetTextColor(1, 0.82, 0)
    local line = parent:CreateTexture(nil, "ARTWORK")
    line:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -2)
    line:SetSize(510, 1)
    line:SetColorTexture(0.5, 0.45, 0.3, 0.6)
    return h
end

local function AddCheckbox(parent, label, anchor, xOff, yOff, getVal, setVal)
    local cb = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    if CinematicTaxi_Themes then CinematicTaxi_Themes.Toggle(cb) end
    cb:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", xOff or 0, yOff or -6)
    local txt = cb:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    txt:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    txt:SetText(label)
    if CinematicTaxi_Themes then CinematicTaxi_Themes.Font(txt,false) end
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

    local input = CreateFrame("EditBox", nil, wrap, "InputBoxTemplate")
    input:SetSize(65,22); input:SetPoint("TOPLEFT",wrap,"TOPLEFT",270,-20)
    input:SetAutoFocus(false)
    local refreshing=false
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
        input:SetText(fmt(v))
        if not refreshing then setVal(v) end
    end)
    input:SetScript("OnEnterPressed",function(self)
        local v=tonumber(self:GetText())
        if v then sl:SetValue(math.max(lo,math.min(hi,v))) end
        self:ClearFocus();wrap:Refresh()
    end)
    input:SetScript("OnEscapePressed",function(self) self:ClearFocus();wrap:Refresh() end)

    wrap.Refresh = function(self)
        local v = getVal()
        refreshing=true; sl:SetValue(v);refreshing=false
        input:SetText(fmt(v))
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
    if CinematicTaxi_Themes then CinematicTaxi_Themes.Font(txt,false) end

    local function UpdateSwatch()
        swatch:SetColorTexture(getR(), getG(), getB(), 1)
    end

    btn:SetScript("OnClick", function()
        cpPollCallback = nil
        cpPollFrame:Hide()
        ColorPickerFrame:Hide()
        if optionsFrame and ColorPickerFrame.GetParent and ColorPickerFrame.HookScript then
            if not ColorPickerFrame.ctOriginalParent then
                ColorPickerFrame.ctOriginalParent=ColorPickerFrame:GetParent()
                ColorPickerFrame.ctOriginalStrata=ColorPickerFrame:GetFrameStrata()
                ColorPickerFrame.ctOriginalLevel=ColorPickerFrame:GetFrameLevel()
                if not ColorPickerFrame.ctRestoreHook then
                    ColorPickerFrame.ctRestoreHook=true
                    ColorPickerFrame:HookScript("OnHide",function(self)
                        if self.ctOriginalParent then
                            self:SetParent(self.ctOriginalParent);self:SetFrameStrata(self.ctOriginalStrata)
                            self:SetFrameLevel(self.ctOriginalLevel);self.ctOriginalParent=nil
                        end
                    end)
                end
            end
            ColorPickerFrame:SetParent(optionsFrame);ColorPickerFrame:SetFrameStrata("FULLSCREEN_DIALOG")
            ColorPickerFrame:SetFrameLevel(optionsFrame:GetFrameLevel()+100)
        end
        local r, g, b = getR(), getG(), getB()
        local prevR, prevG, prevB = r, g, b
        ColorPickerFrame.ctCancelColor=function() setRGB(prevR,prevG,prevB);UpdateSwatch();ApplyBar() end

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

    local menu
    btn:SetScript("OnClick", function()
        if menu and menu:IsShown() then menu:Hide();return end
        for _,m in ipairs(dropdownMenus) do m:Hide() end
        if not menu then
            menu=CreateFrame("Frame",nil,wrap,BackdropTemplateMixin and "BackdropTemplate" or nil)
            menu:SetFrameStrata("FULLSCREEN_DIALOG");menu:SetFrameLevel(2700)
            menu:SetSize(320,math.min(8,#options)*27+10);menu:SetPoint("TOPLEFT",btn,"BOTTOMLEFT",0,0)
            menu:SetClampedToScreen(true);menu:EnableMouse(true)
            if menu.SetBackdrop then
                menu:SetBackdrop({bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",edgeSize=12})
                menu:SetBackdropColor(.03,.07,.11,1)
            end
            local sc=CreateFrame("ScrollFrame",nil,menu,"UIPanelScrollFrameTemplate")
            sc:SetPoint("TOPLEFT",5,-5);sc:SetPoint("BOTTOMRIGHT",-25,5)
            local body=CreateFrame("Frame",nil,sc);body:SetSize(285,#options*27);sc:SetScrollChild(body)
            for i,o in ipairs(options) do
                local choice=CreateFrame("Button",nil,body,"UIPanelButtonTemplate")
                choice:SetSize(280,25);choice:SetPoint("TOPLEFT",0,-(i-1)*27);choice:SetText(o.label)
                choice:SetScript("OnClick",function() setVal(o.value);btnTxt:SetText(o.label);ApplyBar();menu:Hide() end)
            end
            dropdownMenus[#dropdownMenus+1]=menu
        end
        menu:Show()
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
local CT_GUI={}
_G.CinematicTaxi_GUI=CT_GUI
local snapshot,debugSnapshot,picking,wasPaused
local function copy(v)
    if type(v)~="table" then return v end
    local out={};for k,x in pairs(v) do out[k]=copy(x) end;return out
end
local function checkpoint()
    snapshot={}
    for k,v in pairs(CinematicTaxiDB) do
        if k~="routeTimes" and k~="journeyRoutes" then snapshot[k]=copy(v) end
    end
    debugSnapshot=GetCT().debug
end
local function refreshVisuals()
    ApplyBar()
    if CinematicTaxi_Themes then CinematicTaxi_Themes.SafeRefresh() end
    local ct=GetCT()
    if ct and ct.SetArtStyle then ct.SetArtStyle(CinematicTaxiDB.journeyArt and "illustrated" or "classic") end
end
function CT_GUI.Revert()
    if not snapshot then return end
    if ColorPickerFrame and ColorPickerFrame:IsShown() then ColorPickerFrame:Hide() end
    cpPollCallback=nil;cpPollFrame:Hide()
    for k in pairs(CinematicTaxiDB) do
        if k~="routeTimes" and k~="journeyRoutes" then CinematicTaxiDB[k]=nil end
    end
    for k,v in pairs(snapshot) do CinematicTaxiDB[k]=copy(v) end
    GetCT().debug=debugSnapshot
    refreshVisuals();CT_GUI.Refresh()
end
function CT_GUI.Apply()
    if ColorPickerFrame and ColorPickerFrame:IsShown() then ColorPickerFrame:Hide() end
    cpPollFrame:Hide()
    checkpoint();refreshVisuals()
    if not CinematicTaxiDB.enabled and GetCT().isOnTaxi then GetCT().CancelCinematic() end
    DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffCinematicTaxi:|r Settings saved successfully.")
end
local function button(parent,text,x,y,width,action)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(width or 140,26);b:SetPoint("TOPLEFT",x,y);b:SetText(text)
    b:SetScript("OnClick",action)
    if CinematicTaxi_Themes then CinematicTaxi_Themes.Button(b) end
    return b
end
local function label(parent,text,x,y,width)
    local t=parent:CreateFontString(nil,"OVERLAY","GameFontHighlight")
    t:SetPoint("TOPLEFT",x,y);t:SetWidth(width or 510);t:SetJustifyH("LEFT");t:SetText(text)
    if CinematicTaxi_Themes then CinematicTaxi_Themes.Font(t,false) end
    return t
end
local function confirm(b,title,action)
    if b.confirmUntil and GetTime()<b.confirmUntil then
        b.confirmUntil=nil;b:SetText(title);action()
    else b.confirmUntil=GetTime()+5;b:SetText("Click again to confirm") end
end
local function BuildOptionsFrame()
    if optionsFrame then return optionsFrame end
    allElements={}
    local f=CreateFrame("Frame","CTOptionsFrame",WorldFrame,BackdropTemplateMixin and "BackdropTemplate" or nil)
    buildingFrame=f;f:Hide()
    f:SetSize(760,650);f:SetPoint("CENTER",UIParent,"CENTER",0,0)
    f:SetFrameStrata("FULLSCREEN_DIALOG");f:SetFrameLevel(2500)
    f:SetClampedToScreen(true);f:SetMovable(true);f:EnableMouse(true)
    f:RegisterForDrag("LeftButton");f:SetScript("OnDragStart",f.StartMoving);f:SetScript("OnDragStop",f.StopMovingOrSizing)
    if f.SetBackdrop then
        f.ctNativeBackdrop={bgFile="Interface\\Buttons\\WHITE8X8",edgeFile="Interface\\DialogFrame\\UI-DialogBox-Border",tile=false,edgeSize=28,insets={left=7,right=7,top=7,bottom=7}}
        f:SetBackdrop(f.ctNativeBackdrop)
        f:SetBackdropColor(.025,.055,.085,.98);f:SetBackdropBorderColor(.65,.73,.8,1)
    end
    local title=label(f,"CinematicTaxi  |  Travel settings",26,-23,650)
    if CinematicTaxi_Themes then CinematicTaxi_Themes.Font(title,true) end
    label(f,"Your journey, your view.",26,-48,500):SetTextColor(.55,.82,1)
    -- Theme creation is deferred until every native settings control exists.
    button(f,"X",714,-18,26,function() f:Hide() end)
    local scroll=CreateFrame("ScrollFrame","CTOptionsScroll",f,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",174,-82);scroll:SetPoint("BOTTOMRIGHT",-34,65)
    local pages,tabButtons={},{}
    f.pages=pages
    local function page(id,title)
        local p=CreateFrame("Frame",nil,scroll);p:SetSize(540,540);p.y=-10;p.fields={}
        p.title=AddSection(p,title);p.y=-45;p:Hide();pages[id]=p
        return p
    end
    local function position(p,w,height)
        w:ClearAllPoints();w:SetPoint("TOPLEFT",p,"TOPLEFT",8,p.y)
        p.y=p.y-height;p:SetHeight(math.max(540,-p.y+25));return w
    end
    local function check(p,text,key)
        p.fields[key]=true
        return position(p,AddCheckbox(p,text,p.title,0,0,function() return CinematicTaxiDB[key] end,function(v) CinematicTaxiDB[key]=v end),34)
    end
    local function slider(p,text,key,lo,hi,step,bar)
        p.fields[bar and "bar" or key]=true
        return position(p,AddSlider(p,text,p.title,0,0,lo,hi,step,function()
            return (bar and GetBar() or CinematicTaxiDB)[key] or lo
        end,function(v) (bar and GetBar() or CinematicTaxiDB)[key]=v;ApplyBar() end),62)
    end
    local function dropdown(p,text,key,opts,bar)
        p.fields[bar and "bar" or key]=true
        return position(p,AddDropdown(p,text,p.title,0,0,opts,function() return (bar and GetBar() or CinematicTaxiDB)[key] end,
            function(v) (bar and GetBar() or CinematicTaxiDB)[key]=v;refreshVisuals() end),62)
    end
    local function note(p,text,height)
        label(p,text,8,p.y,510);p.y=p.y-(height or 44);p:SetHeight(math.max(540,-p.y+25))
    end
    local function color(p,title,prefix)
        p.fields.bar=true
        return position(p,AddColorPicker(p,title,p.title,0,0,
            function() return GetBar()[prefix.."R"] end,function() return GetBar()[prefix.."G"] end,function() return GetBar()[prefix.."B"] end,
            function(r,g,b) local bar=GetBar();bar[prefix.."R"],bar[prefix.."G"],bar[prefix.."B"]=r,g,b;ApplyBar() end),38)
    end
    local flight=page("flight","Flight & camera")
    note(flight,"Camera and visibility changes apply to the next flight. Opening this panel holds the camera, not your flight timer.",48)
    check(flight,"Addon enabled","enabled");check(flight,"Departure / cruise / arrival stages","flightStages")
    slider(flight,"Scene duration (seconds)","cycleDuration",2,30,1)
    check(flight,"Zoom out on departure","zoomOut");slider(flight,"Zoom-out amount","zoomLevel",0,50,1)
    check(flight,"Restore camera zoom after flight","restoreZoom");check(flight,"Vertical camera variation","verticalVariation")
    check(flight,"Auto-resume after camera interaction","autoResume");slider(flight,"Auto-resume delay (seconds)","autoResumeDelay",1,60,1)
    local art=page("appearance","Appearance")
    dropdown(art,"Options-window faction theme","optionsTheme",{{value="auto",label="Automatic - my character faction"},{value="Alliance",label="Alliance - lion shields & gryphons"},{value="Horde",label="Horde - banners, tusks & skulls"}})
    dropdown(art,"Flight display","journeyArt",{{value=true,label="Illustrated - animated journey"},{value=false,label="Classic - simple timer"}})
    check(art,"Show destination and timer","hudEnabled")
    dropdown(art,"Timer display","timerMode",{{value="both",label="Bar + number"},{value="number",label="Number only"},{value="bar",label="Bar only"}})
    check(art,"Fade between camera scenes","fadeEnabled");note(art,"Full-screen fades are suppressed in social modes to keep windows readable.",42)
    check(art,"Vignette / edge darkening","vignette");slider(art,"Vignette strength (next flight)","vignetteStrength",0,1,.05)
    dropdown(art,"Journey lighting","journeyLighting",{{value="auto",label="Automatic - server time"},{value="dawn",label="Dawn"},{value="day",label="Day"},{value="dusk",label="Dusk"},{value="night",label="Night"}})
    check(art,"Reduce settings-panel animation and particles","reducedMotion");check(art,"Show subtle in-flight settings button","settingsButton")
    local bar=page("timer","Timer styling")
    note(bar,"These controls style the Classic timer. The illustrated journey ribbon uses its own artwork.",44)
    slider(bar,"Scale (%)","scale",50,200,5,true);slider(bar,"Overall opacity","barAlpha",0,1,.05,true)
    color(bar,"Fill color","fill");slider(bar,"Fill opacity","fillA",0,1,.05,true)
    local textures={};for _,t in ipairs(GetCT().GetBarTextures()) do textures[#textures+1]={value=t.path,label=t.name} end
    dropdown(bar,"Fill texture","fillTexture",textures,true)
    color(bar,"Background color","bg");slider(bar,"Background opacity","bgA",0,1,.05,true)
    position(bar,AddCheckbox(bar,"Spark enabled",bar.title,0,0,function() return GetBar().sparkEnabled end,function(v) GetBar().sparkEnabled=v;ApplyBar() end),34)
    color(bar,"Spark color","spark");slider(bar,"Spark opacity","sparkA",0,1,.05,true)
    position(bar,AddCheckbox(bar,"Border enabled",bar.title,0,0,function() return GetBar().borderEnabled end,function(v) GetBar().borderEnabled=v;ApplyBar() end),34)
    dropdown(bar,"Border style","borderTexture",{{value="",label="None"},{value="Interface\\CastingBar\\UI-CastingBar-Border",label="Cast bar"},{value="Interface\\CastingBar\\UI-CastingBar-Border-Small",label="Small cast bar"},{value="Interface\\Tooltips\\UI-Tooltip-Border",label="Tooltip"}},true)
    local social=page("social","Social & games")
    dropdown(social,"UI visibility (next flight)","socialMode",{{value="cinematic",label="Cinematic - current behavior"},{value="selected",label="Selected windows"},{value="full",label="Full UI"}})
    check(social,"Allow normal chat and chat input","socialChat")
    social.fields.socialAddons=true;social.fields.socialWindows=true
    note(social,"Select installed addons below. Selection allows windows; it does not enable or load addons. Map unknown windows on the ground. Full UI is the compatibility fallback.",64)
    note(social,"In social modes: Escape goes to the UI first; press twice within one second to stop the cinematic. Protected changes wait until combat ends.",52)
    local search=CreateFrame("EditBox",nil,social,"InputBoxTemplate")
    search:SetSize(490,24);search:SetPoint("TOPLEFT",10,social.y);search:SetAutoFocus(false)
    search:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    social.y=social.y-32
    local searchHint=label(social,"Search addon name",14,social.y+26,300);searchHint:SetTextColor(.5,.6,.7)
    local listTop=social.y;local rows={}
    local function rebuildAddons()
        for _,row in ipairs(rows) do row:Hide() end
        local query=(search:GetText() or ""):lower();searchHint:SetShown(query=="")
        local count=0;local service=_G.CinematicTaxi_Social
        for _,item in ipairs(service.Inventory()) do
            if query=="" or (item.title.." "..item.id):lower():find(query,1,true) then
                count=count+1
                local row=rows[count]
                if not row then
                    row=CreateFrame("Frame",nil,social);row:SetSize(515,100);rows[count]=row
                    row.check=CreateFrame("CheckButton",nil,row,"UICheckButtonTemplate");row.check:SetPoint("TOPLEFT")
                    if CinematicTaxi_Themes then CinematicTaxi_Themes.Toggle(row.check) end
                    row.title=label(row,"",52,-3,450);row.status=label(row,"",52,-25,450)
                    row.map=button(row,"Pick window",34,-53,115,function()
                        local id=row.item.id
                        picking=true;f:Hide()
                        service.BeginPick(id,function(ok,message)
                            picking=false;if f.themeShell then f.themeShell:Show() end;f:Show();rebuildAddons()
                            DEFAULT_CHAT_FRAME:AddMessage("CinematicTaxi: "..(ok and "Mapped " or "")..message)
                        end)
                    end)
                    row.clear=button(row,"Clear mapping",153,-53,125,function(b) confirm(b,"Clear mapping",function() service.Unmap(row.item.id);rebuildAddons() end) end)
                    row.open=button(row,"Open",282,-53,65,function() service.Open(row.item.id) end)
                    row.check:SetScript("OnClick",function(self) CinematicTaxiDB.socialAddons[row.item.id]=self:GetChecked() or nil end)
                end
                row.item=item;row:SetPoint("TOPLEFT",0,listTop-(count-1)*100)
                row.title:SetText(item.title);row.check:SetChecked(CinematicTaxiDB.socialAddons[item.id] or false)
                local state=item.missing and "Missing" or not item.enabled and "Disabled" or item.loaded and "Loaded" or "Not loaded"
                row.status:SetText(state.." | "..service.Status(item.id));row.status:SetTextColor(.55,.8,.9)
                local adapter=service.adapters[item.id]
                row.open:SetEnabled(item.loaded and adapter and adapter.open and true or false)
                row:Show()
            end
        end
        social:SetHeight(math.max(540,-listTop+count*100+20))
        if CinematicTaxi_Themes then CinematicTaxi_Themes.SafeRefresh() end
    end
    search:SetScript("OnTextChanged",rebuildAddons);social.Refresh=rebuildAddons;table.insert(allElements,social)
    local presets=page("presets","Bar presets")
    presets.fields.barPresets=true;presets.fields.bar=true
    note(presets,"Presets contain timer styling only. Social preferences and learned routes are separate.",42)
    local presetRows={}
    local presetName=CreateFrame("EditBox",nil,presets,"InputBoxTemplate")
    presetName:SetSize(270,24);presetName:SetPoint("TOPLEFT",10,presets.y);presetName:SetAutoFocus(false)
    presetName:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    button(presets,"Save preset",290,presets.y,130,function()
        local n=(presetName:GetText() or ""):match("^%s*(.-)%s*$")
        if n~="" then GetCT().SavePreset(n);presetName:SetText("");CT_GUI.Refresh() end
    end)
    presets.y=presets.y-36
    local function rebuildPresets()
        for _,row in ipairs(presetRows) do row:Hide() end
        local names={}
        for n in pairs(GetCT().BuiltInPresets) do names[#names+1]={name=n,builtin=true} end
        for n in pairs(CinematicTaxiDB.barPresets) do names[#names+1]={name=n} end
        table.sort(names,function(a,b) return a.name<b.name end)
        for i,item in ipairs(names) do
            local row=presetRows[i]
            if not row then
                row=CreateFrame("Frame",nil,presets);row:SetSize(510,32);presetRows[i]=row
                row.load=button(row,"",0,0,300,function() GetCT().LoadPreset(row.item.name);CT_GUI.Refresh() end)
                row.delete=button(row,"Delete",310,0,90,function(b) confirm(b,"Delete",function() CinematicTaxiDB.barPresets[row.item.name]=nil;rebuildPresets() end) end)
            end
            row.item=item;row:SetPoint("TOPLEFT",8,presets.y-(i-1)*34)
            row.load:SetText(item.name..(item.builtin and " (built-in)" or ""));row.delete:SetShown(not item.builtin);row:Show()
        end
        presets:SetHeight(math.max(540,-presets.y+#names*34+20))
    end
    presets.Refresh=rebuildPresets;table.insert(allElements,presets)
    local tools=page("tools","Preview & diagnostics")
    note(tools,"Previews run on the ground. Route learning continues while settings are open; reverting settings never removes learned flight data.",52)
    local function command(cmd) SlashCmdList.CINEMATICTAXI(cmd) end
    button(tools,"Preview flight",8,tools.y,150,function() CT_GUI.Apply();f:Hide();command("test") end)
    button(tools,"Preview fillers",170,tools.y,150,function() CT_GUI.Apply();f:Hide();command("test fillers") end)
    tools.y=tools.y-42
    local zone=CreateFrame("EditBox",nil,tools,"InputBoxTemplate");zone:SetSize(250,24);zone:SetPoint("TOPLEFT",10,tools.y);zone:SetAutoFocus(false);zone:SetText("Stormwind")
    zone:SetScript("OnEscapePressed",function(self) self:ClearFocus() end)
    button(tools,"Preview zone",280,tools.y,150,function() local z=zone:GetText();CT_GUI.Apply();f:Hide();command("test zone "..z) end)
    tools.y=tools.y-45
    button(tools,"Show status",8,tools.y,150,function() command("status") end)
    button(tools,"Stop cinematic",170,tools.y,150,function() GetCT().CancelCinematic() end)
    tools.y=tools.y-40
    button(tools,"Resume camera",8,tools.y,150,function() CT_GUI.Apply();f:Hide();GetCT().ResumeCinematic() end)
    tools.y=tools.y-40
    position(tools,AddCheckbox(tools,"Debug messages",tools.title,0,0,function() return GetCT().debug end,function(v) GetCT().debug=v end),34)
    button(tools,"Clear learned routes",8,tools.y,200,function(b) confirm(b,"Clear learned routes",function() command("clearroutes");CT_GUI.Refresh() end) end)
    tools.y=tools.y-42
    local routes=label(tools,"",8,tools.y,510)
    tools.Refresh=function()
        local lines={"Learned routes:"}
        for k,v in pairs(CinematicTaxiDB.routeTimes) do lines[#lines+1]=k:gsub("::"," -> ").."  "..v.."s" end
        if #lines==1 then lines[2]="No completed routes yet." end
        table.sort(lines,function(a,b) if a=="Learned routes:" then return true elseif b=="Learned routes:" then return false else return a<b end end)
        routes:SetText(table.concat(lines,"\n"));tools:SetHeight(math.max(540,-tools.y+#lines*18+30))
    end
    table.insert(allElements,tools)
    local tabs={{"flight","Flight"},{"appearance","Appearance"},{"timer","Timer style"},{"social","Social & games"},{"presets","Presets"},{"tools","Tools"}}
    function f.Select(id)
        for k,p in pairs(pages) do p:Hide() end
        f.selected=id;scroll:SetScrollChild(pages[id]);pages[id]:Show();scroll:SetVerticalScroll(0)
        if pages[id].Refresh then pages[id]:Refresh() end
        for k,b in pairs(tabButtons) do b:SetAlpha(k==id and 1 or .65) end
    end
    for i,t in ipairs(tabs) do tabButtons[t[1]]=button(f,t[2],18,-86-(i-1)*36,140,function() f.Select(t[1]) end) end
    button(f,"Reset tab",18,-326,140,function(b)
        confirm(b,"Reset tab",function()
            for key in pairs(pages[f.selected].fields) do CinematicTaxiDB[key]=copy(GetCT().SettingsDefaults[key]) end
            refreshVisuals();CT_GUI.Refresh()
        end)
    end)
    button(f,"Reset settings",18,-362,140,function(b)
        confirm(b,"Reset settings",function()
            for k,v in pairs(GetCT().SettingsDefaults) do if k~="routeTimes" and k~="journeyRoutes" then CinematicTaxiDB[k]=copy(v) end end
            CinematicTaxiDB.journeyLighting="auto";refreshVisuals();CT_GUI.Refresh()
        end)
    end)
    label(f,"Changes are previewed.\nApply to keep them.\nClosing reverts unsaved edits.",24,-414,130):SetTextColor(.65,.78,.85)
    button(f,"Apply",400,-602,100,function() CT_GUI.Apply() end)
    button(f,"Revert",510,-602,100,function() CT_GUI.Revert() end)
    button(f,"Done",620,-602,100,function() CT_GUI.Apply();f:Hide() end)
    f:SetScript("OnHide",function()
        if f.themeShell then f.themeShell:Hide() end
        if picking or not snapshot then return end
        for _,m in ipairs(dropdownMenus) do m:Hide() end
        if escape then escape:EnableKeyboard(false) end
        if ColorPickerFrame then ColorPickerFrame:Hide() end
        cpPollFrame:Hide();CT_GUI.Revert();snapshot=nil
        local ct=GetCT();ct.optionsHold=false
        if ct.isOnTaxi and not wasPaused then ct.ResumeCinematic() end
    end)
    f:Hide();optionsFrame=f;f.Select("flight");buildingFrame=nil
    return f
end
function CT_GUI.Refresh()
    for _,el in ipairs(allElements) do
        -- Dynamic lists are expensive and irrelevant until their tab is selected.
        local dynamic=optionsFrame and (el==optionsFrame.pages.social or el==optionsFrame.pages.presets or el==optionsFrame.pages.tools)
        if el.Refresh and (not dynamic or el==optionsFrame.pages[optionsFrame.selected]) then el:Refresh() end
    end
end
function CT_GUI.Toggle()
    if buildFailure then
        DEFAULT_CHAT_FRAME:AddMessage("CinematicTaxi settings could not be built: "..buildFailure)
        return
    end
    local ok,f=pcall(BuildOptionsFrame)
    if not ok then
        buildFailure=tostring(f)
        if buildingFrame then buildingFrame:Hide() end
        DEFAULT_CHAT_FRAME:AddMessage("CinematicTaxi settings error: "..buildFailure)
        return
    end
    if f:IsShown() then f:Hide();return end
    if CinematicTaxi_Themes then CinematicTaxi_Themes.SafePrepare(f) end
    checkpoint();wasPaused=GetCT().isPaused
    local uiScale=UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    local worldScale=WorldFrame.GetEffectiveScale and WorldFrame:GetEffectiveScale() or 1
    local root=f.themeShell or f
    local width,height=f.themeShell and f.themeShell:GetWidth() or 760,f.themeShell and f.themeShell:GetHeight() or 650
    local fit=math.min(1,(UIParent:GetWidth()-40)/width,(UIParent:GetHeight()-40)/height)
    root:SetScale(uiScale/worldScale*math.max(.1,fit))
    if f.themeShell then f:SetScale(1);f.themeShell:Show() end
    CT_GUI.Refresh();if CinematicTaxi_Themes then CinematicTaxi_Themes.SafeRefresh() end;f:Show();if escape then escape:EnableKeyboard(true) end;CT_GUI.FlightStarted()
end
function CT_GUI.HandleEscape()
    if _G.CinematicTaxi_Social and _G.CinematicTaxi_Social.picker then _G.CinematicTaxi_Social.CancelPick();return true end
    if not optionsFrame or not optionsFrame:IsShown() then return false end
    for _,m in ipairs(dropdownMenus) do if m:IsShown() then m:Hide();return true end end
    if ColorPickerFrame and ColorPickerFrame:IsShown() then
        if ColorPickerFrame.ctOriginalParent and ColorPickerFrame.ctCancelColor then ColorPickerFrame.ctCancelColor() end
        ColorPickerFrame:Hide();return true
    end
    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if focus and focus.ClearFocus then focus:ClearFocus();return true end
    optionsFrame:Hide();return true
end
function CT_GUI.FlightStarted()
    local ct=GetCT()
    if optionsFrame and optionsFrame:IsShown() and ct.isOnTaxi then
        ct.optionsHold=true;ct.PauseCinematic()
    end
    if CinematicTaxiDB.settingsButton and ct.isOnTaxi then
        if not CT_GUI.flightButton then
            CT_GUI.flightButton=button(WorldFrame,"Settings",28,-96,100,CT_GUI.Toggle)
            CT_GUI.flightButton:SetFrameStrata("FULLSCREEN_DIALOG");CT_GUI.flightButton:SetAlpha(.25)
            CT_GUI.flightButton:SetScript("OnEnter",function(self) self:SetAlpha(1) end)
            CT_GUI.flightButton:SetScript("OnLeave",function(self) self:SetAlpha(.25) end)
        end
        CT_GUI.flightButton:Show()
    end
end
function CT_GUI.FlightStopped()
    GetCT().optionsHold=false
    if CT_GUI.flightButton then CT_GUI.flightButton:Hide() end
end
-- Ground Escape handling without registering the window with UIParent's hidden hierarchy.
escape=CreateFrame("Frame",nil,WorldFrame)
if escape.EnableKeyboard then escape:EnableKeyboard(false) end
escape:SetPropagateKeyboardInput(true)
escape:SetScript("OnKeyDown",function(self,key)
    local ct=GetCT()
    if key=="ESCAPE" and not ct.isOnTaxi then self:SetPropagateKeyboardInput(not CT_GUI.HandleEscape())
    else self:SetPropagateKeyboardInput(true) end
end)
