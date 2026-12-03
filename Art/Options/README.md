# Faction options artwork

Created with the built-in image-generation tool, December 2, 2026. Original
stylized illustrations; not extracted Blizzard art or exact model reproductions.
Final generation prompts are Alliance-prompt.txt, Horde-prompt.txt and
Toggles-prompt.txt alongside the PNG sources and runtime TGAs.

Alliance: golden lion shield, gryphon guardians, blue enamel, white stone and gold.
Horde: Horde insignia on red orcish flags, tusks, skulls, iron, wood and leather.

References reviewed:
- https://foreverdiff.com/zones/stormwind-city-1519/
- https://foreverdiff.com/zones/orgrimmar-1637/
- https://outof.games/news/8302-what-your-world-of-warcraft-horde-race-says-about-you/
- https://lfcarry.com/guides/wow-forever-blizzcon-2026

ForeverDiff describes beta-derived zone records matching Classic Era; that does
not prove all release art is unchanged. Later-expansion banners returned by image
search were not used as the Forever baseline. The user specified the faction
symbols and motifs; classic-era capital materials guide these interpretations.

Runtime frame textures are sliced with UV coordinates into header, side rails and
footer so decorative artwork does not cover the settings. The frame hero is static
painted artwork; separate Wind/Ambient sprites provide the moving effects. Toggle
atlas: four equal columns of frames; rows Alliance off/on then Horde off/on.

PNG-to-TGA conversion uses tools/convert-packs.ps1, only resizing and BGRA encoding,
without background painting or alpha removal. Each TGA is 1024 square, 32-bit alpha.
