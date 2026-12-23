class_name Trackside
extends Node3D

## What stands right beside the road, on every circuit: a deck with a light line under the road
## and piers holding it up, pipe runs along the walls, footbridges with people on them, gantries
## with signs, holograms turning over the track, and terraces of spectators.
##
## Nothing here collides, so nothing may reach into the space ships fly through: everything is
## placed against `_free`, and tools/check_trackside.gd checks every vertex of the result.
## On a landscape circuit only the city zones are dressed (Scenery and Landscape do the
## rest, start stands and road supports included).

const CELL := 24.0
const CLEAR := 12.6          ## headroom kept above the road: ships, jumps and the camera
const PALETTE: Array[Color] = [
	Color(1.0, 0.2, 0.6), Color(0.2, 0.9, 1.0), Color(1.0, 0.5, 0.1), Color(0.3, 1.0, 0.45), Color(0.7, 0.3, 1.0),
]

var track: TrackBuilder
var land: Landscape
var ground_y := 0.0
var counts := {}

var _rng := RandomNumberGenerator.new()
var _cells := {}                    # Vector2i -> PackedInt32Array of frame indices
var _boxes: Array[Transform3D] = []  # dark structure, all in one MultiMesh of unit boxes
var _box_tints: Array[Color] = []
var _lamps: Array[Transform3D] = []  # the same, glowing
var _lamp_colors: Array[Color] = []
var _signs: Array[Transform3D] = []
var _sign_colors: Array[Color] = []
var overhead: Array[int] = []         # frame of each, for tools
var terraces: Array[Vector2i] = []
var _taken: Array[Vector2i] = []     # frame ranges with something overhead or a terrace
var _holograms: Array[Node3D] = []
var _night := 1.0
var _structure: ShaderMaterial
var _crowd: ShaderMaterial


func build(p_track: TrackBuilder, env: Dictionary, p_ground_y: float, p_land: Landscape = null) -> void:
	track = p_track
	land = p_land
	ground_y = p_ground_y
	_night = clampf(env.get("window_lit", 1.0), 0.0, 1.0)
	_rng.seed = 90210 + track.frames.size()
	_index()
	_make_materials()
	_add_deck()
	if land == null:
		_add_piers()
	_add_overhead()
	_add_terraces()
	_add_pipes()
	_commit()


func _process(delta: float) -> void:
	for h in _holograms:
		h.rotate_object_local(Vector3.UP, delta * 0.5)


# --- Where things may go ----------------------------------------------------------------

func _index() -> void:
	for i in track.frames.size():
		var o := track.frames[i].origin
		var c := Vector2i(floori(o.x / CELL), floori(o.z / CELL))
		if not _cells.has(c):
			_cells[c] = PackedInt32Array()
		_cells[c].append(i)


## True if a ball of radius `r` at `p` stays out of the flying space of every part of the lap.
## `below` is how far under a road still counts (a pier must not come up through a lower road,
## but its own road sits on top of it).
func _free(p: Vector3, r: float, below := 1.0) -> bool:
	var half := track.track_width * 0.5
	var reach := ceili((half + r + 2.0) / CELL)
	var c := Vector2i(floori(p.x / CELL), floori(p.z / CELL))
	for dx in range(-reach, reach + 1):
		for dz in range(-reach, reach + 1):
			for i in _cells.get(c + Vector2i(dx, dz), PackedInt32Array()):
				var f := track.frames[i]
				var d := p - f.origin
				var z := d.dot(f.basis.z)
				if absf(z) > r + track.step:
					continue
				var y := d.dot(f.basis.y)
				if absf(d.dot(f.basis.x)) < half + 0.3 + r and y > -below - r and y < CLEAR + r - 0.6:
					return false
	return true


func _free_line(a: Vector3, b: Vector3, r: float) -> bool:
	var steps := maxi(ceili(a.distance_to(b) / maxf(r, 1.0)), 1)
	for k in steps + 1:
		if not _free(a.lerp(b, float(k) / steps), r):
			return false
	return true


func _wrap(i: int) -> int:
	return posmod(i, track.frames.size())


func _dressed(i: int) -> bool:
	if track.in_gap(i) or track.in_tunnel(i):
		return false
	return land == null or land.zone_kind(_wrap(i)) == "city"


func _near_relief(i: int, margin: int) -> bool:
	for r in track.relief_placed:
		if i > int(r[1]) - margin and i < int(r[2]) + margin:
			return true
	return false


