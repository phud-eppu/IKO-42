# Known issues

## Music Panner update: first object X restored as -100

After updating Dolby Atmos Music Panner, *Pan X* of the **first object of every stereo instance**
was restored as −100 (left wall); Y and Z were correct, the second object was correct.
In the Renderer the grid looked "rotated", with about half of the objects on the left wall.

**Fix:** select the track and run **IKO42 - Build Atmos panners from layout** with the layout JSON.
It rewrites all positions and verifies them. Save and reopen the project to confirm the values stick.

## Parameter indices depend on the Music Panner version

The build script addresses parameters by index (v1.4.0: `[1-3]` Pan X/Y/Z, `[28-30]` Pan X/Y/Z R,
`[26]` Object 0, `[27]` Object 1; object normalized = object / 129, displayed = object − 1).
It checks the parameter names before writing and skips instances that do not match.
After a plug-in update run **IKO42 - Dump panner parameters** and update `PI` / `EXPECT` in the script.

## Audio does not pass through the panners inside a container

Each stereo panner writes its outputs to the container's channels 1–2 by default.
Run **IKO42 - Disconnect panner audio pins** (or use `DISCONNECT_AUDIO = true` in the build script).

## FX names in scripts

`TrackFX_GetFXName` may return the original plug-in name instead of a user-renamed one, depending on
the REAPER version. The scripts identify panners by the original plug-in name (`fx_name`).

## LFE channel overwrites Ambisonic channel 43

Ring Gain writes the LFE to track channel 43, which carries Ambisonic ACN 43 at 7th order.
This is harmless with the decoder at 5th order (channels 1–36). Move the LFE pin if you decode at 6th/7th order.

## Platform

Dolby Atmos Music Panner is macOS-only, and the Dolby Audio Bridge is not supported on Windows
(the Renderer on Windows must run on a separate computer). On Windows, consider EAR Production Suite
objects or an ADM-based workflow.
