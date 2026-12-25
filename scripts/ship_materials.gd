class_name ShipMaterials

## Finishes for the detailed racers (tools/blender). Their materials are named by role
## (hull_primary, metal_titanium, glow_engine ...) and swapped here for the game's own, so the
## paint chips, gets wet and scorches. Models with other material names keep what they came with.

const PAINTS := {   # role: [metal, rough, wear, rim]
	"hull_primary": [0.1, 0.36, 1.0, 0.22],
	"hull_secondary": [0.1, 0.34, 1.0, 0.22],
	"hull_graphite": [0.35, 0.5, 0.35, 0.3],
	"metal_titanium": [0.75, 0.36, 0.0, 0.2],
	"metal_burnt": [0.8, 0.4, 0.0, 0.1],
	"metal_brass": [0.8, 0.34, 0.0, 0.15],
	"decal_dark": [0.0, 0.5, 0.5, 0.0],
	"decal_light": [0.0, 0.5, 0.5, 0.0],
}
const SHADER := preload("res://shaders/ship_hull.gdshader")


## Dresses `model` and returns the engine-glow material, unique to this ship so throttle can
## drive it, or null if the model has none. The paints are this ship's own too, and end up in
## `paints`, so it can scorch by itself: as a per-object value the web build runs out of room.
static func dress(model: Node3D, wet: float, paints: Dictionary) -> StandardMaterial3D:
	var engine: StandardMaterial3D = null
	for mesh: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		for i in mesh.mesh.get_surface_count():
			var source := mesh.mesh.surface_get_material(i) as BaseMaterial3D
			if source == null:
				continue
			var role := source.resource_name
			if PAINTS.has(role):
				mesh.set_surface_override_material(i, _paint(role, source.albedo_color, wet, paints))
			elif role == "glow_engine":
				if engine == null:
					engine = source.duplicate()
					engine.emission_enabled = true
				mesh.set_surface_override_material(i, engine)
	return engine


static func _paint(role: String, color: Color, wet: float, paints: Dictionary) -> ShaderMaterial:
	if not paints.has(role):
		var spec: Array = PAINTS[role]
		var mat := ShaderMaterial.new()
		mat.shader = SHADER
		mat.set_shader_parameter("paint", color)
		mat.set_shader_parameter("metal", spec[0])
		mat.set_shader_parameter("rough", spec[1])
		mat.set_shader_parameter("wear", spec[2])
		mat.set_shader_parameter("rim_strength", spec[3])
		mat.set_shader_parameter("wet", wet)
		paints[role] = mat
	return paints[role]
