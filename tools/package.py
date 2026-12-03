"""Build a Forever-only upload archive; run from any working directory."""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import re
import json

root = Path(__file__).resolve().parents[1]
source = (root / "CinematicTaxi.lua").read_text(encoding="utf-8-sig")
version = re.search(r'CT.version = "([^"]+)"', source).group(1)
manifest = (root / "CinematicTaxi_Camelot.toc").read_text()
assert f"## Version: {version}" in manifest
assert "## Interface: 16001" in manifest
output = root / "dist" / f"CinematicTaxi-{version}-Forever.zip"
output.parent.mkdir(exist_ok=True)
specs = json.loads((root / 'Art/zone-specs.json').read_text(encoding='utf-8'))
art = [f'Art/Zones/{s["id"]}.tga' for s in specs]
art += [f'Art/FX/{kind}.tga' for kind in ('Smoke', 'Fire', 'Lava', 'Ambient', 'Wind')]
art += ['Art/Options/' + kind + '.tga' for kind in ('Alliance', 'Horde', 'Toggles')]
missing = [name for name in art if not (root / name).is_file()]
assert not missing, f'Cannot package missing art: {missing}'
with ZipFile(output, "w", ZIP_DEFLATED) as archive:
    for name in ("CinematicTaxi.lua", "CinematicTaxiPacks.lua", "CinematicTaxiJourney.lua", "CinematicTaxiOptions.lua", "CinematicTaxiSocial.lua", "CinematicTaxiThemes.lua", "Bindings.xml", "CHANGELOG.md"):
        archive.write(root / name, f"CinematicTaxi/{name}")
    for name in art:
        archive.write(root / name, f"CinematicTaxi/{name}")
    # The generic fallback and both flavor selectors are Forever-only here.
    for name in ("CinematicTaxi.toc", "CinematicTaxi_Mainline.toc", "CinematicTaxi_Camelot.toc"):
        archive.writestr(f"CinematicTaxi/{name}", manifest)
with ZipFile(output) as archive:
    assert archive.testzip() is None
    assert all(name.startswith("CinematicTaxi/") for name in archive.namelist())
    assert len(archive.namelist()) == 11 + len(art)
print(output)
