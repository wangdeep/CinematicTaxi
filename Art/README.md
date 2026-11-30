# Journey artwork

## Current Forever packs (3.6.0)

`zone-specs.json` defines 58 areas. Each `Zones/<id>-source.png` has five columns
(hero, then four filler types) and three rows (distinct painted variants).
`Zones/<id>-prompt.txt` records the generation prompt. There are 870 scenery
sprites; the renderer chooses a stable variant for each visit and occurrence.

`FX/Smoke`, `FX/Fire` and `FX/Lava` have four animation-frame columns and three
variant rows. `FX/Ambient` has cloud, leaf, snow and magic columns with three
variants each. These add 48 cells. Effects are layered over the scenery and
animated in Lua; buildings are not full frame-by-frame character animations.

All sources were generated with the image tool. Background extraction was
corrected with the same tool for Stormwind, Dun Morogh, Tanaris, Arathi Highlands,
Searing Gorge, the Hinterlands, Elwynn, Ironforge and Riverglades; Booty Bay's banners
were edited to neutral goblin motifs. No casting-bar addon assets were copied.
`tools/convert-packs.ps1` only resizes/encodes to 1024-square BGRA TGA with alpha.
`tools/audit-art.py` checks coverage, every cell's alpha and TGA encoding.
The runtime restores the individual sprites' intended display proportions.
`tools/build-packs.py` reads alpha gutters to record per-row column coordinates;
generated hero columns sometimes occupy more than one fifth of the sheet.
This avoids assuming an exact equal-width grid and clipping adjacent sprites.

Only the 58 zone sheets and five FX sheets ship in 3.6.0. Earlier atlases below
are design history. Each uncompressed runtime sheet is approximately 4 MiB;
the renderer selects sheets on demand rather than loading the whole collection.

## Current Forever pilot

`ForeverPilot-source.png` is the current 4-column, 3-row transparent atlas.
Pairs are hero then terrain: Stormwind, Elwynn Forest, Burning Steppes,
Searing Gorge, Dun Morogh, Ironforge. `JourneyCasing-source.png` is the original
gryphon casing. Both were generated using the built-in image tool. Exact
prompts are in `pilot-prompts.md`; lore evidence and limitations are in
`../docs/FOREVER_ART_DIRECTION.md`.

`tools/convert-art.ps1` converts the sources to 32-bit BGRA TGA with alpha.
The atlas is stored at 2048x2048 and restored to square tiles by the renderer;
the casing is stored at 2048x1024 and restored to its 3:1 drawing ratio.
As of alpha.5 only ForeverPilot.tga ships in the ZIP. The casing and earlier
atlases are retained as design history; the active ribbon is built from UI textures.

## Relief revision

JourneyRelief-source.png was generated with the built-in image generation tool.
JourneyRelief.tga is its 2048x1024 32-bit BGRA TGA conversion, preserving alpha.
Runtime tiles are laid out in four columns and two rows.

Prompt: Production fantasy MMORPG UI ornament sprite atlas, transparent
background. Four columns by two rows, eight isolated sculpted miniature
landscapes with delicate antique brass filigree through the middle, architecture
and trees above, roots, rock tips, and hanging jewels below. Top row: blue-roof
human city; red desert spiked settlement; snowy dwarven fortress; purple ancient
tree settlement. Bottom row: haunted green gothic ruins; grassland mesas and
totems; lush forest and cascading waterfall; volcanic crags and smoking peaks.
No text or rectangular backdrops. Detailed painterly relief and transparent alpha.

The runtime records actual zone names. Theme aliases select shared motifs;
unknown zones are not silently mapped to a specific terrain type.

## Earlier rectangular prototype

Original artwork generated with the built-in image generation tool on November
27, 2026. Source: JourneyAtlas-source.png. Runtime: JourneyAtlas.tga, uncompressed
24-bit RGB, 2048 x 1024, top-left origin. The runtime file is a resized format
conversion of the source. No assets from Opulent Casting Bars were copied.

Prompt: Create a production game UI texture atlas for Cinematic Taxi, original
hand-painted fantasy travel scenery, rich jewel colors and crisp illustrated
silhouettes, no text, no labels, no borders. Exactly 4 columns by 2 rows, eight
equally sized rectangular panoramic panels, edge-to-edge grid with no gutters.
Top row: blue-roof white stone human castle city; red desert orcish settlement;
dwarven snowy mountain fortress; violet moonlit elven giant tree city.
Bottom row: haunted green-lit gothic ruins; golden grassland mesa settlement;
lush green forest and river; neutral blue mountains and clouds. Dark navy mist
in the bottom third for UI overlays. Original painted game interface artwork.

Endpoints are illustrated themes, not exact geographic renderings. Unknown
or non-English endpoint names use the neutral panel. No intermediate geography
is inferred from elapsed time.