## Free of tunnels, jumps, other structures; `span` frames either side.
func _open_stretch(i: int, span: int) -> bool:
	for k in range(-span, span + 1, 3):
		if not _dressed(i + k):
			return false
	var w := _wrap(i)
	for t in _taken:
		if w + span >= t.x and w - span <= t.y:
			return false
	return true


## Level axes of a frame: right, up, back, at the road's centre.
func _level(i: int) -> Transform3D:
	var f := track.frames[_wrap(i)]
	var right := Vector3(f.basis.x.x, 0.0, f.basis.x.z).normalized()
	return Transform3D(Basis(right, Vector3.UP, right.cross(Vector3.UP)), f.origin)


func _ground_at(p: Vector3) -> float:
	return land.height_at(p.x, p.z) if land else ground_y


# --- Parts ------------------------------------------------------------------------------

func _box(at: Transform3D, centre: Vector3, size: Vector3, tint := 1.0) -> void:
	_boxes.append(at * Transform3D(Basis.from_scale(size), centre))
	_box_tints.append(Color(tint, tint, tint))


func _lamp(at: Transform3D, centre: Vector3, size: Vector3, color: Color) -> void:
	_lamps.append(at * Transform3D(Basis.from_scale(size), centre))
	_lamp_colors.append(color)


## A box beam between two points, `up` choosing its roll.
func _beam(a: Vector3, b: Vector3, w: float, h: float, tint := 1.0, up := Vector3.UP) -> void:
	var d := b - a
	if d.length() < 0.01:
		return
	if absf(d.normalized().dot(up)) > 0.98:
		up = Vector3.RIGHT
	_boxes.append(Transform3D(Basis.looking_at(d, up) * Basis.from_scale(Vector3(w, h, d.length())), (a + b) * 0.5))
	_box_tints.append(Color(tint, tint, tint))


func _sign(at: Transform3D, centre: Vector3, size: Vector2, color: Color, turned := false) -> void:
	var b := Basis(Vector3.UP, PI if turned else 0.0) * Basis.from_scale(Vector3(size.x, size.y, 1.0))
	_signs.append(at * Transform3D(b, centre))
	color.a = _seed_for((_signs.size() * 2 + track.frames.size()) % 5)
	_sign_colors.append(color)


## A sign's design comes from its seed by a hash in the shader; this finds a seed for design
## `kind`, so the few signs over the road are all different.
func _seed_for(kind: int) -> float:
	for t in 200:
		var s := float(_rng.randi_range(1, 249))
		var x := fposmod(s * 123.34, 1.0)
		var y := fposmod(3.0 * 456.21, 1.0)
		var d := x * (x + 45.32) + y * (y + 45.32)
		if int(fposmod((x + d) * (y + d), 1.0) * 5.0) == kind:
			return (s + 0.5) / 251.0
	return 0.5


## Headroom over a banked road is measured from its high side.
func _lift(i: int) -> float:
	return absf(track.frames[_wrap(i)].basis.x.y) * (track.track_width * 0.5 + 1.0)


func _pick() -> Color:
	return PALETTE[_rng.randi_range(0, PALETTE.size() - 1)]


func _make_materials() -> void:
	_structure = ShaderMaterial.new()
	_structure.shader = load("res://shaders/structure.gdshader")
	_structure.set_shader_parameter("paint", Color(0.24, 0.26, 0.32) if _night > 0.3 else Color(0.46, 0.48, 0.52))
	_structure.set_shader_parameter("neon", track.neon_color)
	_structure.set_shader_parameter("spill", 0.55 * _night)
	_crowd = ShaderMaterial.new()
	_crowd.shader = load("res://shaders/crowd.gdshader")
	_crowd.set_shader_parameter("sticks", _night)
	_crowd.set_shader_parameter("own_light", 0.16 * _night)
	_crowd.set_shader_parameter("team", track.neon_color)
	if _night > 0.3:
		_crowd.set_shader_parameter("seat", Color(0.10, 0.10, 0.14))
	_crowd.set_shader_parameter("standing", true)


# --- Under the road ---------------------------------------------------------------------

