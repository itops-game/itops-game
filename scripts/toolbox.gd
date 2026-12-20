extends StaticBody3D

const BODY := Color(0.58, 0.12, 0.12)
const BODY_DARK := Color(0.36, 0.08, 0.08)
const METAL := Color(0.55, 0.56, 0.59)
const HANDLE := Color(0.12, 0.12, 0.13)

var on_shelf := false
var taken := false
var _driver: Node3D

func _ready() -> void:
	collision_layer = 0 if on_shelf else 1
	collision_mask = 0

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.44, 0.24, 0.28)
	col.shape = bs
	col.position = Vector3(0, 0.12, 0)
	add_child(col)

	# body + lid
	_part(Vector3(0.44, 0.20, 0.26), Vector3(0, 0.10, 0), BODY)
	_part(Vector3(0.46, 0.05, 0.28), Vector3(0, 0.225, 0), BODY_DARK)
	_part(Vector3(0.40, 0.012, 0.04), Vector3(0, 0.256, 0), METAL)
	for sx in [-0.13, 0.13]:
		_part(Vector3(0.03, 0.06, 0.30), Vector3(sx, 0.20, 0), METAL)
	_part(Vector3(0.10, 0.05, 0.035), Vector3(0, 0.255, 0), HANDLE)

	# screwdriver lying on the lid
	_driver = Node3D.new()
	_driver.position = Vector3(0.02, 0.295, 0.02)
	_driver.rotation_degrees = Vector3(0, 24.0, 0)
	add_child(_driver)
	_part(Vector3(0.115, 0.032, 0.032), Vector3(-0.04, 0, 0), Color(0.85, 0.55, 0.10), _driver)
	_part(Vector3(0.02, 0.022, 0.022), Vector3(0.022, 0, 0), METAL, _driver)
	_part(Vector3(0.16, 0.009, 0.009), Vector3(0.11, 0, 0), Color(0.72, 0.73, 0.76), _driver)
	_part(Vector3(0.03, 0.007, 0.007), Vector3(0.20, 0, 0), Color(0.35, 0.35, 0.38), _driver)

	if on_shelf:
		_driver.position = Vector3(-0.055, 0.105, 0.166)
		_driver.rotation_degrees = Vector3(0, 0, 12.0)
		return

	var lb := Label3D.new()
	lb.text = "NARZĘDZIA"
	lb.font_size = 36
	lb.pixel_size = 0.0018
	lb.position = Vector3(0, 0.32, 0.20)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = Color(1.0, 0.82, 0.4)
	add_child(lb)

func _part(size: Vector3, pos: Vector3, color: Color, parent: Node3D = null) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.45
	mat.roughness = 0.45
	m.material_override = mat
	(parent if parent != null else self).add_child(m)

func get_prompt() -> String:
	if taken:
		return "Skrzynka narzędziowa (pusta)"
	return "[E] Weź śrubokręt"

func interact(_actor: Node) -> void:
	if taken:
		return
	taken = true
	if is_instance_valid(_driver):
		_driver.visible = false
	var g := get_tree().get_first_node_in_group("game")
	if g:
		g.has_screwdriver = true
		if g.has_method("_message"):
			g._message("Masz śrubokręt")
		if g.has_method("_update_held"):
			g._update_held()
