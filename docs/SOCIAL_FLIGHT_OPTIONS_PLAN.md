# Social flight and themed options plan

Status: implemented as local 3.7.0-alpha.1 on December 2, 2026; live validation pending. Not published.
Scope: WoW Forever. Preserve current saved settings and cinematic behavior by default.

## Confirmed design

Match the ethereal journey bar: ornate metal edging, restrained cyan/gold runes,
wind accents, dark translucent panels and readable text. Use familiar WoW-sized
controls with generous click targets, keyboard focus and reduced-motion support.
Provide a searchable installed-addon selector rather than a fixed list of games.
Enumeration does not force-load disabled or load-on-demand addons.

## Popup and settings inventory

Replace the long scrolling options sheet with a movable, screen-clamped tabbed
popup. Keep /ctaxi options, config and settings aliases. Offer a key binding and
an optional hover-revealed settings button; no new permanent flight clutter by
default. Make the popup usable while the cinematic UI is hidden. Opening settings
holds camera cycling while editing, without stopping the flight timer or learning.

- Flight: addon enabled, flight stages, scene duration, zoom-out toggle and amount,
  restore zoom, vertical variation, auto-resume and delay.
- Appearance: Classic/Illustrated, HUD visibility, timer mode, fades, vignette and
  strength, automatic/manual dawn/day/dusk/night lighting. Keep proven fade timing
  constants internal; they are not currently supported settings.
- Timer styling: scale, overall opacity, fill color/opacity/texture, background
  color/opacity, spark toggle/color/opacity, border toggle/style. Clearly indicate
  Classic-only controls rather than suggesting they affect the illustrated ribbon.
- Social & Games: visibility mode, built-in chat and input, installed-addon
  selection, mapped windows and integration status, in-flight window launch controls.
- Presets: built-in bar presets, save/load/delete named presets; retain existing
  presets and avoid silently changing their meaning to include social preferences.
- Tools: normal preview, zone preview, filler preview, status/debug, learned routes
  and route reset with a confirmation. Include reset-per-section and reset-all;
  clearing settings must not implicitly erase learned routes.

Use live preview with Apply/Revert for the editing session; closing without Apply
reverts only edited settings, never route data learned during the session.
Clearly label next-flight-only changes. Color-picker Cancel restores prior color.

## Visibility modes and defaults

1. Cinematic (default): existing hidden game UI, current camera and Escape behavior.
   No addon or chat exceptions enabled automatically on install or migration.
2. Selected windows: keep UIParent alive and manage visibility of supported UI
   groups, allowing selected windows and their needed dependencies to work.
3. Full UI: leave the normal interface visible while the cinematic camera, timer
   and chosen art run. Reliable fallback for unsupported integrations.

Keep the existing UIParent-hide implementation for the default mode. Do not solve
selected mode by indiscriminately reparenting third-party or protected frames.
Track only changes owned by CinematicTaxi and restore them on landing, cancel,
disable, early landing and preview exit; respect pre-existing hidden UI and windows
opened or closed by the player during flight. Defer restricted operations during
combat and report them in the menu. Unknown integrations must not compromise cleanup.

## Installed-addon picker

Show all installed addons with title, search, enabled/disabled, loaded/not-loaded,
selected state, and window-support status. Group library/dependency modules so the
normal list is understandable; allow showing every module. Do not auto-enable or
force-load an addon merely to enumerate it. Remember selections when temporarily
missing; present them as unavailable, not as working integrations.

Keep distinct operations: allow an addon's windows during flight, and open an
addon window. Opening is offered only through a known integration entry point.
Selecting an addon must not execute guessed slash commands or expose all UI.

Frame ownership is not universally identifiable from addon name. Use an adapter
registry for known roots, child menus, tooltips and launch behavior; a window picker
for user-mapped stable, named, non-protected windows; and a public registration API
for other addons. Indicate supported, needs window selection, unavailable, or
restricted. Session-only mappings for anonymous windows must not claim persistence.
List dependent UI that must remain visible. Never promise universal compatibility.

