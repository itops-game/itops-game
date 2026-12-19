extends RefCounted

const SCENE := preload("res://assets/models/rack_rails.glb")

const EAR_X := 0.238
const EAR_W := 0.060
const EAR_H := 0.056
const EAR_REAR := 0.358
const EAR_FRONT := 0.445
const SCREW_DY := 0.016
const SCREW_Z0 := 0.440
const SCREW_Z1 := 0.434
const REAR_LIP_Z := 0.429
const REAR_SCREW_Z0 := 0.418
const REAR_SCREW_Z1 := 0.424

static func make() -> Node3D:
	# Outer wrapper stays unrotated (rack axes: x=width, y=up, z=depth).
	# The GLB model itself is rotated inside it; ears/screws added to the
	# wrapper therefore land at the real front/back ends of the rail.
	var root := Node3D.new()
	root.name = "rack_rails"
	var n: Node3D = SCENE.instantiate()
	n.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	root.add_child(n)
	add_mount_ears(root)
	return root

static func _metal(color: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = 0.85
	m.roughness = rough
	return m

static func add_mount_ears(root: Node3D) -> void:
	for face in [1.0, -1.0]:
		# ear plates end against the cage-nut strips on the upright faces:
		# front plate ends at local 0.429 (rack 0.449), rear plate at local -0.431
		var plate_end: float = 0.429 if face > 0.0 else EAR_FRONT
		var p_mid := (EAR_REAR + plate_end) * 0.5
		var p_depth := plate_end - EAR_REAR
		for sx in [-EAR_X, EAR_X]:
			var plate := MeshInstance3D.new()
			var pb := BoxMesh.new()
			pb.size = Vector3(EAR_W, EAR_H, p_depth)
			plate.mesh = pb
			plate.position = Vector3(sx, 0.0, face * p_mid)
			plate.material_override = _metal(Color(0.42, 0.44, 0.48), 0.42)
			root.add_child(plate)
			var lip := MeshInstance3D.new()
			var lb := BoxMesh.new()
			lb.size = Vector3(EAR_W + 0.002, EAR_H + 0.002, 0.004)
			lip.mesh = lb
			var lip_z: float = 0.431 if face > 0.0 else -REAR_LIP_Z
			lip.position = Vector3(sx, 0.0, lip_z)
			lip.material_override = _metal(Color(0.42, 0.44, 0.48), 0.42)
			root.add_child(lip)
			for dy in [-SCREW_DY, SCREW_DY]:
				var hole := MeshInstance3D.new()
				var hb := CylinderMesh.new()
				hb.top_radius = 0.0062
				hb.bottom_radius = 0.0062
				hb.height = 0.007
				hb.radial_segments = 12
				hole.mesh = hb
				hole.rotation.x = deg_to_rad(90.0)
				hole.position = Vector3(sx, dy, lip_z)
				hole.material_override = _metal(Color(0.06, 0.06, 0.07), 0.65)
				root.add_child(hole)

static func add_screws(root: Node3D) -> void:
	# visible screw heads seated on the ear lips, aligned with the holes
	var metal := _metal(Color(0.72, 0.73, 0.77), 0.28)
	var dark := _metal(Color(0.20, 0.20, 0.23), 0.40)
	for face in [1.0, -1.0]:
		for sx in [-EAR_X, EAR_X]:
			for dy in [-SCREW_DY, SCREW_DY]:
				var head_z: float = face * SCREW_Z1 if face > 0.0 else -REAR_SCREW_Z1
				var head := MeshInstance3D.new()
				var hm := CylinderMesh.new()
				hm.top_radius = 0.0105
				hm.bottom_radius = 0.0105
				hm.height = 0.006
				hm.radial_segments = 6
				head.mesh = hm
				head.rotation.x = deg_to_rad(90.0)
				head.position = Vector3(sx, dy, head_z)
				head.material_override = metal
				root.add_child(head)
				var slot := MeshInstance3D.new()
				var sb := BoxMesh.new()
				sb.size = Vector3(0.014, 0.0032, 0.0026)
				slot.mesh = sb
				slot.position = Vector3(sx, dy, head_z + 0.0034)
				slot.material_override = dark
				root.add_child(slot)
