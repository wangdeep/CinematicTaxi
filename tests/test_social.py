"""Run the baseline regressions plus social/UI integration tests with Lua 5.1 mocks."""
from pathlib import Path
import runpy
scope=runpy.run_path(str(Path(__file__).with_name('test_compatibility.py')))
lua,ROOT=scope['lua'],scope['ROOT']
lua.execute('''
local methods=getmetatable(UIParent).__index
function methods:GetParent() return self.parent end
function methods:GetName() return self.name end
function methods:GetChildren() return unpack(self.children or {}) end
function methods:SetParent(p) self.parent=p end
function methods:GetWidth() return self.width or 1200 end
function methods:GetHeight() return self.height or 900 end
function methods:SetHeight(v) self.height=v end
function methods:GetAlpha() return self.alpha or 1 end
function methods:IsProtected() return self.protected or false end
function methods:IsForbidden() return false end
function methods:IsMouseEnabled() return self.mouse or false end
function methods:IsMouseWheelEnabled() return self.wheel or false end
function methods:IsKeyboardEnabled() return self.keyboard or false end
function methods:EnableMouse(v) self.mouse=v end
function methods:EnableMouseWheel(v) self.wheel=v end
function methods:EnableKeyboard(v) self.keyboard=v end
function methods:SetFrameStrata(v) self.strata=v end
function methods:GetFrameStrata() return self.strata or "MEDIUM" end
function methods:GetFrameLevel() return self.level or 1 end
function methods:SetFrameLevel(v) self.level=v end
function methods:SetText(v) self.text=tostring(v or "");if self.scripts.OnTextChanged then self.scripts.OnTextChanged(self) end end
function methods:GetText() return self.text or "" end
function methods:SetChecked(v) self.checked=v end
function methods:GetChecked() return self.checked end
function methods:SetShown(v) if v then self:Show() else self:Hide() end end
function methods:Hide() local old=self.shown;self.shown=false;if old and self.scripts.OnHide then self.scripts.OnHide(self) end end
function methods:Show() local old=self.shown;self.shown=true;if not old and self.scripts.OnShow then self.scripts.OnShow(self) end end
function methods:HookScript(event,fn) local old=self.scripts[event];self.scripts[event]=function(...) if old then old(...) end;fn(...) end end
function methods:SetEnabled(v) self.enabled=v end
function methods:SetValue(v) self.value=v;if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self,v) end end
function methods:SetScrollChild(v) self.scrollChild=v end
function methods:SetVerticalScroll(v) self.scroll=v end
function methods:SetPropagateKeyboardInput(v) self.propagate=v end
for _,n in ipairs({"SetMovable","RegisterForDrag","StartMoving","StopMovingOrSizing","SetClampedToScreen","SetBackdrop","SetBackdropColor","SetBackdropBorderColor","SetTextColor","SetMinMaxValues","SetValueStep","SetObeyStepOnDrag","SetAutoFocus","ClearFocus","SetJustifyV"}) do methods[n]=function() end end
function methods:SetBackdrop(v) self.backdrop=v end
local original=CreateFrame
function CreateFrame(kind,n,p,template)
 local f=original(kind,n);f.name=n;f.parent=p;f.children={}
 if p then p.children=p.children or {};table.insert(p.children,f) end
 return f
end
function methods:CreateTexture() return CreateFrame("Texture",nil,self) end
function methods:CreateFontString() return CreateFrame("FontString",nil,self) end
function UnitName() return "Tester" end
function GetCurrentKeyBoardFocus() return keyboardFocus end
function GetMouseFoci() return {mouseFocus or WorldFrame} end
function IsMouseButtonDown() return mouseDown or false end
function IsKeyDown() return false end
UIParent.width=1200;UIParent.height=900;UIParent.shown=true
C_AddOns={GetNumAddOns=function() return 3 end,GetAddOnInfo=function(i) return ({"WIM","PuzzleGame","DisabledGame"})[i],({"WIM","Puzzle Game","Disabled Game"})[i] end,
 IsAddOnLoaded=function(id) return id=="WIM" end,GetAddOnEnableState=function(id,character) assert(character=="Tester");return id=="DisabledGame" and 0 or 2 end}
-- Start with clean settings and no active cinematic.
local ct=CinematicTaxi_CT
ct.isOnTaxi=false;ct.isPreview=false;ct.isPaused=false
CinematicTaxiDB.socialMode="cinematic";CinematicTaxiDB.socialChat=false
CinematicTaxiDB.socialAddons={};CinematicTaxiDB.socialWindows={}
''')
lua.execute((ROOT/'CinematicTaxiSocial.lua').read_text(encoding='utf-8-sig'))
lua.execute((ROOT/'CinematicTaxiThemes.lua').read_text(encoding='utf-8-sig'))
lua.execute('''
local s,ct=CinematicTaxi_Social,CinematicTaxi_CT
local rows=s.Inventory();assert(#rows==3)
for _,r in ipairs(rows) do if r.id=="DisabledGame" then assert(not r.enabled and not r.loaded) end end
local chat=CreateFrame("Frame","ChatFrame1",UIParent);chat:EnableMouse(true)
local wim=CreateFrame("Frame","WIM_UIParent",UIParent);wim:EnableMouse(true)
local game=CreateFrame("Frame","PuzzleWindow",UIParent);game:SetAlpha(.7);game:EnableMouse(true)
local child=CreateFrame("Button","PuzzleButton",game);child:EnableMouse(true);child:EnableMouseWheel(true)
local action=CreateFrame("Frame","ActionBar",UIParent);action:SetAlpha(.8);action:EnableMouse(true)
assert(not s.Start(ct));assert(game:GetAlpha()==.7 and action:GetAlpha()==.8)
CinematicTaxiDB.socialMode="selected";CinematicTaxiDB.socialChat=true;CinematicTaxiDB.socialAddons.WIM=true
assert(s.Start(ct));assert(chat:GetAlpha()==1 and wim:GetAlpha()==1)
assert(game:GetAlpha()==0 and not child:IsMouseEnabled() and not child:IsMouseWheelEnabled())
assert(UIParent:IsShown(),"selected mode hid UIParent")
local ok,n=s.MapWindow("PuzzleGame",child);assert(ok and n=="PuzzleWindow")
CinematicTaxiDB.socialAddons.PuzzleGame=true;s.Refresh()
assert(game:GetAlpha()==.7 and child:IsMouseEnabled())
local late=CreateFrame("Frame","LateWindow",UIParent);late:EnableMouse(true);s.Refresh()
assert(late:GetAlpha()==0 and not late:IsMouseEnabled(),"late window not gated")
game:Hide();s.Stop();assert(not game:IsShown(),"cleanup reopened user-closed window")
assert(action:GetAlpha()==.8 and late:GetAlpha()==1 and late:IsMouseEnabled())
assert(not s.MapWindow("PuzzleGame",UIParent))
game.protected=true;assert(not s.MapWindow("PuzzleGame",game));game.protected=false
CinematicTaxiDB.socialMode="full";s.Start(ct);assert(action:GetAlpha()==.8);s.Stop()
-- Missing selections survive enumeration without loading any addon.
CinematicTaxiDB.socialAddons.MissingGame=true
local missing=false;for _,r in ipairs(s.Inventory()) do if r.id=="MissingGame" then missing=r.missing end end;assert(missing)
-- Interrupted cleanup must defer protected changes until combat ends.
CinematicTaxiDB.socialMode="selected";action.protected=true;s.Start(ct)
InCombatLockdown=function() return true end;s.Stop();assert(s.owned[action])
InCombatLockdown=function() return false end;s.Restore();assert(not s.owned[action] and action:GetAlpha()==.8)
UIParent:Hide();assert(not s.Start(ct),"pre-hidden UI unexpectedly enabled");UIParent:Show()
CinematicTaxiDB.socialMode="cinematic"
''')
print('PASS: addon inventory, default/full/selected modes, nested input, late windows, mapping, cleanup and combat deferral')
lua.execute('''
local gui,ct=CinematicTaxi_GUI,CinematicTaxi_CT
-- Render the entire popup, exercising every widget and dynamic list.
CinematicTaxiDB.journeyLighting="auto"
gui.Toggle();assert(CTOptionsFrame:IsShown())
for _,id in ipairs({"flight","appearance","timer","social","presets","tools"}) do CTOptionsFrame.Select(id) end
local before=CinematicTaxiDB.bar.scale
CinematicTaxiDB.bar.scale=175;CinematicTaxiDB.socialMode="full"
CinematicTaxiDB.routeTimes.duringEdit=77;CinematicTaxiDB.journeyRoutes.duringEdit={{name="Elwynn Forest",duration=77}}
gui.Revert()
assert(CinematicTaxiDB.bar.scale==before and CinematicTaxiDB.socialMode=="cinematic")
assert(CinematicTaxiDB.routeTimes.duringEdit==77 and CinematicTaxiDB.journeyRoutes.duringEdit[1].duration==77)
CinematicTaxiDB.socialMode="full";gui.Apply();CinematicTaxiDB.socialMode="selected"
CTOptionsFrame:Hide();assert(CinematicTaxiDB.socialMode=="full","closing failed to revert since last Apply")
-- Settings holds camera without destroying the flight or route state.
local pauses,resumes=0,0
ct.PauseCinematic=function() pauses=pauses+1;ct.isPaused=true end
ct.ResumeCinematic=function() resumes=resumes+1;ct.isPaused=false end
ct.isOnTaxi=true;ct.isPaused=false;gui.Toggle()
assert(ct.optionsHold and pauses==1 and ct.isOnTaxi)
assert(gui.HandleEscape());assert(not ct.optionsHold and resumes==1 and ct.isOnTaxi)
ct.isOnTaxi=false;ct.isPaused=false
''')
print('PASS: all popup tabs construct, Apply/Revert preserve routes, close reverts, and settings pause/resume ownership')

