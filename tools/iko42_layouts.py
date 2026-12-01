#!/usr/bin/env python3
"""
IKO42 layout tools.

Generates the symmetric object-grid layouts used by IKO42 as IEM AllRADecoder-compatible
JSON files, exports the matching Dolby Atmos object coordinates (CSV) and preview images.

Layouts
-------
IKO42_SYM  42 points  geodesic icosphere (frequency 2), 2-fold axes on X/Y/Z
                      -> mirror-symmetric left/right, front/back, up/down
LEB50      50 points  Lebedev grid, degree 11 (exact up to 5th-order Ambisonics)
LEB86      86 points  Lebedev grid, degree 15 (exact up to 7th-order Ambisonics)

Conventions
-----------
Cartesian x = front, y = left, z = up.  Azimuth: IEM/AmbiX convention (+ = left).
Atmos coordinates (Dolby Atmos Music Panner, range -100..100 / 0..100):
    X = -sin(az)*cos(el)*100     (-100 left ... +100 right)
    Y =  cos(az)*cos(el)*100     (+100 front ... -100 back)
    Z =  max(0, sin(el)*100)     (lower hemisphere flattened to the floor plane)
Channels are numbered top -> bottom, within a ring starting at the front, going right.

Usage
-----
    python iko42_layouts.py                # writes ../layouts/*.json, *.csv and ../docs/img/*.png
    python iko42_layouts.py --offset 10    # Atmos object = channel + offset (default 10)
"""
import argparse
import itertools
import json
import math
from pathlib import Path

import numpy as np

PHI = (1 + 5 ** 0.5) / 2


# ------------------------------------------------------------------ geometry
def _norm(v):
    v = np.asarray(v, float)
    return v / np.linalg.norm(v, axis=-1, keepdims=True)


def _unique(points, tol=1e-6):
    out = []
    for p in points:
        if not any(np.linalg.norm(p - q) < tol for q in out):
            out.append(p)
    return np.array(out)


def icosahedron():
    """12 vertices (0, ±1, ±φ) and cyclic permutations -> 2-fold axes on X/Y/Z."""
    v = []
    for a in (-1, 1):
        for b in (-PHI, PHI):
            v += [(0, a, b), (a, b, 0), (b, 0, a)]
    return _norm(v)


def iko42_sym():
    """Geodesic icosphere, frequency 2: 12 vertices + 30 edge midpoints."""
    v = icosahedron()
    d = np.linalg.norm(v[:, None] - v[None], axis=-1)
    m = d[d > 1e-9].min()
    edges = [(i, j) for i in range(12) for j in range(i + 1, 12) if abs(d[i, j] - m) < 1e-6]
    return np.vstack([v, _norm([v[i] + v[j] for i, j in edges])])


def _oct_orbit(v):
    pts = []
    for perm in itertools.permutations(range(3)):
        for s in itertools.product((-1, 1), repeat=3):
            pts.append([v[perm[i]] * s[i] for i in range(3)])
    return _unique(_norm(pts))


def _lebedev(b_params=(), c_params=(), with_edges=False):
    parts = [_oct_orbit([1, 0, 0]), _oct_orbit([1, 1, 1])]
    if with_edges:
        parts.append(_oct_orbit([1, 1, 0]))
    for l in b_params:
        parts.append(_oct_orbit([l, l, (1 - 2 * l * l) ** 0.5]))
    for p in c_params:
        parts.append(_oct_orbit([p, (1 - p * p) ** 0.5, 0]))
    return np.vstack(parts)


def leb50():
    return _lebedev(b_params=[0.3015113445777636], with_edges=True)


def leb86():
    return _lebedev(b_params=[0.3696028464541502, 0.6943540066026664],
                    c_params=[0.3742430390903412])


LAYOUTS = {
    "IKO42_SYM": (iko42_sym, "Geodesic icosphere 42 (frequency 2), 2-fold axes on X/Y/Z: "
                             "symmetric L/R, F/B, U/D; points at front, back, left, right, top, bottom."),
    "LEB50": (leb50, "Lebedev 50-point grid (degree 11), octahedral symmetry."),
    "LEB86": (leb86, "Lebedev 86-point grid (degree 15, exact for 7th-order Ambisonics), octahedral symmetry."),
}


# ------------------------------------------------------------------ conversions
def to_azel(p):
    az = np.degrees(np.arctan2(p[:, 1], p[:, 0]))
    el = np.degrees(np.arcsin(np.clip(p[:, 2], -1, 1)))
    return az, el


