class_name FireCard
extends MeshInstance3D

## One card of simulated fire and smoke (shaders/fire_sheet.gdshader): either a blast that plays
## once and frees itself, or a flame that burns for a while.

const SHEETS := {
	"blast": [preload("res://assets/fx/blast_smoke.png"), preload("res://assets/fx/blast_fire.png")],
	"burn": [preload("res://assets/fx/burn_smoke.png"), preload("res://assets/fx/burn_fire.png")],
}

static var _mats := {}

var seconds := 2.0
var drift := Vector3.ZERO    ## m/s, dying away: what blew up was moving
var burning := false
var _mat: ShaderMaterial
var _age := 0.0
var _from := 0.0


static func material(sheet: String) -> ShaderMaterial:
	if not _mats.has(sheet):
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/fire_sheet.gdshader")
		m.set_shader_parameter("smoke_sheet", SHEETS[sheet][0])
		m.set_shader_parameter("fire_sheet", SHEETS[sheet][1])
		m.set_shader_parameter("loops", sheet == "burn")
		_mats[sheet] = m
	return _mats[sheet]


## The light the smoke is seen by. Race calls it once the circuit's sky is up.
static func set_sky(sun: DirectionalLight3D, ambient: Color) -> void:
	for sheet in SHEETS:
		var m := material(sheet)
		if sun:
			m.set_shader_parameter("to_sun", sun.global_basis.z)
			var c := sun.light_color.srgb_to_linear() * clampf(sun.light_energy, 0.35, 1.6)
			m.set_shader_parameter("sun_light", Vector3(c.r, c.g, c.b))
		var a := ambient.srgb_to_linear()
		m.set_shader_parameter("sky_light", Vector3(a.r, a.g, a.b) * 0.8 + Vector3.ONE * 0.22)


static func make(sheet: String, size: float, lasting: float) -> FireCard:
	var card := FireCard.new()
	var quad := QuadMesh.new()
	quad.custom_aabb = AABB(Vector3(-1, -1, -1), Vector3(2, 2.4, 2))
	card.mesh = quad
	# Its own copy: web browsers only have room for a few dozen per-instance shader values.
	card._mat = material(sheet).duplicate()
	card.material_override = card._mat
	card.cast_shadow = SHADOW_CASTING_SETTING_OFF
	card.scale = Vector3.ONE * size
	card.seconds = lasting
	card.burning = sheet == "burn"
	card._from = randf() * 64.0 if card.burning else 0.0
	card._mat.set_shader_parameter(&"mirror", 1.0 if randf() < 0.5 else -1.0)
	card._mat.set_shader_parameter(&"frame", card._from)
	return card


func _process(delta: float) -> void:
	_age += delta
	if _age >= seconds:
		queue_free()
		return
	var u := _age / seconds
	if burning:
		_mat.set_shader_parameter(&"frame", _from + _age * 26.0)
		_mat.set_shader_parameter(&"fade", smoothstep(0.0, 0.08, u) * smoothstep(1.0, 0.7, u))
	else:
		# The flash is quick and the smoke hangs.
		_mat.set_shader_parameter(&"frame", 63.0 * pow(u, 0.8))
		_mat.set_shader_parameter(&"fade", smoothstep(1.0, 0.55, u))
		global_position += drift * delta
		drift *= exp(-2.6 * delta)
