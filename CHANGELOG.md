# CinematicTaxi 3.7.0-beta.1 - WoW Forever test build

- Add a tabbed settings window with Alliance and Horde artwork, automatic faction selection, animated toggles, presets, and reduced-motion controls.
- Add optional chat, selected addon windows, and full-UI modes during flights; include WIM support and a window picker for suitable windows.
- Preserve cinematic visibility as the default. Addon-window compatibility varies and needs further in-game testing.
- Fix oversized/empty settings construction and the gap and duplicate border between the options panel and faction art.
- Confirm successful settings saves in chat when applying changes or choosing Done.
- Refresh the project descriptions and getting-started documentation.

This is a test build for WoW Forever, not a stable-release replacement. The user confirmed the corrected options layout in game. Lua 5.1 regression and social/settings integration checks pass; broader WIM/travel-game, combat, and UI-scaling testing remains open.

Install the ZIP's CinematicTaxi folder into the Forever client's Interface/AddOns folder, then restart WoW. Open /ctaxi options. Please report the route, addon/client versions, affected window, and any Lua error when reporting problems.

# 3.7.0-alpha.6 - seamless options background (local prerelease)

- Remove the native inner window border while faction artwork is active.
- Extend one opaque background beneath all four artwork edges to close the gap
  between the controls panel and decorative frame. Keep existing art geometry.
- Restore the native backdrop if faction rendering fails.

# 3.7.0-alpha.5 - options artwork proportions (local prerelease)

- Preserve header and footer aspect ratios and give side art its intended width.
- Refit the complete window when switching faction themes.
- Enlarge toggle hit targets, crop empty sprite padding, and remove the duplicate
  native checkmark over the illustrated checkmark.
- Replace red action/tab button backgrounds with faction-colored gold-edged fills.
- Keep section rules within the scrolling content width.

# 3.7.0-alpha.4 - bounded faction options artwork (local prerelease)

- Restore Alliance and Horde artwork around the verified native settings layout.
- Construct decoration only after controls are ready; fit the complete 840x850
  shell to the viewport without changing the 760x650 controls panel.
- Animate cached faction toggle sprites and border particles at 10 Hz; honor
  reduced menu motion and stop updating when the window closes.
- Disable decoration on Lua rendering errors while preserving usable settings.
- Keep lazy addon lists and native checkbox input/checkmarks.

The user confirmed alpha.3 recovery works in game. Alpha.4 needs an in-game check.

# 3.7.0-alpha.3 - settings recovery build

- Disable loading the faction-art renderer following a reported client stall/crash
  and oversized, empty settings window. Preserve the artwork for further diagnosis.
- Build the window hidden, show it only after construction, and report construction
  failures in chat. Avoid repeated construction attempts after a failure.
- Restore the native 760x650 settings layout and scale it to the UI viewport.
- Populate addon, preset and route lists only when their tab is selected.

The native-layout recovery passes automated checks. The client crash cause remains
unconfirmed; actual in-game recovery still needs verification.

# 3.7.0-alpha.2 - faction options artwork (local prerelease)

- Add original Alliance lion-shield/gryphon and Horde banner/tusk/skull frames,
  with large hero headers and separately fitted side/bottom artwork.
- Default options theme to Automatic using the character faction; provide Alliance
  and Horde overrides in Appearance. Unknown/neutral characters temporarily use
  Alliance until faction information becomes available.
- Add four-frame faction toggle sprites, animated border filigree and drifting
  three-variant particles. Reduced menu motion freezes the animation.
- Use the client's Morpheus fantasy font for headings and readable body text.
  Fit and clamp the entire decorative frame, including the hero above the menu.
- Tests cover auto/manual selection, reversion, flipbook animation, reduced motion
  and bounded texture allocation. Art alpha and toggle-frame uniqueness checked.

Local preview only; actual in-game readability and positioning need validation.

