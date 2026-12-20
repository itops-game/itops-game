extends RefCounted

const ServerUnitScript := preload("res://scripts/server_unit.gd")
const Hardware := preload("res://scripts/hardware.gd")
const COMPONENT_TYPES := Hardware.PARTS

const S := Vector3(0.46, 0.042, 0.6)

static func make(type: String) -> Node3D:
	if type in Hardware.CASES:
		var su: Node3D = ServerUnitScript.new()
		su.build(type)
		return su
	var root := Node3D.new()
	match type:
		"switch":
			_switch(root)
		"patch":
			_patch(root)
		"router":
			_router(root)
		_:
			_switch(root)
	_rack_ears(root)
	return root

static func make_component(type: String) -> Node3D:
	return ServerUnitScript.make_component_visual(type)

static func _chassis(root: Node3D, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = S
	m.mesh = b
	m.material_override = _mat(color, 0.2, 0.55)
	root.add_child(m)
	var face := MeshInstance3D.new()
	var fb := BoxMesh.new()
	fb.size = Vector3(S.x - 0.03, S.y * 0.78, 0.004)
	face.mesh = fb
	face.position = Vector3(0, 0, S.z * 0.5 - 0.004)
	face.material_override = _mat(color.lightened(0.38), 0.25, 0.5)
	root.add_child(face)
	var lid := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(S.x - 0.07, 0.002, S.z - 0.10)
	lid.mesh = lb
	lid.position = Vector3(0, S.y * 0.5 + 0.001, 0)
	lid.material_override = _mat(color.lightened(0.22), 0.15, 0.6)
	root.add_child(lid)
	for ex in [-1.0, 1.0]:
		var ear := MeshInstance3D.new()
		var eb := BoxMesh.new()
		eb.size = Vector3(0.024, 0.042, 0.05)
		ear.mesh = eb
		ear.position = Vector3(ex * (S.x * 0.5 - 0.006), 0.0, S.z * 0.5 - 0.028)
		ear.material_override = _mat(Color(0.42, 0.44, 0.47), 0.6, 0.4)
		root.add_child(ear)

static func _rack_ears(root: Node3D) -> void:
	var metal := _mat(Color(0.50, 0.52, 0.56), 0.75, 0.35)
	var dark := _mat(Color(0.06, 0.06, 0.07), 0.4, 0.6)
	for ex in [-1.0, 1.0]:
		var plate := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.052, 0.043, 0.016)
		plate.mesh = pb
		plate.position = Vector3(ex * 0.245, 0.0, S.z * 0.5 + 0.004)
		plate.material_override = metal
		root.add_child(plate)
		for dy in [-0.012, 0.012]:
			var hole := MeshInstance3D.new()
			var hb := CylinderMesh.new()
			hb.top_radius = 0.0065
			hb.bottom_radius = 0.0065
			hb.height = 0.004
			hb.radial_segments = 12
			hole.mesh = hb
			hole.rotation.x = deg_to_rad(90.0)
			hole.position = Vector3(ex * 0.245, dy, S.z * 0.5 + 0.013)
			hole.material_override = dark
			root.add_child(hole)
			var head := MeshInstance3D.new()
			var hm := CylinderMesh.new()
			hm.top_radius = 0.0060
			hm.bottom_radius = 0.0060
			hm.height = 0.004
			hm.radial_segments = 6
			head.mesh = hm
			head.rotation.x = deg_to_rad(90.0)
			head.position = Vector3(ex * 0.245, dy, S.z * 0.5 + 0.0155)
			head.material_override = _mat(Color(0.74, 0.75, 0.79), 0.8, 0.28)
			root.add_child(head)

static func _mat(color: Color, metallic := 0.0, roughness := 0.7, emission := Color(0, 0, 0)) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = metallic
	mat.roughness = roughness
	if emission != Color(0, 0, 0):
		mat.emission_enabled = true
		mat.emission = emission
		mat.emission_energy_multiplier = 2.0
	return mat

static func _part(root: Node3D, size: Vector3, pos: Vector3, color: Color, emission := Color(0, 0, 0)) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = _mat(color, 0.2, 0.5, emission)
	root.add_child(m)

static func _switch(root: Node3D) -> void:
	_chassis(root, Color(0.20, 0.22, 0.25))
	for row in range(2):
		for i in range(8):
			_part(root, Vector3(0.026, 0.012, 0.008), Vector3(-0.18 + i * 0.045, -0.008 + row * 0.017, S.z * 0.5), Color(0.02, 0.02, 0.02))
	_part(root, Vector3(0.01, 0.01, 0.008), Vector3(0.2, 0.01, S.z * 0.5), Color(0.1, 0.1, 0.1), Color(0.2, 1.0, 0.4))
	_part(root, Vector3(0.34, 0.009, 0.007), Vector3(0, 0.013, S.z * 0.5), Color(0.04, 0.06, 0.04), Color(0.10, 0.85, 0.30))
	for i in range(4):
		_part(root, Vector3(0.30, 0.002, 0.028), Vector3(0, 0.022, -0.13 + i * 0.075), Color(0.07, 0.08, 0.10))

static func _patch(root: Node3D) -> void:
	_chassis(root, Color(0.25, 0.27, 0.30))
	for i in range(12):
		_part(root, Vector3(0.022, 0.02, 0.008), Vector3(-0.19 + i * 0.033, 0.0, S.z * 0.5), Color(0.03, 0.03, 0.03))
	_part(root, Vector3(0.34, 0.009, 0.007), Vector3(0, 0.013, S.z * 0.5), Color(0.05, 0.06, 0.08), Color(0.16, 0.40, 0.90))

static func _router(root: Node3D) -> void:
	_chassis(root, Color(0.18, 0.23, 0.22))
	for i in range(6):
		_part(root, Vector3(0.030, 0.014, 0.008), Vector3(-0.175 + i * 0.036, -0.006, S.z * 0.5), Color(0.02, 0.02, 0.02))
		for j in range(2):
			_part(root, Vector3(0.005, 0.003, 0.007), Vector3(-0.175 + i * 0.036, -0.002 + j * 0.007, S.z * 0.5 + 0.004), Color(0.14, 0.9, 0.35), Color(0.1, 0.8, 0.3))
	_part(root, Vector3(0.012, 0.012, 0.008), Vector3(0.19, 0.008, S.z * 0.5), Color(0.1, 0.1, 0.1), Color(1.0, 0.6, 0.1))
	_part(root, Vector3(0.34, 0.009, 0.007), Vector3(-0.02, 0.014, S.z * 0.5), Color(0.04, 0.07, 0.05), Color(0.15, 0.85, 0.45))
	for ex in [-0.15, 0.15]:
		_part(root, Vector3(0.010, 0.012, 0.06), Vector3(ex, 0.025, -0.22), Color(0.06, 0.06, 0.07))
	for i in range(4):
		_part(root, Vector3(0.30, 0.002, 0.028), Vector3(0, 0.022, -0.13 + i * 0.075), Color(0.06, 0.08, 0.07))
