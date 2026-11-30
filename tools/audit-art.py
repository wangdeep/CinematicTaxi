"""Read-only coverage, alpha, cell and encoding checks for generated sprite packs."""
import json
from pathlib import Path
from PIL import Image

root=Path(__file__).resolve().parents[1]
specs=json.loads((root/'Art/zone-specs.json').read_text(encoding='utf-8'))
assets=[('Zones/'+s['id'],5,3) for s in specs]+[('FX/'+name,4,3) for name in ('Smoke','Fire','Lava','Ambient','Wind')]
issues=[]
complete=0
for name,cols,rows in assets:
    source=root/'Art'/f'{name}-source.png'
    if not source.exists(): issues.append((name,'missing PNG')); continue
    im=Image.open(source)
    if im.mode!='RGBA': issues.append((name,'no alpha channel')); continue
    alpha=im.getchannel('A')
    for row in range(rows):
        for col in range(cols):
            cell=alpha.crop((round(col*im.width/cols),round(row*im.height/rows),round((col+1)*im.width/cols),round((row+1)*im.height/rows)))
            h=cell.histogram(); total=cell.width*cell.height
            if sum(h[:20])/total<.06: issues.append((name,f'cell {col},{row} lacks clear background'))
            if sum(h[180:])/total<.01: issues.append((name,f'cell {col},{row} empty or too faint'))
    target=root/'Art'/f'{name}.tga'
    if not target.exists(): issues.append((name,'missing TGA'))
    if target.exists():
        data=target.read_bytes()
        w=int.from_bytes(data[12:14],'little');h=int.from_bytes(data[14:16],'little')
        if data[:3]!=bytes([0,0,2]) or data[16:18]!=bytes([32,40]) or len(data)!=18+w*h*4:
            issues.append((name,'invalid TGA encoding'))
        runtime=Image.open(target)
        if runtime.mode!='RGBA':
            issues.append((name,'runtime texture lost alpha'))
        else:
            runtime_alpha=runtime.getchannel('A')
            for row in range(rows):
                for col in range(cols):
                    cell=runtime_alpha.crop((round(col*w/cols),round(row*h/rows),round((col+1)*w/cols),round((row+1)*h/rows)))
                    counts=cell.histogram(); total=cell.width*cell.height
                    if sum(counts[:20])/total<.06 or sum(counts[180:])/total<.01:
                        issues.append((name,f'runtime cell {col},{row} alpha invalid'))
    complete+=1
print(f'{complete}/{len(assets)} sprite sheets present; {len(issues)} issues')
for issue in issues: print(*issue,sep=': ')
(root/'Art/audit.json').write_text(json.dumps({'present':complete,'expected':len(assets),'issues':issues},indent=2),encoding='utf-8')
raise SystemExit(bool(issues))