## A box girder under the whole lap with a light line down each side: the road is a sheet, and
## where the lap comes round again you see it from beside and below.
func _add_deck() -> void:
	var n := track.frames.size()
	var half := track.track_width * 0.5
	var profile := [Vector2(-half - 0.45, 0.0), Vector2(-half - 0.45, -0.7), Vector2(-half * 0.55, -1.9),
		Vector2(half * 0.55, -1.9), Vector2(half + 0.45, -0.7), Vector2(half + 0.45, 0.0)]
	var chunk := 60
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = track.neon_color * lerpf(0.7, 1.8, _night)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	for from in range(0, n, chunk):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var lit := SurfaceTool.new()
		lit.begin(Mesh.PRIMITIVE_TRIANGLES)
		var any := false
		for i in range(from, mini(from + chunk, n)):
			if track.in_gap(i):
				continue
			any = true
			var f0 := track.frames[i]
			var f1 := track.frames[(i + 1) % n]
			for k in profile.size() - 1:
				var a: Vector2 = profile[k]
				var b: Vector2 = profile[k + 1]
				var shade := 0.7 if (i / 4) % 2 == 0 else 0.95   # plates
				_quad(st, _at(f0, a), _at(f0, b), _at(f1, b), _at(f1, a), Color(shade, shade, shade))
			for s in [-1.0, 1.0]:
				var x: float = s * (half + 0.48)
				_quad(lit, _at(f0, Vector2(x, -0.42)), _at(f0, Vector2(x, -0.60)), _at(f1, Vector2(x, -0.60)), _at(f1, Vector2(x, -0.42)))
		if any:
			_mesh("Deck", st.commit(), _structure)
			_mesh("DeckLight", lit.commit(), glow, false)


static func _at(f: Transform3D, p: Vector2) -> Vector3:
	return f.origin + f.basis.x * p.x + f.basis.y * p.y


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, color := Color.WHITE, uv := Rect2(0, 0, 1, 1)) -> void:
	var normal := (b - a).cross(d - a).normalized()
	var uvs := [uv.position, Vector2(uv.position.x, uv.end.y), uv.end, Vector2(uv.end.x, uv.position.y)]
	var pts := [a, b, c, d]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_normal(normal)
		st.set_color(color)
		st.set_uv(uvs[k])
		st.add_vertex(pts[k])


