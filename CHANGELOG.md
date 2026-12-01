# Changelog

## 2.0.0 — 2026-12-01

* New symmetric layout **IKO42-SYM** (same 42-point icosphere, 2-fold axes on X/Y/Z).
* Additional layouts: **LEB50**, **LEB86** (Lebedev grids).
* Decoding moved to SPARTA AmbiDEC, 5th order, SAD + max_rE.
* **IKO42 Ring Gain** JSFX: 9 elevation bands with knobs, solo/mute, meters, LFE send (LR4), master.
* ReaScripts: build/update Music Panners from a layout JSON (incl. FX containers, read-back verification),
  disconnect panner audio pins, dump panner parameters.
* Python tool: layout generator (JSON, Atmos CSV, previews).
* Documentation: setup, design notes, known issues.
* REAPER project and FX chains (IKO42, IKO42-SYM DAMP14) for Dolby Atmos Music Panner 1.4.0.
* Licensing: MIT (code), CC BY 4.0 (content); CITATION.cff.

## 1.0 (tag `v1.0`)

* Original IKO-42: REAPER template with IEM AllRADecoder and Dolby Atmos Music Panners.
