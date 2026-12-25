"""Hard-surface modelling helpers for the racers (run inside Blender).

Everything is written in the game's axes: metres, x right, y up, nose along -z. `B()` turns that
into Blender's axes on the way in, and the glTF export turns it back.

A ship is a dark chassis with armour plates floating a centimetre above it, so every panel line
is a real gap. The texture coordinates carry what the hull shader needs (the glTF exporter drops
these vertex colours): UV = plate rim, where paint chips, and baked occlusion; UV2.x = a tone per plate.
"""
import math
import random

import bmesh
import bpy
from mathutils import Vector
from mathutils.bvhtree import BVHTree

rng = random.Random(7)
OBJS = []
HINGES = {}   # moving part: (point on its hinge, a second point along it)

MATS = {   # name: colour, metallic, roughness, emission strength
    "hull_primary": ((0.80, 0.78, 0.72), 0.1, 0.38, 0),
    "hull_secondary": ((0.62, 0.045, 0.03), 0.1, 0.36, 0),
    "hull_graphite": ((0.055, 0.062, 0.075), 0.35, 0.5, 0),
    "metal_titanium": ((0.42, 0.44, 0.47), 0.8, 0.34, 0),
    "metal_burnt": ((0.30, 0.22, 0.20), 0.85, 0.38, 0),
    "metal_brass": ((0.60, 0.36, 0.12), 0.8, 0.35, 0),
    "dark_recess": ((0.012, 0.013, 0.016), 0.2, 0.7, 0),
    "glass_canopy": ((0.012, 0.018, 0.026), 0.2, 0.06, 0),
    "glow_engine": ((0.25, 0.75, 1.0), 0.0, 0.4, 4),
    "glow_light": ((0.2, 0.85, 1.0), 0.0, 0.4, 3),
    "glow_edge": ((0.2, 0.85, 1.0), 0.0, 0.4, 2),   # a wing flap's trailing edge; the game lights it in a turn
    "glow_red": ((1.0, 0.06, 0.03), 0.0, 0.4, 3),
    "decal_dark": ((0.03, 0.03, 0.035), 0.0, 0.55, 0),
    "decal_light": ((0.85, 0.85, 0.82), 0.0, 0.5, 0),
}


def B(p):
    return Vector((p[0], -p[2], p[1]))


def reset(primary=None, secondary=None):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    OBJS.clear()
    HINGES.clear()
    rng.seed(7)
    for name, (col, metal, rough, emit) in MATS.items():
        col = {"hull_primary": primary, "hull_secondary": secondary}.get(name) or col
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        s = m.node_tree.nodes["Principled BSDF"]
        s.inputs["Base Color"].default_value = (*col, 1)
        s.inputs["Metallic"].default_value = metal
        s.inputs["Roughness"].default_value = rough
        if emit:
            s.inputs["Emission Color"].default_value = (*col, 1)
            s.inputs["Emission Strength"].default_value = emit