# 3.7.0-alpha.1 - themed settings and social flights (local prerelease)

- Replace the options sheet with an ethereal, movable tabbed popup, animated wind
  trim, numeric slider inputs, dropdown menus, Apply/Revert, presets and tools.
- Expose camera zoom/restore, vertical variation, resume delay, lighting, vignette
  strength and spark opacity alongside the existing settings. Route data is not
  reverted when settings edits are canceled.
- Keep Cinematic visibility as the default. Add opt-in Selected Windows and Full UI
  modes. Social modes suppress full-screen fades and preserve usable window input.
- List installed addons without enabling/loading them. Include WIM and default-chat
  support, an EllesmereUIChat adapter, a ground-only named-window picker and a public
  adapter registration API. Unsupported/protected mappings use the Full UI fallback.
- Add configurable key bindings for settings and Stop Cinematic, an optional subtle
  flight settings button, and explicit camera resume. Social-mode Escape goes to the
  UI first; two presses within one second stop the cinematic.
- Preserve window shown/hidden state; restore owned alpha/input changes and defer
  restricted cleanup during combat. Discover new roots/children during flights.

Lua 5.1 baseline and social/UI integration mocks pass. Real Forever rendering,
protected-frame behavior and WIM/travel-game interaction still need flight testing.
This prerelease has not been published to CurseForge or GitHub.

# CinematicTaxi 3.6.0 - WoW Forever

- Illustrated journeys driven by actual zone detection, with 58 area art packs, four filler types per area and three variants per sprite.
- Animated wind, magic and environmental effects with time-of-day lighting.
- Larger main-city scenes; other zones introduce filler scenery before revealing landmarks. Brief zone visits stay filler-only.
- Learned route timing, fixed scene placement, persistent shrinking history and terrain boundaries that prevent neighboring scenery bleeding together.
- Choose Classic for a simple cinematic flight timer or Illustrated for journey artwork in /ctaxi options.
- Improved Forever compatibility, landing cleanup and camera/UI restoration.

Forever 1.60.1 only. No dependencies. Promoted from alpha.28 after user flight testing and acceptance; automated Lua 5.1 regression and packaging checks pass. Other WoW flavors are not certified for this journey-art release.

# 3.6.0-alpha.28 - contain terrain within zone scenes

- Crop side scenery, opening terrain and timed fillers at shared scene seams
  so displaced terrain cannot bleed into neighboring zones. Cropping preserves
  sprite scale instead of compressing scenery or stacking it at a boundary.
- Verify every pack uses the extra 50-percent enlargement only for main-city
  heroes and their two sides. Ordinary hero sizes are unchanged.

Automated seam and full-registry sizing checks added; live visual check pending.

# 3.6.0-alpha.27 - separate early scene batches

- Space closely timed known-route scenes with a small connecting overlap,
  within the screen safe margins. Earlier scenes remain fixed.
- Offset accompanying timed scenery consistently and skip stamps already
  covered by each opening composition, not only the departure.
- Regression checks cover rapid early zone transitions and stable positions.
  Live visual check pending.

# 3.6.0-alpha.26 - longer filler-first zone introductions

- Increase non-city hero delay from 8 to 18 seconds, followed by the existing
  smooth reveal. Shorter visits stay filler-only.
- Only main cities bypass the delay; non-city departure and arrival points
  follow the same filler-first rule as other zones.
- Include all four opening terrain pieces at non-city departures.

# 3.6.0-alpha.25 - match main-city side artwork

- Apply the additional 50-percent city enlargement to both hero side pieces
  and their attached effect anchors. Generic fillers retain their current size.

# 3.6.0-alpha.24 - larger main-city landmarks

- Enlarge main-city hero artwork another 50 percent. Keep fillers and
  non-city heroes at their existing sizes. Attached effects follow hero sizing.

# 3.6.0-alpha.23 - unclutter departure scenery

