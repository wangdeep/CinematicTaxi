"""Export draw calls from the real Lua renderer to an interactive browser preview.
This checks composition; it does not emulate WoW's blend implementation or APIs.
"""
from pathlib import Path
import json
from lupa.lua51 import LuaRuntime

root=Path(__file__).resolve().parents[1]
lua=LuaRuntime(unpack_returned_tuples=True)
setup=(root/'tests/test_compatibility.py').read_text(encoding='utf-8').split("lua.execute('''",1)[1].split("''')",1)[0]
lua.execute(setup)
lua.execute('''
local m=getmetatable(CreateFrame()).__index
function m:CreateTexture(_,layer) local t=CreateFrame(); t.parent=self; t.layer=layer; return t end
function m:SetTexture(file) self.file=file; self.solid=nil end
function m:SetColorTexture(r,g,b,a) self.solid={r,g,b,a}; self.file=nil end
function m:SetTexCoord(...) self.uv={...} end
function m:SetVertexColor(...) self.color={...} end
function m:SetBlendMode(mode) self.blend=mode end
function m:SetRotation(r) self.rotation=r end
function m:SetPoint(anchor,parent,relative,x,y)
    if type(parent)=="number" then x,y=parent,relative end
    self.x,self.y,self.anchor=x or 0,-(y or 0),anchor
end
function m:SetSize(w,h) self.width,self.height=w,h end
function m:SetAlpha(a) self.alpha=a end
function GetRealZoneText() return "Stormwind" end
now=0
function GetTime() return now end
function GetGameTime() return 21,0 end
CinematicTaxiDB={journeyArt=true,hudEnabled=true,journeyLighting="auto"}
CinematicTaxi_CT={hudFrame=CreateFrame(),hudDestText=CreateFrame(),hudTimerText=CreateFrame(),barContainer=CreateFrame(),isOnTaxi=true,isPreview=false,flightStart=0,origin="Stormwind"}
''')
for name in ('CinematicTaxiPacks.lua','CinematicTaxiJourney.lua'):
    lua.execute((root/name).read_text(encoding='utf-8'))
lua.execute('CinematicTaxi_Journey.Start(CinematicTaxi_CT)')
g=lua.globals(); j=g.CinematicTaxi_Journey; ct=g.CinematicTaxi_CT
frames=[]
for i in range(450):
    t=i/10; g.now=t
    if i==80: j.Record('Elwynn Forest',t)
    if i==220: j.Record('Dun Morogh',t)
    if i==350: j.Record('Ironforge',t)
    if i==380: j.Finish(True,False,'Ironforge')
    if i<380: j.Update(ct,t,True)
    elif j.landing: j.LandingTick(.1)
    draws=[]
    for _,tex in g.frames.items():
        if tex.parent is None or not tex.layer or not tex.shown: continue
        if not tex.width or not tex.height or not tex.file: continue
        file=tex.file
        if not file.startswith('Interface\\AddOns\\CinematicTaxi\\Art\\'): continue
        file='../Art/'+file.split('\\Art\\',1)[1].replace('\\','/').replace('.tga','-source.png')
        if not (root/'dist'/file).resolve().is_file(): continue
        def array(v,default):return list(v.values()) if v is not None else default
        draws.append(dict(file=file,x=tex.x or 0,y=tex.y or 0,w=tex.width,h=tex.height,
                          center=tex.anchor=='CENTER',uv=array(tex.uv,[0,1,0,1]),
                          alpha=(tex.alpha or 0)*float(j.frame.alpha or 1),color=array(tex.color,[1,1,1,1]),
                          rotation=tex.rotation or 0,blend=tex.blend or 'BLEND',layer={'BACKGROUND':0,'ARTWORK':1,'OVERLAY':2}[tex.layer]))
    draws.sort(key=lambda d:d['layer'])
    if not j.frame.shown: draws=[]
    frames.append(draws)
out=root/'dist/journey-preview.html'
out.parent.mkdir(exist_ok=True)
html='''<!doctype html><meta charset="utf-8"><title>CinematicTaxi sprite preview</title>
<style>body{background:#111b28;color:#e6d5a6;font:16px system-ui;margin:30px}canvas{background:linear-gradient(#182d45,#31536a);border-radius:12px;width:100%;max-width:1100px}input{width:650px}button{padding:8px}small{display:block;margin:12px 0}</style>
<h1>CinematicTaxi · sprite playback</h1><small>Recorded draw calls from the Lua renderer. Composition preview; not an in-game verification.</small>
<canvas width="1100" height="340"></canvas><p><button id="play">Pause</button> <input id="time" type="range" min="0" max="449" value="0"><span id="label"></span></p>
<script>const frames=DATA;const canvas=document.querySelector('canvas'),ctx=canvas.getContext('2d'),slider=document.querySelector('#time');const images={};let playing=true,index=0;
const files=[...new Set(frames.flat().map(d=>d.file))];Promise.all(files.map(file=>new Promise(resolve=>{let im=new Image();images[file]=im;im.onload=resolve;im.onerror=resolve;im.src=file}))).then(()=>setInterval(()=>{if(playing)index=(index+1)%frames.length;slider.value=index;draw()},100));
document.querySelector('#play').onclick=()=>{playing=!playing;document.querySelector('#play').textContent=playing?'Pause':'Play'};slider.oninput=()=>{playing=false;index=+slider.value;draw()};
function draw(){ctx.clearRect(0,0,1100,340);document.querySelector('#label').textContent=(index/10).toFixed(1)+'s';for(const d of frames[index]){let im=images[d.file];if(!im.complete||!im.naturalWidth)continue;let u=d.uv;ctx.save();ctx.globalAlpha=Math.max(0,Math.min(1,d.alpha*(d.color[3]??1)));ctx.globalCompositeOperation=d.blend==='ADD'?'lighter':'source-over';ctx.translate(d.x+35,d.y+55);ctx.rotate(-d.rotation);let x=d.center?-d.w/2:0,y=d.center?-d.h/2:0;ctx.drawImage(im,u[0]*im.width,u[2]*im.height,(u[1]-u[0])*im.width,(u[3]-u[2])*im.height,x,y,d.w,d.h);ctx.restore();}}
</script>'''
out.write_text(html.replace('DATA',json.dumps(frames,separators=(',',':'))),encoding='utf-8')
print(out)
