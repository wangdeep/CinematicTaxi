# Cinematic Taxi

Cinematic camera scenes, fade transitions, a vignette, and a customizable
destination/countdown display for World of Warcraft taxi rides. Route durations
are learned locally after completed flights.

## WoW Forever release

This branch adds Forever interface `16001` to the generic and Mainline manifests
and supplies `CinematicTaxi_Camelot.toc`. Existing Classic manifests are retained.
The options window selects the modern color-picker API by capability, with the
legacy picker retained for older clients. No external addon libraries are required.

Version 3.6.0 was promoted from alpha.28 after user flight testing and acceptance. Interface `16001` and
the available taxi/camera globals were checked against the captured Forever
1.60.1 build 69893 API. The modern picker was checked against the Forever UI
source. These references do not prove camera permissions or event timing on
the installed release build.

References:
- [Captured Forever API and porting findings](https://github.com/Thunderz96/forever-addon-kit)
- [Forever color-picker source](https://github.com/Gethe/wow-ui-source/blob/forever/Interface/AddOns/Blizzard_ColorPickerFrame/Mainline/ColorPickerFrame.lua)

## Install and check in game

1. Extract the release ZIP, including its `Art` folder, into `Interface/AddOns`.
   For a source install, copy the `.lua`, `.toc` files and `Art` folder into `CinematicTaxi` inside
   the Forever client's `Interface/AddOns` directory. The files must be directly
   inside that folder, not inside another nested project folder.
2. Enable CinematicTaxi in the character selection AddOns list. To check the
   actual client version, run `/dump GetBuildInfo()` in game. If its interface
   differs from `16001`, record that value before updating the manifests.
3. Enable Lua errors with `/console scriptErrors 1`. Run `/ctaxi options` and
   check live color changes, OK, and Cancel for the fill, background, and spark.
4. Run `/ctaxi test` on the ground. Check scenes, fades, HUD, Escape, right-click,
   scrolling, and automatic resume. The preview must not change learned routes.
5. Take an actual flight. Check the destination and origin, normal landing,
   UI restoration, camera restoration, and `/ctaxi routes`. Repeat the same
   route to check the countdown. Cancel a cinematic mid-flight and confirm its
   partial time does not overwrite a previous duration.
6. Log out normally, then log back in and check settings and learned routes.
   This journey-art release targets Forever only.

If a check fails, record the full Lua error, `/dump GetBuildInfo()` output,
the route, and whether the failure happened on boarding, in flight, or landing.

## Local verification

```powershell
python -m pip install lupa
python tests/test_compatibility.py
git diff --check
```

The tests load the addon modules in Lua 5.1 with WoW mocks and exercise route
capture/reset, completed versus canceled/preview duration saving, modern and
legacy color changes/cancel, and manifest file references. They do not emulate
WoW's protected UI, rendering, camera restrictions, or event timing.

## Forever illustrated journey

The Forever release has 58 area packs, each with a hero and four filler
types, and three painted variants of every type. Real zone changes drive the art, independently
of taxi endpoints and learned flight durations. Older scenery stays visible at
reduced size and opacity along a thin enchanted ribbon. The previous zone
holds at 75% size until another zone is entered; older history settles at 52%.
Terrain unfurls, landmarks rise through light and mist, and regional particles
animate around the current and previous zones. Successful landing sweeps the
completed illustration with light and dissolves it while restoring your UI.

Restart the game after installation for the new textures. Use `/ctaxi test`
for the labelled simulated demo, then take a real flight. `/ctaxi journey`
prints observed zones and unmapped areas. `/ctaxi light day` and
`/ctaxi light night` compare lighting; `/ctaxi light auto` returns to server time.
Automatic lighting is a tint effect, sampled once per minute.

Longer zone visits now add a terrain filler every 10 seconds, up to six extra
pieces. Each unfurls over two seconds and cycles the four painted filler types
with stable variants. No hero repeats within a visit. Actual zone exit stops
new pieces, and a return visit starts its own timer. Longer visits gain bounded
timeline width while older scenery compresses. `/ctaxi test fillers` runs a
30-second Elwynn preview at 3x visual time to demonstrate the progression.

See [art direction and live checks](docs/FOREVER_ART_DIRECTION.md) for source
research, rendering limits, and the English-only zone registry.

Transparent sprite effects provide animated smoke, fire, lava, clouds, leaves,
snow and magic. Successful landing shows the destination city's hero with both
side pieces, holds for three seconds, then fades for 1.5 seconds. Camera and UI
control restore immediately. Use `/ctaxi test zone Ironforge` (or another registry
name) to inspect a single pack. The normal preview still uses the pilot corridor.

## Suggested next improvements

1. **Separate flight tracking from cinematic playback.** Continue learning when
   the player dismisses the camera, resume safely after reload, and reject early
   landings/disconnects. Currently cancellation discards that flight's sample;
   early-landing requests and loading screens now also discard the sample.
2. **More reliable estimates.** Store sample counts and a rolling estimate,
   keyed by route IDs, faction, and client flavor. Show elapsed time for unknown
   routes and an estimate indicator for known ones. Current keys use localized
   endpoint names and do not distinguish intermediate paths.
3. **Comfort controls.** Offer a gentle preset, adjustable movement speed,
   a scene allowlist, and an option to keep the normal UI visible. Restore the
   camera settings after every exit path. This beta preserves an already-hidden
   UI and respects the restore-zoom preference.
4. **Controller support.** Add explicit pause/cancel bindings and test them
   with Forever's gamepad UI; current manual interruption focuses on mouse and
   Escape input.
5. **Maintainability and releases.** Split flight tracking, camera scenes, and
   display code and automate the existing Lua checks and ZIP builder in CI.
   The existing CurseForge project lists Apache 2.0; the Git repository does
   not yet contain the license text.

Prioritize flight lifecycle and restoration before adding more camera effects.

## Release files

Run `powershell -File tools/convert-packs.ps1`, `python tools/audit-art.py`, then
`python tools/package.py` to create the Forever-only alpha ZIP in `dist/`.
See `CURSEFORGE.md` for upload metadata and the outstanding live checks.
See `ROADMAP.md` for the prioritized feature backlog.

## Display style

Open `/ctaxi options` and choose **Flight Display Style**. **Classic - Simple
Timer** keeps the original timer with camera scenes; **Illustrated - Animated
Zone Art** enables the animated scenery ribbon. The choice is saved and can be
changed during a flight. Shortcuts: `/ctaxi art classic` and
`/ctaxi art illustrated`. Camera and timer preferences are preserved.