lua.execute('''
local s,ct=CinematicTaxi_Social,CinematicTaxi_CT
local driver
for _,f in ipairs(frames) do
 if f.scripts.OnUpdate and f.scripts.OnEvent then
  local ok,value=pcall(upvalue,f.scripts.OnUpdate,"S")
  if ok and value==s then driver=f end
 end
end
assert(driver,"social driver missing")
-- Picker maps the selected window's stable root, not a child button.
local result
mouseFocus=PuzzleButton;mouseDown=false
s.BeginPick("PuzzleGame",function(ok,n) result={ok,n} end)
driver.scripts.OnUpdate(driver,.02);mouseDown=true;driver.scripts.OnUpdate(driver,.02)
assert(result[1] and result[2]=="PuzzleWindow")
mouseDown=false
s.BeginPick("PuzzleGame",function(ok,n) result={ok,n} end);s.CancelPick();assert(not result[1])
-- Root opacity changes made by another addon are preserved on restoration.
CinematicTaxiDB.socialMode="selected";s.Start(ct)
ActionBar:SetAlpha(.35);s.Refresh();s.Stop();assert(ActionBar:GetAlpha()==.35)
-- Both core keyboard handlers must not turn one Escape into a double press.
local event=CTEventFrame.scripts.OnEvent
upvalue(event,"SetupPanicKey")()
ct.isOnTaxi=true;CinematicTaxiDB.socialMode="full";s.Start(ct)
local canceled=0;local oldCancel=ct.CancelCinematic
ct.CancelCinematic=function() canceled=canceled+1 end
CTPanicFrame.scripts.OnKeyDown(CTPanicFrame,"ESCAPE")
CTPanicFrame2.scripts.OnKeyDown(CTPanicFrame2,"ESCAPE")
assert(canceled==0,"one Escape canceled social mode")
CTPanicFrame.scripts.OnKeyDown(CTPanicFrame,"ESCAPE")
CTPanicFrame2.scripts.OnKeyDown(CTPanicFrame2,"ESCAPE")
assert(canceled==1,"second Escape did not stop")
ct.CancelCinematic=oldCancel;ct.isOnTaxi=false;s.Stop()
''')
print('PASS: window picker, external opacity ownership and single/double Escape routing')

