"""Run with: python -m pip install lupa && python tests/test_compatibility.py.
Uses Lua 5.1 and isolated WoW mocks; does not certify in-game behavior.
"""
from pathlib import Path
from lupa.lua51 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
lua = LuaRuntime(unpack_returned_tuples=True)
lua.execute('''
frames = {}
function string.trim(s) return s:match("^%s*(.-)%s*$") end
local methods = {}
function methods:SetScript(name, fn) self.scripts[name] = fn end
function methods:Hide() self.shown = false end
function methods:Show() self.shown = true end
function methods:IsShown() return self.shown end
function methods:CreateTexture() return CreateFrame() end
function methods:CreateFontString() return CreateFrame() end
for _, name in ipairs({"SetPropagateKeyboardInput", "SetParent", "SetRotation", "SetScale", "SetBlendMode", "RegisterEvent", "SetSize", "SetPoint", "SetAllPoints", "SetColorTexture", "SetText", "SetTexture", "SetTexCoord", "SetVertexColor", "SetJustifyH", "ClearAllPoints", "SetAlpha", "SetFrameLevel"}) do
    methods[name] = function() end
end
function methods:SetWidth(value) self.width = value end
function methods:SetSize(w,h) self.width=w; self.height=h end
function methods:SetAlpha(value) self.alpha=value end
function methods:SetTexture(value) self.texture=value; self.solid=false end
function methods:SetColorTexture(...) self.solid=true end
function methods:SetTexCoord(...) self.uv={...} end
function methods:SetPoint(...) self.point={...} end
function methods:SetRotation(value) self.rotation=value end
function methods:SetScale(value) self.scale=value end
function methods:GetEffectiveScale() return 1 end
function methods:GetLeft() return 30 end
function methods:GetTop() return 900 end
function CreateFrame(_, name)
    local f = setmetatable({scripts = {}, shown = true}, {__index = methods})
    frames[#frames + 1] = f
    if name then _G[name] = f end
    return f
end
UIParent = CreateFrame()
WorldFrame = CreateFrame()
SlashCmdList = {}
DEFAULT_CHAT_FRAME = {AddMessage = function() end}
hooks = {}
function hooksecurefunc(name, fn) hooks[name] = fn; taxiHook = hooks.TakeTaxiNode end
function TaxiRequestEarlyLanding() end
function InCombatLockdown() return false end
function UnitOnTaxi() return false end
function GetTime() return 130 end
function upvalue(fn, wanted)
    for i = 1, 100 do
        local name, value = debug.getupvalue(fn, i)
        if not name then break end
        if name == wanted then return value end
    end
    error("Missing upvalue: " .. wanted)
end
''')
for filename in ("CinematicTaxi.lua", "CinematicTaxiOptions.lua"):
    lua.execute((ROOT / filename).read_text(encoding="utf-8-sig"))