def atmos_xyz(az, el, flatten=True, rnd=True):
    a, e = math.radians(az), math.radians(el)
    x = -math.sin(a) * math.cos(e) * 100
    y = math.cos(a) * math.cos(e) * 100
    z = math.sin(e) * 100
    if flatten:
        z = max(0.0, z)
    if rnd:
        x, y, z = (round(x) + 0, round(y) + 0, round(z) + 0)
    return x, y, z


def ordered_speakers(points):
    """Round angles, order top -> bottom, then from the front going right."""
    az, el = to_azel(points)
    az, el = np.round(az, 2), np.round(el, 2)
    az[np.isclose(az, -180)] = 180.0
    az[np.isclose(az, 0)] = 0.0
    az[np.abs(el) > 89.99] = 0.0
    order = sorted(range(len(points)), key=lambda i: (-el[i], (-az[i]) % 360))
    return [(ch, float(az[i]), float(el[i])) for ch, i in enumerate(order, 1)]


def write_allrad_json(path, name, desc, speakers):
    data = {
        "Name": name,
        "Description": desc,
        "LoudspeakerLayout": {
            "Name": name,
            "Loudspeakers": [
                {"Azimuth": az, "Elevation": el, "Radius": 1.0, "IsImaginary": False,
                 "Channel": ch, "Gain": 1.0}
                for ch, az, el in speakers
            ],
        },
    }
    Path(path).write_text(json.dumps(data, indent=2))


def write_atmos_csv(path, speakers, offset):
    lines = ["channel,object,azimuth,elevation,atmos_x,atmos_y,atmos_z"]
    for ch, az, el in speakers:
        x, y, z = atmos_xyz(az, el)
        lines.append(f"{ch},{ch + offset},{az},{el},{x},{y},{z}")
    Path(path).write_text("\n".join(lines) + "\n")


def plot_atmos(path, title, speakers, offset):
    import matplotlib
    matplotlib.use("Agg")
    import matplotlib.pyplot as plt

    fig = plt.figure(figsize=(14, 6.5))
    ax = fig.add_subplot(1, 2, 1)
    ax.set_aspect("equal"); ax.set_xlim(-110, 110); ax.set_ylim(-110, 110)
    ax.add_patch(plt.Rectangle((-100, -100), 200, 200, fill=False, color="gray"))
    ax3 = fig.add_subplot(1, 2, 2, projection="3d")
    for ch, az, el in speakers:
        x, y, z = atmos_xyz(az, el)
        c = "tab:blue" if el > 0.01 else ("tab:green" if el > -0.01 else "tab:red")
        ax.scatter(x, y, s=40 + z * 2, color=c, alpha=.7)
        ax.annotate(str(ch + offset), (x, y), fontsize=6, ha="center", va="center")
        ax3.scatter(x, y, z, s=40, color=c, alpha=.8)
        ax3.text(x, y, z + 3, str(ch + offset), fontsize=5)
    ax.set_title(f"{title} - top view in Atmos (front = up)\n"
                 "blue: upper hemisphere, green: equator, red: lower (flattened to Z=0)")
    ax.set_xlabel("X (-100 left ... 100 right)"); ax.set_ylabel("Y (100 front ... -100 back)")
    ax3.set_xlim(-100, 100); ax3.set_ylim(-100, 100); ax3.set_zlim(0, 100)
    ax3.set_xlabel("X"); ax3.set_ylabel("Y (front +)"); ax3.set_zlabel("Z")
    ax3.view_init(28, -120); ax3.set_title(f"{title} - 3D in Atmos")
    plt.tight_layout(); plt.savefig(path, dpi=120); plt.close(fig)


# ------------------------------------------------------------------ main
def main():
    here = Path(__file__).resolve().parent
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--out", default=str(here.parent / "layouts"))
    ap.add_argument("--img", default=str(here.parent / "docs" / "img"))
    ap.add_argument("--offset", type=int, default=10, help="Atmos object = channel + offset")
    ap.add_argument("--no-plots", action="store_true")
    args = ap.parse_args()

    out, img = Path(args.out), Path(args.img)
    out.mkdir(parents=True, exist_ok=True); img.mkdir(parents=True, exist_ok=True)
    for name, (fn, desc) in LAYOUTS.items():
        spk = ordered_speakers(fn())
        write_allrad_json(out / f"{name}.json", name, desc, spk)
        write_atmos_csv(out / f"{name}_atmos.csv", spk, args.offset)
        if not args.no_plots:
            plot_atmos(img / f"{name}_atmos.png", name, spk, args.offset)
        print(f"{name}: {len(spk)} points -> {name}.json, {name}_atmos.csv")


if __name__ == "__main__":
    main()
