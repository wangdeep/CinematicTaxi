-- Forever journey: observed zones select art; flight endpoints never select it.
local J = {}
_G.CinematicTaxi_Journey = J
local path = "Interface\\AddOns\\CinematicTaxi\\Art\\"
local WIDTH, LEFT, RAIL, BASE = 868, 24, 820, 170
local min, max, sin = math.min, math.max, math.sin
local function clamp(v, a, b) return max(a, min(b, v)) end
local function smooth(v)
    v=clamp(v,0,1); return v*v*(3-2*v)
end
local function mix(a,b,t) return a+(b-a)*t end
local function key(name)
    return type(name) == "string" and string.lower(name:match("^%s*(.-)%s*$")) or ""
end

-- All art coverage lives in the data registry, never in flight paths.
J.registry = CinematicTaxi_ZonePacks or {}
local lookup = {}
for i, pack in ipairs(J.registry) do
    for _, alias in ipairs(pack.aliases) do lookup[key(alias)] = i end
end
function J.Theme(name) return lookup[key(name)] or 0 end

-- A known map name is only a fallback when zone text is unavailable. Never
-- replace an unknown zone with its neighbour or with the flight destination.
function J.Location()
    local name = GetRealZoneText and GetRealZoneText() or ""
    local mapID, mapName
    if C_Map and C_Map.GetBestMapForUnit and C_Map.GetMapInfo then
        mapID = C_Map.GetBestMapForUnit("player")
        local info = mapID and C_Map.GetMapInfo(mapID)
        mapName = info and info.name
    end
    if key(name) == "" then name = mapName or "" end
    return name, mapID
end

function J.Progress(elapsed, duration)
    if type(duration) ~= "number" or duration <= 0 or duration >= math.huge then return nil end
    return clamp(elapsed / duration, 0, .98)
end

