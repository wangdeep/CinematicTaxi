# Forever upload preparation

Existing project: https://www.curseforge.com/wow/addons/cinematictaxi
Project ID: 1501951. Owner: wangdeep. Existing license designation: Apache 2.0.
Use this project rather than creating a duplicate.

## File metadata

- File: `dist/CinematicTaxi-3.5.1-beta.2-Forever.zip`
- Display name: `CinematicTaxi 3.5.1-beta.2 — Forever`
- Release type: Beta
- Game flavor: select the actual **WoW Forever** option in the author dashboard.
- Game version: select **1.60.1** only after confirming the installed build.
- Changelog: use `CHANGELOG.md`.
- Dependencies: none.
- Do not tag Retail or Classic versions on this Forever-only archive.

The signed-in author dashboard offers **WoW Forever / 1.60.1**, verified
November 27, 2026. It initially copies seven older version selections from the
previous file: remove those when preparing the Forever-only submission.
Interface metadata alone does not assign a CurseForge game flavor.

## Proposed project description

CinematicTaxi turns taxi rides into cinematic flights with rotating camera
scenes, fade transitions, a vignette, and a customizable destination and timer
display. Flight times are learned locally after completed routes. Choose bar
colors, textures, spark effects, and presets in `/ctaxi options`. Press Escape
to exit the cinematic, or use mouse interaction to pause and automatically resume.

The Forever compatibility build is a beta candidate. See the file changelog for
its tested status. Older releases remain available for the client versions listed
on those files; compatibility with future game updates is not guaranteed.

## Release checks

- [x] Local Lua 5.1 regression tests and archive integrity check.
- [x] Installed executable confirmed as 1.60.1.71139 (wowf product).
- [ ] In-game interface value confirmed with `/ctaxi status`.
- [ ] Options, picker OK/Cancel, and ground preview checked in game.
- [ ] Full route flown twice; countdown and UI/camera restoration checked.
- [ ] Cancellation, pause/resume, early landing, and logout persistence checked.
- [x] Author access and WoW Forever / 1.60.1 option verified.
- [ ] File uploaded and submission/moderation status recorded.

Build: `python tools/package.py`. The archive has one `CinematicTaxi` root
folder, with no tests, development tools, or saved account data.

Submission reference:
https://support.curseforge.com/support/solutions/articles/9000197241-creating-and-submitting-a-project

## Submission — November 27, 2026

Submitted beta 2 for WoW Forever 1.60.1, automatic publication after approval.
File ID: 9854676.
Author page: https://authors.curseforge.com/#/projects/1501951/files/9854676
User confirmed preview and actual-flight landing retest passed. Moderation pending.

## Release submission - November 30, 2026

Version 3.6.0 promoted from user-accepted alpha.28. Submitted as Release for
WoW Forever 1.60.1 only, with automatic publication after approval.
File ID: 9936104. Status verified: Under Review; automatic publication after approval.
https://authors.curseforge.com/#/projects/1501951/files/9936104

GitHub release published: https://github.com/wangdeep/CinematicTaxi/releases/tag/v3.6.0
