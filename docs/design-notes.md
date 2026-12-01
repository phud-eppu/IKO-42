# Design notes

## Layout: why IKO42-SYM

The original IKO-42 layout (`IKO42_ST_TD_CW.json`) is a frequency-2 geodesic icosphere with a
vertex at the zenith. Its 5-fold symmetry around the vertical axis means it is only mirror-symmetric
front/back: e.g. at +26.6° there is a point at 90° right but a pair at ±54° on the left.

**IKO42-SYM** uses the *same* point set rotated so that the icosahedron's 2-fold axes lie on X/Y/Z:

* mirror-symmetric left/right, front/back and up/down;
* points exactly at front, back, left, right, top and bottom;
* identical decoding quality (it is the same grid, rotated);
* channels sorted top → bottom, so elevation bands are contiguous channel blocks;
* lower-hemisphere objects land exactly below their upper twins after flattening to Z = 0.

## Decoding order

A sampling decoder (SAD) with max-rE weighting was modelled numerically for 6000 source directions:

| Layout | Order | Loudness ripple | Direction error max / mean | Width mean / spread |
|---|---|---|---|---|
| IKO42-SYM | 3 | 0.06 dB | 0.7° / 0.4° | 61° / 3° |
| IKO42-SYM | 4 | 0.30 dB | 1.3° / 0.8° | 50° / 4° |
| IKO42-SYM | **5** | **0.60 dB** | **1.9° / 1.1°** | **42° / 7°** |
| IKO42-SYM | 6 | 1.14 dB | 4.2° / 2.1° | 36° / 20° |
| IKO42-SYM | 7 | 2.34 dB | 7.2° / 3.8° | 31° / 30° |
| LEB50 | 5 | 1.16 dB | 2.3° / 1.1° | 42° / 5° |
| LEB86 | 7 | 0.15 dB | 0.3° / 0.2° | 32° / 1° |

At 7th order the beam becomes narrower than the grid spacing (31.7°): sources pointing at an object
are narrow, sources between objects spread over several — audible as width "pumping", up to 2.3 dB
level variation and a pull towards the nearest object. **5th order** is the best compromise for
42 points. For true 7th order use **LEB86** (86 objects); with SAD every output depends only on its
own direction, so it can be split over two 64-output decoder instances (43 + 43). This has not
been verified in practice yet.

SAD is appropriate for IKO42-SYM and LEB86 (near-uniform grids). For LEB50 (non-uniform weights)
use EPAD or AllRAD.

Keep **max_rE in both frequency bands**: a "basic" low band adds opposite-phase side lobes, which
cause comb filtering once the Atmos renderer sums neighbouring objects into the same speakers.

## Lower hemisphere

Dolby Atmos has no negative Z, so the 17 lower-hemisphere objects are placed on the floor plane
(Z = 0) together with the 8 equator objects — 25 of 42 objects at ear level. Sound from below is
folded to ear level; muting the lower bands in Ring Gain changes the energy at ear level, not
"below the floor". A hemisphere-only grid would avoid this but requires a decoder other than SAD.

## LFE and bass management

* Objects stay **full range**; no high-pass in the decoder.
* The LFE send is an **optional additive effect**: the sum of the 42 decoder outputs (≈ omni W,
  amplitude-sum ripple < 0.01 dB at 5th order) → Linkwitz-Riley 4th-order low-pass → LFE.
  Start at −10 dB (playback adds +10 dB to LFE) and set by ear.
* LFE is band-limited at 120 Hz on encoding and may be dropped in some headphone renders and
  downmixes — essential bass must not live in the LFE only.
* Bass management for monitoring belongs to the speaker processor / monitor controller, not to the
  content.

## Why static panners (and the ADM alternative)

The object positions never change, so the panners only re-send constant metadata. A cross-platform
alternative is to render the 42 decoder channels and wrap them as an ADM BWF with static object
positions (not implemented yet). Dolby Atmos Music Panner is macOS-only.
