extends RefCounted

const SCENE := preload("res://assets/models/rack_rails.glb")

# All dimensions in metres. The two outer holes of each U share these axes
# across uprights, sliding rails, network devices and the animated driver.
const EAR_X := 0.238
const SCREW_DY := 0.015875
const U_HEIGHT := 0.04445
const RAIL_OFFSET := 0.020
const PLATE := 0.004
const HEAD_HEIGHT := 0.004
const HEAD_RADIUS := 0.006
const TRAVEL := 0.010
const FULL_DEPTH := 0.90

static func make(depth := FULL_DEPTH) -> Node3D:
	var root := Node3D.new()
	root.name = "rack_rails"
	var n: Node3D = SCENE.instantiate()
	n.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	# The imported profile extends 29 mm above the centre. Keep it inside one U.
	n.scale.z = (U_HEIGHT * 0.5 - 0.001) / 0.029
	var reach := depth * 0.5 - RAIL_OFFSET
	# Only the telescoping section changes length. Flanges and holes stay full size.
	n.scale.y = reach / (FULL_DEPTH * 0.5 - RAIL_OFFSET)
	root.add_child(n)
	var metal := _metal(Color("8994a1"))
	for face in [-1.0, 1.0]:
		var start := 0.35 * n.scale.y
		var end := reach if face > 0 else reach - PLATE
		for x in [-EAR_X, EAR_X]:
			var rail := MeshInstance3D.new()
			var block := BoxMesh.new()
			block.size = Vector3(0.012, 0.032, end - start)
			rail.mesh = block
			rail.position = Vector3(x + signf(x) * 0.013, 0.0, face * (start + end) * 0.5)
			rail.material_override = metal
			root.add_child(rail)
		add_ears(root, face * reach)
	return root

static func _metal(color: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.70
	m.roughness = 0.35
	return m

static func add_ears(root: Node3D, plane_z: float, y := 0.0) -> void:
	var steel := _metal(Color("94a1af"))
	var dark := _metal(Color("151b25"))
	for x in [-EAR_X, EAR_X]:
		var lip := MeshInstance3D.new()
		var plate := BoxMesh.new()
		plate.size = Vector3(0.041, 0.043, PLATE)
		lip.mesh = plate
		lip.position = Vector3(x, y, plane_z + PLATE * 0.5)
		lip.material_override = steel
		root.add_child(lip)
		for dy in [-SCREW_DY, SCREW_DY]:
			var hole := MeshInstance3D.new()
			var bore := CylinderMesh.new()
			bore.top_radius = 0.004
			bore.bottom_radius = bore.top_radius
			bore.height = 0.0005
			bore.radial_segments = 16
			hole.mesh = bore
			hole.rotation.x = PI * 0.5
			hole.position = Vector3(x, y + dy, plane_z + PLATE)
			hole.material_override = dark
			hole.set_meta("mount_hole", true)
			root.add_child(hole)

# Use the actual hole centres, including the rear pair. The same screw nodes
# are reused when unscrewing, so no static heads remain underneath.
static func add_screws(root: Node3D) -> Array:
	var screws := []
	for child in root.get_children():
		if child.has_meta("z1"):
			screws.append(child)
	if not screws.is_empty():
		return screws
	var metal := _metal(Color("d4dce4"))
	var dark := _metal(Color("15212d"))
	for hole in root.get_children():
		if not hole.has_meta("mount_hole"):
			continue
		var pivot := Node3D.new()
		pivot.position = hole.position + Vector3.BACK * HEAD_HEIGHT * 0.5
		pivot.set_meta("bore", hole)
		hole.visible = false
		pivot.set_meta("z1", pivot.position.z)
		pivot.set_meta("z0", pivot.position.z + TRAVEL)
		root.add_child(pivot)
		screws.append(pivot)
		var head := MeshInstance3D.new()
		var hm := CylinderMesh.new()
		hm.top_radius = HEAD_RADIUS
		hm.bottom_radius = HEAD_RADIUS
		hm.height = HEAD_HEIGHT
		hm.radial_segments = 6
		head.mesh = hm
		head.rotation.x = PI * 0.5
		head.material_override = metal
		pivot.add_child(head)
		var shaft := MeshInstance3D.new()
		var stem := CylinderMesh.new()
		stem.top_radius = 0.003
		stem.bottom_radius = stem.top_radius
		stem.height = TRAVEL + PLATE
		stem.radial_segments = 8
		shaft.mesh = stem
		shaft.rotation.x = PI * 0.5
		shaft.position.z = -(stem.height + HEAD_HEIGHT) * 0.5
		shaft.material_override = metal
		pivot.add_child(shaft)
		for angle in [0.0, PI * 0.5]:
			var slot := MeshInstance3D.new()
			var sb := BoxMesh.new()
			sb.size = Vector3(0.008, 0.0016, 0.0006)
			slot.mesh = sb
			slot.position.z = HEAD_HEIGHT * 0.5
			slot.rotation.z = angle
			slot.material_override = dark
			pivot.add_child(slot)
	return screws