- Give known-route departures enough room for the enlarged hero and side pieces.
- Use two side pieces at departure; keep four-piece entrances for later zones.
- Skip timed fillers already covered by the departure composition, retaining
  fixed timeline positions for scenery extending beyond it.

# 3.6.0-alpha.22 - main-city heroes on brief visits

- Main cities bypass the eight-second dwell requirement and reveal their hero
  with the departure animation, even if the flight quickly leaves the city.
- Other zones retain the brief-visit filler-only rule.

# 3.6.0-alpha.21 - remove extra journey labels

- Remove the origin, local zone and time-of-day labels beneath the timer,
  including the journey overlay arrival label. Keep the main flight HUD intact.

# 3.6.0-alpha.20 - fuller entrances and larger scenery

- Enlarge hero landmarks, side scenery and timed fillers by 50 percent.
- Reveal two additional foreground terrain pieces during the first six seconds
  in a zone, establishing all four terrain types before its hero appears.
- Retain opening terrain around the hero and align attached effects with
  scenery clamped at the screen safe margins.

Automated reveal, sizing, layout and bottom-clearance checks pass. Live visual check pending.

# 3.6.0-alpha.19 - width-based known-route scenery coverage

- Calculate known-route filler count from each zone's learned timeline width.
  Use at most 24 UI units between 64-unit sprites, retaining overlap at the
  oldest history scale. Cycle four terrain roles and their three variants.
- Remove the six-piece cap for known flights; lazily create and reuse up to 256
  filler textures per visit. Unknown-route timing retains its six-piece cap.
- Keep filler positions fixed, reveal them as the timer reaches their locations,
  and freeze new scenery at the actual zone exit. Continue beyond an underestimated
  zone duration while there is remaining timeline space.
- Total-time-only routes use the same spatial density until zone durations are learned.

Tests cover count scaling, endpoint coverage, history overlap, actual exit,
longer visits, fixed placement and texture reuse. Live visual check pending.

# 3.6.0-alpha.18 - fixed timing-based scene layout

- Known-duration flights anchor each scene to its actual zone-entry timestamp.
  Scene footprints stay fixed; no cursor chasing, one-pixel initial widths or
  neighbor reallocation. History scale changes remain smooth and independent.
- Stamp fillers at scheduled timeline positions without moving earlier pieces.
- Learn per-zone durations after successful flights and reuse pacing only while
  the observed zone sequence matches. Total-time-only routes use deterministic
  timeline spacing until a zone profile is recorded. Actual zones still pick art.
- Unknown flights use contiguous elapsed-time scenery, compressing only when full.
- Reset zone timing profiles along with route times. Interrupted and preview
  flights never overwrite learned zone timing profiles.

Tests cover fixed anchors, boundary size continuity, monotonic history shrink,
unknown-route packing and successful-only learning. Live flight check pending.

# 3.6.0-alpha.17 - foreground scenery over hero backdrops

- Draw the large hero landmark on BACKGROUND, behind the two smaller side
  pieces and accumulated terrain on ARTWORK. Effects remain on OVERLAY.

# 3.6.0-alpha.16 - slower, brighter journey history

- Keep newly departed scenery fully opaque for eight seconds, then gently ease
  to 92% over twelve seconds while it remains the previous zone.
- Hold older history at its existing opacity for twenty seconds before a
  thirty-second fade toward 72%, replacing the fast fade to 40%.
- Keep size transitions and packing unchanged. Tests cover hold and opacity floor.

# 3.6.0-alpha.15 - scenes follow the timer tip

- Grow the illustrated strip from natural scene widths instead of distributing
  scenes across the entire ribbon. Remove empty space between zone allocations.
- Position the newest scene at the moving timer tip, constrained by safe margins;
  pack earlier scenes directly behind it and compress history only when needed.
- Known durations drive the tip. Unknown routes use observed scenery growth
  rather than a looping cursor that repeatedly jumps back to the beginning.
