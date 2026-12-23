extends SceneTree

## On every circuit: nothing from Trackside may reach into the space ships fly through, on any
## part of the lap (a pier of one stretch must not stand in the road of another). Checks every
## vertex, and points along long edges, against every frame nearby.
##   godot --headless --path . -s tools/check_trackside.gd [-- circuit]

const HEIGHT := 12.0
const EDGE := 0.2

var _cells := {}


func _init() -> void:
	var failed := false
	var args := OS.get_cmdline_user_args()
	for d in TrackDefs.ALL.size():
		if not args.is_empty() and int(args[0]) != d:
			continue
		var def: Dictionary = TrackDefs.ALL[d]
		var tb := TrackBuilder.new()
		tb.load_def(def)
		var land: Landscape = null
		if def.has("landscape"):
			land = Landscape.new()
			land.build(tb, def)
		var side := Trackside.new()
		side.build(tb, def.get("env", TrackDefs.NIGHT_RAIN), tb.lowest_y() - def.get("setting", {}).get("drop", 35.0), land)
		_cells.clear()
		for i in tb.frames.size():
			var o := tb.frames[i].origin
			var c := Vector2i(floori(o.x / 16.0), floori(o.z / 16.0))
			if not _cells.has(c):
				_cells[c] = PackedInt32Array()
			_cells[c].append(i)
		var hits := {}
		var tested := 0
		for node in side.find_children("*", "GeometryInstance3D", true, false):
			var label: String = node.get_meta("label", "Hologram")
			var xforms: Array = [_world(node, side)]
			var mesh: Mesh
			if node is MultiMeshInstance3D:
				mesh = node.multimesh.mesh
				xforms = node.get_meta("xforms")
			else:
				mesh = node.mesh
			var points := _points(mesh)
			for x: Transform3D in xforms:
				for p in points:
					tested += 1
					var bad := _inside(tb, x * p)
					if bad >= 0:
						var at: Array = hits.get(label, [0, bad, tb.frames[bad].affine_inverse() * (x * p), x.basis.get_scale()])
						at[0] += 1
						hits[label] = at
		print("%-13s %s" % [def.name, side.counts])
		print("%-13s %d points tested  %s" % [def.name, tested, "clear of the road  OK" if hits.is_empty() else "IN THE ROAD: %s" % hits])
		failed = failed or not hits.is_empty()
		side.free()
		if land:
			land.free()
		tb.free()
	quit(1 if failed else 0)


func _world(node: Node, root: Node) -> Transform3D:
	var t := Transform3D.IDENTITY
	while node != root:
		t = (node as Node3D).transform * t
		node = node.get_parent()
	return t


## A unit box is long and thin once scaled: test along its edges too, not just the corners.
func _points(mesh: Mesh) -> PackedVector3Array:
	var out := PackedVector3Array()
	if mesh is BoxMesh:
		for a in range(0, 25):
			var t := a / 24.0 - 0.5
			for u in [-0.5, 0.5]:
				for v in [-0.5, 0.5]:
					out.append(Vector3(t, u, v))
					out.append(Vector3(u, t, v))
					out.append(Vector3(u, v, t))
		return out
	for s in mesh.get_surface_count():
		out.append_array(mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX])
	return out


func _inside(tb: TrackBuilder, p: Vector3) -> int:
	var half := tb.track_width * 0.5
	var c := Vector2i(floori(p.x / 16.0), floori(p.z / 16.0))
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			for i in _cells.get(c + Vector2i(dx, dz), PackedInt32Array()):
				if tb.in_gap(i):
					continue
				var l := tb.frames[i].affine_inverse() * p
				if absf(l.z) < tb.step * 0.5 and l.y > 0.02 and l.y < HEIGHT and absf(l.x) < half + EDGE:
					return i
	return -1