def add(name, verts, faces, mat, rims=None, smooth=30, group="hull", tone=None):
    """A mesh from game-space points. `rims` marks the vertices on an exposed edge."""
    me = bpy.data.meshes.new(name)
    me.from_pydata([B(v) for v in verts], [], faces)
    me.materials.append(bpy.data.materials[mat])
    bm = bmesh.new()
    bm.from_mesh(me)
    lay = bm.verts.layers.float_color.new("Col")
    tone = rng.random() if tone is None else tone
    bm.verts.ensure_lookup_table()
    for i, v in enumerate(bm.verts):
        v[lay] = (1.0 if rims and i in rims else 0.0, 1.0, tone, 1.0)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
    bmesh.ops.dissolve_degenerate(bm, edges=bm.edges, dist=1e-5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = True
    me.set_sharp_from_angle(angle=math.radians(smooth))
    ob = bpy.data.objects.new(name, me)
    ob["group"] = group
    bpy.context.scene.collection.objects.link(ob)
    OBJS.append(ob)
    return ob


# --- Lofted surfaces -------------------------------------------------------------------

def _cr(a, b, c, d, t):
    return 0.5 * (2 * b + (c - a) * t + (2 * a - 5 * b + 4 * c - d) * t * t + (3 * b - a - 3 * c + d) * t ** 3)


class Surf:
    """A closed hull through cross-sections. Each section is (z, [(x, y), ...]) with the same
    number of points, running round the hull; u is the z coordinate, v the point index."""

    def __init__(self, sections, x=0.0, mirror=False):
        self.s = sections
        self.x = x
        self.m = -1 if mirror else 1
        self.n = len(sections[0][1])

    def at(self, z, v):
        s = self.s
        i = 0
        while i < len(s) - 2 and z > s[i + 1][0]:
            i += 1
        t = (z - s[i][0]) / (s[i + 1][0] - s[i][0])
        t = min(max(t, 0.0), 1.0)
        j = int(math.floor(v))
        f = v - j

        def pt(k, jj):
            return s[min(max(k, 0), len(s) - 1)][1][jj % self.n]
        out = []
        for c in (0, 1):
            a = _cr(*[pt(i + k, j)[c] for k in (-1, 0, 1, 2)], t)
            b = _cr(*[pt(i + k, j + 1)[c] for k in (-1, 0, 1, 2)], t)
            out.append(a + (b - a) * f)
        return Vector((self.m * (self.x + out[0]), out[1], z))

    def normal(self, z, v):
        e = 0.01
        lo, hi = self.s[0][0], self.s[-1][0]
        du = self.at(min(z + e, hi), v) - self.at(max(z - e, lo), v)
        dv = self.at(z, v + 0.04) - self.at(z, v - 0.04)
        n = du.cross(dv)
        if n.length < 1e-9:
            return Vector((0, 1, 0))
        n.normalize()
        c = Vector((self.m * self.x, sum(p[1] for p in self.s[0][1]) / self.n, z))
        mid = self.at(z, 0) + self.at(z, self.n / 2)
        c.y = mid.y / 2
        return n if n.dot(self.at(z, v) - c) > 0 else -n

    def skin(self, name, mat, nz=24, shrink=0.0, group="hull"):
        z0, z1 = self.s[0][0], self.s[-1][0]
        verts, faces = [], []
        for i in range(nz + 1):
            z = z0 + (z1 - z0) * i / nz
            for j in range(self.n):
                p = self.at(z, j)
                verts.append(p - self.normal(z, j + 0.001) * shrink if shrink else p)
        for i in range(nz):
            for j in range(self.n):
                a, b = i * self.n + j, i * self.n + (j + 1) % self.n
                faces.append((a, b, b + self.n, a + self.n))
        faces.append(tuple(range(self.n)))
        faces.append(tuple(nz * self.n + j for j in range(self.n)))
        return add(name, verts, faces, mat, smooth=28, group=group)

    def plate(self, name, z0, z1, v0, v1, mat, h=0.014, gap=0.006, v0b=None, v1b=None, cut=0.0, group="hull", lift=0.0):
        """An armour plate over z0..z1, v0..v1. v0b/v1b give the bounds at the z1 end, for
        diagonals; `cut` clips the corners (metres along z)."""
        v0b = v0 if v0b is None else v0b
        v1b = v1 if v1b is None else v1b
        z0 += gap
        z1 -= gap
        nz = max(2, int((z1 - z0) / 0.1))
        zs = [z0 + (z1 - z0) * i / nz for i in range(nz + 1)]
        if cut:
            zs = sorted(set(zs + [z0 + cut, z1 - cut]))
        knots = sorted({k for k in range(int(math.floor(min(v0, v0b))), int(math.ceil(max(v1, v1b))) + 1)})
        lo_v, hi_v = min(v0, v0b), max(v1, v1b)
        ks = [0.0] + [(k - lo_v) / (hi_v - lo_v) for k in knots if lo_v + 0.02 < k < hi_v - 0.02] + [1.0]
        rows = []
        for z in zs:
            t = (z - z0) / (z1 - z0)
            a, b = v0 + (v0b - v0) * t, v1 + (v1b - v1) * t
            if cut:
                c = max(0.0, 1 - (z - z0) / cut, 1 - (z1 - z) / cut)
                a, b = a + (b - a) * 0.28 * c, b - (b - a) * 0.28 * c
            width = max((self.at(z, b) - self.at(z, a)).length, 1e-4)
            gv = min(gap / width, 0.3) * (b - a)
            rows.append([a + gv + (b - a - 2 * gv) * k for k in ks])
        bev = min(0.006, h * 0.5)
        verts, rims, faces = [], set(), []
        nv = len(ks)
        # Three layers: the foot on the chassis, the shoulder, and the bevelled top.
        for layer in range(3):
            for i, z in enumerate(zs):
                for j, v in enumerate(rows[i]):
                    zz = z
                    if layer == 2:
                        zz = z + (bev if i == 0 else -bev if i == len(zs) - 1 else 0)
                        w = max((self.at(z, rows[i][-1]) - self.at(z, rows[i][0])).length, 1e-4)
                        dv = min(bev / w, 0.3) * (rows[i][-1] - rows[i][0])
                        v = v + (dv if j == 0 else -dv if j == nv - 1 else 0)
                    d = lift + (-0.012 if layer == 0 else h - bev if layer == 1 else h)
                    if layer != 2 and (i in (0, len(zs) - 1) or j in (0, nv - 1)):
                        rims.add(len(verts)) if layer == 1 else None
                    verts.append(self.at(zz, v) + self.normal(zz, v) * d)
        m = len(zs) * nv
        ring = [(i, 0) for i in range(len(zs))] + [(len(zs) - 1, j) for j in range(1, nv)] \
            + [(i, nv - 1) for i in range(len(zs) - 2, -1, -1)] + [(0, j) for j in range(nv - 2, 0, -1)]
        for i in range(len(zs) - 1):
            for j in range(nv - 1):
                a = 2 * m + i * nv + j
                faces.append((a, a + 1, a + nv + 1, a + nv))
        for k in range(len(ring)):
            (i0, j0), (i1, j1) = ring[k], ring[(k + 1) % len(ring)]
            for layer in (0, 1):
                a, b = layer * m + i0 * nv + j0, layer * m + i1 * nv + j1
                faces.append((a, b, b + m, a + m))
        return add(name, verts, faces, mat, rims, smooth=24, group=group)


# --- Parts -----------------------------------------------------------------------------

def box(name, c, s, mat, rot=(0, 0, 0), bev=0.006, group="hull", taper=(1, 1)):
    from mathutils import Euler
    e = Euler(rot).to_matrix()
    b = min(bev, min(s) * 0.4)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector((v.co.x * s[0] * (taper[0] if v.co.z < 0 else 1), v.co.y * s[1] * (taper[1] if v.co.z < 0 else 1), v.co.z * s[2]))
    if b > 0:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=b, segments=1, affect="EDGES")
    bm.verts.index_update()
    vs = [e @ v.co + Vector(c) for v in bm.verts]
    fs = [tuple(v.index for v in f.verts) for f in bm.faces]
    bm.free()
    return add(name, vs, fs, mat, set(range(len(vs))) if b else None, smooth=20, group=group)


