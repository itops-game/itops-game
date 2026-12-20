extends StaticBody3D
## Single tool pickup shared by the 3D workbench and the service view.
var taken := false
var _driver := Node3D.new()
var _tag := Label3D.new()

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.39, 0.075, 0.14)
	col.shape = shape
	col.position.y = 0.036
	add_child(col)
	_box(self, Vector3(0.39, 0.013, 0.14), Vector3(0, 0.007, 0), Color("d05222"))
	_box(self, Vector3(0.38, 0.006, 0.13), Vector3(0, 0.016, 0), Color("202936"))
	_driver.position = Vector3(-0.02, 0.039, -0.015)
	add_child(_driver)
	_shaft(-0.089, 0.14, 0.022, Color("f39426"))
	for x in [-0.145, -0.119, -0.095, -0.071, -0.037]:
		_shaft(x, 0.012, 0.023, Color("253141"))
	_shaft(-0.014, 0.024, 0.014, Color("96a7b3"))
	_shaft(0.087, 0.178, 0.005, Color("bdc9d4"))
	_box(_driver, Vector3(0.019, 0.005, 0.005), Vector3(0.18, 0, 0), Color("475565"))
	_tag.text = "[E]   ŚRUBOKRĘT"
	_tag.font_size = 40
	_tag.pixel_size = 0.00068
	_tag.position = Vector3(0, 0.023, 0.042)
	_tag.rotation.x = -PI * 0.4
	_tag.modulate = Color("ffc362")
	add_child(_tag)

func _shaft(x: float, length: float, radius: float, color: Color) -> void:
	var shape := CylinderMesh.new()
	shape.height = length
	shape.top_radius = radius
	shape.bottom_radius = radius
	shape.radial_segments = 12
	_part(_driver, shape, Vector3(x, 0, 0), color).rotation.z = PI / 2

func _box(parent: Node, size: Vector3, pos: Vector3, color: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	_part(parent, shape, pos, color)

func _part(parent: Node, shape: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var mesh := MeshInstance3D.new()
	mesh.mesh = shape
	mesh.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mesh.material_override = mat
	parent.add_child(mesh)
	return mesh

func get_prompt() -> String:
	return "Masz już śrubokręt" if taken else "[E] Weź śrubokręt z blatu"

func interact(_actor: Node) -> void:
	var game := get_tree().get_first_node_in_group("game")
	if taken or game == null or game.has_screwdriver:
		return
	taken = true
	_driver.hide()
	_tag.text = "NARZĘDZIA"
	collision_layer = 0
	game.has_screwdriver = true
	game._update_held()
	if game.service_active:
		game._update_service_hud()
	game._message("Masz śrubokręt")
