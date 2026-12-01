# Setup (REAPER + Dolby Atmos Renderer, macOS)

## 1. Install

**JSFX** — copy `reaper/jsfx/IKO42_RingGain.jsfx` to the `Effects` folder of the REAPER resource path
(*Options → Show REAPER resource path*), e.g. `Effects/IKO42/`. Press F5 in the FX browser.
It appears as **JS: IKO42 Ring Gain + LFE**.

**FX chains** — copy `reaper/fxchains/*.RfxChain` to the `FXChains` folder of the resource path.
`IKO42.RfxChain` is the whole chain (decoder, Ring Gain, panner container);
`IKO42-SYM_DAMP14.RfxChain` is only the container with the 21 panners.

**Project** — `reaper/IKO42-SYM.RPP` contains the configured track, routing and project notes;
the quickest start is to open it and replace the placeholder item with your Ambisonic file.

**Scripts** — *Actions → Show action list → New action → Load ReaScript…* and load the files from
`reaper/scripts/`. Optionally assign keyboard shortcuts (e.g. to *Disconnect panner audio pins*).

## 2. Renderer and audio device

* REAPER audio device: **Dolby Audio Bridge**, all 128 outputs enabled.
* Renderer input configuration: inputs **1–10 = 7.1.2 bed** (input 4 = LFE), inputs **11–52 = objects**.
  The object number equals the Renderer input number.

## 3. Decoder track (from the FX chain)

1. Create a track with **64 channels** (7th-order Ambisonic input; the decoder uses channels 1–36 at 5th order).
2. Add the FX chain **IKO42.RfxChain** (FX browser → *FX Chains*). It restores everything at once:
   * **SPARTA AmbiDEC** — 5th order, ACN/SN3D, SAD + max_rE, IKO42-SYM layout (42 outputs);
   * **JS: IKO42 Ring Gain + LFE** — pins 1–42 → 1–42, pin 43 "LFE" → channel 43;
   * container **IKO42-SYM DAMP14** — 21 × Dolby Atmos Music Panner with object numbers 11–52,
     X/Y/Z positions, manual elevation and disconnected audio pins.
3. Open one panner and check that it is connected to the Renderer (green dot).

Alternatively open `reaper/IKO42-SYM.RPP`, which already contains this track and its routing.

## 4. Panners — rebuild or repair (optional)

The FX chain needs no script. Use **IKO42 - Build Atmos panners from layout** only to

* build a chain for a **different layout JSON** (e.g. LEB50), or
* **repair positions** after a Music Panner update (see [known issues](known-issues.md)).

Select the track and run the script with the layout JSON. It uses existing panners (also inside nested
containers), names them `[1-2]` … `[41-42]`, sets object numbers 11/12 … 51/52, manual elevation,
sequencer and channel link off, writes X/Y/Z for both objects with read-back verification and
disconnects all panner audio pins. New instances are added at the top level — move them into the container.

## 5. Routing

Track *Route* window:

* Master send: **off**
* Hardware output A: multichannel source **42 ch, 1–42** → **Dolby Audio Bridge 11–52**
* Hardware output B (optional LFE): mono source **ch 43** → **Dolby Audio Bridge 4**

## 6. Ring Gain

| Control | Function |
|---|---|
| 9 band knobs | N pole, +55°, +31°, +18°, Equator, −18°, −31°, −55°, S pole (−60 dB = off) |
| S / M | solo (several allowed) / mute per band |
| LFE knob, Hz box, M | LFE level (default −10 dB), LR4 crossover 40–160 Hz (default 100 Hz), mute |
| Master | scales all bands and the LFE |
| Layout (top right) | IKO42-SYM / original IKO42 band mapping |

Drag = adjust, Ctrl/Cmd = fine, mouse wheel, double-click = default.

IKO42-SYM band mapping (decoder channel → Atmos object):

| Band | Elevation | Channels | Objects |
|---|---|---|---|
| N pole | 90° | 1 | 11 |
| Ring +55° | +54° / +58.3° | 2–7 | 12–17 |
| Ring +31° | +30° / +31.7° | 8–13 | 18–23 |
| Ring +18° | +18° | 14–17 | 24–27 |
| Equator | 0° | 18–25 | 28–35 |
| Ring −18° | −18° | 26–29 | 36–39 |
| Ring −31° | −30° / −31.7° | 30–35 | 40–45 |
| Ring −55° | −54° / −58.3° | 36–41 | 46–51 |
| S pole | −90° | 42 | 52 |

## 7. Checks

1. Solo **N pole** → only object 11 (top centre) is active.
2. Solo **Equator** → objects 28–35 around the listener at ear level.
3. Move a noise source slowly in azimuth and elevation → level and width stay even.
4. Save, close and reopen the project → positions unchanged (see [known issues](known-issues.md)).