def slab(name, pts, t0, t1, mat, bev=0.012, group="hull"):
    """A flat polygon given as 3D points, thickened by t0/t1 at each point's own share: fins."""
    pts = [Vector(p) for p in pts]
    n = (pts[1] - pts[0]).cross(pts[2] - pts[0]).normalized()
    c = sum(pts, Vector()) / len(pts)
    th = [t0 + (t1 - t0) * i / 1 for i in (0, 1)]
    k = len(pts)
    verts, rims = [], set()
    zs = [p for p in pts]
    far = max((p - pts[0]).length for p in pts)
    for side, inset in ((-1, 0), (-1, bev), (1, bev), (1, 0)):
        for p in zs:
            t = th[0] + (th[1] - th[0]) * (p - pts[0]).length / far
            q = p + (c - p).normalized() * inset * 1.6
            verts.append(q + n * side * (t * 0.5 if inset else t * 0.12))
            if not inset:
                rims.add(len(verts) - 1)
    faces = [tuple(range(k, 2 * k)), tuple(range(2 * k, 3 * k))]
    for a, b in ((0, 1), (3, 2), (0, 3)):
        for i in range(k):
            j = (i + 1) % k
            faces.append((a * k + i, a * k + j, b * k + j, b * k + i))
    return add(name, verts, faces, mat, rims, smooth=15, group=group)