func _mesh(label: String, mesh: Mesh, material: Material, shadows := true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = material
	mi.set_meta("label", label)
	if not shadows:
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## A pier every 64 m, down to the city floor, unless it would stand in a road below.
func _add_piers() -> void:
	var half := track.track_width * 0.5
	var placed := 0
	for i in range(16, track.frames.size(), 32):
		if track.in_gap(i):
			continue
		var at := _level(i)
		var top := at.origin + Vector3.DOWN * 2.4
		var foot := Vector3(top.x, _ground_at(top), top.z)
		if top.y - foot.y < 3.0 or not _free_line(top + Vector3.DOWN * 3.5, foot, 2.0):
			continue
		var h := top.y - foot.y
		_box(at, Vector3(0, -2.4 - h * 0.5, 0), Vector3(2.6, h, 1.9), 0.75)
		_box(track.frames[i], Vector3(0, -2.5, 0), Vector3(half * 1.05, 1.2, 2.3), 0.85)   # the head tilts with the road
		for s in [-1.0, 1.0]:
			_lamp(at, Vector3(s * 1.33, -2.4 - minf(h * 0.5, 9.0), 0), Vector3(0.08, minf(h * 0.8, 14.0), 0.22), track.neon_color * 0.8)
		placed += 1
	counts["piers"] = placed


# --- Over the road ----------------------------------------------------------------------

func _add_overhead() -> void:
	var n := track.frames.size()
	var wanted := maxi(roundi(n * track.step / 330.0), 4)
	var kinds := ["bridge", "sign", "hologram", "bridge", "pipes", "sign"]
	var k := 0
	for w in wanted:
		var base := int((w + 0.55) * n / wanted)
		# The nearest spot to where it's wanted that is level, open and has clear air.
		for t in int(n / wanted / 6.0):
			var i := _wrap(base + (t + 1) / 2 * (6 if t % 2 == 0 else -6))
			if i < 60 or i > n - 45 or not _open_stretch(i, 9) or _near_relief(i, 25):
				continue
			if absf(track.frames[i].basis.x.y) > 0.2:
				continue
			if not _overhead_fits(i):
				continue
			var kind: String = kinds[k % kinds.size()]
			k += 1
			_taken.append(Vector2i(i - 12, i + 12))
			overhead.append(i)
			match kind:
				"bridge": _footbridge(i)
				"sign": _sign_gantry(i, false)
				"hologram": _sign_gantry(i, true)
				"pipes": _pipe_bridge(i)
			counts[kind] = counts.get(kind, 0) + 1
			break


func _overhead_fits(i: int) -> bool:
	var at := _level(i)
	var arm := track.track_width * 0.5 + 5.0
	for x in range(-1, 2):
		for y in [18.0, 25.0, 32.0]:
			if not _free(at * Vector3(x * arm * 0.8, y, 0), 4.0):
				return false
	for s in [-1.0, 1.0]:
		if not _free_line(at * Vector3(s * arm, 14.0, 0), at * Vector3(s * arm, -4.0, 0), 1.6):
			return false
	return true


## The two towers something overhead stands on. Returns their distance from the centre.
func _towers(at: Transform3D, top: float, depth: float) -> float:
	var x := track.track_width * 0.5 + 3.4
	for s in [-1.0, 1.0]:
		var foot := at * Vector3(s * x, 0, 0)
		var bottom := maxf(_ground_at(foot) - at.origin.y, -90.0)
		if not _free_line(at * Vector3(s * x, -4.0, 0), at * Vector3(s * x, bottom, 0), 1.6):
			bottom = -5.0    # another road runs below: hang from the deck instead
			_box(at, Vector3(s * (x - 1.6), -1.2, 0), Vector3(4.4, 0.9, depth), 0.8)
		for z in [-1.0, 1.0]:
			_box(at, Vector3(s * x, (top + bottom) * 0.5, z * depth * 0.42), Vector3(0.7, top - bottom, 0.5))
		# Cross-bracing between the two legs, and a light up the face the ships see.
		var y := -2.0
		while y < top - 3.0:
			_beam(at * Vector3(s * x, y, -depth * 0.42), at * Vector3(s * x, y + 3.4, depth * 0.42), 0.22, 0.22, 0.8, at.basis.x)
			_box(at, Vector3(s * x, y, 0), Vector3(0.5, 0.25, depth * 0.84), 0.9)
			y += 3.4
		_lamp(at, Vector3(s * (x - 0.38), top * 0.5 + 1.0, depth * 0.42), Vector3(0.08, top - 3.0, 0.16), track.neon_color)
		_lamp(at, Vector3(s * x, top + 0.5, 0), Vector3(0.3, 0.3, 0.3), Color(1.0, 0.1, 0.08) * 1.6)
	return x


## People on a trussed footbridge, watching the race go under them.
func _footbridge(i: int) -> void:
	var at := _level(i)
	var deck := 13.4 + _lift(i)
	var x := _towers(at, deck + 4.2, 4.4)
	var span := x * 2.0 + 3.0
	_box(at, Vector3(0, deck, 0), Vector3(span, 0.5, 4.2))
	for z in [-2.05, 2.05]:
		_box(at, Vector3(0, deck + 1.35, z), Vector3(span, 0.10, 0.10), 1.6)
		_box(at, Vector3(0, deck + 4.0, z), Vector3(span, 0.30, 0.26))
		_lamp(at, Vector3(0, deck - 0.12, z * 1.04), Vector3(span, 0.14, 0.10), track.neon_color)
		_lamp(at, Vector3(0, deck + 3.80, z * 0.9), Vector3(span * 0.96, 0.07, 0.14), Color(1.0, 0.85, 0.65) * (0.5 + _night))
		var bays := 8
		for b in bays:
			var a := lerpf(-x, x, float(b) / bays)
			var c := lerpf(-x, x, float(b + 1) / bays)
			var flip := b % 2 == 0
			_beam(at * Vector3(a, deck + (0.3 if flip else 3.9), z), at * Vector3(c, deck + (3.9 if flip else 0.3), z), 0.13, 0.13, 0.9, at.basis.z)
			_box(at, Vector3(a, deck + 1.9, z), Vector3(0.16, 4.0, 0.16))
	_box(at, Vector3(0, deck + 4.25, 0), Vector3(span, 0.16, 4.8), 0.7)
	# Two rows, looking each way.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row := 0
	for z in [1.75, 1.15, -1.75, -1.15]:
		var y0 := deck + 0.25
		var u := x * 2.0
		_quad(st, at * Vector3(-x, y0 + 1.85, z), at * Vector3(-x, y0, z), at * Vector3(x, y0, z), at * Vector3(x, y0 + 1.85, z),
			Color.WHITE, Rect2(row * 53.0, row * 2.0 + 1.99, u, -1.99))
		row += 1
	_mesh("Bridge crowd", st.commit(), _crowd, false)
	# A sign slung on the side the ships come from.
	_sign(at, Vector3(0, deck + 5.9, 1.2), Vector2(minf(span * 0.55, 13.0), 2.8), _pick())
	_box(at, Vector3(0, deck + 5.9, 1.05), Vector3(minf(span * 0.55, 13.0) + 0.3, 3.1, 0.2), 0.6)


## A truss with a big sign, or with projectors under a hologram.
func _sign_gantry(i: int, hologram: bool) -> void:
	var at := _level(i)
	var y := 13.2 + _lift(i)
	var x := _towers(at, y + 2.4, 2.4)
	for z in [-1.0, 1.0]:
		for h in [0.0, 2.0]:
			_box(at, Vector3(0, y + h, z), Vector3(x * 2.0 + 0.8, 0.28, 0.28))
		var bays := 10
		for b in bays:
			var a := lerpf(-x, x, float(b) / bays)
			var c := lerpf(-x, x, float(b + 1) / bays)
			var flip := b % 2 == 0
			_beam(at * Vector3(a, y + (0.0 if flip else 2.0), z), at * Vector3(c, y + (2.0 if flip else 0.0), z), 0.12, 0.12, 0.9, at.basis.z)
	_lamp(at, Vector3(0, y - 0.18, 1.16), Vector3(x * 2.0, 0.12, 0.08), track.neon_color)
	if not hologram:
		var w := track.track_width * 0.86
		var h := 5.2
		_box(at, Vector3(0, y + 2.4 + h * 0.5, 0.9), Vector3(w + 0.5, h + 0.5, 0.35), 0.6)
		_sign(at, Vector3(0, y + 2.4 + h * 0.5, 1.12), Vector2(w, h), _pick())
		_sign(at, Vector3(0, y + 2.4 + h * 0.5, 0.68), Vector2(w, h), _pick(), true)
		for s in [-1.0, 1.0]:
			_beam(at * Vector3(s * w * 0.4, y + 2.0, -1.0), at * Vector3(s * w * 0.4, y + 6.4, 0.7), 0.16, 0.16, 0.9, at.basis.x)
		return
	# One of the league's ships, five times life size, turning in the projectors' light.
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/hologram.gdshader")
	mat.set_shader_parameter("color", track.neon_color.lerp(Color(0.4, 0.8, 1.0), 0.35))
	mat.set_shader_parameter("strength", lerpf(0.9, 0.75, _night))
	var which := (track.frames.size() + _holograms.size()) % 4
	var ship: Node3D = load("res://models/ships/ai_%d.glb" % which).instantiate()
	var spin := Node3D.new()
	spin.transform = Transform3D(at.basis * Basis(Vector3.RIGHT, 0.16), at * Vector3(0, y + 9.5, 0))
	spin.scale = Vector3.ONE * 3.2
	add_child(spin)
	spin.add_child(ship)
	for mi: MeshInstance3D in ship.find_children("*", "MeshInstance3D", true, false):
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_holograms.append(spin)
	var cone := CylinderMesh.new()
	cone.top_radius = 6.5
	cone.bottom_radius = 0.7
	cone.height = 6.4
	cone.cap_top = false
	cone.cap_bottom = false
	cone.radial_segments = 32
	var beam := mat.duplicate()
	beam.set_shader_parameter("beam", true)
	_mesh("Hologram beam", cone, beam, false).transform = Transform3D(at.basis, at * Vector3(0, y + 5.4, 0))
	_box(at, Vector3(0, y + 2.1, 0), Vector3(3.2, 0.5, 2.6), 0.7)
	_lamp(at, Vector3(0, y + 2.4, 0), Vector3(1.6, 0.1, 1.6), track.neon_color * 1.5)


## A service crossing: a bundle of fat pipes on a truss.
func _pipe_bridge(i: int) -> void:
	var at := _level(i)
	var y := 13.6 + _lift(i)
	var x := _towers(at, y + 2.6, 3.6)
	for z in [-1.5, 1.5]:
		_box(at, Vector3(0, y - 0.3, z), Vector3(x * 2.0 + 0.8, 0.35, 0.3))
	for b in 7:
		_box(at, Vector3(lerpf(-x, x, b / 6.0), y - 0.1, 0), Vector3(0.3, 0.2, 3.2))
	_lamp(at, Vector3(0, y - 0.55, 1.55), Vector3(x * 2.0, 0.12, 0.08), track.neon_color)
	for p in [[-0.9, 0.75, 0.62, 1.0], [0.5, 0.62, 0.48, 1.35], [1.3, 0.42, 0.28, 0.8]]:
		var z: float = p[0]
		var r: float = p[2]
		var pts := PackedVector3Array()
		for q in [Vector3(-x - 0.9, -7, z), Vector3(-x - 0.9, y + p[1] - 1.2, z), Vector3(-x + 0.2, y + p[1], z), Vector3(x - 0.2, y + p[1], z), Vector3(x + 0.9, y + p[1] - 1.2, z), Vector3(x + 0.9, -7, z)]:
			pts.append(at * q)
		_mesh("Pipe bridge", _tube(pts, r, p[3]), _structure)
		for b in 4:
			_box(at, Vector3(lerpf(-x, x, (b + 0.5) / 4.0), y + p[1], z), Vector3(0.3, r * 2.25, r * 2.25), 1.5)


# --- Beside the road --------------------------------------------------------------------

## Terraces of spectators: both sides of the start, then wherever there's a straight or the
## outside of a gentle bend with air to stand in.
func _add_terraces() -> void:
	var n := track.frames.size()
	var spots := []
	if land == null:
		spots.append_array([[10, -1.0], [10, 1.0], [n - 34, -1.0], [n - 34, 1.0]])
		for k in 9:
			spots.append([int((k + 0.9) * n / 10.0), -1.0 if k % 2 == 0 else 1.0])
	else:
		for fraction in [0.07]:
			spots.append([int(fraction * n), -1.0])
			spots.append([int(fraction * n), 1.0])
	var placed := 0
	for s in spots:
		for off in [0, 12, -12, 24, -24]:
			var i: int = _wrap(s[0] + off)
			if _terrace(i, s[1], 22 if s[0] == 10 or s[0] == n - 34 else 16):
				placed += 1
				break
	counts["terraces"] = placed


func _terrace(from: int, side: float, length: int) -> bool:
	var half := track.track_width * 0.5
	var d0 := half + 2.6
	var rows := 6
	var rise := 0.95
	var tread := 1.05
	var floor_y := 1.9
	var back := d0 + rows * tread
	for k in range(-2, length + 3, 2):
		var i := _wrap(from + k)
		if not _dressed(i) or track.is_open(i, side) or track.corner[i] * side < -0.02:
			return false
		if absf(track.frames[i].basis.x.y) > 0.16:
			return false
		var at := _level(i)
		for q in [Vector3(side * (d0 + 1.4), 2.0, 0), Vector3(side * back, 5.0, 0), Vector3(side * back, 11.0, 0)]:
			if not _free(at * q, 1.2):
				return false
		if land and land.height_at((at * Vector3(side * back, 0, 0)).x, (at * Vector3(side * back, 0, 0)).z) > at.origin.y + 1.0:
			return false
	for t in _taken:
		if t.x < from + length and t.y > from and absi(t.x - from) < 40:
			# A terrace may share its stretch with one on the other side, not with a bridge.
			if t.y - t.x == 24:
				return false
	var seats := SurfaceTool.new()
	seats.begin(Mesh.PRIMITIVE_TRIANGLES)
	var shell := SurfaceTool.new()
	shell.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := floor_y + rows * rise
	for k in length:
		var a := _level(from + k)
		var b := _level(from + k + 1)
		var u := k * track.step
		for s in rows:
			var x0 := side * (d0 + s * tread)
			var x1 := side * (d0 + (s + 1) * tread)
			var y0 := floor_y + s * rise
			_quad(shell, a * Vector3(x0, y0, 0), a * Vector3(x0, y0 + rise, 0), b * Vector3(x0, y0 + rise, 0), b * Vector3(x0, y0, 0), Color(0.75, 0.75, 0.75))
			_quad(shell, a * Vector3(x0, y0 + rise, 0), a * Vector3(x1, y0 + rise, 0), b * Vector3(x1, y0 + rise, 0), b * Vector3(x0, y0 + rise, 0), Color(0.6, 0.6, 0.6))
			# The people stand on the step as cut-outs: seen from the road, below, the treads
			# themselves are edge-on.
			var xp := side * (d0 + (s + 0.55) * tread)
			var v0 := (s + int(side) * 9 + 9) * 2.0
			_quad(seats, a * Vector3(xp, y0 + rise + 1.85, 0), a * Vector3(xp, y0 + rise, 0), b * Vector3(xp, y0 + rise, 0), b * Vector3(xp, y0 + rise + 1.85, 0), Color.WHITE, Rect2(u, v0 + 1.99, track.step, -1.99))
		var xb := side * back
		var xf := side * d0
		var xr := side * (d0 + 1.2)
		# Back wall, underside sloping up from the front, roof.
		_quad(shell, a * Vector3(xb, 1.0, 0), a * Vector3(xb, top + 3.6, 0), b * Vector3(xb, top + 3.6, 0), b * Vector3(xb, 1.0, 0), Color(0.8, 0.8, 0.8))
		_quad(shell, a * Vector3(xf, floor_y, 0), a * Vector3(xb, 0.6, 0), b * Vector3(xb, 0.6, 0), b * Vector3(xf, floor_y, 0), Color(0.6, 0.6, 0.6))
		_quad(shell, a * Vector3(xb, top + 3.6, 0), a * Vector3(xr, top + 4.3, 0), b * Vector3(xr, top + 4.3, 0), b * Vector3(xb, top + 3.6, 0), Color(0.9, 0.9, 0.9))
		var seg := track.step * 1.04
		_lamp(a, Vector3(xr, top + 4.3, -track.step * 0.5), Vector3(0.14, 0.30, seg), track.neon_color)
		_lamp(a, Vector3(xf, floor_y + 0.08, -track.step * 0.5), Vector3(0.10, 0.14, seg), track.neon_color * 0.8)
		if k == 0 or k == length - 1:
			var e := a if k == 0 else b
			for s in rows:
				_quad(shell, e * Vector3(side * (d0 + s * tread), 1.0, 0), e * Vector3(side * (d0 + s * tread), floor_y + (s + 1) * rise, 0),
					e * Vector3(side * (d0 + (s + 1) * tread), floor_y + (s + 1) * rise, 0), e * Vector3(side * (d0 + (s + 1) * tread), 1.0, 0), Color(0.7, 0.7, 0.7))
		if k % 3 == 1:
			_lamp(a, Vector3(side * (back - 1.6), top + 3.55, 0), Vector3(1.6, 0.08, 0.5), Color(1.0, 0.9, 0.75) * (0.4 + _night))
		if k % 7 == 0 or k == length - 1:
			_box(a, Vector3(xb, top * 0.5 + 1.0, 0), Vector3(0.4, top + 6.0, 0.4))
			_beam(a * Vector3(xb, top + 3.5, 0), a * Vector3(xr, top + 4.2, 0), 0.22, 0.3, 1.0)
			_beam(a * Vector3(side * (half + 0.6), -1.0, 0), a * Vector3(xb, 1.0, 0), 0.4, 0.5, 0.8)
			var foot := a * Vector3(xb, -2.0, 0)
			var g := _ground_at(foot)
			if g < foot.y - 1.0 and _free_line(foot, Vector3(foot.x, g, foot.z), 0.8):
				_box(a, Vector3(xb, (g - a.origin.y - 2.0) * 0.5, 0), Vector3(0.8, a.origin.y - 2.0 - g, 0.8), 0.7)
	_mesh("Terrace", shell.commit(), _structure)
	_mesh("Terrace crowd", seats.commit(), _crowd, false)
	# One light, so the front rows aren't in the dark.
	var mid := _level(from + length / 2)
	if _night > 0.3:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.88, 0.72)
		light.light_energy = 2.6 * _night
		light.omni_range = 17.0
		light.position = mid * Vector3(side * (d0 + 0.6), top + 2.6, 0)
		add_child(light)
	_taken.append(Vector2i(from, from + length))
	terraces.append(Vector2i(from, int(side)))
	return true


