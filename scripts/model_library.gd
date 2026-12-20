extends RefCounted
## Load each kit once and share its meshes across shelves, previews and mounted parts.
const R2_PATH := "res://assets/models/ITOPS-R2.glb"
const OX_PATH := "res://assets/models/Orvexa.glb"
const KIT := "res://assets/models/Hardware.glb"
const LEGACY := {
	"cooler": [R2_PATH, "Cooler_1"],
	"cooler_amd": [OX_PATH, "Cooler"],
	"fan": [R2_PATH, "Fan_1"],
	"nic": [R2_PATH, "NIC"],
	"hdd_sled": [R2_PATH, "Tray_1"],
	"nvme_card": ["res://assets/models/NVMeCard.glb", "NVMeCard"],
}
static var _meshes := {}

static func make(kind: String) -> Node3D:
	if kind == "paste":
		return null
	var source: Array = LEGACY.get(kind, [KIT, "HW_" + kind])
	var path: String = source[0]
	if not _meshes.has(path):
		if not ResourceLoader.exists(path):
			return null
		var scene := load(path) as PackedScene
		if scene == null:
			return null
		var inst := scene.instantiate()
		var meshes := {}
		for child in inst.find_children("*", "MeshInstance3D", true, false):
			meshes[str(child.name)] = child.mesh
		_meshes[path] = meshes
		inst.free()
	if not _meshes[path].has(source[1]):
		return null
	var part := MeshInstance3D.new()
	part.mesh = _meshes[path][source[1]]
	# The GLB stores PCB and metal colours in COLOR_0, including the first surface.
	for i in part.mesh.get_surface_count():
		var mat := part.get_active_material(i) as StandardMaterial3D
		if mat and (part.mesh.surface_get_format(i) & Mesh.ARRAY_FORMAT_COLOR):
			mat.vertex_color_use_as_albedo = true
	part.name = kind
	part.position = Vector3.ZERO
	part.rotation = Vector3.ZERO
	return part