def lathe(name, c, prof, mat, seg=28, group="hull", squash=1.0, rims=()):
    """Turn a profile of (radius, z) about the z axis through c."""
    verts, faces, rim = [], [], set()
    for i, (r, z) in enumerate(prof):
        for j in range(seg):
            a = 2 * math.pi * j / seg
            if i in rims:
                rim.add(len(verts))
            verts.append((c[0] + r * math.cos(a), c[1] + r * math.sin(a) * squash, c[2] + z))
    for i in range(len(prof) - 1):
        for j in range(seg):
            a, b = i * seg + j, i * seg + (j + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    ob = add(name, verts, faces, mat, rim, smooth=35, group=group)
    return ob


def pipe(name, pts, r, mat, seg=8, group="hull"):
    pts = [Vector(p) for p in pts]
    verts, faces = [], []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.cross(Vector((0, 1, 0.01))).normalized()
        b = d.cross(a)
        for j in range(seg):
            t = 2 * math.pi * j / seg
            verts.append(p + (a * math.cos(t) + b * math.sin(t)) * r)
    for i in range(len(pts) - 1):
        for j in range(seg):
            a, b = i * seg + j, i * seg + (j + 1) % seg
            faces.append((a, b, b + seg, a + seg))
    faces += [tuple(range(seg)), tuple((len(pts) - 1) * seg + j for j in range(seg))]
    return add(name, verts, faces, mat, smooth=60, group=group)


def surface(group, pts, t0, t1, mat, hinge=None, skin=None, light=None):
    """A control surface that the game swings: `pts` are front root, front tip, rear tip, rear
    root. It hinges on its front edge, or on `hinge` (root point, tip point). `skin` lays a panel
    on both faces, `light` runs a lit strip along the trailing edge."""
    pts = [Vector(p) for p in pts]
    a, b, c, d = pts
    slab("surface", pts, t0, t1, mat, bev=0.008, group=group)
    if skin:
        mid = sum(pts, Vector()) / 4
        slab("surface_skin", [mid + (p - mid) * 0.70 for p in pts], t0 + 0.008, t1 + 0.012, skin, bev=0.005, group=group)
    pipe("knuckle", [a.lerp(b, 0.04), a.lerp(b, 0.96)], t0 * 0.42, "metal_titanium", seg=8, group=group)
    if light:
        pipe("edge_light", [d.lerp(c, 0.06), d.lerp(c, 0.94)], 0.017, light, seg=6, group=group)
    h = hinge or (a, b)
    HINGES[group] = (tuple(h[0]), tuple(h[1]))


def nozzle(x, y, z, k=1.0, squash=1.0, group="hull"):
    """An engine from its collar (at z) aft: twelve petals, a burnt throat, glowing rings, and a
    plug on struts. `k` scales it (1 = 0.17 m radius), `squash` flattens it. With a `group` of its
    own everything behind the collar swivels."""
    c = (x, y, z - 1.86 * k)
    if group != "hull":
        HINGES[group] = ((x, y, z + 0.06 * k), (x, y + 0.3, z + 0.06 * k))

    def turn(name, prof, mat, **kw):
        kw.setdefault("group", group)
        lathe(name, c, [(r * k, zz * k) for r, zz in prof], mat, squash=squash, **kw)
    turn("collar", [(0.120, 1.88), (0.172, 1.90), (0.178, 1.95), (0.168, 1.99), (0.150, 1.99)], "metal_titanium", rims=(1, 2, 3), group="hull")
    for i in range(12):
        a = 2 * math.pi * (i + 0.5) / 12
        ca, sa = math.cos(a), math.sin(a)
        vs = []
        for zz, r, w, t in ((1.97, 0.166, 0.040, 0.014), (2.13, 0.150, 0.034, 0.010)):
            for rr, ww in ((r, w), (r - t, w)):
                for q in (-1, 1):
                    vs.append((c[0] + (ca * rr - sa * ww * q) * k, c[1] + (sa * rr + ca * ww * q) * k * squash, c[2] + zz * k))
        add("petal", vs, [(0, 1, 5, 4), (3, 2, 6, 7), (0, 4, 6, 2), (1, 3, 7, 5), (4, 5, 7, 6), (0, 2, 3, 1)], "metal_burnt", {4, 5, 6, 7}, group=group)
    turn("throat", [(0.150, 2.10), (0.135, 2.00), (0.118, 1.86), (0.060, 1.80), (0.0, 1.80)], "dark_recess")
    turn("glow_ring0", [(0.132, 2.035), (0.120, 2.03), (0.120, 2.01), (0.130, 2.00)], "glow_engine")
    turn("glow_ring1", [(0.112, 1.93), (0.096, 1.925), (0.096, 1.90), (0.112, 1.89)], "glow_engine")
    turn("burner", [(0.088, 1.822), (0.030, 1.83)], "glow_engine")
    turn("plug", [(0.044, 1.80), (0.042, 1.93), (0.026, 2.02), (0.0, 2.07)], "metal_burnt", seg=16)
    for i in range(4):
        a = math.pi / 4 + i * math.pi / 2
        box("strut", (c[0] + math.cos(a) * 0.08 * k, c[1] + math.sin(a) * 0.08 * k * squash, c[2] + 1.95 * k), (0.085 * k, 0.010, 0.05 * k),
            "metal_titanium", rot=(0, 0, math.atan2(math.sin(a) * squash, math.cos(a))), bev=0.002, group=group)


def canopy(z, y, length, w, h, trim="hull_primary", stripe="hull_secondary"):
    """A glass teardrop in a titanium frame, nose at z, with a fairing in the ship's paint."""
    def ring(ww, top, base):
        r = [(0, top), (0.42 * ww, base + (top - base) * 0.9), (0.82 * ww, base + (top - base) * 0.52), (ww, base), (0.6 * ww, base - 0.10), (0, base - 0.10)]
        return r + [(-x, yy) for x, yy in r[4:0:-1]]
    rows = [(0.0, 0.18, 0.06), (0.15, 0.67, 0.48), (0.36, 0.95, 0.90), (0.58, 1.0, 1.0), (0.79, 0.86, 0.80), (1.0, 0.47, 0.30)]
    can = Surf([(z + f * length, ring(w * a, y + h * b, y + 0.03 * f)) for f, a, b in rows])

    def at(f):
        return z + f * length
    can.skin("glass", "glass_canopy", 26)
    can.plate("sill_r", at(0.01), at(0.97), 2.55, 3.2, "metal_titanium", h=0.016, gap=0.0)
    can.plate("sill_l", at(0.01), at(0.97), -3.2, -2.55, "metal_titanium", h=0.016, gap=0.0)
    for f, bw in ((0.19, 0.028), (0.47, 0.028), (0.71, 0.04)):
        can.plate("bow", at(f) - bw / 2, at(f) + bw / 2, -2.6, 2.6, "metal_titanium", h=0.010, gap=0.0)
    can.plate("fairing", at(0.73), at(0.99), -2.6, 2.6, trim, h=0.022)
    can.plate("fairing_stripe", at(0.74), at(0.98), -0.5, 0.5, stripe, h=0.030)
    p = can.at(at(0.84), 0)
    box("beacon", (0, p.y + 0.03, p.z), (0.03, 0.03, 0.09), "glow_red")


def oct_ring(w, h, y, k=0.62):
    """Ten points round a chamfered box: 0 top, 1 top edge, 2 shoulder, 3 lower side, 4 bottom edge, 5 bottom."""
    r = [(0, y + h), (k * w, y + h), (w, y + k * h), (w, y - k * h), (k * w, y - h), (0, y - h)]
    return r + [(-x, yy) for x, yy in r[4:0:-1]]


def louvres(surf, z, v, n, w, mat="metal_titanium", pitch=0.046):
    for i in range(n):
        p = surf.at(z + i * pitch, v)
        box("louvre", (p.x, p.y + 0.014, p.z), (w, 0.016, 0.026), mat, rot=(math.radians(-24), 0, 0), bev=0.003)


def airbrake(side, x, y, z, w=0.16, length=0.30, tilt=0.0, mat="hull_secondary"):
    """A hinged panel; returns the hinge for `finish(origins=...)`."""
    g = "Flap" + side
    box("flap", (x, y, z), (w, 0.016, length), mat, rot=(0, 0, tilt), group=g, bev=0.005)
    box("flap_line", (x, y + 0.010, z), (w * 0.66, 0.006, length * 0.66), "hull_graphite", rot=(0, 0, tilt), group=g, bev=0.002)
    return g, (x, y - 0.008, z - length / 2)


def text(name, body, surf, z, v, size, mat, turn=0.0, font=None, h=0.017, flip=False):
    """Stencilled lettering wrapped onto a surface; reads from behind the ship."""
    cu = bpy.data.curves.new(name, "FONT")
    cu.body = body
    cu.size = size
    cu.align_x = "CENTER"
    cu.align_y = "CENTER"
    cu.resolution_u = 2
    if font:
        cu.font = bpy.data.fonts.load(font)
    ob = bpy.data.objects.new(name, cu)
    bpy.context.scene.collection.objects.link(ob)
    me = bpy.data.meshes.new_from_object(ob.evaluated_get(bpy.context.evaluated_depsgraph_get()))
    bpy.data.objects.remove(ob)
    o, n = surf.at(z, v), surf.normal(z, v)
    right = (surf.at(z, v + 0.1) - surf.at(z, v - 0.1)).normalized()
    if right.x < 0:
        right = -right
    fwd = n.cross(right).normalized()
    if fwd.z > 0:
        fwd = -fwd
    ct, st = math.cos(turn), math.sin(turn)
    r2, f2 = right * ct + fwd * st, fwd * ct - right * st
    verts = [o + n * h + r2 * p.co.x + f2 * p.co.y for p in me.vertices]
    faces = [tuple(p.vertices) for p in me.polygons]
    ob = add(name, verts, faces, mat, smooth=60)
    # Flat lettering has no inside: point it away from the hull.
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    want = B(n)
    for f in bm.faces:
        f.normal_update()
        if f.normal.dot(want) < 0:
            f.normal_flip()
    bm.to_mesh(ob.data)
    bm.free()
    return ob


def bake_ao(samples=40, reach=0.55):
    """Ambient occlusion per vertex, from rays against the whole ship."""
    verts, polys = [], []
    for ob in OBJS:
        off = len(verts)
        verts += [ob.matrix_world @ v.co for v in ob.data.vertices]
        polys += [tuple(off + i for i in p.vertices) for p in ob.data.polygons]
    tree = BVHTree.FromPolygons(verts, polys)
    dirs = []
    for i in range(samples):
        z = 1 - (i + 0.5) / samples
        r = math.sqrt(1 - z * z)
        a = i * 2.399963
        dirs.append(Vector((r * math.cos(a), r * math.sin(a), z)))
    for ob in OBJS:
        me = ob.data
        col = me.color_attributes["Col"].data
        for i, v in enumerate(me.vertices):
            n = v.normal
            q = Vector((0, 0, 1)).rotation_difference(n)
            p = v.co + n * 0.004
            occ = 0.0
            for d in dirs:
                hit = tree.ray_cast(p, q @ d, reach)
                if hit[0] is not None:
                    occ += 1 - hit[3] / reach
            c = col[i].color
            col[i].color = (c[0], max(0.0, 1 - occ / samples * 1.25), c[2], 1)


def finish(groups, empties, path, origins=None):
    """Join by group and export. Returns the triangle count. Moving groups get their own origin,
    and those in HINGES an empty, <group>Axis, further along the hinge."""
    origins = {**(origins or {}), **{g: h[0] for g, h in HINGES.items()}}
    groups = groups + sorted(HINGES)
    empties = {**empties, **{g + "Axis": h[1] for g, h in HINGES.items()}}
    tris = 0
    by_group = {g: [o for o in OBJS if o["group"] == g] for g in groups}   # joining frees the parts
    for g, obs in by_group.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in obs:
            o.select_set(True)
        bpy.context.view_layer.objects.active = obs[0]
        bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        ob.name = g
        ob.data.name = g
        me = ob.data
        col = [tuple(c.color) for c in me.color_attributes["Col"].data]
        uv, uv2 = me.uv_layers.new(name="UVMap"), me.uv_layers.new(name="UV2")
        for loop in me.loops:
            c = col[loop.vertex_index]
            uv.data[loop.index].uv = (c[0], 1 - c[1])   # the export flips v
            uv2.data[loop.index].uv = (c[2], 0)
        me.color_attributes.remove(me.color_attributes["Col"])
        if g in origins:
            at = B(origins[g])
            for v in ob.data.vertices:
                v.co -= at
            ob.location = at
        ob.data.calc_loop_triangles()
        tris += len(ob.data.loop_triangles)
    for name, p in empties.items():
        e = bpy.data.objects.new(name, None)
        e.location = B(p[:3])
        if len(p) > 3:   # an engine's size, read by the game for its flame
            e.scale = (p[3],) * 3
        bpy.context.scene.collection.objects.link(e)
    bpy.ops.object.select_all(action="DESELECT")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
                              export_materials="EXPORT")
    return tris


