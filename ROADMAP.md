# Feature priorities

These are proposed follow-up changes, not features of the current beta.

| Priority | Feature | Benefit | Completion check |
| --- | --- | --- | --- |
| 1 | Independent flight tracking | Learn flights after dismissing the cinematic | Cancel midway; actual landing saves the full duration once |
| 1 | Flight recovery and cleanup | Restore control across reloads and unusual landings | No stuck UI/camera; incomplete samples never replace valid times |
| 1 | Robust route identity | Separate factions, locales, client flavors, and intermediate paths | Different paths between the same endpoints keep distinct estimates |
| 2 | Smoothed countdown estimates | Reduce the effect of one unusually fast/slow flight | Several samples produce a stable estimate with sample count |
| 2 | Gentle camera preset | Make long flights more comfortable | Adjustable speed, reduced zoom, optional removal of sudden flips |
| 2 | Scene selection | Disable disliked angles | Disabled scenes never appear; a single enabled scene works |
| 2 | Keep normal UI visible | Allow chatting and inventory use during flights | Optional UI hiding; mouse interactions still pause the camera |
| 2 | Controller bindings | Pause, resume, and cancel on Forever's gamepad UI | Test actual controller input on the release client |
| 3 | Movable HUD and font controls | Fit different resolutions and layouts | Position, scale, and font persist across login |
| 3 | Arrival notification | Make AFK flights useful | Optional sound or visible notification at actual landing |
| 3 | Route history and reset controls | Correct inaccurate routes | Delete one route without erasing all learned times |
| 3 | Settings profiles | Switch immersive, minimal, and streaming setups | Import validates values and preserves existing profiles |
| 3 | Automated release pipeline | Catch regressions and produce consistent uploads | Tests precede tagged releases; only verified flavors are selected |

Recommended sequence: live Forever validation, lifecycle reliability, route
accuracy, comfort controls, then controller/HUD improvements. Defer extra camera
effects until cancellation and restoration are reliable across supported clients.
