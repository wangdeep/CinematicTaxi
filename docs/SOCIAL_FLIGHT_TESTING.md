# Test social flights in Forever

1. Run `/reload`, then `/ctaxi options`. Check each tab and try Apply/Revert.
   New-install visibility stays Cinematic. Existing camera/bar preferences survive.
2. In Social & games choose Selected windows, enable normal chat and select WIM.
   Click Done. These visibility-mode changes apply on the next flight/preview.
3. Open a travel-game addon window on the ground. Search its addon in the list,
   choose Pick window and click that window. Check the mapping status, select the
   addon checkbox and click Done. The addon must already be enabled and loaded.
4. Run `/ctaxi test` or take a flight. Open a WIM conversation using its normal
   launcher/whisper flow. Type, scroll and drag both WIM and the game window.
   No messages are sent by CinematicTaxi itself. Verify interactions do not cancel
   the cinematic; camera resume waits while a window has focus/hover.
5. Try Escape once to return it to the UI, and twice quickly to stop the cinematic.
   Bind Open travel settings / Stop cinematic under WoW key bindings as desired.
6. Check landing and cancellation restore the normal UI. Close a game window during
   flight and verify cleanup does not reopen it. Recheck the old Cinematic mode.
7. If an addon root cannot be mapped, use Full UI. Report addon name, operation and
   any Lua error. Fullscreen fades are intentionally suppressed in social modes.

Protected-frame and actual addon behavior require this in-game check. A new unmapped
window can take up to half a second to be discovered. Preserve your normal addon
settings; the picker does not enable or force-load third-party addons.