Start adapters with default chat and WIM. Inspect EllesmereUIChat as an installed
chat integration. Travel games need no hardcoded whitelist to appear in the picker;
validate actual interaction with a user-selected installed game before calling it
supported. Test newly created windows and load-on-demand addons during flight,
not only windows already open before takeoff.

## Input and layers

Refactor the fullscreen cancel detector so selected windows receive clicks, drag,
scroll, menus and text input. World-camera gestures may pause/resume the cinematic;
scrolling chat or interacting with a game must not pause or cancel it accidentally.
Place usable windows and their tooltips above scenery and full-screen transitions.
Keep chat input key bindings usable and avoid camera shortcuts while typing.

Default mode keeps today's Escape-to-exit behavior. In selected/full-UI mode,
Escape first releases a focused input or closes the active supported popup; a
subsequent Escape exits the cinematic. Provide an explicit Stop Cinematic action
and optional direct binding. Test WIM's own Escape policy rather than swallowing it.
No automatic message sending, whisper replies, game moves or chat-content storage.

## Implementation order

1. Centralize settings definitions and migration; record current default behavior
   in regressions. Add omitted existing settings to the UI inventory.
2. Build themed popup with tabs, accessible controls, preview and Apply/Revert.
   Validate it on the ground and in the existing hidden-UI cinematic mode.
3. Introduce visibility-session management and input routing behind opt-in modes.
   Prove restoration and normal chat interaction before adding addon integrations.
4. Add installed-addon inventory, selections, support statuses, window picker and
   adapter API. Integrate WIM and test the installed chat replacement.
5. Validate one selected travel game, dynamic windows and unsupported-addon fallback.
6. Package a local prerelease for flight testing; retain the current live release
   until the user accepts the new behavior and requests publication.

## Acceptance checks

- Fresh install and upgrades retain current visuals and camera/visibility behavior
  unless the user selects the new mode. Existing bar presets and route data survive.
- Every supported setting is available in the popup; Revert and color Cancel work.
- Chat can be opened and typed into; WIM can create a new conversation during flight.
- Selected game windows accept clicks, dragging, keyboard input and scrolling.
- Window input never triggers unintended cinematic cancellation or camera resume.
- No unwanted UI reappears; menus/tooltips remain usable; disabled addons are not loaded.
- Landing, early landing, Escape, disable, preview completion and combat transitions
  restore owned state correctly without resurrecting user-closed windows.
- Missing/late-loaded addons and unmapped/protected frames fail with clear status.
- Check UI scaling, smaller screens, reduced motion, both art styles and low overhead.
- Lua 5.1 mock tests cover migrations, visibility ownership, adapters, dynamic windows
  and input decisions. Real Forever flights validate rendering, protected UI and actual
  addon interoperability, which mocks cannot certify.

## Prerelease implementation notes

The selected-window mode keeps shown/hidden flags intact and gates unselected
roots through alpha plus descendant input flags. It restores only properties it
owns. Root/child discovery runs twice per second while social mode is active.
This can leave a short discovery delay for a newly created unknown window.

The picker maps a named UIParent child root from the clicked descendant. It does
not claim anonymous or protected frame support. Generic opening of unknown addons
is intentionally absent; Open is enabled only for adapters with a known launcher.
WIM uses its existing ToggleWindows API. The addon list includes all modules with
search rather than guessing dependency groups from folder names.

The popup uses existing Wind artwork and Blizzard metal framing, with optional
reduced menu animation. Camera/visibility settings marked next-flight are not
promised to reconfigure an already-running flight. Selected-window preferences
can be previewed by the active social visibility session.

Social mode uses explicit double-Escape within one second for reliable exit instead
of assuming every third-party window has an inspectable close/Escape API. Stop
Cinematic is also available in Tools and key bindings. Map windows on the ground.

Validation: `python tests/test_social.py` includes the baseline suite and tests
inventory, selection, nested input, late windows, mapping, combat cleanup,
Apply/Revert, all tab construction, opacity ownership and Escape routing.
