extends StaticBody3D

var width := 1.1
var height := 2.05
var thickness := 0.06
var closed_deg := 0.0
var open_deg := -75.0
var is_rack := false
var is_glass := true
var is_open := false
var close_blocked := false
var close_blocked_text := "Wsuń urządzenie do szafy, aby zamknąć drzwi"

var _tween: Tween

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	rotation.y = deg_to_rad(closed_deg)
	_build_leaf()

func _build_leaf() -> void:
	var mesh := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(width, height, thickness)
	mesh.mesh = bm
	mesh.position = Vector3(width * 0.5, height * 0.5, 0.0)
	mesh.material_override = _leaf_material()
	add_child(mesh)

	var frame := Color(0.14, 0.15, 0.17)
	if is_rack:
		for y in [0.012, height - 0.012]:
			_strip(Vector3(width, 0.024, thickness + 0.012), Vector3(width * 0.5, y, 0.0), frame)
		for x in [0.012, width - 0.012]:
			_strip(Vector3(0.024, height, thickness + 0.012), Vector3(x, height * 0.5, 0.0), frame)
	else:
		_strip(Vector3(width, 0.09, thickness + 0.012), Vector3(width * 0.5, 0.055, 0.0), frame)
		_strip(Vector3(width, 0.11, thickness + 0.012), Vector3(width * 0.5, height - 0.055, 0.0), frame)
		_strip(Vector3(0.09, height, thickness + 0.012), Vector3(0.045, height * 0.5, 0.0), frame)
		_strip(Vector3(0.09, height, thickness + 0.012), Vector3(width - 0.045, height * 0.5, 0.0), frame)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.80, 0.73, 0.46)
	hmat.metallic = 0.9
	hmat.roughness = 0.28
	var handle := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.019, minf(0.14, height * 0.44), 0.027) if is_rack else Vector3(0.035, 0.17, 0.035)
	handle.mesh = hb
	handle.position = Vector3(width - (0.021 if is_rack else 0.15), height * 0.5, thickness * 0.5 + 0.02)
	handle.material_override = hmat
	add_child(handle)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, thickness)
	col.shape = bs
	col.position = Vector3(width * 0.5, height * 0.5, 0.0)
	add_child(col)

func _leaf_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if is_glass:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.55, 0.72, 0.86, 0.24)
		m.metallic = 0.0
		m.metallic_specular = 0.2
		m.roughness = 0.08
	else:
		m.albedo_color = Color(0.27, 0.21, 0.16)
		m.metallic = 0.1
		m.roughness = 0.55
	return m

func _strip(size: Vector3, pos: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.4
	mat.roughness = 0.5
	m.material_override = mat
	add_child(m)

func toggle_wheels() -> void:
	if is_rack:
		get_parent().toggle_wheels()

func get_prompt() -> String:
	if is_rack and not is_open:
		return get_parent().get_prompt()
	if is_open and close_blocked:
		return close_blocked_text + " [E]"
	return "Zamknij drzwi [E]" if is_open else "Otworz drzwi [E]"

func interact(_actor: Node) -> void:
	if is_open and close_blocked:
		var g := get_tree().get_first_node_in_group("game")
		if g and g.has_method("_message"):
			g._message(close_blocked_text)
		return
	is_open = not is_open
	var target := deg_to_rad(open_deg if is_open else closed_deg)
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "rotation:y", target, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
