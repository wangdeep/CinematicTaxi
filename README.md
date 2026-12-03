# CinematicTaxi

**Make the flight part of the adventure.**

CinematicTaxi turns flight paths in **WoW Forever** into scenic journeys, pairing cinematic camera movement with a flight timer and an animated, illustrated record of the places you pass through.

Watch city landmarks rise above an enchanted travel ribbon, forests unfold into mountains, and earlier scenery settle into the distance as your journey continues. Prefer a quieter ride? Switch to Classic for camera scenes and a simple flight timer.

## Your journey, illustrated

- **Scenery that follows your flight.** Actual zone changes choose the artwork, so illustrated journeys aren't limited to a predefined list of routes.
- **58 area art packs.** City and zone landmarks, four terrain filler types per area, and three artwork variations bring variety to the landscape.
- **A journey that builds as you travel.** New scenery appears along the ribbon while earlier areas remain visible, gradually shrinking and fading into the background.
- **Landmarks with room to breathe.** Terrain introduces longer zone visits before their hero artwork appears. Brief crossings show filler scenery; main cities receive their landmark treatment immediately.
- **Animated atmosphere.** Regional smoke, fire, lava, clouds, snow, leaves, and magical effects accompany the scenery, with automatic lighting tints based on server time.

## Cinematic views, useful timing

Departure, cruise, and arrival stages give each flight a sense of progression. Camera scenes, fades, and a vignette frame the ride, while the destination and timer keep you oriented.

CinematicTaxi learns route durations from completed flights and uses those timings for future estimates. Learned journeys also help distribute scenery along the timeline. Unknown routes build their scenery as you travel.

Choose **Illustrated** for the animated journey ribbon or **Classic** for a simpler timer with cinematic camera angles. Customize timer colors, textures, sparks, and presets. Camera interaction lets you pause the cinematic view; Escape lets you leave it.

## Getting started

1. Install the **WoW Forever** release and enable CinematicTaxi in the AddOns list.
2. Open `/ctaxi options` to choose your display style and preferences.
3. Take a flight, or try `/ctaxi test` on the ground for a preview.

No additional addon libraries are required. Use the release intended for your game client; the illustrated journey feature is developed for WoW Forever. Zone artwork matching currently uses English zone names.

## Available in the 3.7 test build: faction settings and social flights

The **3.7.0-beta.1 prerelease** adds an expanded settings window with Alliance lion shields and gryphons, or Horde banners, tusks, and skulls. Automatic faction selection is the default, with manual theme overrides, animated toggles, and reduced-motion controls.

It also adds optional modes for keeping chat, selected addon windows, or the full UI available during flights. Installed addons can be listed for selection, with WIM support and a window picker for suitable addon windows. Window compatibility varies; selecting an addon does not guarantee every window can be preserved. The current cinematic visibility remains the default.

**These features are available in the [3.7 test build on GitHub](https://github.com/wangdeep/CinematicTaxi/releases/tag/v3.7.0-beta.1). The stable 3.6 release does not include them.**

## Commands

| Command | Action |
| --- | --- |
| `/ctaxi options` | Open settings |
| `/ctaxi test` | Preview a cinematic on the ground |
| `/ctaxi art classic` | Use the simple flight display |
| `/ctaxi art illustrated` | Use the illustrated journey display |
| `/ctaxi routes` | Inspect learned flight times |
| `/ctaxi light auto` | Follow server-time lighting |
| `/ctaxi status` | Show diagnostic information |

## Downloads and feedback

- [CurseForge](https://www.curseforge.com/wow/addons/cinematictaxi)
- [GitHub releases](https://github.com/wangdeep/CinematicTaxi/releases)
- [Report a problem](https://github.com/wangdeep/CinematicTaxi/issues)

For flight or scenery issues, include your addon version, client version, departure and destination, the affected zone, and any Lua error. Screenshots help with artwork and layout problems.

## Development

See [development notes](docs/DEVELOPMENT_NOTES.md), [the changelog](CHANGELOG.md), and [the roadmap](ROADMAP.md). Automated Lua checks cover flight behavior and settings; in-game testing remains necessary for rendering, camera behavior, and addon interactions.