- Regression checks cover adjacent scenes, tip alignment and unused capacity.

# 3.6.0-alpha.14 - 15% side safe zones

- Use the middle 70% of the viewport, leaving 15% on both sides.
- Match UIParent effective scale when the cinematic HUD inherits WorldFrame's
  scale; this prevents UI scaling from expanding the bar across the screen.
- Bound sprite placement including rotated corners inside the side margins.
- Tests cover alternate UI scale and animated wind extents.

# 3.6.0-alpha.13 - connected zone scenes

- Compose each zone as a compact overlapping diorama within its timeline space.
  Wide screens separate whole zones instead of separating their individual art.
- Grow scene width only as timed fillers appear; keep regional particles inside
  the corresponding scene. Preserve the 75% bottom ribbon and smaller artwork.
- Regression checks cover overlap, wide-screen stability and bounded growth.

# 3.6.0-alpha.12 - Classic / Illustrated display setting

- Replace the journey checkbox with Flight Display Style in options:
  Classic - Simple Timer, or Illustrated - Animated Zone Art.
- Preserve the existing saved preference, camera settings, timer mode and routes.
- Apply changes during a flight, restore classic timer anchors, and cancel any
  lingering illustrated arrival effect. Classic avoids creating art textures.
- Add /ctaxi art classic and /ctaxi art illustrated shortcuts.

# 3.6.0-alpha.11 - bottom artwork, top text

- Anchor the centered 75%-width artwork frame 24 UI units above the screen
  bottom, keeping the wind rail 89 units above the edge for hanging scenery.
- Keep destination, timer and journey labels together at the top-left HUD.

# 3.6.0-alpha.10 - wide ethereal wind ribbon

- Center the journey horizontally, slightly below the screen midpoint, with a
  ribbon spanning 75% of UI viewport width. Center destination and timer text.
- Spread observed zones across the full ribbon; reduce heroes from 158 to 120
  UI units and base fillers from 112 to 86 without magnifying them on wide screens.
- Replace solid rail layers with a transparent animated wind-filigree atlas:
  three visual variants, four looping frames each, flowing waves and gold detail.
- Learned route duration drives the fill and accumulating intricacy. Unknown
  routes show a traveling breeze and elapsed time without a false percentage.
- Preserve brief-crossing filler behavior and full landing composition.

New Wind texture requires a complete game restart. Asset and Lua checks pass;
final appearance still needs live validation.

# 3.6.0-alpha.9 - filler-only brief zone crossings

- Intermediate zones begin with filler scenery. After eight seconds in the zone,
  the hero reveals over two seconds. Visits shorter than eight seconds remain
  filler-only after exit; reentry starts fresh. Departure and arrival are exempt.
- Filler-only sections receive less timeline space and bring their scenery closer
  together. Existing zone detection and route learning are unchanged.
- Regression checks cover threshold, exit freeze, reentry and endpoint exceptions.

# 3.6.0-alpha.8 - attached smoke and moving magic (local test build)

- Replace guessed chimney positions with per-variant source-art coordinates for
  Elwynn, Dun Morogh, Ironforge and Searing Gorge. Smoke stays attached while
  sprites grow, compress and unfurl. Unreviewed chimneys no longer emit smoke.
- Remove biome-wide floating flames and lava overlays; replace airborne flame
  tongues with small drifting embers. Further attached fire needs reviewed anchors.
- Continuously orbit and rotate the top ribbon magic, with a moving, breathing halo.

Automated regression checks pass; visual alignment still needs a live flight check.

# 3.6.0-alpha.7 - Forever zone sprites and animated effects (local test build)

- Expand the registry to 58 Forever areas. Each has one hero and four filler
  types, with three separately painted variants of every type (870 sprites).
- Replace rectangular particles with bundled transparent cloud, leaf, snow and
  magic sprites. Smoke, fire and lava have three variants with four animation
  frames each; animation frames do not count as visual variants.