## Runs of pipework along the outside of the walls, on racks with a lamp each: they flick past
## at speed. Kept off the inside of corners, where they would hide the road ahead.
func _add_pipes() -> void:
	var n := track.frames.size()
	var half := track.track_width * 0.5
	var runs := 0
	for side in [-1.0, 1.0]:
		var i := 26 + (40 if side > 0.0 else 0)
		while i < n - 20:
			var want := _rng.randi_range(28, 80)
			var got := 0
			while got < want and i + got < n - 6 and _pipe_ok(i + got, side):
				got += 1
			if got >= 18:
				_pipe_run(i, got, side, half)
				runs += 1
				i += got + _rng.randi_range(18, 60)
			else:
				i += maxi(got, 1) + 5
	counts["pipe runs"] = runs


func _pipe_ok(i: int, side: float) -> bool:
	if not _dressed(i) or track.is_open(i, side) or track.corner[_wrap(i)] * side < -0.02:
		return false
	for t in _taken:
		if i >= t.x - 3 and i <= t.y + 3:
			return false
	return _free(_at(track.frames[_wrap(i)], Vector2(side * (track.track_width * 0.5 + 2.2), 2.9)), 1.2)


func _pipe_run(from: int, length: int, side: float, half: float) -> void:
	var bundle := [[1.55, 2.72, 0.36, 1.0], [2.35, 2.95, 0.26, 1.5], [1.40, 3.30, 0.13, 1.2], [1.78, 3.32, 0.10, 0.7]]
	for p in bundle:
		var pts := PackedVector3Array()
		# Out of the deck, up, along, and back down.
		var first := track.frames[_wrap(from)]
		var last := track.frames[_wrap(from + length)]
		var x: float = side * (half + p[0])
		pts.append(_at(first, Vector2(x, -1.4)))
		pts.append(_at(first, Vector2(x, p[1] - 0.7)))
		for k in range(1, length, 2):
			pts.append(_at(track.frames[_wrap(from + k)], Vector2(x, p[1])))
		pts.append(_at(last, Vector2(x, p[1] - 0.7)))
		pts.append(_at(last, Vector2(x, -1.4)))
		_mesh("Pipes", _tube(pts, p[2], p[3]), _structure, false)
	var color := _pick() if _rng.randf() < 0.35 else track.neon_color
	for k in range(2, length - 1, 5):
		var f := track.frames[_wrap(from + k)]
		_box(f, Vector3(side * (half + 1.95), 0.95, 0), Vector3(0.22, 4.0, 0.3))
		_box(f, Vector3(side * (half + 1.80), 2.28, 0), Vector3(1.7, 0.14, 0.34), 1.3)
		_box(f, Vector3(side * (half + 1.20), -0.5, 0), Vector3(1.7, 0.3, 0.3), 0.8)
		_box(f, Vector3(side * (half + 1.55), 2.72, 0.5), Vector3(0.86, 0.86, 0.16), 1.6)   # flange
		_lamp(f, Vector3(side * (half + 1.95), 3.05, 0), Vector3(0.22, 0.60, 0.36), color)
	# A valve station somewhere along it.
	var v := track.frames[_wrap(from + length / 2 + 1)]
	_box(v, Vector3(side * (half + 1.7), 3.1, 0), Vector3(1.2, 1.5, 2.2), 1.2)
	_lamp(v, Vector3(side * (half + 1.07), 3.35, 0.5), Vector3(0.05, 0.22, 0.6), Color(1.0, 0.55, 0.1) * 1.4)
	_lamp(v, Vector3(side * (half + 1.07), 3.35, -0.4), Vector3(0.05, 0.22, 0.3), Color(0.3, 1.0, 0.4))