function J.Record(name, elapsed, mapID)
    if key(name) == "" then return end
    J.segments = J.segments or {}
    local theme = J.Theme(name)
    local identity = theme > 0 and J.registry[theme].name or name
    local last = J.segments[#J.segments]
    if last and key(last.name) == key(identity) then return end
    if #J.segments >= 64 then J.overflow = true; return end
    elapsed = max(last and last.started or 0, elapsed)
    if last then last.ended = elapsed end
    local planned=J.routePlan and J.routePlan[#J.segments+1]
    if planned and planned.name~=identity then J.routePlan=nil; planned=nil end
    local seconds=planned and planned.duration or 30
    local fillPlan=J.MakeFillerPlan(J.duration,elapsed,planned and planned.duration,RAIL)
    J.segments[#J.segments+1] = {fillPlan=fillPlan,layoutSeconds=seconds,fillerInterval=10,name=identity, rawName=name, mapID=mapID, theme=theme, started=elapsed, seed=(J.sessionSeed or 0)+#J.segments*5+theme*7}
end

function J.Start(ct)
    local screen=UIParent.GetWidth and UIParent:GetWidth() or 1200
    if screen and screen>0 then RAIL=screen*.70; WIDTH=RAIL+LEFT*2 end
    if not ct.isPreview then CinematicTaxiDB.journeySeed=((CinematicTaxiDB.journeySeed or 0)+1)%997 end
    J.sessionSeed=CinematicTaxiDB.journeySeed or 1
    J.duration=J.Progress(0,ct.knownDuration) and ct.knownDuration or nil
    if ct.isPreview and (ct.journeyPreviewZone or ct.journeyPreviewFillers) then J.duration=nil end
    local profiles=CinematicTaxiDB.journeyRoutes
    J.routePlan=not ct.isPreview and profiles and profiles[ct.routeKey] or nil
    J.segments, J.pending, J.overflow = {}, nil, false
    J.tracking, J.clockPoll, J.renderTime, J.displaySpan = true, nil, nil, nil
    J.landing=nil
    if J.frame then
        J.frame:SetParent(ct.hudFrame); J.frame:ClearAllPoints()
        J.Layout(ct)
        J.frame:SetAlpha(1)
    end
    for _,p in ipairs(J.panels or {}) do p.width=nil end
    if J.arrival then J.arrival:Hide() end
    if ct.isPreview then J.Record(ct.journeyPreviewZone or (ct.journeyPreviewFillers and "Elwynn Forest" or "Stormwind"), 0)
    else local name, id = J.Location(); J.Record(name, 0, id) end
end

function J.Sample(ct, flush)
    if not ct or not J.tracking or not ct.isOnTaxi or ct.isPreview then return end
    local name, mapID = J.Location()
    if key(name) == "" then return end
    local elapsed = max(0, GetTime() - ct.flightStart)
    local theme = J.Theme(name)
    local identity = theme > 0 and J.registry[theme].name or name
    local last = J.segments[#J.segments]
    if last and key(last.name) == key(identity) then J.pending=nil; return end
    -- Boundary flicker must settle for half a second; retain its first timestamp.
    if not J.pending or key(J.pending.name) ~= key(identity) then
        J.pending = {name=identity, raw=name, started=elapsed, mapID=mapID}
    end
    if flush or elapsed - J.pending.started >= .5 then
        J.Record(J.pending.raw, J.pending.started, J.pending.mapID)
        J.pending = nil
    end
end

-- Stage changes follow observed zone visits, never a flight route or timer estimate.
function J.Appearance(segment, elapsed, index, segments)
    if segment.arrival or not segment.ended then return 1, 1, "current" end
    local previousAge=max(0,elapsed-segment.ended)
    local nextVisit=segments and index and segments[index+1]
    local olderAt=nextVisit and nextVisit.ended
    if not olderAt then
        local t=smooth(previousAge/2.8)
        return mix(1,.75,t), mix(1,.92,smooth((previousAge-8)/12)), "previous"
    end
    -- Rapid crossings may promote a zone before its first transition finishes.
    -- Start the next transition at that exact interpolated size, without a jump.
    local t=smooth(max(0,olderAt-segment.ended)/2.8)
    local age=smooth(max(0,elapsed-olderAt)/4.5)
    -- Opacity has its own slower clock: keep the last scene bright, hold
    -- older history for 20 seconds, then ease toward a readable 72% floor.
    local atPromotion=mix(1,.92,smooth((olderAt-segment.ended-8)/12))
    local fade=smooth((elapsed-olderAt-20)/30)
    return mix(mix(1,.75,t),.52,age), mix(atPromotion,.72,fade), "history"
end

-- Unknown visits earn a piece every ten seconds, up to six. Known flights
-- use a width-based plan; textures are allocated lazily as pieces reveal.
-- Exit freezes eligibility; an already-started reveal may finish gracefully.
J.maxFillers = 6
-- At the oldest 52% scale a 64-unit tile is still 33 units wide. A maximum
-- 24-unit pitch leaves overlap even in history instead of opening gaps.
function J.MakeFillerPlan(duration,started,zoneSeconds,rail)
    if not J.Progress(0,duration) then return nil end
    local remaining=max(0,duration-started)
    if remaining<=0 then return {count=0,interval=1} end
    local seconds=min(remaining,max(.01,zoneSeconds or remaining))
    local count=max(1,math.ceil(rail*seconds/duration/24))
    local interval=seconds/count
    return {count=min(256,math.ceil(remaining/interval)),plannedCount=count,interval=interval}
end
function J.FillerCount(segment)
    return segment.fillPlan and segment.fillPlan.count or J.maxFillers
end
function J.FillerTime(segment,slot)
    local plan=segment.fillPlan
    return segment.started+(plan and (slot-.5)*plan.interval or slot*(segment.fillerInterval or 10))
end
function J.FillerReveal(segment, elapsed, slot)
    local at=J.FillerTime(segment,slot)
    if slot<1 or slot>J.FillerCount(segment) or (segment.ended and segment.ended<=at) then return 0 end
    return smooth((elapsed-at)/2)
end
function J.FillerGrowth(segment, elapsed)
    local growth=0
    for slot=1,J.FillerCount(segment) do growth=growth+J.FillerReveal(segment,elapsed,slot) end
    return growth
end

-- A brief boundary brush earns scenery, not a landmark. Eligibility is based
-- on this visit's duration, so time after leaving cannot promote old scenery.
-- Main cities always reveal their landmark, even during a brief pass-through.
J.heroDelay = 18
function J.HeroReveal(segment, elapsed, index)
    local pack=J.registry[segment.theme or J.Theme(segment.name)]
    if pack and pack.city then
        if segment.arrival then return 1 end
        return smooth((elapsed-segment.started-.2)/2)
    end
    local dwell=(segment.ended or elapsed)-segment.started
    if dwell<J.heroDelay then return 0 end
    return smooth((elapsed-segment.started-J.heroDelay)/2)
end

function J.Widths(segments, elapsed, width)
    local n,total,weights,widths=#segments,0,{},{}
    if n==0 then return widths end
    local floorWidth=min(48,width/n)
    for i,segment in ipairs(segments) do
        local scale=J.Appearance(segment,elapsed,i,segments)
        local duration=max(1,(segment.ended or elapsed)-segment.started)
        -- Long visits earn bounded space; every other visit keeps its floor.
        weights[i]=scale*(1+min(.15,math.sqrt(duration)/80)+J.FillerGrowth(segment,elapsed)*.12)*(segment.arrival and 2 or 1)*(.55+.45*J.HeroReveal(segment,elapsed,i))
        total=total+weights[i]
    end
    for i=1,n do widths[i]=floorWidth+(width-n*floorWidth)*weights[i]/total end
    return widths
end

local lighting = {
    dawn={1,.78,.68}, day={1,1,1}, dusk={1,.68,.55}, night={.52,.66,.95},
}
function J.TimePeriod(hour)
    if hour >= 6 and hour < 8 then return "dawn" end
    if hour >= 8 and hour < 18 then return "day" end
    if hour >= 18 and hour < 20 then return "dusk" end
    return "night"
end
function J.Lighting(now)
    local mode = CinematicTaxiDB.journeyLighting or "auto"
    if lighting[mode] then return lighting[mode], mode end
    if not J.clockPoll or now-J.clockPoll >= 60 then
        J.clockPoll = now
        local hour, minute
        if GetGameTime then hour, minute = GetGameTime() end
        J.period = type(hour)=="number" and J.TimePeriod(hour+(minute or 0)/60) or "day"
    end
    return lighting[J.period or "day"], J.period or "day"
end
function J.SetLighting(mode)
    if mode ~= "auto" and not lighting[mode] then
        print("CinematicTaxi: /ctaxi light auto|dawn|day|dusk|night"); return
    end
    CinematicTaxiDB.journeyLighting, J.clockPoll = mode, nil
    print("CinematicTaxi journey lighting: " .. mode)
end

function J.Variant(segment, role, occurrence)
    return ((segment.seed or 0)+role*2+math.floor((occurrence or 0)/4))%3+1
end
local function tile(t, pack, role, variant, reveal)
    local file=path.."Zones\\"..pack.id..".tga"
    if t.journeyFile~=file then t:SetTexture(file); t.journeyFile=file end
    local edges=pack.edges and pack.edges[variant]
    local x=edges and edges[role+1] or role/5
    local right=edges and edges[role+2] or (role+1)/5
    local y=(variant-1)/3
    local u1,u2,v1,v2=x+.001,x+.001+(right-x-.002)*(reveal or 1),y+.002,y+1/3-.002
    t:SetTexCoord(u1,u2,v1,v2)
    t.journeyUV={u1,u2,v1,v2}
end
-- Explicit source files, three variants, and four animation frames per variant.
function J.EffectCell(kind,variant,time,phase)
    local row=(variant-1)%3
    local col=math.floor((time+(phase or 0))*(kind=="Smoke" and 1.12 or kind=="Wind" and 5 or 8))%4
    if kind=="Cloud" then col=0 elseif kind=="Leaf" then col=1
    elseif kind=="Snow" then col=2 elseif kind=="Magic" then col=3 end
    return col,row
end
local function effect(t,kind,variant,time,phase)
    local ambient=kind=="Cloud" or kind=="Leaf" or kind=="Snow" or kind=="Magic"
    local file=path.."FX\\"..(ambient and "Ambient" or kind)..".tga"
    if t.journeyFile~=file then t:SetTexture(file); t.journeyFile=file end
    local col,row=J.EffectCell(kind,variant,time,phase)
    t:SetTexCoord(col/4+.003,(col+1)/4-.003,row/3+.003,(row+1)/3-.003)
    t:SetBlendMode((kind=="Fire" or kind=="Lava" or kind=="Magic" or kind=="Wind") and "ADD" or "BLEND")
end
local function texture(parent, layer, file, blend)
    local t = parent:CreateTexture(nil, layer)
    if file then t:SetTexture(file) end
    if blend then t:SetBlendMode(blend) end
    return t
end
local function place(t, x, y, w, h)
    -- Keep even rotated sprite corners inside the 15% screen safe margins.
    local diagonal=math.sqrt(w*w+h*h)
    if diagonal>RAIL then local ratio=RAIL/diagonal; w=w*ratio; h=h*ratio; diagonal=RAIL end
    x=clamp(x,LEFT+diagonal/2,LEFT+RAIL-diagonal/2)
    t:ClearAllPoints(); t:SetPoint("CENTER", J.frame, "TOPLEFT", x, -y); t:SetSize(w,h)
    t.journeyRect={x=x,y=y,w=w,h=h}
    return x,y
end

-- Crop terrain at scene seams; do not squeeze or relocate it into a pile.
local function cropTerrain(t,left,right)
    if not t:IsShown() or not t.journeyRect or not t.journeyUV then return end
    local r,uv=t.journeyRect,t.journeyUV
    local start,finish=max(left,r.x-r.w/2),min(right,r.x+r.w/2)
    if finish<=start then t:Hide(); return end
    local a,b=(start-r.x+r.w/2)/r.w,(finish-r.x+r.w/2)/r.w
    t:SetTexCoord(mix(uv[1],uv[2],a),mix(uv[1],uv[2],b),uv[3],uv[4])
    t:ClearAllPoints(); t:SetPoint("CENTER",J.frame,"TOPLEFT",(start+finish)/2,-r.y)
    t:SetSize(finish-start,r.h)
end

function J.Create(ct)
    if J.frame then return end
    local f = CreateFrame("Frame", nil, ct.hudFrame)
    f:SetSize(WIDTH, 235)
    f:SetPoint("TOPLEFT", ct.hudDestText, "BOTTOMLEFT", 0, -8)
    J.frame, J.panels, J.particles = f, {}, {}
    -- A fine ribbon threads THROUGH the landscape; no large enclosing casing.
    J.rail=texture(f,"BACKGROUND")
    J.rail:SetColorTexture(.15,.23,.35,.65)
    place(J.rail,LEFT+RAIL/2,BASE,RAIL,3)
    J.trail=texture(f,"OVERLAY","Interface\\TargetingFrame\\UI-StatusBar","ADD")
    J.trail:SetPoint("TOPLEFT",f,"TOPLEFT",LEFT,-BASE+2)
    J.trail:SetSize(1,4)
    J.filament=texture(f,"OVERLAY")
    J.filament:SetColorTexture(1,.85,.48,.85)
    J.filament:SetPoint("TOPLEFT",f,"TOPLEFT",LEFT,-BASE)
    J.filament:SetSize(1,1)
    J.marker=texture(f,"OVERLAY",path.."FX\\Ambient.tga","ADD")
    J.halo=texture(f,"BACKGROUND",path.."FX\\Ambient.tga","ADD")
    J.sweep=texture(f,"OVERLAY",path.."FX\\Ambient.tga","ADD")
    J.flourish=texture(f,"OVERLAY",path.."FX\\Ambient.tga","ADD")
    J.mist=texture(f,"OVERLAY",path.."FX\\Ambient.tga","ADD")
    J.departure=texture(f,"OVERLAY",path.."FX\\Ambient.tga","ADD")
    place(J.departure,LEFT,BASE,24,24)
    J.departure:SetVertexColor(1,.8,.35)
    J.runes={}
    for i=1,9 do
        local r=texture(f,"OVERLAY",path.."FX\\Ambient.tga","ADD")
        effect(r,"Magic",i%3+1,0); r:SetRotation(math.pi/4)
        J.runes[i]=r
    end
    for i=1,36 do
        J.particles[i]=texture(f,"OVERLAY",path.."FX\\Ambient.tga","ADD")
    end
    J.wind={}
    for i=1,32 do
        J.wind[i]={base=texture(f,"BACKGROUND"),flow=texture(f,"OVERLAY"),detail=texture(f,"OVERLAY")}
    end
    -- Animate separately from the HUD's timer refresh, with a bounded texture pool.
    local age=0
    f:SetScript("OnUpdate",function(_,dt)
        age=age+dt
        if age>=1/30 then
            local step=age; age=0
            if J.landing then J.LandingTick(step)
            elseif J.tracking and ct.isOnTaxi then J.Render(ct,max(0,GetTime()-ct.flightStart)) end
        end
    end)
    f:Hide()
end

local function panel()
    local p = {before=texture(J.frame,"ARTWORK"), after=texture(J.frame,"ARTWORK"), fillers={},openers={}}
    for slot=1,2 do p.openers[slot]=texture(J.frame,"ARTWORK") end
    for slot=1,J.maxFillers do p.fillers[slot]=texture(J.frame,"ARTWORK") end
    -- Large landmarks form the backdrop; side pieces and accumulated terrain
    -- stay on ARTWORK above them to compose a foreground around the hero.
    p.hero=texture(J.frame,"BACKGROUND")
    p.fx={}
    for slot=1,8 do p.fx[slot]=texture(J.frame,"OVERLAY") end
    p.anchors={}
    p.neutral=texture(J.frame,"ARTWORK")
    p.neutral:SetColorTexture(.45,.56,.7,.35)
    function p:Hide()
        self.hero:Hide(); self.before:Hide(); self.after:Hide(); self.neutral:Hide()
        for _,t in ipairs(self.fillers) do t:Hide() end
        for _,t in ipairs(self.openers) do t:Hide() end
        for _,t in ipairs(self.fx) do t:Hide() end
    end
    return p
end

function J.AnimatePanel(p,pack,segment,time,tint)
    local hx,hy,hs=p.heroX,p.heroY,p.heroSize
    local a=p.sceneAlpha or 0
    local variant=J.Variant(segment,0)
    local function emit(slot,kind,x,y,w,h,opacity,phase)
        local t=p.fx[slot]
        effect(t,kind,((variant+slot-2)%3)+1,time,phase)
        place(t,x,y,w,h); t:SetRotation(0)
        t:SetVertexColor(1,1,1); t:SetAlpha(a*opacity); t:Show()
    end
    -- Slow clouds drift behind/around the skyline independently of terrain.
    for slot=1,2 do
        local phase=(time*.025+slot*.43)%1
        emit(slot,"Cloud",p.regionX+p.regionW*phase,BASE-hs*.72-slot*8,hs*.65,hs*.3,.24,0)
    end
    local chimney=pack.chimney
    local anchor=chimney and p.anchors[chimney.role]
    if anchor and chimney.points then
        local point=chimney.points[anchor.variant]
        local edges=pack.edges[anchor.variant]
        local left,right=edges[chimney.role+1]+.001,edges[chimney.role+2]-.001
        local u=(point[1]-left)/(right-left)
        local v=(point[2]-(anchor.variant-1)/3-.002)/(1/3-.004)
        if u <= (anchor.reveal or 1) then
            local sx=anchor.x+(u-.5)*anchor.w
            local sy=anchor.y+(v-.5)*anchor.h
            local sw,sh=anchor.w*.18,anchor.h*.38
            -- Smoke's painted foot is near 92% of its cell height. Keep it
            -- fixed at the chimney mouth; only the plume changes frames.
            emit(3,"Smoke",sx,sy-sh*.42,sw,sh,.72,0)
        end
    end
    -- Fire/lava need reviewed artwork anchors too. Never scatter flames on
    -- arbitrary buildings just because the zone has an industrial biome.
    -- Living window/moonwell/forge light, using a soft sprite rather than a quad.
    emit(8,"Magic",hx,hy+hs*.18,hs*.32,hs*.24,.18+.09*sin(time*2),0)
    p.fx[8]:SetVertexColor(pack.color[1],pack.color[2],pack.color[3])
end

function J.Render(ct, elapsed)
    if ct.isPreview and ct.journeyPreviewFillers then elapsed=elapsed*3 end
    if ct.isPreview and not ct.journeyPreviewFillers and not ct.journeyPreviewZone then
        -- The only itinerary in this module is an explicitly labelled ground demo.
        local demo={"Stormwind","Elwynn Forest","Burning Steppes","Searing Gorge","Dun Morogh","Ironforge"}
        local target=min(#demo,math.floor(elapsed/5)+1)
        for i=#J.segments+1,target do J.Record(demo[i],(i-1)*5) end
    end
    local segments=J.segments or {}
    local duration=J.duration
    local progress=J.landing and 1 or J.Progress(elapsed,duration)
    local tint=J.Lighting(GetTime())
    local layout,total={},0
    for i,segment in ipairs(segments) do
        if not J.panels[i] then J.panels[i]=panel() end
        -- Fixed footprint: age changes the illustration's scale, never the
        -- space allocated to its neighbours. No one-pixel width initialization.
        local width=240+J.FillerGrowth(segment,elapsed)*25
        if duration then
            width=clamp(RAIL*(segment.layoutSeconds or 30)/duration,140,300)
            -- The departure has no space to its left. Reserve enough room for
            -- its enlarged hero and two side pieces instead of clamping all
            -- three onto the same point at the safe margin.
            if i==1 then
                local pack=J.registry[segment.theme or J.Theme(segment.name)]
                width=max(width,pack and pack.city and 320 or 260)
            end
            layout[i]={x=LEFT+RAIL*clamp(segment.started/duration,0,1)-width/2,w=width}
        else
            layout[i]={x=LEFT+total,w=width}
            total=total+width
        end
    end
    local squeeze=not duration and min(1,RAIL/max(1,total)) or 1
    for i,v in ipairs(layout) do
        if duration then
            v.x=clamp(v.x,LEFT,LEFT+RAIL-v.w)
            local originalX=v.x
            local previous=layout[i-1]
            -- Closely spaced entry timestamps must not stack full dioramas.
            -- Keep a small connecting overlap, without moving earlier scenes.
            if previous then
                v.x=min(LEFT+RAIL-v.w,max(v.x,previous.x+previous.w-32))
            end
            v.offset=v.x-originalX
        else v.x=LEFT+(v.x-LEFT)*squeeze; v.w=v.w*squeeze end
    end
    local lastLayout=layout[#layout]
    local activeW=lastLayout and lastLayout.w or 0
    local cursor=progress and LEFT+RAIL*progress or LEFT+min(RAIL,total)
    J.entryCursor=cursor
    J.displaySpan=duration and RAIL or min(RAIL,total)
    local x=LEFT
    for i,segment in ipairs(segments) do
        local p=J.panels[i]
        p:Hide(); p.anchors={}
        x=layout[i].x
        local w=layout[i].w
        p.width=w
        p.layoutX,p.layoutW=x,w
        local scale, alpha=J.Appearance(segment,elapsed,i,segments)
        local pack=J.registry[segment.theme or J.Theme(segment.name)]
        if pack then
            -- Timeline allocation separates zones; it must not stretch a zone's
            -- individual cutouts apart. Compose a bounded, overlapping diorama
            -- inside that allocation, growing only as actual fillers arrive.
            -- Use this compact allocation directly: no unused spacer around scenes.
            local entered=max(0,elapsed-segment.started)
            if segment.arrival then entered=max(entered,5) end
            local reveal=smooth(entered/1.6)
            local heroReveal=J.HeroReveal(segment,elapsed,i)
            local afterReveal=smooth((entered-2)/2)
            -- Keep revealing even if a quick boundary crossing ended this visit.
            local size=min(120*scale,w*.68)*1.5*(pack.city and 1.5 or 1)
            local terrainSize=min(86*scale,w*.46)*1.5
            local sideSize=terrainSize*(pack.city and 1.5 or 1)
            local growth=J.FillerGrowth(segment,elapsed)
            local spread=duration and 0 or clamp(growth/3,0,1)
            local motion=segment.ended and .22 or 1
            local drift=sin(elapsed*.55+i)*3*motion
            tile(p.before,pack,1,J.Variant(segment,1),max(.001,reveal))
            tile(p.after,pack,2,J.Variant(segment,2),max(.001,afterReveal)); tile(p.hero,pack,0,J.Variant(segment,0))
            local beforeX=x+w*mix(.35,.22,heroReveal)+drift
            local afterX=x+w*mix(.65,mix(.79,.48,spread),heroReveal)-drift*.6
            beforeX=place(p.before,beforeX-sideSize*(1-reveal)/2,BASE-17*scale, max(.1,sideSize*reveal),sideSize*.8)+sideSize*(1-reveal)/2
            afterX=place(p.after,afterX-sideSize*(1-afterReveal)/2,BASE-11*scale,max(.1,sideSize*afterReveal),sideSize*.8)+sideSize*(1-afterReveal)/2
            -- Four terrain types establish the zone before the delayed
            -- hero reveal. Opening scenery remains as its foreground foundation.
            for slot,t in ipairs(p.openers) do
                local r=i==1 and pack.city and 0 or smooth((entered-slot*2)/1.5)
                if r>0 then
                    local role=slot+2
                    tile(t,pack,role,J.Variant(segment,role),r)
                    local cx=x+w*.5+(slot==1 and -1 or 1)*terrainSize*.24
                    local fullX=place(t,cx-terrainSize*(1-r)/2,BASE-4*scale,max(.1,terrainSize*r),terrainSize*.72)+terrainSize*(1-r)/2
                    t:SetVertexColor(tint[1],tint[2],tint[3]); t:SetAlpha(alpha*r*.9); t:Show()
                    p.anchors[role]={x=fullX,y=BASE-4*scale,w=terrainSize,h=terrainSize*.72,variant=J.Variant(segment,role),reveal=r}
                end
            end
            for slot=1,J.FillerCount(segment) do
                local r=J.FillerReveal(segment,elapsed,slot)
                if duration then
                    -- Opening side pieces already cover this part of the rail.
                    -- Skip redundant stamps there; keep later stamps on their
                    -- original timeline positions without chasing the timer.
                    local stamp=LEFT+RAIL*clamp(J.FillerTime(segment,slot)/duration,0,1)+(layout[i].offset or 0)
                    if stamp<x+w*.79 then r=0 end
                end
                if r>0 then
                    local t=p.fillers[slot]
                    if not t then
                        -- Keep the pool contiguous even when opening stamps
                        -- are skipped, so every texture is hidden on reuse.
                        while #p.fillers<slot do
                            local filler=texture(J.frame,"ARTWORK")
                            filler:Hide(); p.fillers[#p.fillers+1]=filler
                        end
                        t=p.fillers[slot]
                    end
                    local role=(slot+1)%4+1
                    tile(t,pack,role,J.Variant(segment,role,slot),r)
                    local fw=(duration and 64*scale or min((52+(slot%3)*9)*scale,w*.32))*1.5
                    local fh=fw*(role%2==0 and .8 or 1.05)
                    -- New pieces unfold on the right; established fillers ease
                    -- closer together as the strip reaches its fixed budget.
                    local position=min(.93,.55+.38*slot/max(1,growth))
                    local cx
                    if duration then
                        -- Stamp each filler at its scheduled time; already
                        -- placed pieces never chase the moving progress edge.
                        cx=LEFT+RAIL*clamp(J.FillerTime(segment,slot)/duration,0,1)+(layout[i].offset or 0)
                        cx=clamp(cx,LEFT+fw/2,LEFT+RAIL-fw/2)
                    else cx=clamp(x+w*position,x+fw/2,x+w-fw/2) end
                    cx=place(t,cx-fw*(1-r)/2,BASE-9*scale-(slot%2)*8*scale, max(.1,fw*r),fh)+fw*(1-r)/2
                    t:SetVertexColor(tint[1],tint[2],tint[3])
                    t:SetAlpha(alpha*r*(.65+(slot%2)*.12)); t:Show()
                    p.anchors[role]={x=cx,y=BASE-9*scale-(slot%2)*8*scale,w=fw,h=fh,variant=J.Variant(segment,role,slot),reveal=r}
                end
            end
            p.anchors[1]={x=beforeX,y=BASE-17*scale,w=sideSize,h=sideSize*.8,variant=J.Variant(segment,1),reveal=reveal}
            p.anchors[2]={x=afterX,y=BASE-11*scale,w=sideSize,h=sideSize*.8,variant=J.Variant(segment,2),reveal=afterReveal}
            local lift=(1-heroReveal)*48
            local overshoot=sin(heroReveal*math.pi)*.12
            local hx=x+w*mix(.5,.30,spread)
            local hy=BASE-size*.40+lift
            local hs=size*(.85+.15*heroReveal+overshoot)
            hx,hy=place(p.hero,hx,hy,hs,hs)
            p.heroX,p.heroY,p.heroSize=hx,hy,hs
            p.anchors[0]={x=hx,y=hy,w=hs,h=hs,variant=J.Variant(segment,0),reveal=1}
            p.regionX,p.regionW,p.sceneAlpha=x,w,alpha*heroReveal
            p.before:SetVertexColor(tint[1],tint[2],tint[3]); p.before:Show()
            p.after:SetVertexColor(tint[1],tint[2],tint[3]); p.after:Show()
            p.hero:SetVertexColor(tint[1],tint[2],tint[3]); p.hero:Show()
            p.before:SetAlpha(alpha*reveal*.9)
            p.after:SetAlpha(alpha*afterReveal*.9)
            p.hero:SetAlpha(alpha*heroReveal)
            -- Neighboring batches share a seam through their connecting overlap.
            -- The same bounds apply to side pieces, opening terrain and timed fillers.
            local sceneLeft=i>1 and x+16 or LEFT
            local sceneRight=layout[i+1] and layout[i+1].x+16 or LEFT+RAIL
            sceneRight=max(sceneLeft,sceneRight)
            p.terrainLeft,p.terrainRight=sceneLeft,sceneRight
            cropTerrain(p.before,sceneLeft,sceneRight)
            cropTerrain(p.after,sceneLeft,sceneRight)
            for _,t in ipairs(p.openers) do cropTerrain(t,sceneLeft,sceneRight) end
            for _,t in ipairs(p.fillers) do cropTerrain(t,sceneLeft,sceneRight) end
            J.AnimatePanel(p,pack,segment,elapsed,tint)
        else
            -- Unmapped zones remain visible and recorded; never borrow city art.
            place(p.neutral,x+w/2,BASE-6,w,12); p.neutral:SetAlpha(alpha); p.neutral:Show()
        end
        x=x+w
    end
    for i=#segments+1,#J.panels do J.panels[i]:Hide(); J.panels[i].width=nil end
    local last=segments[#segments]
    local pack=last and J.registry[last.theme or J.Theme(last.name)]
    local color=pack and pack.color or {.6,.75,1}
    local head=clamp(x,LEFT+1,LEFT+RAIL)
    J.head=head
    J.DrawWind(ct,elapsed,color)
    local magicHead=cursor
    for n,t in ipairs({J.marker,J.sweep,J.flourish,J.halo,J.departure}) do effect(t,"Magic",n%3+1,elapsed) end
    effect(J.mist,"Cloud",2,elapsed)
    J.trail:SetWidth(head-LEFT); J.filament:SetWidth(head-LEFT)
    J.trail:SetVertexColor(color[1],color[2],color[3],.65+.15*sin(elapsed*2))
    place(J.marker,magicHead,BASE,18,46); J.marker:SetAlpha(.8+.2*sin(elapsed*3))
    J.marker:SetVertexColor(color[1],color[2],color[3])
    local activeWidth=activeW>0 and activeW or 100
    local activeLeft=head-activeWidth
    local entered=last and max(0,elapsed-last.started) or 0
    local sweep=smooth(entered/1.6)
    place(J.sweep,activeLeft+activeWidth*sweep,BASE,22,70)
    J.sweep:SetAlpha(entered<1.6 and sin(sweep*math.pi) or 0)
    local burst=clamp((entered-.7)/2.5,0,1)
    place(J.flourish,activeLeft+activeWidth/2,BASE-45,30+burst*160,30+burst*160)
    J.flourish:SetRotation(elapsed*.65)
    J.flourish:SetVertexColor(color[1],color[2],color[3])
    J.flourish:SetAlpha(sin(burst*math.pi)*.75)
    place(J.mist,activeLeft+activeWidth/2,BASE-18-burst*28,activeWidth*1.25,35+burst*50)
    J.mist:SetAlpha(sin(burst*math.pi)*.5)
    J.mist:SetVertexColor(color[1],color[2],color[3])
    place(J.halo,head-activeWidth/2+sin(elapsed*.8)*14,BASE-40+sin(elapsed*1.1)*8,170+sin(elapsed*1.3)*25,130)
    J.halo:SetRotation(elapsed*.35)
    J.halo:SetVertexColor(color[1],color[2],color[3]); J.halo:SetAlpha(.2+.1*sin(elapsed*1.5))
    for i,r in ipairs(J.runes) do
        local phase=elapsed*1.3+i*.7
        local offset=(i-5)*8
        place(r,clamp(magicHead+offset+sin(phase)*7,LEFT,LEFT+RAIL),BASE-14-math.abs(offset)*.28+math.cos(phase)*8,10+sin(phase)*2,10+sin(phase)*2)
        r:SetRotation(phase)
        r:SetAlpha(.3+.4*(.5+.5*sin(elapsed*3-i*.5)))
    end
    -- First 24 particles belong to the present, last 12 to the previous visit.
    -- Old history retains its illustration without noisy perpetual effects.
    for i,t in ipairs(J.particles) do
        local previous=i>24 and #segments>1
        local s=previous and segments[#segments-1] or last
        local fxPack=s and J.registry[s.theme or J.Theme(s.name)]
        local biome=fxPack and fxPack.biome or "wind"
        local c=fxPack and fxPack.color or color
        local scenePanel=J.panels[previous and #segments-1 or #segments]
        local regionWidth=scenePanel and scenePanel.regionW or activeWidth
        local regionLeft=scenePanel and scenePanel.regionX or activeLeft
        local phase=(elapsed*(.12+(i%4)*.02)+i*.618)%1
        local px=regionLeft+(i%11)/11*regionWidth+sin(elapsed+i)*7
        local py=BASE-12-phase*(45+(i%5)*13)
        local size=7+(i%3)*3
        local kind="Magic"
        if biome=="snow" then
            kind="Snow"; py=BASE-100+phase*95; px=px+sin(phase*6+i)*10
        elseif biome=="forest" or biome=="grass" or biome=="jungle" then
            kind="Leaf"; py=BASE-85+phase*80; px=px+sin(phase*5+i)*14
        elseif biome=="volcanic" or biome=="industrial" or biome=="forge" then
            kind="Magic"; size=size*.45 -- tiny drifting embers, not detached flame tongues
        end
        effect(t,kind,((s and s.seed or 0)+i)%3+1,elapsed,i*.23)
        if kind=="Magic" then t:SetVertexColor(c[1],c[2],c[3]) else t:SetVertexColor(1,1,1) end
        t:SetRotation(elapsed*.4+i)
        place(t,px,py,size,size)
        t:SetAlpha(sin(phase*math.pi)*(previous and .25 or .65))
        if not last or (i>24 and not previous) then t:SetAlpha(0) end
    end
end

-- Full ribbon width is 70% of the UI viewport, centered horizontally.
-- Resize the layout instead of scaling all the scenery up with the monitor.
function J.Layout(ct)
    local screen=UIParent.GetWidth and UIParent:GetWidth() or 1200
    if not screen or screen<=0 then screen=1200 end
    RAIL=screen*.70; WIDTH=RAIL+LEFT*2
    J.railWidth=RAIL
    -- The cinematic HUD can be parented to WorldFrame, whose scale differs
    -- from UIParent. Match UIParent units before using its screen width.
    local uiScale=UIParent:GetEffectiveScale()
    local parentScale=ct.hudFrame:GetEffectiveScale()
    J.frame:SetScale(uiScale/parentScale); J.frame:SetSize(WIDTH,235)
    -- The rail sits 89 UI units above the bottom (235-170+24), leaving
    -- clearance for the hanging scenery and animated wind beneath it.
    J.frame:ClearAllPoints(); J.frame:SetPoint("BOTTOM",UIParent,"BOTTOM",0,24)
    if ct and ct.hudDestText then
        ct.hudDestText:ClearAllPoints()
        ct.hudDestText:SetPoint("TOPLEFT",ct.hudFrame,"TOPLEFT",0,0)
        ct.hudDestText:SetWidth(400); ct.hudDestText:SetJustifyH("LEFT")
    end
    J.rail:Hide(); J.trail:Hide(); J.filament:Hide()

end

function J.DrawWind(ct,elapsed,color)
    local progress=J.landing and 1 or J.Progress(elapsed,ct.knownDuration)
    if ct.isPreview then progress=clamp(elapsed/30,0,1) end
    J.ribbonProgress=progress
    local step=RAIL/32
    for i,layer in ipairs(J.wind) do
        local u=(i-.5)/32
        local x=LEFT+(i-.5)*step
        local wave=sin(elapsed*1.4-i*.45)
        local fill=progress and smooth((progress-(i-1)/32)*32) or 0
        local breeze=.5+.5*sin(elapsed*2-i*.5)
        effect(layer.base,"Wind",i%3+1,elapsed,i*.17)
        place(layer.base,x,BASE,step*1.65,32)
        layer.base:SetVertexColor(.55,.78,1); layer.base:SetAlpha(.09)
        effect(layer.flow,"Wind",i%3+1,elapsed,i*.17)
        place(layer.flow,x+wave*3,BASE+wave*3,step*1.7,34+wave*4)
        layer.flow:SetRotation(wave*.06)
        layer.flow:SetVertexColor(.65+color[1]*.35,.75+color[2]*.25,1)
        layer.flow:SetAlpha(progress and fill*(.40+.15*breeze) or .08+.15*breeze)
        -- Completed portions gradually acquire a second, finer interlaced layer.
        effect(layer.detail,"Wind",(i+1)%3+1,elapsed*.7,i*.31)
        place(layer.detail,x-wave*4,BASE-5-wave*3,step*1.3,20)
        layer.detail:SetRotation(-wave*.10)
        layer.detail:SetVertexColor(1,.83,.5)
        local maturity=progress and smooth((progress-u)*5) or 0
        layer.detail:SetAlpha(maturity*(.22+.12*breeze))
    end
end

function J.Update(ct, elapsed, showBar)
    if not ct.hudFrame then return end
    if not CinematicTaxiDB.journeyArt or not showBar then
        if J.frame then J.frame:Hide() end
        if ct.hudDestText then
            ct.hudDestText:ClearAllPoints(); ct.hudDestText:SetPoint("TOPLEFT",ct.hudFrame,"TOPLEFT",0,0)
            ct.hudDestText:SetWidth(400); ct.hudDestText:SetJustifyH("LEFT")
        end
        return
    end
    J.Create(ct)
    J.Layout(ct)
    J.frame:Show(); ct.barContainer:Hide()
    J.Render(ct,elapsed)
    if ct.hudTimerText then
        ct.hudTimerText:ClearAllPoints(); ct.hudTimerText:SetPoint("TOPLEFT",ct.hudDestText,"BOTTOMLEFT",2,-6)
        if not J.Progress(elapsed,ct.knownDuration) then ct.hudTimerText:SetText("Learning route - "..math.floor(elapsed).."s elapsed") end
    end
end

local zoneEvents=CreateFrame("Frame")
for _,event in ipairs({"ZONE_CHANGED","ZONE_CHANGED_INDOORS","ZONE_CHANGED_NEW_AREA"}) do zoneEvents:RegisterEvent(event) end
zoneEvents:SetScript("OnEvent",function() J.Sample(CinematicTaxi_CT) end)
local sampleElapsed=0
zoneEvents:SetScript("OnUpdate",function(_,dt)
    sampleElapsed=sampleElapsed+dt
    if sampleElapsed>=.5 then sampleElapsed=0; J.Sample(CinematicTaxi_CT) end
end)

function J.Report()
    local segments=J.tracking and J.segments or CinematicTaxiDB.lastJourney
    print("CinematicTaxi observed zones (not a predicted flight path):")
    for _,s in ipairs(segments or {}) do
        print(string.format("%s: %.1fs to %s | art %s | map %s",s.name,s.started,s.ended and string.format("%.1fs",s.ended) or "now",J.Theme(s.name)>0 and "hero + terrain" or "unmapped",tostring(s.mapID or "unavailable")))
    end
    if J.overflow then print("Journey reached the 64-zone display limit.") end
end

-- A completed journey briefly lives outside the cinematic parent. Camera/UI
-- restoration still happens immediately; no input is captured by this flourish.
function J.LandingTheme(destination)
    if type(destination)~="string" then return 0 end
    local exact=J.Theme(destination)
    if exact>0 then return exact end
    -- Taxi labels such as "Stormwind, Elwynn" are exact endpoint evidence at
    -- successful landing only. Never use them to select art while flying.
    return J.Theme(destination:match("^([^,]+)"))
end

function J.LandingTick(dt)
    local finish=J.landing
    if not finish then return end
    finish.age=finish.age+dt
    local t=finish.age
    -- Keep scene animation alive during the hold; no taxi/preview simulation.
    J.Render(finish.ct,finish.elapsed+t)
    local head=J.head or LEFT
    place(J.sweep,LEFT+(head-LEFT)*smooth(t/1.5),BASE,40,140)
    J.sweep:SetAlpha(t<1.5 and sin(clamp(t/1.5,0,1)*math.pi) or 0)
    J.frame:SetAlpha(1-smooth((t-3)/1.5))
    if t>=4.5 then
        J.frame:Hide(); J.frame:SetAlpha(1); J.landing=nil
        if J.landingKeys then J.landingKeys:Hide() end
    end
end

function J.Finish(completed, interrupted, destination)
    local ct=CinematicTaxi_CT
    if J.tracking then
        J.Sample(ct,true)
        local elapsed=max(0,GetTime()-ct.flightStart)
        if completed and not interrupted and not ct.isPreview then
            local theme=J.LandingTheme(destination)
            if theme>0 and J.registry[theme].city then J.Record(J.registry[theme].name,elapsed) end
        end
        local last=J.segments[#J.segments]
        if last then
            last.ended=max(last.started,elapsed)
            if completed and not interrupted and not ct.isPreview then last.arrival=true end
        end
        if not ct.isPreview then CinematicTaxiDB.lastJourney=J.segments end
        if completed and not interrupted and not ct.isPreview and ct.routeKey and elapsed>0 and elapsed<3600 then
            CinematicTaxiDB.journeyRoutes=CinematicTaxiDB.journeyRoutes or {}
            local profile={}
            for _,segment in ipairs(J.segments) do
                profile[#profile+1]={name=segment.name,duration=max(0,(segment.ended or elapsed)-segment.started)}
            end
            CinematicTaxiDB.journeyRoutes[ct.routeKey]=profile
        end
        J.tracking=false
    end
    if not J.frame then return end
    J.landing=nil
    if not completed or interrupted or ct.isPreview or not CinematicTaxiDB.journeyArt or not CinematicTaxiDB.hudEnabled or not J.frame:IsShown() then
        J.frame:Hide(); return
    end
    -- Preserve screen position when escaping the HUD that core cleanup hides.
    local scale=J.frame:GetEffectiveScale()/WorldFrame:GetEffectiveScale()
    local left,top=J.frame:GetLeft(),J.frame:GetTop()
    if not left or not top then J.frame:Hide(); return end
    J.frame:SetParent(WorldFrame); J.frame:ClearAllPoints()
    J.frame:SetScale(scale)
    J.frame:SetPoint("TOPLEFT",WorldFrame,"BOTTOMLEFT",left*scale,top*scale)
    J.frame:SetAlpha(1)
    local elapsed=max(0,GetTime()-ct.flightStart)
    -- Force a final complete composition even if city detection arrived at touchdown.
    J.renderTime=nil
    for _,p in ipairs(J.panels) do p.width=nil end
    J.Render(ct,elapsed)
    J.landing={age=0,elapsed=elapsed,ct={isPreview=false,origin=ct.origin,knownDuration=J.duration},destination=destination or "Destination"}
end