def preview(path, cam, look, lens=50, size=(1400, 800)):
    """A quick studio render, for checking shapes without the game."""
    sc = bpy.context.scene
    sc.render.engine = "BLENDER_EEVEE_NEXT" if "BLENDER_EEVEE_NEXT" in {e.identifier for e in bpy.types.RenderSettings.bl_rna.properties["engine"].enum_items} else "BLENDER_EEVEE"
    sc.render.resolution_x, sc.render.resolution_y = size
    if sc.world is None:
        sc.world = bpy.data.worlds.new("w")
        sc.world.use_nodes = True
        bg = sc.world.node_tree.nodes.get("Background") or sc.world.node_tree.nodes.new("ShaderNodeBackground")
        bg.inputs[0].default_value = (0.30, 0.32, 0.36, 1)
        for loc, e, sz in (((4, 3, 6), 500, 4), ((-5, -4, 4), 300, 3), ((0, -7, 2), 150, 2)):
            la = bpy.data.lights.new("a", "AREA")
            la.energy, la.size = e, sz
            lo = bpy.data.objects.new("a", la)
            lo.location = loc
            lo.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
            sc.collection.objects.link(lo)
    c = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    c.data.lens = lens
    c.location = B(cam)
    c.rotation_euler = (B(look) - B(cam)).to_track_quat("-Z", "Y").to_euler()
    sc.collection.objects.link(c)
    sc.camera = c
    sc.render.filepath = path
    bpy.ops.render.render(write_still=True)