- Animate chimney smoke, drifting clouds, sparks, falling snow, tumbling leaves,
  fire and volcanic lava. Reuse bounded effect pools and load zone sheets on demand.
- Preserve zone-driven detection, timed fillers, and full/medium/small history.
  Variants stay stable during each visit and vary between flights.
- Show the destination city's complete hero and both side pieces on successful
  touchdown, including when the client has not reported its city zone yet.
  Hold the completed journey for three seconds, then fade for 1.5 seconds while
  normal camera and UI control return immediately.
- Add `/ctaxi test zone <name>` for individual art/effect checks.
- Read actual sprite-column gutters when building the registry to avoid clipping
  wider hero illustrations into neighboring filler cells.

Art is an original stylized interpretation of representative landmarks. Registry
names are English; undocumented/localized zones retain the unknown-zone fallback.
New texture files require a full game restart. Live visual validation is pending.

# 3.6.0-alpha.6 - terrain for longer zone visits (local test build)

- Reveal an additional terrain filler every 10 seconds spent in a zone, with
  a two-second unfurl and a six-piece cap. Eligibility freezes at zone exit.
- Vary crops, orientation and sizes of the existing zone terrain; keep one hero
  per visit and draw it above the fillers. No additional painted assets yet.
- Longer visits earn bounded timeline space; accumulated terrain compresses
  within the ribbon while every recorded visit retains its minimum width.
- `/ctaxi test fillers` demonstrates a long Elwynn visit at 3x visual time during
  the existing 30-second preview. Real timing and duration learning are unchanged.
- Works identically on known and unknown flights. Learned zone pacing is deferred
  until live tests establish whether it improves this time-based baseline.

Automated checks cover thresholds, exit freeze, reentry, cap, pool reuse and reset.

# 3.6.0-alpha.5 - enchanted ribbon and staged journey (local test build)

- Replace the large gryphon casing with a thin luminous ribbon, departure jewel,
  moving spark and animated diamond accents at the leading edge.
- Terrain unfurls with a texture wipe; each hero rises through mist and a rotating
  light flourish. Foreground/background scenery drifts at different speeds.
- Current / previous / older history now have distinct stages: 100%, 75%, 52%.
  The previous visit stays medium until another zone is entered. Both promotions
  ease smoothly, including rapid crossings; older art remains visible at 40% alpha.
- Elwynn leaves tumble, Dun Morogh snow falls, volcanic embers rise. The previous
  zone keeps softer effects. A fixed pool of 36 particles is reused.
- Successful landing illuminates the recorded journey with a traveling sweep and
  dissolves it over 2.75 seconds. Camera and normal UI restore immediately.
  Cancel, interrupted flight and preview exit hide the journey immediately.
- Preserve actual zone-driven selection, six Forever pilot packs, and server-time
  lighting. No new path-specific rules or additional zone artwork.

Lua 5.1 regressions pass, including staged sizing, rapid crossings, animation
allocation and landing/cancel cleanup. In-game visual quality still needs testing.

# 3.6.0-alpha.4 — Forever hero and terrain pilot (local test build)

- Six distinct zone packs for Stormwind–Ironforge testing: one hero per visit,
  generic terrain before and after it, no city art reused for surrounding zones.
- Wider gryphon casing with sapphire accents, flowing light, breathing aura
  and a bounded pool of animated motes around the current zone.
- Earlier scenery smoothly compresses, shrinks and fades while remaining visible.
- Exact zone aliases and brief boundary stabilization; unknown areas remain
  recorded without fabricated artwork. No live route sequence is hardcoded.
- Server-time lighting and `/ctaxi light auto|dawn|day|dusk|night` overrides.
  This is tint-based lighting, not separate night paintings or weather detection.
- Expanded Lua 5.1 tests cover zone identity, flicker, fallback, fade floors,
  clock polling, animation allocation, texture alpha and landing cleanup.