lua.execute('''
local t=CinematicTaxi_Themes
assert(t and not t.failed, "theme preparation failed")
assert(t.Resolve("auto","Horde")=="Horde")
assert(t.Resolve("Alliance","Horde")=="Alliance")
local count=0;local inventory=CinematicTaxi_Social.Inventory
CinematicTaxi_Social.Inventory=function() count=count+1;return inventory() end
CinematicTaxi_GUI.Toggle();CTOptionsFrame.Select("flight")
count=0;CinematicTaxi_GUI.Refresh();assert(count==0,"hidden addon list was rebuilt")
CTOptionsFrame.Select("social");assert(count==1,"addon list did not load on demand")
assert(CTOptionsFrame.width==760 and CTOptionsFrame.height==650)
CTOptionsFrame:Hide()
''')
print('PASS: themed native window and lazy addon inventory')
lua.execute('''
local t=CinematicTaxi_Themes
CinematicTaxi_GUI.Toggle()
assert(not t.failed)
assert(t.shell.width>760 and t.shell.height>650)
assert(math.abs(t.art[1].height/t.art[1].width-.31)<.001)
assert(math.abs(t.art[4].height/t.art[4].width-.11)<.001)
assert(CTOptionsFrame:GetParent()==t.shell)
assert(t.shell:IsShown())
assert(CTOptionsFrame.backdrop==nil,"duplicate native border remains")
assert(t.backing.width==824 and t.backing.height==714,"backing must overlap artwork")
CinematicTaxiDB.optionsTheme="Horde";t.SafeRefresh();assert(t.theme=="Horde")
CinematicTaxiDB.optionsTheme="Alliance";t.SafeRefresh();assert(t.theme=="Alliance")
local count=#frames
local methods=getmetatable(UIParent).__index
local original=methods.SetTexture
methods.SetTexture=function() error("animation reloaded texture") end
for i=1,100 do t.Animate(i*.1) end
assert(#frames==count,"animation allocated frames")
methods.SetTexture=original
CinematicTaxiDB.reducedMotion=true;t.Animate(1)
local cell=t.toggles[1].ctThemeCell;t.Animate(20)
assert(t.toggles[1].ctThemeCell==cell)
CTOptionsFrame:Hide();assert(not t.shell:IsShown())
CinematicTaxi_GUI.Toggle();assert(t.shell:IsShown())
local animate=t.Animate;t.Animate=function() error("injected decoration failure") end
t.shell.scripts.OnUpdate(t.shell,.2)
assert(t.failed and CTOptionsFrame:IsShown())
assert(not t.shell.scripts.OnUpdate)
assert(CTOptionsFrame.backdrop==CTOptionsFrame.ctNativeBackdrop,"fallback background missing")
CTOptionsFrame.Select("flight");CinematicTaxi_GUI.Refresh()
CTOptionsFrame:Hide();CinematicTaxi_GUI.Toggle();assert(CTOptionsFrame:IsShown())
t.Animate=animate;CTOptionsFrame:Hide()
''')
print('PASS: faction selection, fixed geometry, allocation-free animation, reduced motion and decoration failure recovery')
