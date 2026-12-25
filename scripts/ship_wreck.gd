class_name ShipWreck
extends Node3D

## What is left of a racer whose energy ran out: the hull goes on without its engines, comes down,
## bounces and slides along the road shedding plates and sparks, blows a second time and burns
## out. Nothing collides with it.

const GRAVITY := 32.0

var velocity := Vector3.ZERO
var spin := Vector3.ZERO
var track: TrackBuilder
var frame_hint := -1
var _hull: Node3D
var _loose: Array = []      # [node, velocity, spin]
var _sparks: GPUParticles3D
var _age := 0.0
var _blown := false
var _fuse := 0.9
var _rest := 0.55           ## how high the hull's middle rides when it lies on the road


static func leave(ship: Ship, going: Vector3) -> ShipWreck:
	var w := ShipWreck.new()
	ship.get_parent().add_child(w)
	w.global_transform = ship.body.global_transform.orthonormalized()
	w.velocity = going * 0.8 + ship.global_basis.y * randf_range(5.0, 8.0)
	w.spin = Vector3(randf_range(-3.5, -1.5), randf_range(-3.0, 3.0), randf_range(4.0, 8.0) * (1.0 if randf() < 0.5 else -1.0))
	w.frame_hint = ship.frame_hint
	var above: Node = w.get_parent()
	# Not by the name Race: the checks in tools/ compile this without the autoloads Race needs.
	while above and not above.get("track") is TrackBuilder:
		above = above.get_parent()
	if above:
		w.track = above.get("track")
	w._take(ship)
	return w


func _take(ship: Ship) -> void:
	_fuse = randf_range(0.7, 1.15)
	_hull = Node3D.new()
	add_child(_hull)
	for mesh: MeshInstance3D in ship.body.find_children("*", "MeshInstance3D", true, false):
		var part := String(mesh.name)
		var moving := part.begins_with("Flap")
		for kind: String in ShipSurfaces.PARTS:
			moving = moving or part.begins_with(kind)
		if not (part == "hull" or moving):
			continue
		var copy := MeshInstance3D.new()
		copy.mesh = mesh.mesh
		for i in mesh.get_surface_override_material_count():
			var mat := mesh.get_surface_override_material(i)
			copy.set_surface_override_material(i, mat)
			if mat is ShaderMaterial:
				mat.set_shader_parameter("damage", 1.0)
		# The wings and flaps tear off; the engines stay with the hull.
		if part == "hull" or part.begins_with("Nozzle"):
			_hull.add_child(copy)
			copy.global_transform = mesh.global_transform
		else:
			add_child(copy)
			copy.global_transform = mesh.global_transform
			_throw(copy, ship.global_basis)
	# Plates torn off the hull.
	for k in 7:
		var plate := MeshInstance3D.new()
		var box := PrismMesh.new()   # a torn wedge of plate
		box.size = Vector3(randf_range(0.3, 0.9), randf_range(0.3, 1.0), 0.05)
		box.left_to_right = randf()
		plate.mesh = box
		var mat := ShaderMaterial.new()
		mat.shader = ShipMaterials.SHADER
		mat.set_shader_parameter("paint", ship.team_color if k < 4 else Color(0.2, 0.2, 0.22))
		plate.material_override = mat
		mat.set_shader_parameter("damage", randf_range(0.3, 0.9))
		add_child(plate)
		plate.global_position = global_position + global_basis * Vector3(randf_range(-1.2, 1.2), 0.2, randf_range(-1.5, 1.5))
		_throw(plate, ship.global_basis)
	_sparks = Fx.sparks(120, true)
	_sparks.top_level = true
	add_child(_sparks)
	var fire := FireCard.make("burn", 3.6, 13.0)
	_hull.add_child(fire)
	fire.position = Vector3(0, 0.2, 0.8)


func _throw(node: Node3D, axes: Basis) -> void:
	var out := axes * Vector3(randf_range(-9.0, 9.0), randf_range(5.0, 15.0), randf_range(-6.0, 10.0))
	_loose.append([node, velocity * randf_range(0.6, 0.95) + out, Vector3(randf_range(-14, 14), randf_range(-14, 14), randf_range(-14, 14))])
	node.top_level = true


## Returns [height of the road under `p`, its normal], or [] over a gap.
func _road(p: Vector3) -> Array:
	var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 3.0, p + Vector3.DOWN * 40.0, 1)
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty() or hit.normal.y < 0.3:
		return []
	return [hit.position, hit.normal]


