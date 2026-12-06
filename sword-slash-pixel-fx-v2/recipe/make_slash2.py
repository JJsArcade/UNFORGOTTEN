"""Writes the three Sword Slash v2 recipes (one per colour set): fx-slash2-violet, -ember, -frost.

Usage: python make_slash2.py [OUT_DIR]      (Python 3, no packages; writes OUT_DIR/fx-slash2-<colour>.fx.json, OUT_DIR
                                             being the current folder unless given)

The three recipes are the same shapes; only the palette differs. Change a shape here once and all three follow.
"""
import json
import math
import pathlib
import sys

COLOURS = {
    # halo, dark wake, bright wake, pale edge (the edge's core is white in every set)
    "violet": ("#1d1240", "#4b2fa8", "#8a6cf0", "#d4c8ff"),
    "ember": ("#3a1010", "#a8301c", "#f07a2c", "#ffd98a"),
    "frost": ("#0b2a38", "#17708c", "#3fc4cf", "#c4f6f0"),
}
WAKE = {"colors": ["v", "l"], "thresholds": [0.2, 0.55], "dither": 0.6}
EDGE = {"colors": ["l", "p", "W"], "thresholds": [0.25, 0.55, 0.82], "halo": {"color": "h", "width": 2}}
CLEAN = {"corners": True, "strays": True}


def crescent(at, r, w, arc, squash, tilt, frames, wake=0.7, reveal=(0.5, 0.3), edge_w=(5, 3), tuck=(7, 4)):
    """A blade: a dithered wake tucked under a white edge. The wake starts `tuck[0]` px after the edge along the arc
    and ends `tuck[1]` px before it, so the tips come to one point; both share one outer edge, so no gap opens
    between them as they fade."""
    sign = 1 if arc[1] > arc[0] else -1
    deg = 57.2958 / r
    warc = [round(arc[0] + sign * tuck[0] * deg, 1), round(arc[1] - sign * tuck[1] * deg, 1)]
    return [
        {"kind": "slash", "look": "wake", "at": at, "frames": frames, "radius": r, "width": w, "arc": warc,
         "squash": squash, "tilt": tilt, "reveal": reveal[0], "power": [1, wake]},
        {"kind": "slash", "look": "edge", "at": at, "frames": frames, "radius": r, "width": list(edge_w), "arc": arc,
         "squash": squash, "tilt": tilt, "reveal": reveal[1], "power": [1.3, 0.75]},
    ]


def thrust(a, b, bulge, w, frames, power):
    """An almost straight blade from a to b, bowed `bulge` px upward (negative: downward)."""
    up = 1 if bulge > 0 else -1
    dx, dy = b[0] - a[0], b[1] - a[1]
    length = math.hypot(dx, dy)
    nx, ny = dy / length * up, -dx / length * up      # the bowed side
    r = ((length / 2) ** 2 + bulge * bulge) / (2 * abs(bulge))
    cx, cy = (a[0] + b[0]) / 2 + nx * (abs(bulge) - r), (a[1] + b[1]) / 2 + ny * (abs(bulge) - r)
    arc = [round(math.degrees(math.atan2(y - cy, x - cx)), 2) for x, y in (a, b)]
    base = {"kind": "slash", "at": [round(cx, 2), round(cy, 2)], "frames": frames, "radius": round(r, 2)}
    tuck = math.degrees(7 / r) * (1 if arc[1] > arc[0] else -1)
    nose = 2 if frames[1] == 1 else 0.2          # how far the wake stays behind the tip, in tucks
    return [dict(base, look="wake", width=w, arc=[round(arc[0] + tuck, 2), round(arc[1] - nose * tuck, 2)], reveal=0,
                 power=[power, 0.7 * power]),
            dict(base, look="edge", width=[4, 2.5], arc=arc, reveal=0, power=[1.3 * power, 0.75 * power])]


def effect(frames, seed, layers, emitters=(), looks=("wake", "edge"), dur=(40, 80)):
    table = {"wake": WAKE, "edge": EDGE}
    e = {"frames": frames, "duration": {"from": dur[0], "to": dur[1], "ease": "in"}, "seed": seed,
         "looks": {k: table[k] for k in looks}, "cleanup": CLEAN, "layers": layers}
    if emitters:
        e["emitters"] = list(emitters)
    return e


SPARKS = ["spark-w", "spark-p", "spark-l"]          # over a spark's life: white, pale, then the bright wake colour


def sparks(at, n, start, arc, speed, life, gravity):
    """Two-pixel sparks thrown outward from an arc round a point; they dim and shrink as they fly."""
    return {"at": at, "ring": {"radius": [3, 6], "arc": arc, "even": True, "outward": True}, "burst": n, "start": start,
            "speed": speed, "gravity": gravity, "drag": 0.03, "life": life, "shapes": SPARKS}