## A round pipe through `pts`, ten-sided.
func _tube(pts: PackedVector3Array, r: float, tint: float) -> ArrayMesh:
	var sides := 10
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_color(Color(tint, tint, tint))
	var up := Vector3.UP
	for k in pts.size():
		var dir := (pts[mini(k + 1, pts.size() - 1)] - pts[maxi(k - 1, 0)]).normalized()
		if absf(dir.dot(up)) > 0.95:
			up = (Vector3.RIGHT if absf(dir.x) < 0.7 else Vector3.BACK)
		var a := dir.cross(up).normalized()
		var b := a.cross(dir).normalized()
		up = b    # carried along, so the pipe doesn't twist at the bends
		for s in sides:
			var t := TAU * s / sides
			var normal := a * cos(t) + b * sin(t)
			st.set_color(Color(tint, tint, tint))
			st.set_normal(normal)
			st.add_vertex(pts[k] + normal * r)
	for k in pts.size() - 1:
		for s in sides:
			var q := (s + 1) % sides
			for v in [k * sides + s, k * sides + q, (k + 1) * sides + q, k * sides + s, (k + 1) * sides + q, (k + 1) * sides + s]:
				st.add_index(v)
	return st.commit()


# --- Everything numerous, in one draw each ----------------------------------------------