lua.execute('''
local event = CTEventFrame.scripts.OnEvent
upvalue(event, "InitDB")()
local init = upvalue(event, "InitDB")
CinematicTaxiDB.bar = {width = 450, fillR = .9, sparkEnabled = false}
init()
assert(CinematicTaxiDB.bar.scale == 150)
assert(CinematicTaxiDB.bar.fillR == .9 and CinematicTaxiDB.bar.sparkEnabled == false)
assert(CinematicTaxiDB.bar.fillG ~= nil)
CinematicTaxiDB.bar = "invalid"
init()
assert(type(CinematicTaxiDB.bar) == "table")
upvalue(event, "SetupTaxiHook")()
local ct = CinematicTaxi_CT
function NumTaxiNodes() return 2 end
function TaxiNodeName(i) return ({"Origin", "Destination"})[i] end
function TaxiNodeGetType(i) return i == 1 and "CURRENT" or "REACHABLE" end
CinematicTaxiDB.routeTimes["Origin::Destination"] = 90
taxiHook(2)
assert(ct.routeKey == "Origin::Destination" and ct.knownDuration == 90)
taxiHook(99)
assert(ct.destination == nil and ct.routeKey == nil and ct.knownDuration == nil)

local stop = upvalue(upvalue(event, "OnTaxiEnd"), "StopCinematic")
local stopTimer = upvalue(stop, "StopFlightTimer")
ct.routeKey, ct.flightStart = "Origin::Destination", 100
stopTimer(false)
assert(CinematicTaxiDB.routeTimes[ct.routeKey] == 90, "cancel overwrote duration")
stopTimer()
assert(CinematicTaxiDB.routeTimes[ct.routeKey] == 90, "preview overwrote duration")
stopTimer(true)
assert(CinematicTaxiDB.routeTimes[ct.routeKey] == 30, "landing did not learn duration")
hooks.TaxiRequestEarlyLanding()
CinematicTaxiDB.routeTimes[ct.routeKey] = 90
stopTimer(true)
assert(CinematicTaxiDB.routeTimes[ct.routeKey] == 90, "early landing overwrote duration")
taxiHook(2)
assert(ct.routeInterrupted == false)
event(CTEventFrame, "PLAYER_LEAVING_WORLD")
stopTimer(true)
assert(CinematicTaxiDB.routeTimes[ct.routeKey] == 90, "loading screen overwrote duration")

-- Exercise restoration through the real start/stop functions with UI-only mocks.
function wipe(t) for k in pairs(t) do t[k] = nil end end
for _, name in ipairs({"MoveViewLeftStop", "MoveViewRightStop", "MoveViewUpStop", "MoveViewDownStop", "MoveViewRightStart", "MoveViewLeftStart", "FlipCameraYaw"}) do
    _G[name] = function() end
end
local zoomCalls = 0
function CameraZoomIn() zoomCalls = zoomCalls + 1 end
function CameraZoomOut() zoomCalls = zoomCalls + 1 end
ct.savedZoomDist = 10
CinematicTaxiDB.restoreZoom = false
stop()
assert(zoomCalls == 0, "restoreZoom=false was ignored")

-- Set the private visibility snapshot to represent a previously hidden UI.
local restore = upvalue(stop, "RestoreUI")
local function setSavedUI(value)
    for i = 1, 10 do
        local name = debug.getupvalue(restore, i)
        if name == "savedUIShown" then debug.setupvalue(restore, i, value); return end
    end
    error("No visibility snapshot")
end
UIParent:Hide(); setSavedUI(false); restore()
assert(not UIParent:IsShown(), "restoration exposed previously hidden UI")
setSavedUI(true); restore()
assert(UIParent:IsShown(), "restoration left UI hidden")

function InCombatLockdown() return true end
upvalue(event, "OnTaxiStart")()
assert(not ct.isOnTaxi, "cinematic started during combat")
SlashCmdList.CINEMATICTAXI("test")
assert(not ct.isOnTaxi, "preview started during combat")
function InCombatLockdown() return false end
function UnitOnTaxi() return true end
SlashCmdList.CINEMATICTAXI("test")
assert(not ct.isOnTaxi, "preview started on a real taxi")

local build = upvalue(CinematicTaxi_GUI.Toggle, "BuildOptionsFrame")
local addPicker = upvalue(build, "AddColorPicker")
local r, g, b = .1, .2, .3
local function setRGB(nr, ng, nb) r, g, b = nr, ng, nb end
local function makeButton()
    local first = #frames
    addPicker(UIParent, "Color", UIParent, 0, 0,
        function() return r end, function() return g end, function() return b end, setRGB)
    return frames[first + 2]
end
ColorPickerFrame = CreateFrame()
function ColorPickerFrame:GetColorRGB() return .7, .8, .9 end
function ColorPickerFrame:SetupColorPickerAndShow(info) self.info = info; self:Show() end
makeButton().scripts.OnClick()
ColorPickerFrame.info.swatchFunc()
assert(r == .7 and g == .8 and b == .9)
ColorPickerFrame.info.cancelFunc({r = .1, g = .2, b = .3})
assert(r == .1 and g == .2 and b == .3, "modern cancel failed")
ColorPickerFrame.SetupColorPickerAndShow = nil
function ColorPickerFrame:SetColorRGB() end
makeButton().scripts.OnClick()
ColorPickerFrame.func()
assert(r == .7 and g == .8 and b == .9)
ColorPickerFrame.cancelFunc({.1, .2, .3})
assert(r == .1 and g == .2 and b == .3, "legacy cancel failed")
''')
lua.execute('''
local ct = CinematicTaxi_CT
local event = CTEventFrame.scripts.OnEvent
local tick = CTLandingWatcher.scripts.OnUpdate
ct.overlayParent = CreateFrame()
ct.isOnTaxi, ct.isPreview = true, false
ct.routeKey, ct.flightStart, ct.routeInterrupted = "Landing regression", 100, false
function UnitOnTaxi() return true end
event(CTEventFrame, "PLAYER_CONTROL_GAINED")
assert(ct.isOnTaxi, "ended before taxi flag cleared")
tick(CTLandingWatcher, .25)
assert(ct.isOnTaxi, "watcher ended an ongoing flight")
function UnitOnTaxi() return false end
tick(CTLandingWatcher, .25)
assert(not ct.isOnTaxi and not ct.overlayParent:IsShown(), "missed landing left overlays active")
assert(CinematicTaxiDB.routeTimes["Landing regression"] == 30)
tick(CTLandingWatcher, .25)
assert(CinematicTaxiDB.routeTimes["Landing regression"] == 30)

ct.isOnTaxi, ct.isPreview, ct.isPaused = true, true, true
ct.flightStart, ct.routeKey = 110, "Preview regression"
ct.overlayParent:Show()
event(CTEventFrame, "PLAYER_CONTROL_GAINED")
tick(CTLandingWatcher, .25)
assert(ct.isOnTaxi, "ground preview treated as landing")
ct.flightStart = 100
tick(CTLandingWatcher, .25)
assert(not ct.isOnTaxi and not ct.isPaused and not ct.overlayParent:IsShown(), "preview deadline missed")
assert(CinematicTaxiDB.routeTimes["Preview regression"] == nil)
''')
print("PASS: missed/early landing event, overlay cleanup, paused preview deadline")
lua.execute('''
local ct = CinematicTaxi_CT
local stage = ct.GetFlightStage
assert(stage(0, 100, true) == "departure")
assert(stage(8, 100, true) == "cruise")
assert(stage(88, 100, true) == "arrival")
assert(stage(150, 100, true) == "arrival", "overdue estimate restarted scenes")
assert(stage(1, 10, true) == "departure")
assert(stage(2, 10, true) == "cruise")
assert(stage(8, 10, true) == "arrival")
assert(stage(5, nil, true) == "departure")
assert(stage(1000, nil, true) == "cruise")
assert(stage(1000, 0, true) == "cruise")
assert(stage(1000, "bad", true) == "cruise")
assert(stage(0, 100, false) == "cruise")
local cycle = upvalue(ct.ResumeCinematic, "RunCinematicCycle")
local scene = upvalue(cycle, "FlightScene")
local delay = upvalue(cycle, "NextSceneDelay")
ct.stagesEnabled, ct.knownDuration = true, 100
ct.flightStart = 130
assert(scene().name == "Departure" and delay() == 8)
ct.flightStart = 50 -- 80 elapsed, 8 until arrival.
scene()
assert(ct.flightStage == "cruise" and delay() == 8)
ct.flightStart = 42
assert(delay() == .01, "stage transition deferred by scene duration")
assert(scene().name == "Arrival" and delay() == nil)
ct.knownDuration = nil
scene()
assert(ct.flightStage == "cruise" and delay() == CinematicTaxiDB.cycleDuration)
''')
print("PASS: flight stage boundaries, short/unknown routes, overdue arrival hold, scene scheduling")
lua.execute((ROOT / "CinematicTaxiPacks.lua").read_text(encoding="utf-8"))
lua.execute((ROOT / "CinematicTaxiJourney.lua").read_text(encoding="utf-8"))
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
local currentZone="Stormwind"
function GetRealZoneText() return currentZone end
ct.isOnTaxi,ct.isPreview,ct.flightStart=true,false,100
j.Start(ct)
assert(#j.segments==1 and j.segments[1].name=="Stormwind")
j.Record("Stormwind",5)
assert(#j.segments==1)
j.Record("Elwynn Forest",10)
j.Record("Burning Steppes",20)
assert(j.segments[1].ended==10 and j.segments[2].ended==20)
j.Record("",25)
assert(#j.segments==3)
j.Record("Elwynn Forest",26)
assert(#j.segments==4, "reentry lost")
local widths=j.Widths(j.segments,30,464)
local sum=0
for _,w in ipairs(widths) do assert(w>=48); sum=sum+w end
assert(math.abs(sum-464)<.0001)
assert(j.Theme("Stormwind")==1 and j.Theme("Burning Steppes")==3 and j.Theme("Unknown")==0)
currentZone="Dun Morogh"
j.Sample(ct, true)
assert(j.segments[#j.segments].name=="Dun Morogh")
ct.hudFrame,ct.hudDestText,ct.hudTimerText,ct.barContainer=CreateFrame(),CreateFrame(),CreateFrame(),CreateFrame()
CinematicTaxiDB.journeyArt=true
j.Update(ct,30,true)
assert(j.frame:IsShown() and #j.panels==5)
ct.isOnTaxi=false
currentZone="Ironforge"
j.Sample(ct)
assert(#j.segments==5, "recorded after stop")
j.Finish(false,false,"Ironforge")
assert(not j.tracking and CinematicTaxiDB.lastJourney[5].name=="Dun Morogh")
ct.isPreview,ct.isOnTaxi=true,true
j.Start(ct)
j.Update(ct,16,true)
assert(#j.segments==4 and j.segments[4].name=="Searing Gorge")
j.Finish(false,false,"Ironforge")
assert(CinematicTaxiDB.lastJourney[5].name=="Dun Morogh", "demo overwrote real trace")
''')
texture = (ROOT / "Art/ForeverPilot.tga").read_bytes()
assert texture[:3] == bytes([0,0,2]) and texture[16:18] == bytes([32,40])
print("PASS: zone recording, duplicate events, reentry, proportional sizing, demo isolation, RGBA texture")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
assert(j.Theme(" Stormwind City ")==j.Theme("Stormwind"))
assert(j.Theme("Ironforge")~=j.Theme("Dun Morogh"))
assert(j.Theme("Burning Steppes")~=j.Theme("Searing Gorge"))
assert(j.Theme("Fake Stormwind Forest")==0, "substring incorrectly borrowed art")
local old={started=0,ended=10}
local scale,alpha=j.Appearance(old,100000,1,{old,{started=10,ended=20},{started=20}})
assert(scale>=.52 and alpha>=.38, "old scenery disappeared")
assert(j.Appearance({started=0},100000)==1)
assert(j.TimePeriod(6)=="dawn" and j.TimePeriod(8)=="day")
assert(j.TimePeriod(18)=="dusk" and j.TimePeriod(20)=="night")
local polls=0
function GetGameTime() polls=polls+1; return 23,30 end
CinematicTaxiDB.journeyLighting="auto"; j.clockPoll=nil
local tint,period=j.Lighting(100)
assert(period=="night")
j.Lighting(159); assert(polls==1)
j.Lighting(160); assert(polls==2)
j.SetLighting("day")
local _,forced=j.Lighting(161); assert(forced=="day")
j.SetLighting("invalid"); assert(CinematicTaxiDB.journeyLighting=="day")

local now,zone=200,"Ironforge"
function GetTime() return now end
function GetRealZoneText() return zone end
C_Map={GetBestMapForUnit=function() return 999 end,GetMapInfo=function() return {name="Ironforge"} end}
ct.isPreview,ct.isOnTaxi,ct.flightStart=false,true,200
j.Start(ct)
zone="Dun Morogh"; now=201; j.Sample(ct)
assert(#j.segments==1)
zone="Ironforge"; now=201.2; j.Sample(ct)
assert(not j.pending, "transient boundary was retained")
zone="Dun Morogh"; now=202; j.Sample(ct)
now=202.5; j.Sample(ct)
assert(#j.segments==2 and j.segments[1].ended==2)
zone="Unknown Territory"; now=203; j.Sample(ct)
now=203.5; j.Sample(ct)
assert(j.segments[3].theme==0 and j.segments[3].name==zone)
zone=""; now=204; j.Sample(ct)
now=204.5; j.Sample(ct)
assert(j.segments[4].name=="Ironforge", "map fallback failed on blank zone text")
zone="Ironforge"
j.Update(ct,5,true)
local count=#frames
for i=1,100 do j.Render(ct,5+i*.1) end
assert(#frames==count and #j.particles==36, "animation leaked textures")
j.Finish(false,false,"Stormwind")
assert(not j.frame:IsShown() and not j.tracking)
local widths=j.Widths(CinematicTaxiDB.lastJourney,10000,640)
local sum=0; for _,w in ipairs(widths) do assert(w>=48); sum=sum+w end
assert(math.abs(sum-640)<.001)
''')
for filename in ("ForeverPilot.tga", "JourneyCasing.tga"):
    data = (ROOT / "Art" / filename).read_bytes()
    width = int.from_bytes(data[12:14], "little")
    height = int.from_bytes(data[14:16], "little")
    assert len(data) == 18 + width * height * 4
    assert min(data[21::4]) == 0 and max(data[21::4]) > 240, "missing alpha range"
print("PASS: exact zone registry, boundary flicker, map fallback, visible history, clock polling, bounded animation")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
local history={{started=0,ended=10},{started=10}}
local scale,alpha,stage=j.Appearance(history[1],10000,1,history)
assert(scale==.75 and alpha==.92 and stage=="previous", "previous zone shrank while still previous")
assert(j.Appearance(history[1],10,1,history)==1, "exit snapped to medium")
history[2].ended=10000; history[3]={started=10000}
assert(j.Appearance(history[1],10000,1,history)==.75, "promotion snapped to smallest")
scale,alpha,stage=j.Appearance(history[1],10010,1,history)
assert(math.abs(scale-.52)<.00001 and alpha==.92 and stage=="history", "history faded during hold")
scale,alpha,stage=j.Appearance(history[1],10060,1,history)
assert(math.abs(alpha-.72)<.00001, "history opacity floor changed")
local _,freshAlpha=j.Appearance({started=0,ended=10},17,1,{{started=0,ended=10},{started=10}})
assert(freshAlpha==1, "freshly departed scenery faded too early")
local rapid={{started=0,ended=1},{started=1,ended=1.2},{started=1.2}}
local before=j.Appearance(rapid[1],1.2,1,{rapid[1],{started=1}})
assert(math.abs(before-j.Appearance(rapid[1],1.2,1,rapid))<.00001, "rapid crossing broke continuity")
local previous=1
for i=0,100 do
    local v=j.Appearance(rapid[1],1.2+i/20,1,rapid)
    assert(v<=previous+.000001 and v>=.52); previous=v
end

ct.isOnTaxi,ct.isPreview,ct.flightStart=true,true,200
j.Start(ct); j.Update(ct,1,true)
assert(j.casing==nil, "bulky casing still created")
j.Render(ct,6)
local early=j.panels[2].hero.alpha
j.Render(ct,8.5)
assert(early==0 and j.panels[2].hero.alpha==0 and j.panels[2].before.alpha>0, "short demo crossing should reveal terrain only")
for i=1,90 do j.Render(ct,8.5+i/30) end
local count=#frames
for i=1,120 do j.Render(ct,12.5+i/30) end
-- The first render into a new zone allocates its reusable panel only.
local settled=#frames
for i=1,90 do j.Render(ct,16.5+i/100) end
assert(#frames==settled, "effects allocated continuously")
assert(j.trail.width<=j.railWidth+.001 and j.trail.width>0)
ct.isPreview=false; CinematicTaxiDB.hudEnabled=true
j.Finish(true,false,"Ironforge")
assert(j.landing and j.frame:IsShown() and not j.tracking)
ct.isOnTaxi=false
local tick=j.frame.scripts.OnUpdate
tick(j.frame,1); assert(j.landing and j.frame:IsShown())
tick(j.frame,2.5); assert(j.frame.alpha<1 and j.frame.alpha>0)
tick(j.frame,1.25); assert(not j.landing and not j.frame:IsShown(), "landing dissolve did not clean up")
ct.isOnTaxi=true; j.Start(ct); j.Update(ct,1,true)
j.Finish(true,false,"Ironforge"); assert(j.landing)
j.Start(ct); assert(not j.landing, "next flight inherited landing animation")
j.Update(ct,2,true); j.Finish(false,false,"Ironforge")
assert(not j.landing and not j.frame:IsShown(), "Escape/cancel played landing effects")
j.Start(ct); j.Update(ct,2,true); j.Finish(true,true,"Ironforge")
assert(not j.landing and not j.frame:IsShown(), "interrupted flight played success animation")
''')
print("PASS: three size stages, rapid crossings, reveal progression, ribbon bounds, landing dissolve and cancellation")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
local visit={started=0}
assert(j.FillerGrowth(visit,9.99)==0)
assert(j.FillerReveal(visit,10,1)==0)
assert(j.FillerReveal(visit,11,1)>.4 and j.FillerReveal(visit,11,1)<.6)
assert(j.FillerGrowth(visit,12)==1 and j.FillerGrowth(visit,22)==2)
assert(j.FillerGrowth(visit,100000)==6, "long zone exceeded filler cap")
visit.ended=21
assert(j.FillerGrowth(visit,100000)==2, "left zone kept adding terrain")
visit.ended=20
assert(j.FillerGrowth(visit,100000)==1, "exit-boundary filler appeared after leaving")
assert(j.FillerGrowth({started=100},109)==0, "reentry inherited old dwell time")
local zones={{started=0,ended=15},{started=15}}
local early=j.Widths(zones,20,820)
local late=j.Widths(zones,1000,820)
assert(late[2]>early[2] and late[1]>=48, "long zone did not earn bounded space")

ct.isOnTaxi,ct.isPreview,ct.journeyPreviewFillers=true,true,true
j.Start(ct); j.Update(ct,1,true)
assert(#j.segments==1 and j.segments[1].name=="Elwynn Forest")
local p=j.panels[1]
assert(#p.fillers==6)
local framesBefore=#frames
j.Render(ct,4)
assert(p.fillers[1]:IsShown() and not p.fillers[2]:IsShown())
j.Render(ct,25)
for _,t in ipairs(p.fillers) do assert(t:IsShown() and t.alpha>0 and t.width>0) end
for i=1,100 do j.Render(ct,25+i/10) end
assert(#frames==framesBefore and #j.segments==1, "long preview leaked or added fake zones")
assert(j.trail.width<=j.railWidth)
j.Finish(false,false,"Ironforge")
ct.journeyPreviewFillers=false
j.Start(ct); j.Update(ct,1,true)
for _,t in ipairs(p.fillers) do assert(not t:IsShown(), "new flight inherited filler art") end
j.Finish(false,false,"Ironforge")
''')
print("PASS: timed fillers, smooth reveals, frozen exits, reentry reset, width budget, pool reuse, filler preview")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
assert(#j.registry==58)
for _,name in ipairs({"Riverglades","Shen'dralas","Zephras Isle","Orgrimmar","Thunder Bluff","Gilneas"}) do assert(j.Theme(name)>0,name) end
local s={seed=6}
for role=0,4 do
    local found={}
    for seed=1,3 do s.seed=seed; found[j.Variant(s,role)]=true end
    assert(found[1] and found[2] and found[3])
end
local col,row=j.EffectCell("Smoke",2,0,0)
assert(col==0 and row==1)
col,row=j.EffectCell("Smoke",2,.9,0)
assert(col==1 and row==1, "animation changed variation instead of frame")
col,row=j.EffectCell("Leaf",3,100,0)
assert(col==1 and row==2)
ct.isOnTaxi,ct.isPreview,ct.flightStart=true,false,200
j.Start(ct)
j.Record("Elwynn Forest",1); j.Update(ct,20,true)
for _,t in ipairs(j.particles) do
    assert(not t.solid and t.texture:find("FX",1,true), "particle is a colored block")
    assert(t.uv[2]-t.uv[1]<.26 and t.uv[4]-t.uv[3]<.34, "particle shows whole sheet")
end
local seed=j.segments[#j.segments].seed
j.Render(ct,25); assert(j.segments[#j.segments].seed==seed, "variation changed mid-visit")
assert(j.LandingTheme("Ironforge, Dun Morogh")==j.Theme("Ironforge"))
assert(j.LandingTheme("Fake Ironforge")==0)
j.Finish(true,false,"Ironforge, Dun Morogh")
local last=j.segments[#j.segments]
assert(last.name=="Ironforge" and last.arrival, "touchdown failed to add destination hero")
local p=j.panels[#j.segments]
assert(p.hero.alpha==1 and p.before.alpha==.9 and p.after.alpha==.9, "arrival composition incomplete")
assert(p.hero.width>100, "destination hero stayed tiny at touchdown")
j.LandingTick(5); assert(not j.landing and not j.frame:IsShown())
''')
print("PASS: full registry, stable three-way variants, separate VFX frames, transparent sprite usage, full arrival hero")
lua.execute('''
local j=CinematicTaxi_Journey
local ct=CinematicTaxi_CT
ct.isOnTaxi,ct.isPreview,ct.flightStart=true,true,200
ct.journeyPreviewZone="Searing Gorge"
j.Start(ct); j.Render(ct,35)
local p=j.panels[1]
assert(not p.fx[5]:IsShown() and not p.fx[6]:IsShown() and not p.fx[7]:IsShown(), "unanchored fire returned")
assert(p.fx[3]:IsShown(), "reviewed chimney has no smoke")
local x,y,rotation=j.runes[1].point[4],j.runes[1].point[5],j.runes[1].rotation
j.Render(ct,35.5)
assert(j.runes[1].point[4]~=x and j.runes[1].point[5]~=y and j.runes[1].rotation~=rotation, "magic stopped moving")
ct.journeyPreviewZone="Burning Steppes"
j.Start(ct); j.Render(ct,35)
assert(not j.panels[1].fx[3]:IsShown(), "invented chimney smoke")
assert(not j.panels[1].fx[6]:IsShown(), "random mountain flame")
ct.journeyPreviewZone=nil
''')
print("PASS: reviewed chimney smoke, no arbitrary building flames, continuously moving magic")
lua.execute('''
local j=CinematicTaxi_Journey
for _,pack in ipairs(j.registry) do
 if pack.city then
  local visit={name=pack.name,started=10,ended=10.5}
  assert(j.HeroReveal(visit,11,2)>0, "city hero delayed: "..pack.name)
  assert(j.HeroReveal(visit,13,2)==1, "brief city hero did not finish: "..pack.name)
 end
end
assert(j.HeroReveal({name="Stormwind City",started=10,ended=10.5},13,2)==1)
assert(j.HeroReveal({name="Dun Morogh",started=10,ended=10.5},30,2)==0)
assert(j.HeroReveal({started=10},27.99,2)==0)
assert(j.HeroReveal({started=10},29,2)>0)
assert(j.HeroReveal({started=10},30,2)==1)
assert(j.HeroReveal({started=10,ended=27.99},300,2)==0, "brief visit promoted after exit")
assert(j.HeroReveal({started=10,ended=28},30,2)==1, "qualified reveal did not finish")
assert(j.HeroReveal({name="Elwynn Forest",started=0},17,1)==0, "non-city departure skipped filler buffer")
assert(j.HeroReveal({name="Elwynn Forest",started=10,ended=11,arrival=true},11,2)==0, "non-city arrival skipped filler buffer")
local ct=CinematicTaxi_CT
ct.isPreview,ct.isOnTaxi=true,true
ct.journeyPreviewZone="Stormwind"
j.Start(ct); j.Record("Elwynn Forest",1); j.Record("Dun Morogh",4)
j.Render(ct,6)
assert(j.panels[2].hero.alpha==0 and j.panels[2].before.alpha>0, "brush should show only filler")
j.Render(ct,40)
assert(j.panels[2].hero.alpha==0, "old brush landmark appeared later")
j.Record("Elwynn Forest",41); j.Render(ct,43)
assert(j.panels[4].hero.alpha==0, "return visit inherited landmark eligibility")
ct.journeyPreviewZone=nil
''')
print("PASS: brief crossings stay filler-only, longer visits reveal heroes, endpoint exceptions and reentry")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
UIParent.GetWidth=function() return 1920 end
j.Layout(ct)
assert(j.railWidth==1344 and j.frame.width==1392)
assert(j.frame.point[1]=="BOTTOM" and j.frame.point[2]==UIParent and j.frame.point[3]=="BOTTOM" and j.frame.point[4]==0 and j.frame.point[5]==24)
assert(ct.hudDestText.point[1]=="TOPLEFT" and ct.hudDestText.point[2]==ct.hudFrame)
ct.isPreview=false; ct.knownDuration=100
j.landing=nil
j.DrawWind(ct,25,{1,1,1})
assert(j.ribbonProgress==.25 and j.wind[1].detail.alpha>0 and j.wind[20].flow.alpha==0)
local first=j.wind[1].flow.uv[1]
j.DrawWind(ct,25.21,{1,1,1})
assert(j.wind[1].flow.uv[1]~=first, "wind animation frame is static")
ct.knownDuration=nil
j.DrawWind(ct,40,{1,1,1})
assert(j.ribbonProgress==nil and j.wind[1].detail.alpha==0, "unknown route invented completion")
UIParent.GetWidth=function() return 1280 end
j.Layout(ct); assert(j.railWidth==896)
UIParent.GetEffectiveScale=function() return .8 end
j.Layout(ct); assert(j.frame.scale==.8, "WorldFrame parent ignored UI scaling")
j.DrawWind(ct,45,{1,1,1})
for _,layer in ipairs(j.wind) do
    for _,t in pairs(layer) do
        local radius=math.sqrt(t.width*t.width+t.height*t.height)/2
        assert(t.point[4]-radius>=24-.001 and t.point[4]+radius<=24+j.railWidth+.001, "wind entered safe zone")
    end
end
UIParent.GetEffectiveScale=nil
UIParent.GetWidth=nil
''')
print("PASS: 15-percent safe margins, UI scale compensation, bounded wind, filigree and unknown-route behavior")
lua.execute('''
local ct,j=CinematicTaxi_CT,CinematicTaxi_Journey
ct.isOnTaxi=false
local duration=CinematicTaxiDB.cycleDuration
local mode=CinematicTaxiDB.timerMode
j.landing={age=1}; j.frame:Show()
assert(ct.SetArtStyle("classic") and CinematicTaxiDB.journeyArt==false)
assert(not j.frame:IsShown() and j.landing==nil)
local saved=j.frame; j.frame=nil
local count=#frames
j.Update(ct,10,true)
assert(j.frame==nil and #frames==count, "Classic unnecessarily loaded illustrated textures")
j.frame=saved
assert(ct.SetArtStyle("illustrated") and CinematicTaxiDB.journeyArt==true)
assert(CinematicTaxiDB.cycleDuration==duration and CinematicTaxiDB.timerMode==mode)
assert(not ct.SetArtStyle("invalid") and CinematicTaxiDB.journeyArt==true)
''')
print("PASS: classic/illustrated preference, landing cleanup, lazy art creation and camera/timer settings preserved")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
ct.isPreview,ct.isOnTaxi=true,true; ct.journeyPreviewZone="Ironforge"
UIParent.GetWidth=function() return 1920 end
j.Start(ct); j.Update(ct,5,true)
local p=j.panels[1]
local distance=math.abs(p.before.point[4]-p.hero.point[4])
assert(distance<(p.before.width+p.hero.width)/2, "terrain no longer overlaps hero")
assert(p.regionW<=240 and p.regionW<j.railWidth/2, "scene stretched across viewport")
UIParent.GetWidth=function() return 3840 end
j.Update(ct,5,true)
assert(math.abs(math.abs(p.before.point[4]-p.hero.point[4])-distance)<.01, "wide screen scattered scene")
j.Render(ct,65)
assert(p.regionW<=390, "long-visit scene grew without bound")
ct.journeyPreviewZone=nil; UIParent.GetWidth=nil
''')
print("PASS: overlapping scene composition remains compact on wide screens and grows with fillers")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
ct.isPreview=false; ct.knownDuration=1000
j.Start(ct)
j.segments={{name="Stormwind",theme=j.Theme("Stormwind"),started=0,ended=200,seed=1},
 {name="Elwynn Forest",theme=j.Theme("Elwynn Forest"),started=200,ended=500,seed=2},
 {name="Dun Morogh",theme=j.Theme("Dun Morogh"),started=500,seed=3}}
j.Layout(ct)
for i=1,60 do j.Render(ct,500+i/30) end
local current=j.panels[3]
local fixedX,fixedWidth=current.layoutX,current.layoutW
local entryX=24+j.railWidth*.5-fixedWidth/2
local preceding=j.panels[2]
local expectedX=math.min(24+j.railWidth-fixedWidth,math.max(entryX,preceding.layoutX+preceding.layoutW-32))
assert(math.abs(fixedX-expectedX)<.001, "scene not anchored to entry time with collision clearance")
j.Render(ct,650)
assert(current.layoutX==fixedX and current.layoutW==fixedWidth, "scene chased timer")
local previousSize=current.hero.width
j.Record("Searing Gorge",650); j.Render(ct,650)
assert(current.layoutX==fixedX and current.layoutW==fixedWidth, "new zone reallocated previous scene")
assert(math.abs(current.hero.width-previousSize)<.001, "new zone snapped previous art size")
local prior=previousSize
for t=651,670 do
 j.Render(ct,t)
 assert(current.hero.width<=prior+.001, "previous scene regrew during shrink")
 prior=current.hero.width
end
ct.knownDuration=nil
j.Start(ct); j.segments={}
j.Record("Stormwind",0); j.Record("Elwynn Forest",20); j.Render(ct,30)
assert(j.panels[2].layoutX==j.panels[1].layoutX+j.panels[1].layoutW, "unknown route lost contiguous layout")
-- Route profiles guide pacing only after actual matching zone detection.
CinematicTaxiDB.journeyRoutes={test={{name="Elwynn Forest",duration=70}}}
ct.routeKey="test"; ct.knownDuration=100
j.Start(ct); j.segments={}; j.routePlan=CinematicTaxiDB.journeyRoutes.test
j.Record("Elwynn Forest",0)
assert(j.segments[1].fillPlan.plannedCount==math.ceil(j.railWidth*.7/24) and j.segments[1].layoutSeconds==70)
j.Record("Dun Morogh",70)
local saved=GetTime
GetTime=function() return 300 end
ct.flightStart=200
j.Finish(true,false,"Unknown")
assert(CinematicTaxiDB.journeyRoutes.test[1].duration==70)
assert(CinematicTaxiDB.journeyRoutes.test[2].duration==30)
local profile=CinematicTaxiDB.journeyRoutes.test
j.Start(ct); j.Finish(false,true,"Unknown")
assert(CinematicTaxiDB.journeyRoutes.test==profile, "canceled flight overwrote learned zones")
GetTime=saved; ct.routeKey=nil; ct.knownDuration=nil
''')
print("PASS: fixed known-route anchors, no boundary size snap, monotonic shrinking, unknown packing and successful-only zone learning")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
local small=j.MakeFillerPlan(100,0,5,1000)
local large=j.MakeFillerPlan(100,0,70,1000)
assert(large.plannedCount>6 and large.plannedCount>small.plannedCount)
assert(large.interval*1000/100<64*.52, "history filler pitch leaves gaps")
local visit={started=0,ended=70,fillPlan=large}
assert(j.FillerTime(visit,1)*10<32*.52)
assert(700-j.FillerTime(visit,large.plannedCount)*10<32*.52)
assert(j.FillerGrowth(visit,1000)==large.plannedCount, "exit did not freeze learned coverage")
visit.ended=80
assert(j.FillerGrowth(visit,1000)>large.plannedCount, "longer actual visit stopped at predicted exit")
assert(j.MakeFillerPlan(nil,0,nil,1000)==nil)
ct.isOnTaxi=true;ct.isPreview=false;ct.knownDuration=100;ct.routeKey=nil
j.Start(ct);j.segments={};j.Record("Elwynn Forest",0);j.Render(ct,70)
local p=j.panels[1]
assert(#p.fillers>6, "renderer still capped at six pieces")
local x=p.fillers[12].point[4]
local texture=p.fillers[12].texture
j.Render(ct,80)
assert(p.fillers[12].point[4]==x and p.fillers[12].texture==texture, "existing filler shifted when more appeared")
local allocated=#frames
j.Render(ct,80)
assert(#frames==allocated, "unchanged coverage allocated more textures")
ct.knownDuration=nil
''')
print("PASS: width-based filler coverage, overlap at history scale, exit freeze, overrun extension and stable reusable sprites")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
ct.isOnTaxi=true; ct.isPreview=false; ct.knownDuration=nil
j.Start(ct); j.segments={}
j.Record("Stormwind",0); j.Record("Elwynn Forest",20)
j.Render(ct,26)
local p=j.panels[2]
assert(p.before.shown and p.after.shown and p.openers[1].shown and p.openers[2].shown)
assert(p.openers[1].alpha>.8 and p.openers[2].alpha>.8, "opening scenery incomplete before hero")
assert(p.hero.alpha==0, "hero appeared before opening scenery")
assert(math.abs(p.before.width-129)<.001, "side scenery not enlarged 50 percent")
j.Render(ct,42)
assert(math.abs(p.hero.width-180)<.001, "hero not enlarged 50 percent")
assert(p.fillers[1].width>=78, "timed filler not enlarged")
for _,t in ipairs({p.before,p.after,p.openers[1],p.openers[2],p.hero,p.fillers[1]}) do
 assert(-t.point[5]+t.height/2<=259, "scenery extends below screen")
end
''')
print("PASS: four opening terrain pieces before hero, 50-percent larger scenery and bottom clearance")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
ct.isOnTaxi=true;ct.isPreview=false;ct.knownDuration=100;ct.routeKey=nil
j.Start(ct);j.segments={};j.Record("Ironforge",0);j.Render(ct,70)
local p=j.panels[1]
assert(p.layoutW>=260, "departure composition compressed")
assert(not p.openers[1].shown and not p.openers[2].shown, "departure foreground doubled up")
assert(p.after.point[4]-p.before.point[4]>80, "departure sides piled together")
local found=false
for _,t in ipairs(p.fillers) do
 if t.shown then
  assert(t.point[4]>=p.layoutX+p.layoutW*.79, "timed filler piled into departure")
  found=true
 end
end
assert(found, "departure never extended with timed scenery")
ct.knownDuration=nil
''')
print("PASS: departure composition clearance and timed scenery extending beyond opening art")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
ct.isOnTaxi=true;ct.isPreview=false;ct.knownDuration=600;ct.routeKey=nil
j.Start(ct);j.segments={}
j.Record("Ironforge",0);j.Record("Dun Morogh",5);j.Record("Searing Gorge",35)
j.Render(ct,60)
local a,b,c=j.panels[1],j.panels[2],j.panels[3]
assert(b.layoutX>=a.layoutX+a.layoutW-32, "first two batches stacked")
assert(c.layoutX>=b.layoutX+b.layoutW-32, "third batch stacked")
local ax,bx,cx=a.layoutX,b.layoutX,c.layoutX
j.Render(ct,90)
assert(a.layoutX==ax and b.layoutX==bx and c.layoutX==cx, "collision spacing chased progress")
ct.knownDuration=nil
''')
print("PASS: closely timed early zones have fixed spacing with limited batch overlap")
lua.execute('''
local j,ct=CinematicTaxi_Journey,CinematicTaxi_CT
ct.isOnTaxi=true;ct.isPreview=false;ct.knownDuration=600;ct.routeKey=nil
j.Start(ct);j.segments={}
j.Record("Ironforge",0);j.Record("Dun Morogh",10);j.Record("Searing Gorge",110)
j.Render(ct,180)
for _,p in ipairs(j.panels) do
 local function bounded(t)
  if t.shown then
   assert(t.point[4]-t.width/2>=p.terrainLeft-.001, "terrain bled left")
   assert(t.point[4]+t.width/2<=p.terrainRight+.001, "terrain bled right")
  end
 end
 if p.before.shown or p.hero.shown then
  bounded(p.before);bounded(p.after)
  for _,t in ipairs(p.openers) do bounded(t) end
  for _,t in ipairs(p.fillers) do bounded(t) end
 end
end
for _,pack in ipairs(j.registry) do
 j.Start(ct);j.segments={};j.Record(pack.name,0);j.Render(ct,30)
 local p=j.panels[1]
 local expected=pack.city and 270 or 180
 assert(math.abs(p.hero.width-expected)<.001, "wrong hero size: "..pack.name)
 local side=pack.city and 193.5 or 129
 assert(math.abs(p.before.journeyRect.w-side)<.001, "wrong side size: "..pack.name)
end
ct.knownDuration=nil
''')
print("PASS: terrain stays within zone seams; all packs retain city-only extra enlargement")
for toc in ROOT.glob("*.toc"):
    for line in toc.read_text().splitlines():
        if line.strip() and not line.startswith("#"):
            assert (ROOT / line).is_file(), (toc, line)
print("PASS: Lua 5.1 load, route capture/reset, duration learning, modern/legacy colors, TOC files")
