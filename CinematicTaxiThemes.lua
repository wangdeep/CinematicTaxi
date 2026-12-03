-- Decorative shell around a fully constructed native settings panel.
-- The shell owns geometry and animation; controls remain native CheckButtons/Buttons.
local T={toggles={},headings={},buttons={}}
_G.CinematicTaxi_Themes=T
local base="Interface\\AddOns\\CinematicTaxi\\Art\\"
function T.Resolve(mode,faction)
    if mode=="Alliance" or mode=="Horde" then return mode end
    return faction=="Horde" and "Horde" or "Alliance"
end
function T.Current()
    return T.Resolve(CinematicTaxiDB and CinematicTaxiDB.optionsTheme,UnitFactionGroup and UnitFactionGroup("player"))
end
-- Construction-time calls only register controls. No textures or frame mutation.
function T.Font(font,large) if large then T.headings[#T.headings+1]=font end end
function T.Toggle(b) b:SetSize(48,32);T.toggles[#T.toggles+1]=b end
function T.Button(b) T.buttons[#T.buttons+1]=b end
function T.Attach() end
local function tex(parent,file,layer)
    local t=parent:CreateTexture(nil,layer or "ARTWORK");t:SetTexture(file);return t
end
function T.Prepare(f)
    if T.failed or f.themeShell then return end
    local shell=CreateFrame("Frame",nil,WorldFrame)
    T.shell=shell;T.frame=f
    shell:Hide();shell:SetSize(840,850);shell:SetPoint("CENTER",UIParent,"CENTER")
    shell:SetFrameStrata("FULLSCREEN_DIALOG");shell:SetFrameLevel(2499)
    shell:SetClampedToScreen(true);shell:SetMovable(true);shell:EnableMouse(true)
    shell:RegisterForDrag("LeftButton");shell:SetScript("OnDragStart",shell.StartMoving);shell:SetScript("OnDragStop",shell.StopMovingOrSizing)
    f.themeShell=shell
    f:SetParent(shell);f:SetClampedToScreen(false);f:ClearAllPoints();f:SetPoint("TOPLEFT",shell,"TOPLEFT",40,-170)
    f:SetScript("OnDragStart",function() shell:StartMoving() end)
    f:SetScript("OnDragStop",function() shell:StopMovingOrSizing() end)
    -- One continuous backing sits UNDER the artwork and its transparent inner edges.
    -- Keep the control frame transparent so it cannot introduce a second border.
    T.backing=tex(shell,"Interface\\Buttons\\WHITE8X8","BACKGROUND")
    T.backing:SetVertexColor(.025,.055,.085,1)
    T.backing:SetSize(824,714)
    if f.SetBackdrop then f:SetBackdrop(nil) end
    T.art={}
    for i=1,4 do T.art[i]=tex(shell,base.."Options\\Alliance.tga") end
    local hero,left,right,foot=unpack(T.art)
    hero:SetPoint("TOPLEFT",0,0);hero:SetSize(840,174)
    left:SetPoint("TOPLEFT",0,-170);left:SetSize(40,650)
    right:SetPoint("TOPLEFT",800,-170);right:SetSize(40,650)
    foot:SetPoint("TOPLEFT",0,-816);foot:SetSize(840,34)
    T.fx={}
    for i=1,8 do
        local t=tex(shell,base.."FX\\Ambient.tga","OVERLAY")
        local row=(i%3)/3;t:SetTexCoord(.753,.997,row+.003,row+1/3-.003)
        t:SetBlendMode("ADD");t:SetSize(10+i%3*3,10+i%3*3);T.fx[i]=t
    end
    -- Decorative sprites sit behind the native checkmark, preserving input/state.
    T.StyleToggles()
    for _,font in ipairs(T.headings) do
        if font.SetFont then font:SetFont("Fonts\\MORPHEUS.TTF",20,"OUTLINE") end
    end
    shell:SetScript("OnUpdate",function(_,dt)
        T.tick=(T.tick or 0)+dt
        if T.tick<.1 then return end
        T.age=(T.age or 0)+T.tick;T.tick=0
        local ok,err=pcall(T.Animate,T.age)
        if not ok then T.Fail(err) end
    end)
    T.Refresh()
end
function T.StyleToggles()
    for _,b in ipairs(T.toggles) do
        if not b.ctFactionToggle then
            local t=tex(b,base.."Options\\Toggles.tga","BACKGROUND")
            t:SetPoint("CENTER",b,"CENTER",0,0);t:SetSize(48,32)
            b.ctFactionToggle=t
            -- Do not replace native textures with nil or alter button geometry.
            local normal=b.GetNormalTexture and b:GetNormalTexture()
            if normal and normal.SetAlpha then normal:SetAlpha(0) end
            local checked=b.GetCheckedTexture and b:GetCheckedTexture()
            if checked then checked:SetAlpha(0) end
        end
    end
end
function T.Refresh()
    if T.failed or not T.shell then return end
    local theme=T.Current()
    if T.theme~=theme then
        T.theme=theme;local h=theme=="Horde"
        for _,t in ipairs(T.art) do t:SetTexture(base.."Options\\"..theme..".tga") end
        local top=h and .40 or .31;local bottom=h and .88 or .89;local side=h and .155 or .108
        T.art[1]:SetTexCoord(0,1,0,top);T.art[2]:SetTexCoord(0,side,top,bottom)
        T.art[3]:SetTexCoord(1-side,1,top,bottom);T.art[4]:SetTexCoord(0,1,bottom,1)
        -- Preserve header/footer proportions; only the middle rails extend vertically.
        local width=760/(1-2*side)
        local rail=width*side;local header=width*top;local footer=width*(1-bottom)
        T.width=width;T.height=header+650+footer;T.rail=rail;T.header=header
        T.shell:SetSize(T.width,T.height)
        T.frame:ClearAllPoints();T.frame:SetPoint("TOPLEFT",T.shell,"TOPLEFT",rail,-header)
        T.backing:ClearAllPoints()
        T.backing:SetPoint("TOPLEFT",T.shell,"TOPLEFT",rail-32,-header+32)
        T.art[1]:SetSize(width,header)
        T.art[2]:ClearAllPoints();T.art[2]:SetPoint("TOPLEFT",0,-header);T.art[2]:SetSize(rail,650)
        T.art[3]:ClearAllPoints();T.art[3]:SetPoint("TOPLEFT",width-rail,-header);T.art[3]:SetSize(rail,650)
        T.art[4]:ClearAllPoints();T.art[4]:SetPoint("TOPLEFT",0,-header-650);T.art[4]:SetSize(width,footer)
        T.Fit()
        local r,g,b=h and 1 or .25,h and .3 or .65,h and .12 or 1
        for _,t in ipairs(T.fx) do t:SetVertexColor(r,g,b) end
    end
    T.StyleButtons();T.StyleToggles();T.Animate(T.age or 0)
end
function T.Animate(age)
    if T.failed or not T.shell then return end
    local quiet=CinematicTaxiDB.reducedMotion
    local col=quiet and 0 or math.floor(age*5)%4
    for _,b in ipairs(T.toggles) do
        if b.ctFactionToggle and b:IsShown() then
            local row=(T.theme=="Horde" and 2 or 0)+(b:GetChecked() and 1 or 0)
            local cell=row*4+col
            if b.ctThemeCell~=cell then
                b.ctThemeCell=cell;b.ctFactionToggle:SetTexCoord(col/4+.006,(col+1)/4-.006,row/4+.045,row/4+.225)
            end
        end
    end
    for i,t in ipairs(T.fx) do
        local phase=quiet and .5 or (age*.12+i*.13)%1
        t:ClearAllPoints();t:SetPoint("CENTER",T.shell,"TOPLEFT",i%2==0 and T.rail*.65 or T.width-T.rail*.65,-(T.header+25+phase*600))
        t:SetAlpha(quiet and .12 or math.sin(phase*math.pi)*.45)
    end
end
function T.Fail(err)
    if T.failed then return end
    T.failed=true
    if T.shell then T.shell:SetScript("OnUpdate",nil) end
    if T.backing then T.backing:Hide() end
    if T.frame and T.frame.SetBackdrop and T.frame.ctNativeBackdrop then
        T.frame:SetBackdrop(T.frame.ctNativeBackdrop)
        T.frame:SetBackdropColor(.025,.055,.085,.98)
        T.frame:SetBackdropBorderColor(.65,.73,.8,1)
    end
    for _,t in ipairs(T.art or {}) do t:Hide() end
    for _,t in ipairs(T.fx or {}) do t:Hide() end
    for _,b in ipairs(T.toggles) do
        if b.ctFactionToggle then b.ctFactionToggle:Hide() end
        local normal=b.GetNormalTexture and b:GetNormalTexture();if normal then normal:SetAlpha(1) end
        local checked=b.GetCheckedTexture and b:GetCheckedTexture();if checked then checked:SetAlpha(1) end
    end
    DEFAULT_CHAT_FRAME:AddMessage("CinematicTaxi: theme disabled; settings remain usable. "..tostring(err))
end
function T.SafePrepare(f)
    local ok,err=pcall(T.Prepare,f)
    if not ok then T.Fail(err) end
end
function T.SafeRefresh()
    local ok,err=pcall(T.Refresh)
    if not ok then T.Fail(err) end
end

function T.Fit()
    if not T.shell or not T.width then return end
    local ui=UIParent.GetEffectiveScale and UIParent:GetEffectiveScale() or 1
    local world=WorldFrame.GetEffectiveScale and WorldFrame:GetEffectiveScale() or 1
    local fit=math.min(1,(UIParent:GetWidth()-40)/T.width,(UIParent:GetHeight()-40)/T.height)
    T.shell:SetScale(ui/world*math.max(.1,fit))
end
function T.StyleButtons()
    for _,b in ipairs(T.buttons) do
        if not b.ctFactionFill then
            -- Native hit targets, labels and hover behavior stay intact.
            for _,key in ipairs({"Left","Middle","Right"}) do
                if b[key] then b[key]:SetAlpha(0) end
            end
            for _,getter in ipairs({"GetNormalTexture","GetPushedTexture"}) do
                local t=b[getter] and b[getter](b);if t then t:SetAlpha(0) end
            end
            local edge=tex(b,"Interface\\Buttons\\WHITE8X8","BACKGROUND")
            edge:SetAllPoints(b);edge:SetVertexColor(.65,.48,.2,1)
            local fill=tex(b,"Interface\\Buttons\\WHITE8X8","BORDER")
            fill:SetPoint("TOPLEFT",b,"TOPLEFT",2,-2);fill:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-2,2)
            b.ctFactionFill=fill
        end
        if T.theme=="Horde" then b.ctFactionFill:SetVertexColor(.25,.035,.025,1)
        else b.ctFactionFill:SetVertexColor(.025,.12,.25,1) end
    end
end
