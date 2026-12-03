-- Opt-in UI visibility. Never reparent addon frames or force-load addons.
local S={adapters={},owned={},active=false,mode="cinematic",clock=0}
_G.CinematicTaxi_Social=S
local function locked() return InCombatLockdown and InCombatLockdown() end
local function protected(f) return f.IsProtected and f:IsProtected() end
local function children(f) return f.GetChildren and {f:GetChildren()} or {} end
local function root(f)
    local seen={}
    while f and f~=UIParent and f~=WorldFrame and not seen[f] do
        seen[f]=true
        local parent=f.GetParent and f:GetParent()
        if parent==UIParent then return f end
        f=parent
    end
end
local function name(f) return f and f.GetName and f:GetName() end
function S.RegisterAddon(id,adapter)
    if type(id)=="string" and type(adapter)=="table" and type(adapter.roots)=="table" then
        S.adapters[id]=adapter
    end
end
S.RegisterAddon("WIM",{roots={"WIM_UIParent"},open=function()
    if WIM and WIM.ToggleWindows then WIM.ToggleWindows("all") end
end})
S.RegisterAddon("EllesmereUIChat",{roots={"ChatFrame1","ChatFrame1EditBox"}})
function S.Inventory()
    local api=C_AddOns or {}
    local count=(api.GetNumAddOns or GetNumAddOns)
    local info=(api.GetAddOnInfo or GetAddOnInfo)
    local loaded=(api.IsAddOnLoaded or IsAddOnLoaded)
    local enabled=(api.GetAddOnEnableState or GetAddOnEnableState)
    local rows,found={},{}
    for i=1,(count and count() or 0) do
        local id,title=info(i)
        if id and id~="CinematicTaxi" then
            found[id]=true
            rows[#rows+1]={id=id,title=title or id,loaded=loaded and loaded(id) or false,
                enabled=not enabled or (tonumber(enabled(id,UnitName and UnitName("player"))) or 0)>0}
        end
    end
    for id in pairs(CinematicTaxiDB.socialAddons or {}) do
        if not found[id] then rows[#rows+1]={id=id,title=id,missing=true} end
    end
    table.sort(rows,function(a,b) return a.title:lower()<b.title:lower() end)
    return rows
end
function S.Status(id)
    local adapter=S.adapters[id]
    local mappings=CinematicTaxiDB.socialWindows and CinematicTaxiDB.socialWindows[id]
    local present=false
    for _,n in ipairs(adapter and adapter.roots or {}) do if root(_G[n]) then present=true end end
    for _,n in ipairs(type(mappings)=="table" and mappings or {}) do if root(_G[n]) then present=true end end
    if present then return adapter and "Adapter ready (flight test recommended)" or "Mapped window available" end
    if adapter or (type(mappings)=="table" and #mappings>0) then return "Waiting for window / addon load" end
    return "Needs window mapping"
end
function S.MapWindow(id,f)
    if locked() then return false,"Map windows outside combat." end
    local r=root(f)
    if not r or not name(r) or r==_G.CTOptionsFrame then return false,"Choose a named addon window, not the world or settings." end
    if protected(r) then return false,"Protected window: use Full UI mode." end
    CinematicTaxiDB.socialWindows=CinematicTaxiDB.socialWindows or {}
    local list=CinematicTaxiDB.socialWindows[id] or {}
    for _,n in ipairs(list) do if n==name(r) then return true,n end end
    list[#list+1]=name(r); CinematicTaxiDB.socialWindows[id]=list
    return true,name(r)
end
function S.Unmap(id) CinematicTaxiDB.socialWindows[id]=nil end
local function allowRoots()
    local allowed={}
    local function add(f) local r=root(f); if r then allowed[r]=true end end
    for _,n in ipairs({"GameTooltip","ItemRefTooltip","ShoppingTooltip1","ShoppingTooltip2","ColorPickerFrame","GameMenuFrame","StaticPopup1","StaticPopup2"}) do add(_G[n]) end
    if CinematicTaxiDB.socialChat then
        for i=1,(NUM_CHAT_WINDOWS or 10) do
            for _,suffix in ipairs({"","EditBox","Tab","ButtonFrame"}) do add(_G["ChatFrame"..i..suffix]) end
        end
        add(_G.GeneralDockManager);add(_G.ChatFrameMenuButton);add(_G.FriendsMicroButton)
    end
    for id,on in pairs(CinematicTaxiDB.socialAddons or {}) do
        if on then
            local adapter=S.adapters[id]
            for _,n in ipairs(adapter and adapter.roots or {}) do add(_G[n]) end
            local mappings=CinematicTaxiDB.socialWindows[id]
            for _,n in ipairs(type(mappings)=="table" and mappings or {}) do add(_G[n]) end
        end
    end
    return allowed
end
local function setOwned(f,key,getter,setter,value)
    if not f[getter] or not f[setter] then return end
    local record=S.owned[f]
    if not record then record={};S.owned[f]=record end
    if not record[key] then record[key]={before=f[getter](f),value=value,setter=setter,getter=getter}
    elseif f[getter](f)~=value then record[key].before=f[getter](f) end
    if f[getter](f)~=value then f[setter](f,value) end
end
local function restore(f,record)
    if f.IsForbidden and f:IsForbidden() then return false end
    if locked() and protected(f) then return false end
    for _,v in pairs(record) do
        -- Do not overwrite changes made by the addon or player since our write.
        if f[v.getter](f)==v.value then f[v.setter](f,v.before) end
    end
    return true
end
function S.Restore()
    for f,record in pairs(S.owned) do if restore(f,record) then S.owned[f]=nil end end
end
function S.Refresh()
    if not S.active or S.mode~="selected" or locked() then return end
    local allowed=allowRoots()
    local blocked={}
    local function suppress(f,top)
        if f.IsForbidden and f:IsForbidden() then return end
        blocked[f]=true
        if top then setOwned(f,"alpha","GetAlpha","SetAlpha",0) end
        setOwned(f,"mouse","IsMouseEnabled","EnableMouse",false)
        setOwned(f,"wheel","IsMouseWheelEnabled","EnableMouseWheel",false)
        setOwned(f,"keyboard","IsKeyboardEnabled","EnableKeyboard",false)
        for _,child in ipairs(children(f)) do suppress(child,false) end
    end
    for _,f in ipairs(children(UIParent)) do
        local n=name(f) or ""
        if not allowed[f] and n:sub(1,2)~="CT" then suppress(f,true) end
    end
    for f,record in pairs(S.owned) do
        if not blocked[f] and restore(f,record) then S.owned[f]=nil end
    end
end
function S.Start(ct)
    S.Restore();S.escapeAt=nil;S.ct=ct;S.mode=CinematicTaxiDB.socialMode or "cinematic"
    S.active=S.mode~="cinematic" and UIParent:IsShown() and not locked()
    if S.active then S.Refresh() end
    return S.active
end
function S.Stop()
    S.active=false;S.mode="cinematic";S.Restore()
end
local function focus()
    if GetMouseFoci then return GetMouseFoci()[1] end
    return GetMouseFocus and GetMouseFocus()
end
function S.InputBusy()
    if not S.active then return false end
    if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return true end
    local f=focus()
    return f and f~=WorldFrame and f~=UIParent and f~=(_G.CinematicTaxi_CT or {}).cancelFrame
end
function S.HandleEscape()
    if not S.active then return false end
    -- Let the game/addon consume Escape first; a second press exits explicitly.
    local now=GetTime()
    if S.escapeAt and now-S.escapeAt<1 then S.escapeAt=nil;return false end
    S.escapeAt=now
    return true
end
function S.Open(id)
    local adapter=S.adapters[id]
    if adapter and adapter.open then adapter.open();return true end
    return false
end
-- Picker samples the hovered frame, then maps it when the mouse button goes down.
-- It does not overlay/capture the click, change parentage, or guess addon ownership.
function S.BeginPick(id,callback)
    if locked() then callback(false,"Map windows outside combat.");return end
    if S.ct and S.ct.isOnTaxi then callback(false,"Map windows on the ground, then test in flight.");return end
    S.picker={id=id,callback=callback,armed=false,down=IsMouseButtonDown and IsMouseButtonDown("LeftButton")}
    if DEFAULT_CHAT_FRAME then DEFAULT_CHAT_FRAME:AddMessage("CinematicTaxi: hover your addon window and click it. Escape cancels mapping.") end
end
function S.CancelPick()
    if S.picker then local p=S.picker;S.picker=nil;p.callback(false,"Window selection canceled.") end
end
local driver=CreateFrame("Frame")
driver:RegisterEvent("PLAYER_REGEN_ENABLED")
driver:RegisterEvent("PLAYER_REGEN_DISABLED")
driver:RegisterEvent("ADDON_LOADED")
driver:SetScript("OnEvent",function(_,event)
    if event=="PLAYER_REGEN_DISABLED" and S.active then
        -- No protected mutations during combat. Pending restoration completes afterward.
        S.active=false;S.Restore()
    elseif event=="PLAYER_REGEN_ENABLED" then
        S.Restore()
        if S.ct and S.ct.isOnTaxi then S.Start(S.ct) end
    elseif event=="ADDON_LOADED" then S.Refresh() end
end)
driver:SetScript("OnUpdate",function(_,dt)
    if S.picker then
        if IsKeyDown and IsKeyDown("ESCAPE") then S.CancelPick();return end
        local p=S.picker
        local down=IsMouseButtonDown and IsMouseButtonDown("LeftButton")
        if not down then p.armed=true;p.hover=focus() end
        if p.armed and down and not p.down then
            S.picker=nil;local ok,message=S.MapWindow(p.id,p.hover);p.callback(ok,message)
        end
        p.down=down
    end
    S.clock=S.clock+dt
    if S.clock<.5 then return end
    S.clock=0
    if not S.active then return end
    S.Refresh()
    -- Hovering a usable window holds the camera, without stopping the flight timer.
    if S.ct and S.ct.isOnTaxi and S.InputBusy() then
        if not S.ct.isPaused then S.ct.PauseCinematic() else S.ct.ResetResumeTimer() end
    end
end)
