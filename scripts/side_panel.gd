extends StaticBody3D

var panel_height := 2.08
var panel_depth := 0.82
var side := 1.0
var removed := false
var rack_side_parts: Array = []
var _rack: Node3D
var _loose := false
var _home_pos := Vector3.ZERO
var _home_rot := Vector3.ZERO
var _tween: Tween
var _parts: Node3D
var _latch: MeshInstance3D
var _col: CollisionShape3D
var _box_shape: BoxShape3D

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_rack = get_parent() as Node3D
	_home_pos = position
	_home_rot = rotation
	_build()

func _mat(color: Color, metallic := 0.0, roughness := 0.45) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _add(size: Vector3, pos: Vector3, color: Color, metallic := 0.0, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = _mat(color, metallic)
	(parent if parent != null else _parts).add_child(m)
	return m

func _build() -> void:
	var h := panel_height
	var d := panel_depth
	var metal := Color(0.13, 0.14, 0.16)
	var edge := Color(0.20, 0.21, 0.24)

	_parts = Node3D.new()
	add_child(_parts)

	_add(Vector3(0.018, h, d), Vector3.ZERO, metal, 0.35)
	_add(Vector3(0.006, h - 0.04, d - 0.04), Vector3(side * 0.012, 0, 0), Color(0.10, 0.11, 0.13), 0.2)
	# perforated vent field
	for i in range(9):
		_add(Vector3(0.005, 0.012, d * 0.40), Vector3(side * 0.018, h * (0.12 + i * 0.032), 0), Color(0.035, 0.04, 0.05), 0.1)
	# bottom + top trim
	_add(Vector3(0.026, 0.038, d), Vector3(side * 0.004, -h * 0.5 + 0.038, 0), edge, 0.5)
	_add(Vector3(0.026, 0.038, d), Vector3(side * 0.004, h * 0.5 - 0.038, 0), edge, 0.5)
	# outer face panel + stiffening ribs
	_add(Vector3(0.006, h - 0.14, d - 0.06), Vector3(side * 0.026, 0, 0), Color(0.16, 0.17, 0.19), 0.4)
	for rz in [-0.30, 0.0, 0.30]:
		_add(Vector3(0.010, h - 0.20, 0.035), Vector3(side * 0.031, 0, rz), edge, 0.45)
	# lock and handle
	var lock := _add(Vector3(0.020, 0.020, 0.020), Vector3(side * 0.036, -0.22, 0.26), Color(0.52, 0.53, 0.56), 0.8)
	lock.rotation.z = deg_to_rad(90.0)
	_add(Vector3(0.016, 0.020, 0.060), Vector3(side * 0.036, -0.22, 0.20), Color(0.40, 0.41, 0.44), 0.7)
	# side label
	var lb := Label3D.new()
	lb.text = "%dU" % _rack.units
	lb.font_size = 13
	lb.pixel_size = 0.0011
	lb.position = Vector3(side * 0.034, h * 0.22, 0.18)
	lb.rotation.y = deg_to_rad(90.0 * side)
	lb.modulate = Color(0.66, 0.68, 0.72)
	_parts.add_child(lb)

	# small mounting bracket left on the rack after the panel is taken off
	_latch = MeshInstance3D.new()
	var lb2 := BoxMesh.new()
	lb2.size = Vector3(0.020, 0.16, 0.10)
	_latch.mesh = lb2
	_latch.position = Vector3(side * 0.020, -0.30, 0.24)
	_latch.material_override = _mat(Color(0.34, 0.35, 0.38), 0.6, 0.4)
	add_child(_latch)
	_latch.visible = false

	_box_shape = BoxShape3D.new()
	_box_shape.size = Vector3(0.035, h, d)
	_col = CollisionShape3D.new()
	_col.shape = _box_shape
	add_child(_col)

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if _loose:
		if g != null and g.held_device != "":
			return "Odłóż trzymane (Q), aby podnieść panel boczny"
		return "[E] Weź panel boczny"
	if removed:
		return "[E] Przykręć panel boczny"
	return "[E] Zdejmij panel boczny (weźmiesz go do ręki)"

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if _loose:
		if g == null:
			return
		if g.held_device != "":
			g._message("Najpierw odłóż trzymane (Q)")
			return
		take_into_hand()
		g.held_device = "side_panel"
		g._held_side_panel = self
		g._update_held()
		g._message("Wziąłeś panel boczny — [E] przykręć go do szafy, [Q] odłóż")
		return
	if removed:
		# panel trzymany w rece (ukryty na miejscu montażu, widać tylko zaczep)
		if g != null and g.held_device == "side_panel" and g.get("_held_side_panel") == self:
			reinstall()
			g.held_device = ""
			g._held_side_panel = null
			g._update_held()
			g._message("Przykręcono panel boczny")
		return
	# zainstalowany -> zdejmij do ręki
	if g != null and g.held_device != "":
		g._message("Najpierw odłóż trzymane (Q)")
		return
	removed = true
	if _tween and _tween.is_valid():
		_tween.kill()
	_set_rack_side_visible(false)
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_parts, "position", Vector3(side * 0.30, -0.10, 0.22), 0.35)
	_tween.parallel().tween_property(_parts, "rotation", Vector3(0, 0, deg_to_rad(-16.0 * side)), 0.35)
	_tween.tween_callback(func():
		_parts.visible = false
		_latch.visible = true
		_box_shape.size = Vector3(0.07, 0.30, 0.22)
		_col.position = Vector3(side * 0.02, -0.30, 0.24)
		if g != null:
			g.held_device = "side_panel"
			g._held_side_panel = self
			g._update_held())
	if g != null:
		g._message("Panel boczny zdjęty — masz go w ręce ([Q] odłóż, [E] przykręć)")