def shock(at, arc, frames):
    """One side of the shock that runs out along the floor: a low arc that grows outward and tapers."""
    return {"kind": "slash", "look": "edge", "at": at, "frames": frames, "radius": [14, 22, 28], "width": [12, 9, 5],
            "arc": arc, "squash": [1, 0.32], "reveal": 0.25, "power": [1.35, 1, 0.55], "floor": 60, "cue": "hit"}


def effects():
    return {
        # 1 an overhead arc: a half circle from behind, over the head and down in front, left to right
        "slash-arc": effect(9, 31, crescent([40, 42], 35, [13, 8], [-172, 14], [1, 0.95], 0, [0, 8],
                                            reveal=(0.5, 0.36))),
        # 2 a diagonal: a long, shallow crescent from high behind to low in front
        "slash-diag": effect(8, 32, crescent([16, 57], 50, [12, 7], [-88, 0], [0.98, 0.96], 0, [0, 7],
                                             reveal=(0.5, 0.35))),
        # 3 a thrust: a spearhead stabbed to the right, two flat mirrored blades that meet in a point: two
        #   thirds of its length on frame 0, all of it on frame 1, then it shrinks to its tip
        "slash-thrust": effect(8, 33, thrust([4, 28.5], [50, 32.4], 2.4, [6, 6], [0, 1], 1.0)
                               + thrust([4, 35.5], [50, 31.6], -2.4, [6, 6], [0, 1], 0.97)
                               + thrust([6, 27.5], [76, 32.4], 3.6, [7, 5], [1, 7], 1.0)
                               + thrust([10, 36.5], [76, 31.6], -3.4, [7, 5], [1, 7], 0.97)),
        # 4 a cross: two straight cuts, the second two frames after the first
        "slash-cross": effect(10, 34, [
            *crescent([-8, 80], 70, [9, 5], [-70, -20], [1, 1], 0, [0, 9], reveal=(0.5, 0.4)),
            *crescent([88, 80], 70, [9, 5], [-110, -160], [1, 1], 0, [2, 9], reveal=(0.45, 0.3))]),
        # 5 an uppercut: a scoop from low behind, round the front and up
        "slash-uppercut": effect(9, 35, crescent([33, 30], 29, [14, 9], [132, -72], [0.98, 0.98], 0, [0, 8],
                                                 reveal=(0.36, 0.24))),
        # 6 a heavy cleave down to the ground; two frames after it lands a shock arc runs out along the floor on
        #   each side, and sparks fly up
        "slash-cleave": effect(10, 48, [
            *crescent([26, 33], 34, [17, 10], [-92, 58], [0.98, 0.88], 0, [0, 8], edge_w=(8, 4), reveal=(0.4, 0.32)),
            shock([46, 60], [-112, -180], [3, 9]),
            shock([46, 60], [-68, 0], [3, 9])],
            [sparks([41, 56], 6, 3, [-172, -104], [3.0, 5.2], [4, 5], [0, 0.42]),
             sparks([54, 56], 5, 3, [-76, -8], [3.0, 5.2], [4, 5], [0, 0.42])]),
        # 7 a dagger flick: two short, quick cuts, the second below and ahead of the first
        "slash-flick": effect(7, 37, [
            *crescent([32, 47], 25, [7, 4], [-126, -44], [1, 1], 0, [0, 5], reveal=(0.4, 0.24), edge_w=(4, 2),
                      tuck=(3, 2)),
            *crescent([44, 60], 25, [7, 4], [-126, -44], [1, 1], 0, [1, 6], reveal=(0.4, 0.24), edge_w=(4, 2),
                      tuck=(3, 2))], dur=(30, 60)),
        # 8 a ground sweep: a flat crescent along the floor, from behind the swordsman across to ahead
        "slash-sweep": effect(9, 38, crescent([40, 48], 36, [28, 18], [168, 8], [1, 0.32], 0, [0, 8],
                                              edge_w=(11, 7), reveal=(0.24, 0.2))),
    }


def main(out):
    for name, (h, v, l, p) in COLOURS.items():
        src = {"format": "pixelforge-fx", "version": 1, "name": f"fx-slash2-{name}", "width": 80, "height": 64,
               "anchor": [40, 32], "palette": {"h": h, "v": v, "l": l, "p": p, "W": "#ffffff"},
               "symbols": {"spark-w": ["WW"], "spark-p": ["pp"], "spark-l": ["l"]},
               "effects": effects()}
        (pathlib.Path(out) / f"fx-slash2-{name}.fx.json").write_text(json.dumps(src, indent=2) + "\n",
                                                                     encoding="utf-8", newline="\n")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else ".")