func _physics_process(delta: float) -> void:
	_age += delta
	if _age > 14.0:
		queue_free()
		return
	velocity.y -= GRAVITY * delta
	# Walls: turn the wreck back along them.
	var step := velocity * delta
	if step.length() > 0.02:
		var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.4, global_position + Vector3.UP * 0.4 + step.normalized() * (step.length() + 1.2), 1)
		var wall := get_world_3d().direct_space_state.intersect_ray(q)
		if not wall.is_empty() and absf(wall.normal.y) < 0.6 and velocity.dot(wall.normal) < 0.0:
			velocity = velocity.bounce(wall.normal) * 0.6
			spin.y = -spin.y * 1.4
			_spray(wall.position, wall.normal)
	global_position += velocity * delta
	if track:
		frame_hint = track.get_nearest_frame_index(global_position, frame_hint)
		var kept := track.keep_inside(global_position, frame_hint, 1.7)
		var push := kept - global_position
		if push.length() > 0.001:
			global_position = kept
			var n := push.normalized()
			if velocity.dot(n) < 0.0:
				velocity = velocity.bounce(n) * 0.6
				_spray(global_position - n * 1.7, n)
	var road := _road(global_position)
	var down := false
	if not road.is_empty():
		var n: Vector3 = road[1]
		var above: float = (global_position - (road[0] as Vector3)).dot(n)
		if above < _rest:
			down = true
			global_position += n * (_rest - above)
			var into := velocity.dot(n)
			if into < -4.0:
				velocity -= n * into * 1.38
				spin *= 0.72
			else:
				velocity -= n * into
				# Lying down: the tumble dies out and it slides on its belly, or its back.
				spin.x *= exp(-6.0 * delta)
				spin.z *= exp(-6.0 * delta)
				var up := _hull.global_basis.y
				var goal := n if up.dot(n) > 0.0 else -n
				var axis := up.cross(goal)
				if axis.length() > 0.01:
					_hull.global_rotate(axis.normalized(), axis.length() * minf(8.0 * delta, 1.0))
			velocity -= velocity * minf((0.9 + 6.0 / maxf(velocity.length(), 3.0)) * delta, 1.0)
			spin.y *= exp(-1.2 * delta)
			if velocity.length() > 7.0:
				_spray(road[0], n)
	_sparks.emitting = down and velocity.length() > 7.0
	if spin.length() > 0.01:
		_hull.global_rotate(spin.normalized(), spin.length() * delta)
	for piece in _loose:
		_fall(piece, delta)
	if not _blown and _age > _fuse:
		_blown = true
		Explosion.spawn(get_parent(), global_position, 1.5, Color(1.0, 0.55, 0.15), velocity)
		velocity = velocity * 0.7 + Vector3.UP * 7.0
		spin += Vector3(randf_range(-6, 6), randf_range(-4, 4), randf_range(-6, 6))
	if _age > 13.0:
		scale = Vector3.ONE * maxf(1.0 - (_age - 13.0), 0.01)   # sinks out of the race


func _fall(piece: Array, delta: float) -> void:
	var node: Node3D = piece[0]
	var v: Vector3 = piece[1]
	v.y -= GRAVITY * delta
	node.global_position += v * delta
	if v.length() > 1.0:
		var road := _road(node.global_position)
		if not road.is_empty() and node.global_position.y < (road[0] as Vector3).y + 0.12:
			node.global_position.y = (road[0] as Vector3).y + 0.12
			v = v.bounce(road[1]) * 0.55 if v.y < -3.0 else v * exp(-3.0 * delta) * Vector3(1, 0, 1)
			piece[2] *= 0.6
		var s: Vector3 = piece[2]
		if s.length() > 0.05:
			node.global_rotate(s.normalized(), s.length() * delta)
	else:
		v = Vector3.ZERO
	piece[1] = v
	if _age > 13.0:
		node.scale = Vector3.ONE * maxf(1.0 - (_age - 13.0), 0.01)


func _spray(at: Vector3, normal: Vector3) -> void:
	var away := (normal * 0.7 - velocity.normalized()).normalized()
	if absf(away.dot(Vector3.UP)) < 0.99:
		_sparks.global_transform = Transform3D(Basis.looking_at(-away, Vector3.UP), at)