func _commit() -> void:
	var lamp_mat := StandardMaterial3D.new()
	lamp_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_mat.vertex_color_use_as_albedo = true
	lamp_mat.albedo_color = Color.WHITE * lerpf(1.0, 2.0, _night)
	var sign_mat := ShaderMaterial.new()
	sign_mat.shader = load("res://shaders/neon_sign.gdshader")
	sign_mat.set_shader_parameter("strength", lerpf(0.75, 1.2, _night))
	_multimesh("Structure", BoxMesh.new(), _boxes, _box_tints, _structure, true)
	_multimesh("Lamps", BoxMesh.new(), _lamps, _lamp_colors, lamp_mat, false)
	_multimesh("Signs", QuadMesh.new(), _signs, _sign_colors, sign_mat, false)
	counts["boxes"] = _boxes.size()
	counts["lamps"] = _lamps.size()
	if OS.has_environment("AG_LANDSCAPE_LOG"):
		print("Trackside: ", counts)


func _multimesh(label: String, mesh: Mesh, xforms: Array[Transform3D], colors: Array[Color], material: Material, shadows: bool) -> void:
	if xforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = material
	mmi.set_meta("label", label)
	mmi.set_meta("xforms", xforms)   # headless runs can't read them back from the renderer
	if not shadows:
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)
