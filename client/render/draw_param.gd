class_name MvDrawParam
extends RefCounted
## Matches render/local.gdshaderinc. Native Forward+ uses shared materials and instance
## parameters. In Compatibility only moving heads and parameterized effects need their
## own materials. Each pool slot keeps its copy across uses.
static var local := RenderingServer.get_current_rendering_method() == "gl_compatibility" and DisplayServer.get_name() != "headless"


static func put(node: GeometryInstance3D, key: StringName, value: Variant) -> void:
	if not local:
		node.set_instance_shader_parameter(key, value)
		return
	var mat := node.material_override as ShaderMaterial
	if mat == null and node is MeshInstance3D:
		mat = (node as MeshInstance3D).get_active_material(0) as ShaderMaterial
	if mat == null:
		return
	if mat.get_meta(&"mv_owner", 0) != node.get_instance_id():
		mat = mat.duplicate() as ShaderMaterial
		mat.set_meta(&"mv_owner", node.get_instance_id())
		node.material_override = mat
	mat.set_shader_parameter(key, value)
