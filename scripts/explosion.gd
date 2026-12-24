class_name Explosion
extends Node3D

## One-shot burst: a simulated fireball and its smoke (FireCard), burning lumps, a shock ring,
## tumbling debris and streaking sparks, with a light flash. `going` is how fast whatever blew up
## was moving. Frees itself.

static var _spark_tex: GradientTexture2D


static func spawn(parent: Node, pos: Vector3, size := 1.0, color := Color(1.0, 0.55, 0.15), going := Vector3.ZERO) -> void:
	var e := Explosion.new()
	parent.add_child(e)
	e.global_position = pos
	e._build(size, color, going)


func _build(size: float, color: Color, going: Vector3) -> void:
	if _spark_tex == null:
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.5, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		_spark_tex = GradientTexture2D.new()
		_spark_tex.gradient = g
		_spark_tex.fill = GradientTexture2D.FILL_RADIAL
		_spark_tex.fill_from = Vector2(0.5, 0.5)
		_spark_tex.fill_to = Vector2(0.5, 0.0)
		_spark_tex.width = 64
		_spark_tex.height = 64

	# Fire is simulated; a shield swallowing a shot is light, not fire.
	var fiery := color.r > color.b
	if fiery:
		_add_fire(size, going)
	else:
		_add_puffs(size, color)

	var camera := get_viewport().get_camera_3d()
	if camera:
		var at := Transform3D(camera.global_transform.basis.orthonormalized(), global_position)
		Fx.ring(get_parent(), at, color.lightened(0.35), 9.0 * size, 0.5)
	if fiery:
		_add_debris(size, going)
		_add_embers(size, going)
	var sparks := Fx.sparks(int(60 * size), true)
	sparks.one_shot = true
	sparks.explosiveness = 0.95
	sparks.lifetime = 0.9
	var spm: ParticleProcessMaterial = sparks.process_material
	spm.spread = 180.0
	spm.initial_velocity_min = 12.0 * size
	spm.initial_velocity_max = 34.0 * size
	add_child(sparks)
	sparks.emitting = true

	var light := OmniLight3D.new()
	light.light_color = color.lightened(0.3)
	light.light_energy = 6.0 * size
	light.omni_range = 30.0 * size
	light.shadow_enabled = false
	light.light_volumetric_fog_energy = 0.12   # a flash, not a sunrise in the haze
	add_child(light)
	var tween := create_tween()
	tween.tween_property(light, ^"light_energy", 0.0, 0.4)
	tween.tween_interval(1.8)
	tween.tween_callback(queue_free)


## Torn plates, still hot, thrown clear and tumbling.
func _add_debris(size: float, _going: Vector3) -> void:
	var hot := Gradient.new()
	hot.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	hot.colors = PackedColorArray([Color(1.6, 0.6, 0.15), Color(0.3, 0.07, 0.02), Color(0.02, 0.02, 0.025)])
	var hot_tex := GradientTexture1D.new()
	hot_tex.gradient = hot
	hot_tex.use_hdr = true
	var shrink := Curve.new()
	shrink.add_point(Vector2(0, 1))
	shrink.add_point(Vector2(0.75, 0.9))
	shrink.add_point(Vector2(1, 0))
	var shrink_tex := CurveTexture.new()
	shrink_tex.curve = shrink
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 95.0
	pm.initial_velocity_min = 7.0 * size
	pm.initial_velocity_max = 17.0 * size
	pm.gravity = Vector3(0, -26.0, 0)
	pm.scale_min = 0.25 * sqrt(size)
	pm.scale_max = 0.8 * sqrt(size)
	pm.scale_curve = shrink_tex
	pm.color_ramp = hot_tex
	pm.particle_flag_rotate_y = true
	pm.angle_min = -180.0
	pm.angle_max = 180.0
	pm.angular_velocity_min = -700.0
	pm.angular_velocity_max = 700.0
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	var chunk := PrismMesh.new()
	chunk.size = Vector3(0.34, 0.07, 0.22)
	chunk.material = mat
	var p := GPUParticles3D.new()
	p.amount = int(10 + 8 * size)
	p.lifetime = 1.5
	p.one_shot = true
	p.explosiveness = 1.0
	p.process_material = pm
	p.draw_pass_1 = chunk
	add_child(p)
	p.emitting = true


## Two or three blasts from the simulation, turned and staggered so they read as one ragged ball.
func _add_fire(size: float, going: Vector3) -> void:
	for k in (3 if size > 1.2 else 2):
		var card := FireCard.make("blast", size * [4.6, 3.4, 2.8][k] * randf_range(0.9, 1.1), randf_range(1.3, 1.7) + size * 0.35)
		card.drift = going * [0.45, 0.6, 0.3][k]
		add_child(card)
		card.position = Vector3(randf_range(-0.7, 0.7), randf_range(-0.2, 0.4), randf_range(-0.7, 0.7)) * size * (0.0 if k == 0 else 1.0)


## Burning lumps that draw smoke and fire across the sky behind them.
func _add_embers(size: float, going: Vector3) -> void:
	for k in int(2 + 2 * size):
		var lump := Ember.new()
		lump.velocity = going * 0.5 + Vector3(randf_range(-1, 1), randf_range(0.6, 1.5), randf_range(-1, 1)).normalized() * randf_range(11.0, 21.0) * sqrt(size)
		lump.size = randf_range(0.5, 0.9) * sqrt(size)
		get_parent().add_child(lump)
		lump.global_position = global_position


class Ember extends Node3D:
	var velocity := Vector3.ZERO
	var size := 1.0
	var _age := 0.0
	var _next := 0.0

	func _process(delta: float) -> void:
		_age += delta
		velocity.y -= 24.0 * delta
		global_position += velocity * delta
		_next -= delta
		if _next <= 0.0 and _age < 0.8:
			_next = 0.07
			var puff := FireCard.make("blast", size * (1.5 - _age), 0.9)
			puff.drift = velocity * 0.12
			get_parent().add_child(puff)
			puff.global_position = global_position
		if _age > 1.0:
			queue_free()


func _add_puffs(size: float, color: Color) -> void:
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.15, 0.6, 1.0])
	ramp.colors = PackedColorArray([Color(color.lightened(0.5), 0.9), Color(color, 0.8), Color(color.darkened(0.4), 0.45), Color(0.2, 0.05, 0.0, 0.0)])
	var ramp_tex := GradientTexture1D.new()
	ramp_tex.gradient = ramp

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.5 * size
	pm.direction = Vector3.UP
	pm.spread = 180.0
	pm.initial_velocity_min = 6.0 * size
	pm.initial_velocity_max = 22.0 * size
	pm.damping_min = 8.0
	pm.damping_max = 14.0
	pm.gravity = Vector3(0, -4.0, 0)
	pm.scale_min = 0.7 * size
	pm.scale_max = 2.0 * size
	pm.color_ramp = ramp_tex

	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.vertex_color_use_as_albedo = true
	mat.albedo_texture = _spark_tex
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = mat

	var p := GPUParticles3D.new()
	p.amount = int(40 + 30 * size)
	p.lifetime = 0.7
	p.one_shot = true
	p.explosiveness = 1.0
	p.process_material = pm
	p.draw_pass_1 = quad
	add_child(p)
	p.emitting = true
