class_name ShipSurfaces
extends RefCounted

## The moving parts of a detailed racer: rudders, wing flaps, foreplanes and swivelling engine
## nozzles. The model names them (tools/blender: Rudder, Elevon, Canard, Nozzle + L or R) and marks
## each hinge with an empty, <part>Axis. All for show: the handling doesn't read any of it.

const PARTS := ["Rudder", "Elevon", "Canard", "Nozzle"]
const TURN_LIGHT := Color(1.0, 0.45, 0.05)

var _parts: Array[Dictionary] = []   ## {node, rest, axis, kind, left}
var _edges: Array = [null, null]     ## trailing-edge light materials, left then right
var _edge_rest := Color.WHITE
var _exhaust: Array = [[], []]       ## flame nodes per side: [node, rest transform in the body]
var _pivot: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _turn := 0.0                     ## where the actuators are, -1..1, +1 = left; they overshoot a little
var _turn_v := 0.0
var _lift := 0.0                     ## both flaps up together: braking, or a crest
var _clock := randf_range(0.0, 1.5)  ## so the grid doesn't run its checks in step
var _raced := false


func _init(model: Node3D, body: Node3D, exhaust: Array) -> void:
	for kind: String in PARTS:
		for i in 2:
			var part := model.find_child(kind + "LR"[i], true, false) as Node3D
			var along := model.find_child(kind + "LR"[i] + "Axis", true, false) as Node3D
			if part == null or along == null:
				continue
			_parts.append({"node": part, "rest": part.transform, "axis": (along.position - part.position).normalized(), "kind": kind, "left": i == 0})
			if kind == "Elevon":
				_edges[i] = _own_light(part as MeshInstance3D)
			elif kind == "Nozzle":
				_pivot[i] = body.global_transform.affine_inverse() * part.global_position
				for node: Node3D in exhaust[i]:
					_exhaust[i].append([node, node.transform])


func is_empty() -> bool:
	return _parts.is_empty()


func _own_light(mesh: MeshInstance3D) -> StandardMaterial3D:
	if mesh == null:
		return null
	for i in mesh.mesh.get_surface_count():
		var source := mesh.mesh.surface_get_material(i) as StandardMaterial3D
		if source and source.resource_name == "glow_edge":
			var mat: StandardMaterial3D = source.duplicate()
			_edge_rest = source.emission
			mesh.set_surface_override_material(i, mat)
			return mat
	return null


## `steer` and `yaw_brake` (an airbrake held on one side) are +1 to the left.
func update(delta: float, steer: float, yaw_brake: float, brake: float, climb: float, thrust: float, boost: float, racing: bool) -> void:
	_clock += delta
	_raced = _raced or racing
	var want := clampf(steer + yaw_brake * 0.6, -1.0, 1.0)
	var lift := clampf(brake * 0.8 + climb, -0.7, 1.0)
	if not _raced:
		# On the grid: the pilot runs everything stop to stop, then again.
		var t := fmod(_clock, 3.4)
		want = sin(t * TAU / 1.1) if t < 1.1 else 0.0
		lift = sin((t - 1.4) * PI / 0.7) if t > 1.4 and t < 2.1 else 0.0
	# Quick electric actuators: a stiff spring that rings once. Small steps keep it stable.
	var left := minf(delta, 0.1)
	while left > 0.0:
		var h := minf(left, 1.0 / 120.0)
		_turn_v += ((want - _turn) * 620.0 - _turn_v * 32.0) * h
		_turn += _turn_v * h
		left -= h
	_lift = lerpf(_lift, lift, 1.0 - exp(-12.0 * delta))
	var buzz := sin(_clock * 61.0) * 0.012 * thrust
	for p in _parts:
		var side := 1.0 if p.left else -1.0
		var rest: Transform3D = p.rest
		var turned: Basis
		match p.kind:
			"Rudder":
				# Both swing into the turn; under braking they toe in against each other.
				turned = Basis(p.axis, -_turn * 0.55 + side * maxf(_lift, 0.0) * 0.22 + buzz)
			"Elevon":
				# The hinges run out from the hull, so one angle lifts one side and drops the other.
				turned = Basis(p.axis, _turn * 0.62 + side * _lift * 0.40 + buzz)
			"Canard":
				turned = Basis(p.axis, _turn * 0.38 - side * _lift * 0.35)
			"Nozzle":
				turned = _swivel(p.left) * Basis.from_scale(_iris(thrust, boost))
		(p.node as Node3D).transform = Transform3D(turned * rest.basis, rest.origin)
	for i in 2:
		for pair: Array in _exhaust[i]:
			var rest: Transform3D = pair[1]
			var turn := _swivel(i == 0)
			(pair[0] as Node3D).transform = Transform3D(turn * rest.basis, _pivot[i] + turn * (rest.origin - _pivot[i]))
		var mat: StandardMaterial3D = _edges[i]
		if mat:
			# The flap on the inside of the turn lights up amber.
			var into := smoothstep(0.12, 0.6, _turn * (1.0 if i == 0 else -1.0))
			mat.emission = _edge_rest.lerp(TURN_LIGHT, into)
			mat.albedo_color = mat.emission
			mat.emission_energy_multiplier = 1.2 + into * 7.0


## Exhaust goes towards the inside, pushing the tail out; one engine tips up, the other down.
func _swivel(left_side: bool) -> Basis:
	return Basis(Vector3.UP, -_turn * 0.17) * Basis(Vector3.RIGHT, (-0.09 if left_side else 0.09) * _turn)


## The petals close as the engine works and spring open on a boost.
func _iris(thrust: float, boost: float) -> Vector3:
	var r := 1.0 - 0.09 * thrust + 0.16 * minf(boost, 1.0)
	return Vector3(r, r, 1.0)