func take_into_hand() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if is_instance_valid(_rack) and get_parent() != _rack:
		reparent(_rack, false)
	position = _home_pos
	rotation = _home_rot
	_parts.position = Vector3.ZERO
	_parts.rotation = Vector3.ZERO
	_parts.visible = false
	_latch.visible = true
	_loose = false
	removed = true
	_box_shape.size = Vector3(0.07, 0.30, 0.22)
	_col.position = Vector3(side * 0.02, -0.30, 0.24)
	_set_rack_side_visible(false)

func drop_loose(world_pos: Vector3, rot_y: float) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_tree().root
	if scene_root != null and get_parent() != scene_root:
		reparent(scene_root, false)
	_loose = true
	removed = true
	_parts.position = Vector3.ZERO
	_parts.rotation = Vector3.ZERO
	_parts.visible = true
	_latch.visible = false
	_box_shape.size = Vector3(0.035, panel_height, panel_depth)
	_col.position = Vector3.ZERO
	global_position = Vector3(world_pos.x, 0.04, world_pos.z)
	rotation = Vector3(0.0, rot_y, deg_to_rad(90.0 * side))

func reinstall() -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	if is_instance_valid(_rack) and get_parent() != _rack:
		reparent(_rack, false)
	position = _home_pos
	rotation = _home_rot
	_loose = false
	removed = false
	_latch.visible = false
	_box_shape.size = Vector3(0.035, panel_height, panel_depth)
	_col.position = Vector3.ZERO
	_set_rack_side_visible(true)
	_parts.visible = true
	_parts.position = Vector3(side * 0.30, -0.10, 0.22)
	_parts.rotation = Vector3(0, 0, deg_to_rad(-16.0 * side))
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(_parts, "position", Vector3.ZERO, 0.35)
	_tween.parallel().tween_property(_parts, "rotation", Vector3.ZERO, 0.35)

func _set_rack_side_visible(v: bool) -> void:
	for m in rack_side_parts:
		if is_instance_valid(m):
			m.visible = v
