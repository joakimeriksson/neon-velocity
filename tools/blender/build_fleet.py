"""The four rivals, after the concept sheet (models/ships/antigravity-reference): Fork, Manta,
Brute and Wraith.

    blender -b --python tools/blender/build_fleet.py -- <ship or all> [preview dir]

Writes models/ships/ai_0..3.glb. See shipkit.py for how a ship is put together.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from shipkit import *   # noqa: E402,F403

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
FONT = os.path.join(ROOT, "assets", "fonts", "SairaCondensed-SemiBold.ttf")
SIDES = ((1, "R"), (-1, "L"))


def mouth(x, y, z, w, h, frame="metal_titanium", bars=3, lit=True):
    """A deep square intake facing forward: frame, dark well, vanes, a glow far inside."""
    t = 0.028
    for dy in (-1, 1):
        box("lip", (x, y + dy * (h - t) / 2, z), (w, t, 0.10), frame)
    for dx in (-1, 1):
        box("lip", (x + dx * (w - t) / 2, y, z), (t, h - 2 * t, 0.10), frame)
    box("well", (x, y, z + 0.035), (w - 2 * t, h - 2 * t, 0.02), "dark_recess", bev=0)
    for i in range(bars):
        box("vane", (x, y - h / 2 + h * (i + 1) / (bars + 1), z + 0.01), (w - 2 * t, 0.008, 0.05), "metal_titanium", bev=0)
    if lit:
        for dx in (-1, 1):
            box("well_light", (x + dx * (w / 2 - t - 0.012), y, z + 0.018), (0.012, h * 0.62, 0.012), "glow_light", bev=0)


def skid(x, y, z, length):
    box("skid", (x, y, z), (0.09, 0.05, length), "metal_titanium", taper=(0.4, 0.5))
    box("hover", (x, y - 0.031, z + 0.03), (0.05, 0.012, length * 0.8), "glow_light", bev=0.003)


def fork():
    """Two long prongs with the pilot slung between them."""
    reset((0.80, 0.42, 0.02), (0.07, 0.08, 0.10))
    ex = 0.70
    body = Surf([(-0.72, oct_ring(0.13, 0.08, 0.05)), (-0.30, oct_ring(0.27, 0.13, 0.06)), (0.40, oct_ring(0.33, 0.18, 0.06)),
                 (1.20, oct_ring(0.34, 0.20, 0.07)), (1.78, oct_ring(0.29, 0.17, 0.07))])
    body.skin("tub", "hull_graphite", 20)
    canopy(-0.62, 0.150, 1.50, 0.21, 0.24)
    body.plate("tub_nose", -0.70, -0.44, 1.05, 2.95, "hull_primary")
    body.plate("tub_nose_l", -0.70, -0.44, 7.05, 8.95, "hull_primary")
    body.plate("tub_aft", 1.42, 1.76, -0.98, 0.98, "hull_primary", cut=0.05)
    text("tubnum", "02", body, 1.59, 0, 0.13, "decal_dark", font=FONT, h=0.018)
    box("tray", (0, 0.265, 1.16), (0.34, 0.05, 0.40), "dark_recess")
    for i in range(6):
        box("cooler", (0, 0.300, 1.01 + i * 0.062), (0.30, 0.050, 0.018), "metal_titanium", bev=0.004)
    for i in range(4):
        box("tail_slat", (0, 0.0 + i * 0.045, 1.80), (0.38, 0.012, 0.03), "metal_titanium", bev=0.003)
    box("tail_bar", (0, 0.20, 1.79), (0.40, 0.022, 0.03), "glow_red", bev=0.004)
    origins = {}
    for s, side in SIDES:
        arm = Surf([(-2.28, oct_ring(0.095, 0.085, 0.0, 0.8)), (-1.95, oct_ring(0.135, 0.112, 0.01)), (-1.10, oct_ring(0.205, 0.160, 0.03)),
                    (-0.20, oct_ring(0.265, 0.205, 0.05)), (0.55, oct_ring(0.300, 0.240, 0.06)), (1.20, oct_ring(0.300, 0.250, 0.07)),
                    (1.86, oct_ring(0.235, 0.205, 0.06))], x=ex, mirror=s < 0)
        arm.skin("arm", "hull_graphite", 34)
        mouth(s * ex, 0.0, -2.29, 0.20, 0.18, "hull_primary", 2)
        # Yellow armour over the top and outside; the inner face stays bare and busy.
        cuts = [-2.22, -1.78, -1.30, -0.80, -0.28]
        for i in range(4):
            a, b = cuts[i], cuts[i + 1]
            arm.plate(f"top{i}", a, b, -0.98, 1.0, "hull_secondary" if i == 2 else "hull_primary", h=0.016)
            arm.plate(f"out{i}", a + 0.06, b + 0.06, 1.02, 2.02, "hull_primary")
            arm.plate(f"inn{i}", a + 0.06, b + 0.06, 8.0, 8.98, "hull_primary" if i % 2 else "hull_secondary")
        arm.plate("side0", -1.95, -1.05, 2.08, 2.95, "hull_primary", cut=0.10)
        arm.plate("side1", -1.02, -0.10, 2.08, 2.95, "hull_secondary", cut=0.10)
        arm.plate("diag", -0.28, 0.22, -0.98, 2.0, "hull_primary", v1b=1.0)
        arm.plate("diag2", -0.12, 0.40, 1.3, 2.0, "hull_secondary", v0b=1.02)
        arm.plate("cowl0", 0.24, 0.62, -0.98, 0.98, "hull_primary", h=0.050, cut=0.06)
        arm.plate("cowl1", 0.62, 1.16, -0.98, 0.98, "hull_secondary", h=0.040)
        arm.plate("cowl2", 1.22, 1.60, -0.98, 0.98, "hull_primary", h=0.050, cut=0.06)
        arm.plate("shoulder", 0.42, 1.50, 1.02, 2.02, "hull_primary", h=0.030, cut=0.10)
        arm.plate("shoulder_i", 0.42, 1.50, 8.0, 8.98, "hull_primary", h=0.022, cut=0.10)
        arm.plate("flank", 0.10, 1.30, 2.08, 2.95, "hull_graphite", h=0.03, cut=0.14)
        arm.plate("flank_mark", 0.40, 0.95, 2.25, 2.75, "hull_primary", lift=0.026, h=0.008, cut=0.05)
        arm.plate("band", 1.62, 1.80, 0, 9.999, "metal_titanium", h=0.018)
        louvres(arm, 0.72, 0.0, 8, 0.26)
        for v, r, m in ((1.9, 0.020, "metal_brass"),):
            pipe("line", [arm.at(z, 7.4) + Vector((-s * 0.035, 0.02, 0)) for z in (-1.5, -1.1, -0.6, 0.0, 0.4)], r, m)
            pipe("line2", [arm.at(z, 7.1) + Vector((-s * 0.030, -0.01, 0)) for z in (-1.3, -0.9, -0.5, 0.0, 0.4)], 0.013, "metal_titanium")
        pipe("rail", [(s * (ex + 0.27), -0.02, -0.75), (s * (ex + 0.315), 0.0, -0.45), (s * (ex + 0.345), 0.01, 0.15)], 0.018, "metal_titanium")
        for i in range(3):
            box("clamp", (s * (ex + 0.245 + i * 0.028), -0.01, -0.62 + i * 0.30), (0.09, 0.05, 0.03), "hull_graphite")
        text(f"num{side}", "02", arm, 1.41, 0, 0.16, "decal_dark", font=FONT, h=0.054)
        text(f"arrow{side}", "///", arm, -1.55, 0, 0.09, "decal_dark", font=FONT, h=0.020)
        text(f"tag{side}", "FORK", arm, -0.54, 0, 0.10, "decal_light", turn=math.pi / 2, font=FONT, h=0.020)
        # Bridges to the tub.
        for z, h in ((0.30, 0.10), (1.10, 0.14)):
            box("bridge", (s * 0.42, 0.05, z), (0.26, h, 0.26), "hull_graphite", bev=0.015)
            box("bridge_cap", (s * 0.42, 0.05 + h / 2 + 0.008, z), (0.18, 0.016, 0.16), "metal_titanium")
        pipe("cable", [(s * 0.30, 0.16, 0.55), (s * 0.42, 0.19, 0.66), (s * 0.50, 0.15, 0.80)], 0.016, "metal_brass")
        nozzle(s * ex, 0.06, 1.84, 1.18, group="Nozzle" + side)
        # Upright fin on the outer shoulder.
        slab("fin", [(s * 0.90, 0.24, 0.95), (s * 1.02, 0.52, 1.62), (s * 1.028, 0.536, 1.71), (s * 0.912, 0.245, 1.45)], 0.05, 0.022, "hull_primary")
        surface("Rudder" + side, [(s * 0.917, 0.265, 1.485), (s * 1.029, 0.538, 1.735), (s * 1.046, 0.572, 2.02), (s * 0.932, 0.29, 1.82)],
                0.036, 0.020, "hull_secondary", skin="hull_primary", light="glow_red")
        # A stub wing outboard of the engine, with a flap; a small foreplane on the prong.
        slab("stub", [(s * 0.96, 0.02, 0.72), (s * 1.18, 0.03, 1.18), (s * 1.20, 0.03, 1.36), (s * 0.96, 0.02, 1.28)], 0.06, 0.034, "hull_graphite")
        surface("Elevon" + side, [(s * 0.965, 0.02, 1.315), (s * 1.20, 0.03, 1.395), (s * 1.225, 0.03, 1.74), (s * 0.965, 0.02, 1.70)],
                0.046, 0.028, "hull_graphite", skin="hull_primary", light="glow_edge")
        surface("Canard" + side, [(s * 0.82, 0.0, -1.64), (s * 1.06, 0.01, -1.36), (s * 1.08, 0.01, -1.18), (s * 0.86, 0.0, -1.24)],
                0.034, 0.018, "hull_secondary", hinge=((s * 0.84, 0.0, -1.46), (s * 1.07, 0.01, -1.28)))
        pipe("fin_light", [(s * 1.024, 0.525, 1.64), (s * 1.030, 0.540, 1.71)], 0.011, "glow_red" if s < 0 else "glow_light", seg=6)
        g, o = airbrake(side, s * ex, 0.352, 1.0, 0.30, 0.26, mat="hull_primary")
        origins[g] = o
        skid(s * ex, -0.22, 0.2, 1.8)
    return ex, 0.06, 2.14, 1.18, (1.03, 0.54, 1.85), origins


def manta():
    """A broad ray with drooping wings."""
    reset((0.02, 0.27, 0.29), (0.78, 0.76, 0.69))

    def ring(w, top, bot, tip):
        r = [(0.0, top), (0.20 * w, top * 0.96), (0.52 * w, top * 0.62), (0.80 * w, top * 0.30 + tip * 0.5), (w, tip),
             (0.72 * w, tip * 0.6 - 0.045), (0.36 * w, -bot), (0.0, -bot)]
        return r + [(-x, y) for x, y in r[6:0:-1]]
    hull = Surf([(-2.25, ring(0.17, 0.075, 0.06, 0.0)), (-1.70, ring(0.30, 0.13, 0.09, 0.0)), (-1.00, ring(0.52, 0.20, 0.13, -0.01)),
                 (-0.30, ring(0.78, 0.26, 0.16, -0.03)), (0.40, ring(0.99, 0.30, 0.17, -0.06)), (1.00, ring(1.14, 0.30, 0.17, -0.09)),
                 (1.40, ring(1.10, 0.27, 0.15, -0.08)), (1.72, ring(0.80, 0.22, 0.13, -0.02))])
    hull.skin("chassis", "hull_graphite", 44)
    n = hull.n
    box("snout", (0, 0.008, -2.20), (0.33, 0.13, 0.16), "hull_graphite", bev=0.02)
    mouth(0, 0.008, -2.25, 0.30, 0.115, "metal_titanium", 1)
    canopy(-1.02, 0.175, 1.55, 0.25, 0.25, "hull_primary", "hull_secondary")
    hull.plate("nose", -2.20, -1.62, -1, 1, "hull_primary")
    hull.plate("nose2", -1.62, -1.10, -1, 1, "hull_primary")
    hull.plate("spine", 0.62, 1.02, -1, 1, "hull_secondary", h=0.028, cut=0.05)
    hull.plate("spine2", 1.42, 1.70, -1, 1, "hull_primary", h=0.022)
    text("name", "MANTA", hull, -1.40, 0, 0.085, "decal_light", font=FONT, h=0.018)
    box("tray", (0, 0.305, 1.22), (0.34, 0.045, 0.36), "dark_recess")
    for i in range(6):
        box("cooler", (0, 0.335, 1.07 + i * 0.058), (0.30, 0.045, 0.017), "metal_titanium", bev=0.004)
    origins = {}
    for s, side in SIDES:
        def pl(name, z0, z1, a, b, mat, **k):
            ab, bb = k.pop("ab", a), k.pop("bb", b)
            if s > 0:
                hull.plate(name + side, z0, z1, a, b, mat, v0b=ab, v1b=bb, **k)
            else:
                hull.plate(name + side, z0, z1, -b, -a, mat, v0b=-bb, v1b=-ab, **k)

        def v(p):
            return p if s > 0 else n - p
        pl("fore0", -2.20, -1.72, 1.02, 3.95, "hull_primary")
        pl("fore1", -1.72, -1.24, 1.02, 3.95, "hull_primary")
        pl("fore1b", -1.24, -0.80, 1.4, 3.95, "hull_secondary")
        # The ivory flash runs from beside the cockpit out to the tip.
        pl("in0", -0.80, -0.25, 1.65, 2.6, "hull_primary", bb=2.2)
        pl("flash0", -0.80, -0.25, 2.62, 3.95, "hull_secondary", ab=2.22)
        pl("in1", -0.25, 0.32, 1.65, 2.2, "hull_primary", bb=1.98)
        pl("flash1", -0.25, 0.32, 2.22, 3.95, "hull_secondary", ab=2.75)
        pl("mid1", -0.10, 0.32, 2.05, 2.2, "hull_primary", bb=2.72)
        pl("in2", 0.32, 0.86, 1.25, 2.4, "hull_primary", cut=0.06)
        pl("flash2", 0.32, 0.86, 2.95, 3.95, "hull_secondary", ab=3.35)
        pl("mid2", 0.32, 0.86, 2.42, 2.93, "hull_primary", bb=3.32)
        pl("in3", 0.86, 1.36, 1.25, 1.9, "hull_primary")
        pl("mid3", 0.86, 1.36, 2.55, 3.6, "hull_primary", cut=0.08)
        pl("tip3", 0.88, 1.34, 3.62, 3.95, "hull_secondary")
        pl("aft", 1.38, 1.68, 1.05, 2.0, "hull_secondary")
        pl("aft2", 1.38, 1.66, 2.05, 3.7, "hull_graphite", h=0.02)
        for k, (a, b) in enumerate([(-1.9, -1.1), (-1.1, -0.2), (-0.2, 0.7), (0.7, 1.5)]):
            pl(f"belly{k}", a, b, 5.05, 6.5, "hull_primary" if k % 2 else "hull_graphite", cut=0.1)
        pl("hatch", 0.50, 0.70, 1.5, 1.9, "metal_titanium", lift=0.012, h=0.005, cut=0.03)
        pl("hatch2", -1.52, -1.38, 2.1, 2.9, "hull_graphite", lift=0.012, h=0.005, cut=0.03)
        pl("lamp", -0.62, -0.36, 3.62, 3.76, "glow_light", lift=0.010, h=0.007, gap=0.0)
        text("num" + side, "03", hull, 0.12, v(3.15), 0.17, "decal_dark", font=FONT, h=0.018)
        text("warn" + side, "NO STEP", hull, 1.12, v(3.05), 0.055, "decal_light", font=FONT, h=0.018)
        # Vents let into the wing root, above the engines.
        for i in range(8):
            p = hull.at(0.90 + i * 0.054, v(2.2))
            box("louvre", (p.x, p.y + 0.012, p.z), (0.17, 0.016, 0.03), "metal_titanium", rot=(math.radians(-24), 0, s * -0.22), bev=0.003)
        # Leading-edge slot and pipe under the wing.
        pipe("edge", [hull.at(z, v(4.25)) + Vector((s * 0.012, -0.01, 0)) for z in (-1.4, -1.0, -0.5, 0.0, 0.5, 0.95)], 0.014, "metal_titanium")
        pipe("line", [(s * 0.42, -0.17, -0.7), (s * 0.52, -0.19, -0.2), (s * 0.58, -0.19, 0.6), (s * 0.50, -0.14, 1.3)], 0.020, "metal_brass")
        # Engine housings under the trailing edge.
        pod = Surf([(0.80, oct_ring(0.14, 0.07, 0.04)), (1.20, oct_ring(0.21, 0.125, 0.05)), (1.76, oct_ring(0.20, 0.120, 0.05))], x=0.46, mirror=s < 0)
        pod.skin("pod", "hull_graphite", 10)
        pod.plate("pod_band", 1.56, 1.72, 0, 9.999, "metal_titanium", h=0.016)
        nozzle(s * 0.46, 0.05, 1.74, 1.22, 0.62, group="Nozzle" + side)
        # Winglets turned down at the tips, and a low blade beside each engine.
        slab("winglet", [(s * 1.06, -0.06, 0.62), (s * 1.17, -0.22, 1.30), (s * 1.175, -0.235, 1.62), (s * 1.08, -0.07, 1.48)], 0.05, 0.02, "hull_secondary")
        pipe("tip_light", [(s * 1.172, -0.225, 1.32), (s * 1.178, -0.238, 1.60)], 0.011, "glow_red" if s < 0 else "glow_light", seg=6)
        slab("blade", [(s * 0.66, 0.16, 0.92), (s * 0.80, 0.42, 1.56), (s * 0.805, 0.43, 1.64), (s * 0.68, 0.15, 1.38)], 0.045, 0.018, "hull_primary")
        surface("Rudder" + side, [(s * 0.695, 0.19, 1.43), (s * 0.806, 0.432, 1.665), (s * 0.822, 0.465, 1.97), (s * 0.712, 0.215, 1.76)],
                0.034, 0.020, "hull_primary", skin="hull_secondary", light="glow_red")
        surface("Elevon" + side, [(s * 0.74, 0.0, 1.715), (s * 1.05, -0.065, 1.475), (s * 1.075, -0.070, 1.83), (s * 0.77, 0.0, 2.03)],
                0.050, 0.030, "hull_graphite", skin="hull_secondary", light="glow_edge")
        surface("Canard" + side, [(s * 0.18, 0.0, -2.00), (s * 0.50, 0.0, -1.70), (s * 0.52, 0.0, -1.52), (s * 0.24, 0.0, -1.62)],
                0.034, 0.016, "hull_secondary", hinge=((s * 0.21, 0.0, -1.83), (s * 0.51, 0.0, -1.61)))
        slab("blade_skin", [(s * 0.722, 0.225, 1.14), (s * 0.795, 0.365, 1.52), (s * 0.796, 0.37, 1.58), (s * 0.727, 0.222, 1.38)], 0.056, 0.036, "hull_secondary", bev=0.005)
        pipe("blade_light", [(s * 0.802, 0.424, 1.58), (s * 0.807, 0.434, 1.64)], 0.011, "glow_red", seg=6)
        g, o = airbrake(side, s * 0.27, 0.300, 0.72, 0.18, 0.28, s * -0.20)
        origins[g] = o
        skid(s * 0.36, -0.20, 0.2, 1.6)
    box("tail_block", (0, 0.05, 1.70), (0.46, 0.22, 0.12), "hull_graphite", bev=0.02)
    for i in range(3):
        box("tail_slat", (0, -0.01 + i * 0.05, 1.77), (0.36, 0.012, 0.03), "metal_titanium", bev=0.003)
    box("tail_bar", (0, 0.165, 1.765), (0.42, 0.022, 0.03), "glow_red", bev=0.004)
    return 0.46, 0.05, 2.07, 1.05, (1.175, -0.23, 1.6), origins


def brute():
    """Two freight-train engines with a cockpit bolted between them."""
    reset((0.72, 0.17, 0.02), (0.10, 0.11, 0.13))
    ex = 0.74
    body = Surf([(-1.55, oct_ring(0.17, 0.16, 0.02, 0.75)), (-1.20, oct_ring(0.24, 0.20, 0.03)), (-0.40, oct_ring(0.30, 0.24, 0.06)),
                 (0.60, oct_ring(0.32, 0.29, 0.09)), (1.60, oct_ring(0.30, 0.27, 0.08))])
    body.skin("tub", "hull_graphite", 24)
    mouth(0, 0.02, -1.57, 0.30, 0.28, "hull_secondary", 4)
    canopy(-1.16, 0.205, 1.35, 0.225, 0.27)
    for v0, v1 in ((1.02, 2.0), (8.0, 8.98)):
        body.plate("tub_sh", -1.50, -0.98, v0, v1, "hull_primary")
        body.plate("tub_sh2", -0.96, -0.30, v0, v1, "hull_primary", cut=0.06)
    body.plate("roof0", 0.24, 0.62, -0.98, 0.98, "hull_primary", h=0.05, cut=0.05)
    body.plate("roof1", 0.64, 1.56, -0.98, 0.98, "hull_secondary", h=0.05, cut=0.08)
    text("roofnum", "04", body, 0.43, 0, 0.18, "decal_dark", font=FONT, h=0.054)
    box("stack", (0, 0.425, 1.06), (0.26, 0.07, 0.62), "dark_recess")
    for i in range(9):
        box("cooler", (0, 0.468, 0.80 + i * 0.065), (0.23, 0.05, 0.02), "metal_titanium", bev=0.004)
    for s in (1, -1):
        pipe("exh", [(s * 0.16, 0.42, 0.72), (s * 0.165, 0.475, 0.85), (s * 0.165, 0.475, 1.35), (s * 0.18, 0.38, 1.52)], 0.022, "metal_brass")
    for i in range(5):
        box("tail_slat", (0, -0.06 + i * 0.05, 1.63), (0.40, 0.014, 0.04), "metal_titanium", bev=0.003)
    box("tail_bar", (0, 0.26, 1.62), (0.42, 0.024, 0.03), "glow_red", bev=0.004)
    origins = {}
    for s, side in SIDES:
        pod = Surf([(-1.98, oct_ring(0.27, 0.225, 0.0, 0.76)), (-1.70, oct_ring(0.325, 0.275, 0.02, 0.72)), (-1.20, oct_ring(0.365, 0.315, 0.04, 0.70)),
                    (0.00, oct_ring(0.385, 0.335, 0.05, 0.70)), (1.20, oct_ring(0.380, 0.335, 0.05, 0.70)), (1.86, oct_ring(0.300, 0.265, 0.05, 0.72))],
                   x=ex, mirror=s < 0)
        pod.skin("pod", "hull_graphite", 34)
        mouth(s * ex, 0.0, -2.00, 0.50, 0.40, "hull_secondary", 3)
        pod.plate("ring", -1.95, -1.76, 0, 9.999, "hull_secondary", h=0.022)
        # Slabs of armour: big, thick, with graphite repairs.
        z = [-1.74, -1.22, -0.62, 0.02, 0.62]
        for i in range(4):
            pod.plate(f"top{i}", z[i], z[i + 1], -0.98, 0.98, "hull_primary", h=0.026)
            pod.plate(f"sho{i}", z[i] + 0.1, z[i + 1] + 0.1, 1.02, 2.0, "hull_primary" if i != 2 else "hull_secondary", h=0.022)
            pod.plate(f"shi{i}", z[i] + 0.1, z[i + 1] + 0.1, 8.0, 8.98, "hull_primary" if i != 1 else "hull_secondary", h=0.022)
        pod.plate("patch0", -1.50, -1.20, -0.8, 0.2, "hull_secondary", lift=0.024, h=0.008, v1b=-0.3)
        pod.plate("patch1", -0.40, -0.10, 0.1, 0.9, "hull_secondary", lift=0.024, h=0.008, cut=0.05)
        pod.plate("patch2", 0.25, 0.60, -0.9, 0.9, "hull_secondary", lift=0.024, h=0.008, v0b=0.2)
        pod.plate("aft0", 0.62, 1.22, -0.98, 0.98, "hull_secondary", h=0.026)
        pod.plate("aft1", 1.24, 1.62, -0.98, 0.98, "hull_primary", h=0.034, cut=0.06)
        pod.plate("afts", 0.74, 1.60, 1.02, 2.0, "hull_primary", h=0.022, cut=0.10)
        pod.plate("aftsi", 0.74, 1.60, 8.0, 8.98, "hull_secondary", h=0.022, cut=0.10)
        pod.plate("band", 1.64, 1.82, 0, 9.999, "metal_titanium", h=0.022)
        for i, (a, b, m) in enumerate([(-1.70, -1.15, "hull_primary"), (-1.10, -0.35, "hull_secondary"), (-0.30, 0.45, "hull_primary"), (0.50, 1.50, "hull_secondary")]):
            pod.plate(f"side{i}", a, b, 2.06, 2.95, m, h=0.028, cut=0.07)
            pod.plate(f"low{i}", a, b, 3.05, 4.0, "hull_graphite", h=0.02)
        pod.plate("side_light", -0.98, -0.48, 2.45, 2.55, "glow_light", lift=0.026, h=0.007, gap=0.0)
        louvres(pod, 0.72, 0.0, 8, 0.40, pitch=0.054)
        text(f"num{side}", "04", pod, -0.92, 0.0, 0.30, "decal_dark", font=FONT, h=0.030)
        text(f"tag{side}", "BRUTE", pod, 1.43, 0, 0.13, "decal_dark", font=FONT, h=0.038)
        # Bolts round the edges of the top plates.
        for a in z[:4]:
            for v in (-0.85, 0.85):
                p = pod.at(a + 0.06, v)
                box("bolt", (p.x, p.y + 0.028, p.z), (0.022, 0.012, 0.022), "metal_titanium", bev=0.004)
        for zz in (-0.75, 0.05, 0.95):
            box("bridge", (s * 0.36, 0.02, zz), (0.20, 0.17, 0.26), "hull_graphite", bev=0.015)
            box("bridge_cap", (s * 0.36, 0.115, zz), (0.12, 0.02, 0.18), "metal_titanium")
        for k in range(3):
            pipe("hose", [(s * 0.29, 0.16 - k * 0.05, -0.55 + k * 0.05), (s * 0.345, 0.19 - k * 0.05, -0.35), (s * 0.345, 0.19 - k * 0.05, 0.55), (s * 0.29, 0.16 - k * 0.05, 0.75)],
                 0.016, ("metal_brass", "metal_titanium", "metal_burnt")[k])
        nozzle(s * ex, 0.05, 1.84, 1.62, group="Nozzle" + side)
        slab("fin", [(s * 0.98, 0.33, 0.86), (s * 1.02, 0.54, 1.38), (s * 1.022, 0.548, 1.46), (s * 0.982, 0.33, 1.28)], 0.06, 0.035, "hull_secondary")
        surface("Rudder" + side, [(s * 0.985, 0.35, 1.315), (s * 1.023, 0.55, 1.49), (s * 1.031, 0.575, 1.82), (s * 0.991, 0.365, 1.70)],
                0.046, 0.032, "hull_secondary", skin="hull_primary", light="glow_red")
        # Steering vanes on the flanks, fore and aft.
        slab("stub", [(s * 1.08, 0.0, 0.66), (s * 1.26, 0.0, 0.98), (s * 1.27, 0.0, 1.14), (s * 1.08, 0.0, 1.10)], 0.08, 0.055, "hull_graphite")
        surface("Elevon" + side, [(s * 1.085, 0.0, 1.135), (s * 1.27, 0.0, 1.175), (s * 1.285, 0.0, 1.58), (s * 1.095, 0.0, 1.56)],
                0.060, 0.040, "hull_graphite", skin="hull_primary", light="glow_edge")
        surface("Canard" + side, [(s * 1.05, 0.03, -1.44), (s * 1.24, 0.03, -1.26), (s * 1.25, 0.03, -1.00), (s * 1.06, 0.03, -0.98)],
                0.050, 0.034, "hull_secondary", hinge=((s * 1.06, 0.03, -1.26), (s * 1.25, 0.03, -1.16)))
        pipe("fin_light", [(s * 1.022, 0.545, 1.40), (s * 1.024, 0.552, 1.46)], 0.012, "glow_red", seg=6)
        g, o = airbrake(side, s * ex, 0.432, 1.0, 0.42, 0.30, mat="hull_primary")
        origins[g] = o
        skid(s * ex, -0.30, 0.0, 2.4)
    return ex, 0.05, 2.25, 1.62, (1.024, 0.55, 1.64), origins


def wraith():
    """A slim spear on swept struts between two silver blades."""
    reset((0.17, 0.055, 0.42), (0.58, 0.60, 0.64))

    def ring(w, top, bot, y=0.0):
        r = [(0.0, y + top), (0.30 * w, y + top * 0.95), (0.72 * w, y + top * 0.55), (w, y), (0.85 * w, y - bot * 0.4), (0.40 * w, y - bot), (0.0, y - bot)]
        return r + [(-x, yy) for x, yy in r[5:0:-1]]
    hull = Surf([(-1.95, ring(0.06, 0.03, 0.035, 0.04)), (-1.45, ring(0.125, 0.075, 0.07, 0.05)), (-0.80, ring(0.215, 0.125, 0.11, 0.07)),
                 (-0.10, ring(0.275, 0.165, 0.14, 0.09)), (0.60, ring(0.290, 0.185, 0.15, 0.10)), (1.20, ring(0.260, 0.180, 0.14, 0.11)), (1.70, ring(0.19, 0.14, 0.11, 0.12))])
    hull.skin("chassis", "hull_graphite", 34)
    box("nose_tip", (0, 0.038, -1.96), (0.11, 0.055, 0.10), "metal_titanium")
    canopy(-0.86, 0.180, 1.45, 0.185, 0.23)
    hull.plate("n0", -1.90, -1.42, -1, 1, "hull_primary")
    hull.plate("n1", -1.42, -0.92, -1, 1, "hull_primary", h=0.018)
    hull.plate("aft", 0.62, 1.04, -1, 1, "hull_primary", h=0.026, cut=0.05)
    hull.plate("aft2", 1.42, 1.68, -1, 1, "hull_secondary", h=0.022)
    text("name", "WRAITH", hull, -1.17, 0, 0.075, "decal_light", turn=math.pi / 2, font=FONT, h=0.021)
    box("tray", (0, 0.285, 1.23), (0.17, 0.045, 0.34), "dark_recess")
    for i in range(6):
        box("cooler", (0, 0.315, 1.09 + i * 0.056), (0.14, 0.045, 0.017), "metal_titanium", bev=0.004)
    nozzle(0, 0.12, 1.68, 0.72)
    origins = {}
    for s, side in SIDES:
        def pl(name, z0, z1, a, b, mat, **k):
            ab, bb = k.pop("ab", a), k.pop("bb", b)
            if s > 0:
                hull.plate(name + side, z0, z1, a, b, mat, v0b=ab, v1b=bb, **k)
            else:
                hull.plate(name + side, z0, z1, -b, -a, mat, v0b=-bb, v1b=-ab, **k)
        pl("d0", -1.88, -1.36, 1.02, 2.95, "hull_secondary")
        pl("d1", -1.36, -0.86, 1.02, 2.95, "hull_secondary", ab=1.5)
        pl("d2", -0.86, -0.34, 1.6, 2.95, "hull_primary")
        pl("d3", -0.34, 0.10, 1.75, 2.95, "hull_secondary")
        pl("d4", 0.10, 0.60, 1.65, 2.95, "hull_primary", cut=0.06)
        pl("d5", 0.62, 1.12, 1.05, 2.95, "hull_secondary", cut=0.07)
        pl("d6", 1.14, 1.64, 1.05, 2.95, "hull_primary")
        for k, (a, b) in enumerate([(-1.6, -0.8), (-0.8, 0.1), (0.1, 1.1)]):
            pl(f"b{k}", a, b, 4.05, 5.6, "hull_graphite", cut=0.1)
        text("num" + side, "05", hull, -0.12, s * 2.3 if s > 0 else 12 - 2.3, 0.10, "decal_dark", font=FONT, h=0.018)
        # Struts, swept forward to the blades, with ram and cable.
        ex = 0.90
        for z, dz in ((-0.05, -0.32), (0.92, -0.12)):
            slab("strut", [(s * 0.22, 0.10, z + 0.14), (s * (ex - 0.08), 0.05, z + dz + 0.12), (s * (ex - 0.08), 0.05, z + dz - 0.10), (s * 0.22, 0.10, z - 0.14)], 0.075, 0.055, "hull_graphite")
            slab("strut_cap", [(s * 0.32, 0.139, z + 0.05), (s * (ex - 0.20), 0.093, z + dz * 0.8 + 0.05), (s * (ex - 0.20), 0.093, z + dz * 0.8 - 0.03), (s * 0.32, 0.139, z - 0.05)], 0.014, 0.012, "hull_secondary", bev=0.004)
            pipe("ram", [(s * 0.26, 0.05, z + 0.20), (s * (ex - 0.10), 0.02, z + dz + 0.19)], 0.017, "metal_brass")
        # The blades.
        out = Surf([(-2.28, oct_ring(0.030, 0.030, 0.0)), (-1.80, oct_ring(0.095, 0.080, 0.01)), (-1.00, oct_ring(0.150, 0.125, 0.02)),
                    (-0.10, oct_ring(0.178, 0.150, 0.03)), (0.80, oct_ring(0.180, 0.158, 0.035)), (1.50, oct_ring(0.145, 0.130, 0.04))], x=ex, mirror=s < 0)
        out.skin("blade", "hull_graphite", 34)
        z = [-2.20, -1.70, -1.15, -0.55, 0.05]
        for i in range(4):
            out.plate(f"t{i}", z[i], z[i + 1], -0.98, 0.98, "hull_secondary" if i in (0, 1) else "hull_primary")
            out.plate(f"o{i}", z[i] + 0.07, z[i + 1] + 0.07, 1.02, 2.0, "hull_secondary" if i in (0, 3) else "hull_primary")
            out.plate(f"i{i}", z[i] + 0.07, z[i + 1] + 0.07, 8.0, 8.98, "hull_secondary" if i in (0, 2) else "hull_primary")
        out.plate("s0", -1.75, -0.85, 2.06, 2.95, "hull_secondary", cut=0.10)
        out.plate("s1", -0.80, 0.30, 2.06, 2.95, "hull_primary", cut=0.10)
        out.plate("s2", 0.34, 1.30, 2.06, 2.95, "hull_graphite", h=0.022, cut=0.10)
        out.plate("sl", -0.55, 0.05, 2.45, 2.58, "glow_light", lift=0.012, h=0.007, gap=0.0)
        out.plate("c0", 0.07, 0.50, -0.98, 0.98, "hull_primary", h=0.026, cut=0.05)
        out.plate("c1", 0.96, 1.28, -0.98, 0.98, "hull_secondary", h=0.022)
        out.plate("cs", 0.16, 1.26, 1.02, 2.0, "hull_primary", h=0.018, cut=0.08)
        out.plate("ci", 0.16, 1.26, 8.0, 8.98, "hull_primary", h=0.018, cut=0.08)
        out.plate("band", 1.30, 1.46, 0, 9.999, "metal_titanium", h=0.014)
        louvres(out, 0.55, 0.0, 8, 0.17)
        text(f"onum{side}", "05", out, 0.27, 0, 0.12, "decal_light", font=FONT, h=0.030)
        text(f"oarrow{side}", ">>", out, -1.42, 0, 0.07, "decal_dark", turn=math.pi / 2, font=FONT, h=0.018)
        nozzle(s * ex, 0.04, 1.48, 0.86, group="Nozzle" + side)
        # Reverse-swept tail blades off the spine, and a keel on each outrigger.
        slab("tail", [(s * 0.17, 0.20, 0.90), (s * 0.40, 0.58, 1.72), (s * 0.415, 0.605, 1.84), (s * 0.18, 0.20, 1.32)], 0.05, 0.018, "hull_primary")
        surface("Rudder" + side, [(s * 0.202, 0.24, 1.395), (s * 0.416, 0.607, 1.87), (s * 0.446, 0.662, 2.20), (s * 0.228, 0.28, 1.76)],
                0.034, 0.018, "hull_primary", skin="hull_secondary", light="glow_red")
        slab("stub", [(s * 1.05, 0.03, 0.52), (s * 1.23, 0.03, 0.92), (s * 1.24, 0.03, 1.06), (s * 1.05, 0.03, 0.97)], 0.05, 0.030, "hull_graphite")
        surface("Elevon" + side, [(s * 1.055, 0.03, 1.005), (s * 1.24, 0.03, 1.095), (s * 1.265, 0.03, 1.46), (s * 1.06, 0.03, 1.40)],
                0.040, 0.026, "hull_graphite", skin="hull_primary", light="glow_edge")
        surface("Canard" + side, [(s * 0.12, 0.06, -1.38), (s * 0.41, 0.07, -1.08), (s * 0.43, 0.07, -0.92), (s * 0.16, 0.06, -1.03)],
                0.030, 0.014, "hull_primary", hinge=((s * 0.14, 0.06, -1.21), (s * 0.42, 0.07, -1.01)))
        for q in (-1, 1):
            off = Vector((s * 0.026 * q, -0.016 * q, 0))
            slab("tail_skin", [Vector(p) + off for p in ((s * 0.215, 0.27, 1.16), (s * 0.335, 0.47, 1.60), (s * 0.342, 0.48, 1.67), (s * 0.228, 0.285, 1.30))], 0.010, 0.006, "hull_secondary", bev=0.006)
        pipe("tail_light", [(s * 0.404, 0.588, 1.76), (s * 0.416, 0.607, 1.84)], 0.011, "glow_red", seg=6)
        slab("keel", [(s * 1.00, -0.08, 0.30), (s * 1.07, -0.25, 0.95), (s * 1.075, -0.26, 1.25), (s * 1.01, -0.08, 1.15)], 0.04, 0.018, "hull_secondary")
        pipe("keel_light", [(s * 1.072, -0.255, 0.97), (s * 1.077, -0.265, 1.23)], 0.010, "glow_red" if s < 0 else "glow_light", seg=6)
        g, o = airbrake(side, s * ex, 0.222, 0.74, 0.20, 0.28)
        origins[g] = o
        skid(s * ex, -0.13, 0.0, 1.9)
    return 0.90, 0.04, 1.72, 0.86, (1.07, -0.25, 1.24), origins


def main():
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    which = args[0] if args else "all"
    prev = args[1] if len(args) > 1 else ""
    for i, build in enumerate((fork, manta, brute, wraith)):
        if which not in ("all", build.__name__):
            continue
        ex, ey, ez, k, tip, origins = build()
        bake_ao()
        if prev:
            preview(os.path.join(prev, build.__name__ + "_front.png"), (2.9, 2.1, -4.0), (0, 0, -0.1), 44, (1000, 640))
            preview(os.path.join(prev, build.__name__ + "_rear.png"), (1.5, 1.8, 4.9), (0, 0.05, 0.3), 44, (1000, 640))
            for o in [o for o in bpy.context.scene.objects if o.type in ("LIGHT", "CAMERA")]:
                bpy.data.objects.remove(o)
        tris = finish(["hull", "FlapL", "FlapR"], {
            "EngineL": (-ex, ey, ez, k), "EngineR": (ex, ey, ez, k), "Headlight": (0, 0.05, -1.9), "Cockpit": (0, 0.3, 0.0),
            "TipL": (-tip[0], tip[1], tip[2]), "TipR": tip,
        }, os.path.join(ROOT, "models", "ships", f"ai_{i}.glb"), origins)
        print("BUILT", build.__name__, tris)


main()
