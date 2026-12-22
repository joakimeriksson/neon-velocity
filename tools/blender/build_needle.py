"""Needle, the player's racer: an ivory and red spear (concept 01 in
models/ships/antigravity-reference/reference/racer-concepts.png).

    blender -b --python tools/blender/build_needle.py -- [preview dir]

Writes models/ships/player.glb. FlapL and FlapR are the airbrakes, separate objects hinged at
their front edge; the game opens them.
"""
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
from shipkit import *   # noqa: E402,F403

ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
FONT = os.path.join(ROOT, "assets", "fonts", "SairaCondensed-SemiBold.ttf")


def ring(w, top, bot, chine=0.0):
    """Twelve points round the hull, starting at the ridge and going right: a flat-topped spine,
    a sloping deck, a hard chine, and an undercut belly."""
    r = [(0.0, top), (0.26 * w, top * 0.95), (0.70 * w, chine + (top - chine) * 0.55), (w, chine),
         (0.90 * w, chine - (bot + chine) * 0.35), (0.45 * w, -bot), (0.0, -bot)]
    return r + [(-x, y) for x, y in r[5:0:-1]]


def main():
    reset()
    hull = Surf([
        (-2.62, ring(0.018, 0.012, 0.022)),
        (-2.10, ring(0.095, 0.050, 0.060)),
        (-1.45, ring(0.195, 0.098, 0.105)),
        (-0.75, ring(0.300, 0.150, 0.150)),
        (-0.10, ring(0.385, 0.200, 0.185)),
        (0.60, ring(0.430, 0.235, 0.205)),
        (1.25, ring(0.420, 0.250, 0.205)),
        (1.85, ring(0.350, 0.225, 0.180)),
    ])
    hull.skin("chassis", "hull_graphite", 40)
    hull.plate("nose_cone", -2.62, -2.30, 0, 11.999, "metal_titanium", h=0.006)

    # Armour. v: 0 ridge, 1 spine edge, 2 deck, 3 chine, 4 undercut, 5-6 belly; 12 - v mirrors.
    breaks = [-2.30, -1.92, -1.50, -1.02, -0.62]
    for i in range(len(breaks) - 1):
        a, b = breaks[i], breaks[i + 1]
        hull.plate(f"spine{i}", a, b, -1, 1, "hull_secondary", h=0.018)
        for s in (1, -1):
            v = (lambda p: p) if s > 0 else (lambda p: -p)
            lo, hi = sorted((v(1), v(2.98)))
            hull.plate(f"deck{i}{s}", a + 0.05 * (i % 2), b + 0.05 * ((i + 1) % 2), lo, hi, "hull_primary", cut=0.0)
    for s in (1, -1):
        def pl(name, z0, z1, a, b, mat, **k):
            ab, bb = k.pop("ab", a), k.pop("bb", b)
            if s > 0:
                hull.plate(f"{name}{s}", z0, z1, a, b, mat, v0b=ab, v1b=bb, **k)
            else:
                hull.plate(f"{name}{s}", z0, z1, -b, -a, mat, v0b=-bb, v1b=-ab, **k)
        # Beside and behind the cockpit; a red slash breaks up the ivory.
        pl("side0", -0.62, -0.18, 1.55, 2.98, "hull_primary")
        pl("side1", -0.18, 0.12, 1.75, 2.98, "hull_primary", ab=1.75)
        pl("slash", 0.12, 0.30, 1.75, 2.98, "hull_secondary")
        pl("side2", 0.30, 0.78, 1.75, 2.98, "hull_primary", cut=0.06)
        pl("side3", 0.78, 1.22, 1.3, 2.98, "hull_primary")
        pl("side4", 1.22, 1.80, 1.3, 2.98, "hull_graphite", cut=0.08)
        # Chine rail and belly.
        for k, (a, b) in enumerate([(-2.0, -1.2), (-1.2, -0.45), (-0.45, 0.35)]):
            pl(f"belly{k}", a, b, 4.05, 5.6, "hull_graphite" if k == 1 else "hull_primary", cut=0.1)
        pl("under", 0.35, 1.4, 4.05, 5.6, "hull_graphite", cut=0.12)
        # Small access hatches, deck lights, warning stencils.
        pl("hatch0", -1.32, -1.16, 1.55, 2.2, "hull_graphite", lift=0.012, h=0.006, cut=0.03)
        pl("hatch1", 0.44, 0.60, 2.1, 2.7, "metal_titanium", lift=0.012, h=0.005, cut=0.03)
        pl("hatch2", -0.48, -0.34, 2.1, 2.7, "hull_secondary", lift=0.012, h=0.004)
        pl("lamp", -0.95, -0.72, 2.72, 2.86, "glow_light", lift=0.010, h=0.007, gap=0.0)
        text(f"num{s}", "01", hull, -0.42, s * 1.85 if s > 0 else 12 - 1.85, 0.12, "decal_dark", font=FONT, h=0.018)
        text(f"warn{s}", "NO STEP  ///", hull, 0.94, s * 2.25 if s > 0 else 12 - 2.25, 0.045, "decal_dark", font=FONT, h=0.018)
    hull.plate("aft_spine", 1.0, 1.42, -1, 1, "hull_secondary", h=0.03, cut=0.05)
    hull.plate("aft_spine2", 1.42, 1.80, -1, 1, "hull_primary", h=0.024)
    text("name", "NEEDLE", hull, -1.27, 0, 0.085, "decal_light", turn=math.pi / 2, font=FONT, h=0.021)

    # Cockpit: a glass teardrop in a titanium frame, over the ridge.
    def cring(w, top, base):
        r = [(0, top), (0.42 * w, base + (top - base) * 0.9), (0.82 * w, base + (top - base) * 0.52), (w, base), (0.6 * w, base - 0.08), (0, base - 0.08)]
        return r + [(-x, y) for x, y in r[4:0:-1]]
    can = Surf([(-0.66, cring(0.04, 0.165, 0.150)), (-0.42, cring(0.145, 0.262, 0.165)), (-0.08, cring(0.205, 0.372, 0.188)),
                (0.28, cring(0.215, 0.405, 0.205)), (0.62, cring(0.185, 0.372, 0.220)), (0.96, cring(0.10, 0.290, 0.235))])
    can.skin("glass", "glass_canopy", 26)
    can.plate("sill_r", -0.64, 0.92, 2.55, 3.2, "metal_titanium", h=0.016, gap=0.0)
    can.plate("sill_l", -0.64, 0.92, -3.2, -2.55, "metal_titanium", h=0.016, gap=0.0)
    for z, w in ((-0.36, 0.028), (0.10, 0.028), (0.50, 0.04)):
        can.plate("bow", z - w / 2, z + w / 2, -2.6, 2.6, "metal_titanium", h=0.010, gap=0.0)
    can.plate("fairing", 0.52, 0.94, -2.6, 2.6, "hull_primary", h=0.022)
    can.plate("fairing_stripe", 0.54, 0.92, -0.5, 0.5, "hull_secondary", h=0.030)
    box("beacon", (0, 0.40, 0.70), (0.03, 0.03, 0.09), "glow_red")

    # Spine machinery between the fins: heat exchanger, ducts, an intake over the shoulders.
    box("tray", (0, 0.262, 1.47), (0.24, 0.05, 0.62), "dark_recess")
    for i in range(9):
        box("fin_plate", (0, 0.300, 1.22 + i * 0.062), (0.20, 0.052, 0.018), "metal_titanium", bev=0.004)
    pipe("heat_pipe_r", [(0.075, 0.34, 1.16), (0.075, 0.342, 1.75), (0.09, 0.28, 1.86)], 0.013, "metal_brass")
    pipe("heat_pipe_l", [(-0.075, 0.34, 1.16), (-0.075, 0.342, 1.75), (-0.09, 0.28, 1.86)], 0.013, "metal_brass")

    # Engines.
    ez, ey, ex = 1.98, 0.045, 0.40
    for s in (1, -1):
        side = "R" if s > 0 else "L"

        def ering(w, h, y):
            k = 0.62
            r = [(0, y + h), (k * w, y + h), (w, y + k * h), (w, y - k * h), (k * w, y - h), (0, y - h)]
            return r + [(-x, yy) for x, yy in r[4:0:-1]]
        pod = Surf([(0.02, ering(0.030, 0.075, 0.03)), (0.40, ering(0.100, 0.135, 0.04)), (0.90, ering(0.150, 0.172, 0.05)),
                    (1.45, ering(0.180, 0.190, 0.05)), (1.92, ering(0.165, 0.175, ey))], x=ex, mirror=s < 0)
        pod.skin("pod", "hull_graphite", 20)
        pod.plate("pod_top0", 0.42, 0.88, -1.0, 2.0, "hull_primary", cut=0.07)
        pod.plate("pod_top1", 0.88, 1.12, -1.0, 2.0, "hull_secondary")
        pod.plate("pod_top2", 1.12, 1.44, 0.95, 2.0, "hull_primary")
        pod.plate("pod_out0", 0.62, 1.16, 2.05, 2.95, "hull_primary", cut=0.07)
        pod.plate("pod_out1", 1.16, 1.72, 2.05, 2.95, "metal_titanium", cut=0.07)
        pod.plate("pod_band", 1.72, 1.86, 0, 9.999, "metal_titanium", h=0.018)
        pod.plate("pod_low", 0.5, 1.6, 3.1, 4.6, "hull_graphite", cut=0.1)
        pod.plate("pod_top3", 1.46, 1.71, -1.0, 2.0, "hull_primary", cut=0.05)
        pod.plate("pod_mark", 1.52, 1.56, -0.9, 1.9, "hull_secondary", lift=0.012, h=0.004, gap=0.0)
        text(f"podnum{side}", "01", pod, 1.63, 0.5 if s > 0 else 0.5, 0.09, "decal_dark", font=FONT, h=0.018)
        # Slatted cooler on top of the pod, behind the red band.
        for i in range(6):
            p = pod.at(1.17 + i * 0.046, -0.1)
            box("louvre", (p.x, p.y + 0.012, p.z), (0.17, 0.016, 0.026), "metal_titanium", rot=(math.radians(-24), 0, 0), bev=0.003)
        # Intake mouth.
        mouth = pod.at(0.30, 2.5)
        box("intake", (s * 0.475, 0.055, 0.30), (0.055, 0.15, 0.18), "dark_recess", rot=(0, s * -0.16, 0))
        box("intake_lip", (s * 0.49, 0.137, 0.30), (0.075, 0.014, 0.22), "hull_secondary", rot=(0, s * -0.16, 0))
        box("intake_lip2", (s * 0.49, -0.027, 0.30), (0.075, 0.014, 0.22), "metal_titanium", rot=(0, s * -0.16, 0))
        for i in range(3):
            box("intake_vane", (s * 0.492, 0.015 + i * 0.040, 0.31), (0.055, 0.007, 0.15), "metal_titanium", rot=(0, s * -0.16, 0), bev=0.0)
        # Plumbing in the undercut.
        for k, (r, m) in enumerate([(0.022, "metal_brass"), (0.014, "metal_titanium"), (0.011, "metal_burnt")]):
            d = k * 0.040
            pipe("line", [(s * 0.20, -0.06, -0.62 + d), (s * 0.31, -0.10 - d, -0.38 + d), (s * 0.385, -0.115 - d, -0.05), (s * 0.43, -0.12 - d, 0.55), (s * 0.44, -0.12 - d, 1.25), (s * 0.40, -0.09 - d * 0.6, 1.62), (s * 0.36, 0.0, 1.80)], r, m)
        for z in (0.0, 0.34, 0.68, 1.02):
            box("clamp", (s * 0.425, -0.155, z), (0.05, 0.125, 0.026), "hull_graphite", rot=(0, 0, s * 0.1))
        # The nozzle: collar, twelve petals, a burnt throat, glowing rings, a plug with struts.
        c = (s * ex, ey, 0)
        lathe("collar", c, [(0.120, 1.88), (0.172, 1.90), (0.178, 1.95), (0.168, 1.99), (0.150, 1.99)], "metal_titanium", rims=(1, 2, 3))
        for i in range(12):
            a = 2 * math.pi * (i + 0.5) / 12
            ca, sa = math.cos(a), math.sin(a)
            ta = (-sa, ca)
            vs = []
            for z, r, w, t in ((1.97, 0.166, 0.040, 0.014), (2.13, 0.150, 0.034, 0.010)):
                for rr, ww in ((r, w), (r - t, w)):
                    for q in (-1, 1):
                        vs.append((c[0] + ca * rr + ta[0] * ww * q, c[1] + sa * rr + ta[1] * ww * q, z))
            add("petal", vs, [(0, 1, 5, 4), (3, 2, 6, 7), (0, 4, 6, 2), (1, 3, 7, 5), (4, 5, 7, 6), (0, 2, 3, 1)], "metal_burnt", {4, 5, 6, 7})
        lathe("throat", c, [(0.150, 2.10), (0.135, 2.00), (0.118, 1.86), (0.060, 1.80), (0.0, 1.80)], "dark_recess")
        lathe("glow_ring0", c, [(0.132, 2.035), (0.120, 2.03), (0.120, 2.01), (0.130, 2.00)], "glow_engine")
        lathe("glow_ring1", c, [(0.112, 1.93), (0.096, 1.925), (0.096, 1.90), (0.112, 1.89)], "glow_engine")
        lathe("burner", c, [(0.088, 1.822), (0.030, 1.83)], "glow_engine")
        lathe("plug", c, [(0.044, 1.80), (0.042, 1.93), (0.026, 2.02), (0.0, 2.07)], "metal_burnt", seg=16)
        for i in range(4):
            a = math.pi / 4 + i * math.pi / 2
            box("strut", (c[0] + math.cos(a) * 0.08, c[1] + math.sin(a) * 0.08, 1.95), (0.085, 0.010, 0.05), "metal_titanium", rot=(0, 0, a), bev=0.002)

        # Wing: a swept blade with a lit tip, and the airbrake let into its root.
        w0 = [(s * 0.55, 0.05, 0.86), (s * 1.02, 0.115, 1.66), (s * 1.10, 0.128, 2.02), (s * 0.98, 0.112, 1.98), (s * 0.57, 0.05, 1.72)]
        slab("wing", w0, 0.075, 0.030, "hull_graphite")
        w1 = [(s * 0.585, 0.098, 1.02), (s * 0.90, 0.137, 1.55), (s * 0.90, 0.137, 1.82), (s * 0.60, 0.098, 1.62)]
        slab("wing_skin", w1, 0.022, 0.016, "hull_primary", bev=0.008)
        w2 = [(s * 0.918, 0.139, 1.58), (s * 1.02, 0.143, 1.73), (s * 1.075, 0.146, 1.955), (s * 0.918, 0.139, 1.84)]
        slab("wing_tip", w2, 0.020, 0.014, "hull_secondary", bev=0.008)
        pipe("wing_light", [(s * 1.055, 0.122, 1.78), (s * 1.106, 0.129, 2.01)], 0.011, "glow_red" if s < 0 else "glow_light", seg=6)
        # Canted tail fin.
        f0 = [(s * 0.30, 0.20, 1.20), (s * 0.56, 0.62, 1.94), (s * 0.585, 0.655, 2.14), (s * 0.54, 0.59, 2.12), (s * 0.33, 0.22, 1.88)]
        slab("tail", f0, 0.055, 0.022, "hull_secondary")
        for q in (-1, 1):
            off = Vector((s * 0.030 * q, -0.018 * q, 0))
            f1 = [Vector(p) + off for p in ((s * 0.345, 0.27, 1.40), (s * 0.47, 0.475, 1.76), (s * 0.49, 0.505, 2.00), (s * 0.365, 0.295, 1.84))]
            slab("tail_skin", f1, 0.010, 0.006, "hull_primary", bev=0.006)
        pipe("tail_light", [(s * 0.563, 0.626, 1.95), (s * 0.587, 0.658, 2.13)], 0.011, "glow_red", seg=6)

        # Airbrake: a panel on the shoulder that stands up into the wind.
        g = "Flap" + side
        fx = s * 0.255
        box("flap", (fx, 0.232, 1.03), (0.15, 0.016, 0.30), "hull_secondary", rot=(0, 0, s * -0.33), group=g, bev=0.005)
        box("flap_line", (fx, 0.242, 1.03), (0.10, 0.006, 0.20), "hull_graphite", rot=(0, 0, s * -0.33), group=g, bev=0.002)
        # Hover pads and their rails.
        box("skid", (s * 0.27, -0.205, 0.35), (0.09, 0.05, 1.7), "metal_titanium", taper=(0.4, 0.5))
        box("hover", (s * 0.27, -0.236, 0.40), (0.05, 0.012, 1.35), "glow_light", bev=0.003)

    # Tail block between the engines.
    box("tail_block", (0, 0.05, 1.86), (0.44, 0.22, 0.16), "hull_graphite", bev=0.02)
    for i in range(4):
        box("tail_slat", (0, -0.025 + i * 0.045, 1.945), (0.34, 0.012, 0.03), "metal_titanium", bev=0.003)
    box("tail_bar", (0, 0.165, 1.93), (0.40, 0.022, 0.03), "glow_red", bev=0.004)

    bake_ao()
    prev = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv and len(sys.argv) > sys.argv.index("--") + 1 else ""
    if prev:
        preview(os.path.join(prev, "front.png"), (2.3, 1.7, -3.6), (0, 0, -0.2), 50)
        preview(os.path.join(prev, "rear.png"), (1.3, 1.35, 4.6), (0, 0.05, 0.6), 50)
        for o in [o for o in bpy.context.scene.objects if o.type in ("LIGHT", "CAMERA")]:
            bpy.data.objects.remove(o)
    tris = finish(["hull", "FlapL", "FlapR"], {
        "EngineL": (-ex, ey, 2.12), "EngineR": (ex, ey, 2.12), "Headlight": (0, 0.06, -2.3), "Cockpit": (0, 0.3, 0.0),
        "TipL": (-1.09, 0.13, 2.0), "TipR": (1.09, 0.13, 2.0),
    }, os.path.join(ROOT, "models", "ships", "player.glb"),
        {"FlapL": (-0.255, 0.224, 0.88), "FlapR": (0.255, 0.224, 0.88)})
    print("NEEDLE triangles:", tris)


main()
