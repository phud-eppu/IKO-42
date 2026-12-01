# IKO-42 — Ambisonics to Dolby Atmos via a spherical grid of objects

IKO-42 decodes a Higher-Order Ambisonics scene to a fixed, spherical grid of **42 virtual
loudspeakers**, each of which is a **static Dolby Atmos object**. The Dolby Atmos Renderer then
renders that object grid to any speaker layout or to binaural, so an Ambisonic production can be
delivered as a regular Dolby Atmos master.

![IKO42-SYM object grid in Dolby Atmos coordinates](docs/img/IKO42_SYM_atmos.png)

## How it works

```
Ambisonic scene (up to 7th order, ACN/SN3D)
  └─ REAPER track (64 ch) ── FX container "IKO42 → Atmos"
       1. SPARTA AmbiDEC      5th order, SAD + max_rE, 42 outputs (IKO42-SYM layout)
       2. JS: IKO42 Ring Gain + LFE   elevation-band gains, solo/mute, LFE send
       3. 21× Dolby Atmos Music Panner   metadata only (audio pins disconnected)
  ├─ hardware out ch 1–42 → Dolby Audio Bridge 11–52 → Renderer objects 11–52
  └─ hardware out ch 43   → Dolby Audio Bridge 4     → Renderer LFE (optional)
```

* **Layout — IKO42-SYM.** A frequency-2 geodesic icosphere (12 vertices + 30 edge midpoints)
  oriented with its 2-fold axes on X/Y/Z. It is mirror-symmetric left/right, front/back and up/down
  and has points exactly at the front, back, sides, top and bottom.
* **Atmos placement.** Each loudspeaker direction is converted to Music Panner coordinates;
  the lower hemisphere is flattened to Z = 0 because Dolby Atmos has no negative height.
* **Decoding order.** 42 points support **5th order** well (see [Design notes](docs/design-notes.md)).
  The input can stay at 7th order — the decoder ignores the higher channels.

## Requirements

| Component | Tested with | Notes |
|---|---|---|
| REAPER | 7.x | FX containers, 64+ channel tracks |
| SPARTA AmbiDEC | 1.7.3 | any decoder that loads the layout works (IEM AllRADecoder: max 64 outputs) |
| Dolby Atmos Renderer | 5.x | with Dolby Audio Bridge (macOS) |
| Dolby Atmos Music Panner | 1.4.0 | **macOS only**, 2 objects per instance |
| Python (optional) | 3.9+ | `numpy`, `matplotlib` for the tools |

## Repository contents

```
layouts/                 decoder layouts (IEM AllRADecoder JSON) + Atmos coordinate tables (CSV)
  IKO42_SYM.json           recommended 42-point symmetric layout
  IKO42_ST_TD_CW.json      original IKO-42 layout (vertex-up icosphere)
  LEB50.json, LEB86.json   Lebedev grids (50 / 86 points) for experiments / 7th order
reaper/
  IKO42-SYM.RPP                  ready-to-use REAPER project (decoder track + routing + notes)
  fxchains/IKO42.RfxChain        complete chain: AmbiDEC → Ring Gain → container with 21 panners
  fxchains/IKO42-SYM_DAMP14.RfxChain   panner container only (21 × Music Panner, objects 11–52)
  jsfx/IKO42_RingGain.jsfx       elevation-band mixer with S/M and LFE send
  scripts/*.lua                  build/update panners from a layout, disconnect audio pins, diagnostics
tools/
  iko42_layouts.py         generates the layouts, CSV tables and preview images
docs/
  setup.md                 step-by-step REAPER / Renderer setup
  design-notes.md          layout choice, decoding order, LFE policy, measurements
  known-issues.md
```

## Quick start

1. Install the JSFX to `Effects/IKO42/` (see [docs/setup.md](docs/setup.md)).
2. Open `reaper/IKO42-SYM.RPP` — or add `reaper/fxchains/IKO42.RfxChain` to a 64-channel track.
3. Set the REAPER audio device to Dolby Audio Bridge; Renderer inputs 11–52 = objects, 4 = LFE.
4. Put your Ambisonic file (ACN/SN3D, up to 7th order) on the IKO42-SYM track and press play.
5. Check: solo the *N pole* band in Ring Gain → only object 11 (top centre) should light up.

The FX chain already contains all 21 panners with their object numbers and positions — no script is needed.
The scripts in `reaper/scripts/` are only for building a chain for a different layout or repairing panner
positions (see [known issues](docs/known-issues.md)).

## Results (decoder model, SAD + max_rE, 6000 source directions)

| Layout | Order | Loudness ripple | Direction error (max) | Source width (mean / spread) |
|---|---|---|---|---|
| IKO42-SYM (42) | 7 | 2.34 dB | 7.2° | 31° / 30° |
| IKO42-SYM (42) | **5** | **0.60 dB** | **1.9°** | **42° / 7°** |
| IKO42-SYM (42) | 4 | 0.30 dB | 1.3° | 50° / 4° |
| LEB86 (86) | 7 | 0.15 dB | 0.3° | 32° / 1° |

Values from a numerical model of the decoder (SAD + max_rE), not from measurements of a specific plug-in.

## Background

IKO-42 implements the method described in:

Danowski, P. (2024). Decoding Ambisonics to Dolby Atmos using beamforming and spherical array of objects.
In A. Miśkiewicz & T. Rogala (Eds.), *Sonic Art. Sound Perception and Audio Engineering*.
Chopin University Press, Warsaw. ISBN 978-83-65990-63-1.
(Based on a paper presented at ISSET 2023.)
[ResearchGate](https://www.researchgate.net/publication/380905519_Decoding_Ambisonics_to_Dolby_Atmos_using_beamforming_and_spherical_array_of_objects) ·
[Publisher](https://ksiegarnia.sawart.com.pl/publikacje-umfc/15782-sonic-art-sound-perception-and-audio-engineering-9788365990631.html)

## License

* **Code** (`reaper/scripts`, `reaper/jsfx`, `tools`): [MIT](LICENSE)
* **Everything else** (layouts, documentation, images, REAPER project, FX chains): [CC BY 4.0](LICENSE-CC-BY-4.0)

## Citation

If you use IKO-42 in research or productions, please cite it — GitHub's *Cite this repository*
button uses [CITATION.cff](CITATION.cff).

Danowski, P. (2026). *IKO-42: Ambisonics to Dolby Atmos via a spherical grid of objects* (Version 2.0.0)
[Computer software]. https://github.com/phud-eppu/IKO-42 — ORCID [0000-0002-3628-7547](https://orcid.org/0000-0002-3628-7547)

## Acknowledgements

SPARTA (Aalto University), IEM Plug-in Suite (IEM Graz). Dolby, Dolby Atmos and the double-D symbol
are trademarks of Dolby Laboratories. This project is not affiliated with or endorsed by Dolby.