Restart the client for the new textures. Art and effects need a live flight test.
English zone aliases only; six-zone art pilot only. Not uploaded to CurseForge.

# 3.6.0-alpha.3 — zone-driven relief journey (local test build)

- Replace rectangular endpoint panels with transparent, gold-framed landmark
  ornaments rising above and hanging below the travel line.
- Record GetRealZoneText changes via zone events plus a half-second fallback
  poll; real flights never use the demo's itinerary or estimated zone boundaries.
- Keep visited zones in order, including reentries. Size segments by observed
  time with a minimum width; the first journey expands and compresses as needed.
- Add forest and volcanic motifs for the Stormwind–Ironforge test. Motifs are
  shared across similar zones; this is not yet unique artwork for every zone.
- `/ctaxi journey` prints the current or last recorded zone trace for testing.
- Ground preview is labeled SIMULATED ZONE DEMO and never overwrites real traces.

Local regressions pass. Forever's zone-event timing and the new texture rendering
still require an in-game test. Unknown zone names retain the travel line without
inventing a landmark. English theme matching only for this prototype.

# 3.6.0-alpha.2 — illustrated journey (local test build)

- Original painted scenery for six city styles, forest, and neutral mountains.
- Match supported English endpoint names to artwork; unrecognized names use mountains.
- Reveal endpoint scenery behind a gryphon icon as estimated travel progresses.
- Unknown routes show elapsed time and ambient motion instead of a percentage.
- Hold estimated progress below completion until landing; show a short arrival message.
- Add Illustrated Journey Bar option. The original customizable bar remains available.

This prototype uses a fixed 400px-wide panel; existing bar styling applies to
the original bar. Intermediate zones, localization, user-selectable art, and
vehicle selection are not yet implemented. In-game artwork testing pending.

# 3.6.0-alpha.1 — flight stages (local test build)

- Departure: slow wide shot for up to eight seconds.
- Cruise: varied scenes, without immediate repeats.
- Arrival: fade to a steady view and restore saved zoom when enabled, starting
  within the final estimated twelve seconds. Actual landing still controls exit.
- Short flights scale stage lengths; unknown routes cruise until actual landing.
- Add a next-flight stage toggle in options and a 30-second staged preview.
- Invalidate stale scene callbacks on pause/cancel and clear interrupted fades.

Local regression tests pass. In-game visual testing is pending. This local
alpha has not replaced the submitted 3.5.1-beta.2 CurseForge file.

# 3.5.1-beta.2 — landing cleanup fix

- Check taxi state every 0.25 seconds while a cinematic is active, independently
  of the control-gained event and hidden UI.
- Stop overlays, countdown, and camera motion when the taxi state ends.
- Keep ground previews separate from real landings; enforce their 30-second
  deadline even while paused.
- Regression tests cover a control-gained event before the taxi flag clears,
  missing landing events, overlay cleanup, and paused preview expiry.

User confirmed the ground preview and real-flight landing retest passed on Forever 1.60.1 build 71139 on November 27, 2026. Broader compatibility checks remain ongoing.

# 3.5.1-beta.1 — Forever compatibility candidate

- Add Forever interface 16001 packaging.
- Use the modern color picker when available, retaining legacy support.
- Keep canceled cinematics and previews from overwriting learned durations.
- Discard duration samples after an early-landing request or loading screen.
- Clear old route information before capturing a new destination.
- Fill missing bar defaults while retaining saved colors and settings.
- Respect the restore-zoom setting and prior UI visibility.
- Cancel the active cinematic when the addon is disabled.
- Prevent cinematic startup in combat and previews on actual taxis.
- Include client version/build/interface in `/ctaxi status`.

Validation: Lua 5.1 mocked regression tests. Live Forever flight, rendering,
protected UI behavior, gamepad controls, and persistence are not yet verified.
Do not mark as a stable release before completing the in-game checklist.
