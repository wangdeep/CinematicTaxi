# Forever: observed zones, illustrated history

## Alpha.7 expansion

Scope: WoW Forever 1.60.1.71139. The registry now contains 58 area packs:
54 mapped areas from the [ForeverDiff zone index](https://foreverdiff.com/zones/),
plus Blackrock Mountain, Gilneas, Ruins of Gilneas and Hyjal Crater. This includes
battleground coverage; it is not a claim to illustrate every dungeon, raid or
named subzone. Subzones use the reported parent zone. The English registry and
limited release geography evidence remain important limits.

Each pack has a hero and four filler types, each painted in three variants.
See `Art/zone-specs.json` for the complete landmark and filler inventory.
New Forever locations use the client-derived landmark vocabulary:
[Riverglades](https://foreverdiff.com/zones/riverglades-16591/) (Farholde Keep),
[Shen'dralas](https://foreverdiff.com/zones/shen-dralas-16651/) (Evenshade's Overlook),
[Zephras Isle](https://foreverdiff.com/zones/zephras-isle-16593/) (Valanaar Skydocks),
and [Mount Hyjal](https://foreverdiff.com/zones/mount-hyjal-616/).
These are stylized interpretations, not verified reconstructions of release models.
Booty Bay uses neutral goblin banners. Hyjal does not assume the Cataclysm invasion.

Bundled transparent sprite atlases replace native UI texture dependencies for
effects. Smoke/fire/lava each have three variants and four animation frames;
cloud/leaf/snow/magic each have three shapes animated with movement and opacity.
Smoke is placed at representative hero/filler chimney anchors. Anchor alignment,
effect density and readability must be judged in the live client.

Successful city arrivals now receive their full hero and both side pieces, even
when the client has not reported a city zone by touchdown. Only this landing
composition can use the exact city destination name. The illustration holds for
three seconds and fades for 1.5 seconds while normal camera/UI return immediately.
All flight-time selection still uses observed zones, independently of known paths.

## Original corridor baseline

Stormwind–Ironforge remains the default ground preview. The live renderer contains no itinerary; the ground
preview alone uses a scripted sequence. Returning to a zone creates a new visit.

## Evidence and limits

Reviewed November 27, 2026. ForeverDiff publishes client-derived area records
and maps, but these pages explicitly identify an October 22 beta build. That
establishes a useful landmark vocabulary, not proof that all release geography
or every flight connection is unchanged. The installed game's observed zone
text determines transitions; neither map adjacency nor a presumed route does.

| Zone | Representative hero | Connecting scenery | Client record |
|---|---|---|---|
| Stormwind | City gate, blue roofs, cathedral silhouette | Canal masonry and houses | https://foreverdiff.com/zones/stormwind-city-1519/ |
| Elwynn Forest | Goldshire-inspired inn | Broadleaf woods, grass, stream | https://foreverdiff.com/zones/elwynn-forest-12/ |
| Burning Steppes | Blackrock mountain and ruined masonry | Scorched basalt and lava seams | https://foreverdiff.com/zones/burning-steppes-46/ |
| Searing Gorge | Cauldron-inspired mining chasm and gantry | Ochre ash cliffs and scrub | https://foreverdiff.com/zones/searing-gorge-51/ |
| Dun Morogh | Kharanos-inspired dwarven lodge | Snow, granite and firs | https://foreverdiff.com/zones/dun-morogh-1/ |
| Ironforge | Monumental mountain entrance | Dwarven terraces and braziers | https://foreverdiff.com/zones/ironforge-1537/ |

The pictures are original, stylized interpretations of representative zone
landmarks, not traced game models or claims that the taxi passes each landmark.
Blackrock Mountain borders both volcanic regions; using mining imagery for
Searing Gorge keeps the two zone packs visually distinct. A separately reported
Blackrock Mountain zone remains unmapped rather than being guessed as either.
No Cataclysm damage or later-expansion landmarks are intentionally introduced.
Art still needs the player's in-game visual comparison before claiming exact
release-build fidelity.

## Visual and technical contract

- Exact zone-name registry; no substring match, endpoint substitution, or
  destination-driven artwork. English aliases for this pilot only.
- GetRealZoneText is authoritative. C_Map supplies diagnostic map ID and a name
  fallback only when the zone text is empty. No guessed map ID constants.
- Half-second boundary stability check retains the first observed entry time.
  Zone events and an independent half-second poll work while the HUD is hidden.
- A city hero appears immediately; other zone heroes emerge after terrain.
  Each visit contains one hero with terrain on either side. Subzone events do
  not repeat it while the parent zone stays the same.
- Width reflects observed time, softened by square-root weighting and recency;
  it does not measure miles or predict time remaining in a zone.
- Current art is full size. The previous zone eases to 75% size / 80% opacity
  over 2.8 seconds and holds there until the next zone entry. Older art eases
  toward 52% size / 40% opacity over 4.5 seconds; it never disappears.
  Widths have a 48px floor for this six-zone pilot. At unusually high segment
  counts the available width is shared. A defensive 64-visit cap is reported.
- Thin enchanted ribbon with a departure jewel and animated leading diamonds;
  terrain wipes, rising hero reveals, expanding rotating light, mist and parallax.
  Thirty-six reusable motes (24 current, 12 previous) render at at most 30Hz.
  Snow falls, leaves tumble, embers rise. No particles are created per frame.
  Successful landing reparents the illustration outside the hidden HUD, sweeps
  it with light and dissolves it in 2.75 seconds. Camera/UI restoration is immediate.
  Cancellation/interruption hides everything immediately.
- Server clock polled once a minute. Dawn 06–08, day 08–18, dusk 18–20, night
  20–06. These are artistic lighting bands, not a weather/sky simulation. This
  iteration tints the shared artwork; separate painted night art is future work.
- `/ctaxi light auto|dawn|day|dusk|night` selects lighting for comparison.
- `/ctaxi journey` prints zone boundaries, pack coverage and observed map IDs.

## Inspiration and asset provenance

The ribbon and layered effects take inspiration from the presentation
of [Opulent Casting Bars](https://www.curseforge.com/wow/addons/opulent-casting-bars/gallery).
Its images and code were not copied. The retained scenery and earlier casing sources were generated using
the built-in image generation tool, then converted by `tools/convert-art.ps1`
to BGRA TGA with alpha. Full generation prompts are in `Art/pilot-prompts.md`.

## Live acceptance flight

Alpha.6 adds timed filler reveals for every route, known or unknown. Each visit
gets one extra terrain piece at 10, 20, 30, 40, 50 and 60 seconds, unfolding for
two seconds. Leaving the zone freezes eligibility; a reveal already in progress
may finish. The hero remains unique and on top. Existing terrain tiles supply
full/left/right crops with alternating orientation and sizes; these are not six
new paintings. Six reusable textures per panel bound allocation. Growth adds
timeline space within the 820px budget; older fillers overlap and compress.
Learned pacing is deliberately deferred. `/ctaxi test fillers` uses one simulated
Elwynn visit at 3x visual time, with the normal 30-second preview deadline.

Restart Forever to discover the new texture files. `/ctaxi test` should show
the six distinct packs and leave older landmarks visible. Try forced day/night
lighting and restore auto. Fly either direction between Stormwind and Ironforge;
compare `/ctaxi journey` with the zone text actually displayed by the client.
Check terrain wipe, hero rise, zone-specific particles, and a previous-zone
75% hold even during a long current-zone stay. Check one hero per visit, smooth
contraction, distinguishable snowy city/zone
art, distinct volcanic zones, no leftover effects at landing, and Escape cleanup.
The mock suite validates state and layout calculations, not the game renderer.
