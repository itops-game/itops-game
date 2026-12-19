extends StaticBody3D

var faceplate_off := false
var ports := 2
var trunk: Node = null

var _game: Node
var _led_mat: StandardMaterial3D
var _face_pivot: Node3D

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_game = get_tree().get_first_node_in_group("game")
	_build()

func _mat(color: Color, metallic := 0.0, roughness := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _box(size: Vector3, pos: Vector3, color: Color, parent: Node3D = null, metallic := 0.0, roughness := 0.5) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = _mat(color, metallic, roughness)
	(parent if parent != null else self).add_child(m)
	return m

func _cyl(radius: float, height: float, pos: Vector3, color: Color, parent: Node3D = null) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = radius
	c.bottom_radius = radius
	c.height = height
	c.radial_segments = 16
	m.mesh = c
	m.rotation.x = deg_to_rad(90.0)
	m.position = pos
	m.material_override = _mat(color, 0.35, 0.4)
	(parent if parent != null else self).add_child(m)
	return m

func _build() -> void:
	# surface mount back box
	_box(Vector3(0.200, 0.150, 0.050), Vector3(0, 0, 0.002), Color(0.72, 0.73, 0.75), self, 0.12, 0.55)
	_box(Vector3(0.184, 0.134, 0.010), Vector3(0, 0, 0.028), Color(0.30, 0.31, 0.33), self, 0.1, 0.6)

	# faceplate pops straight off the front
	_face_pivot = Node3D.new()
	_face_pivot.position = Vector3.ZERO
	add_child(_face_pivot)
	var face := Node3D.new()
	_face_pivot.add_child(face)

	_box(Vector3(0.204, 0.156, 0.011), Vector3(0, 0, 0.045), Color(0.86, 0.87, 0.89), face, 0.12, 0.34)
	_box(Vector3(0.196, 0.148, 0.008), Vector3(0, 0, 0.053), Color(0.97, 0.97, 0.96), face, 0.05, 0.28)
	_box(Vector3(0.170, 0.122, 0.004), Vector3(0, 0, 0.058), Color(0.90, 0.91, 0.92), face, 0.08, 0.4)
	# corner screw caps
	for sx in [-0.082, 0.082]:
		for sy in [0.060, -0.060]:
			_cyl(0.009, 0.006, Vector3(sx, sy, 0.060), Color(0.55, 0.56, 0.58), face)

	# two RJ45 keystone jacks, centred on the faceplate
	for px in [-0.030, 0.030]:
		_box(Vector3(0.054, 0.048, 0.014), Vector3(px, 0.006, 0.056), Color(0.16, 0.17, 0.19), face, 0.06, 0.5)
		_box(Vector3(0.044, 0.038, 0.010), Vector3(px, 0.006, 0.049), Color(0.035, 0.035, 0.04), face, 0.04, 0.55)
		for i in range(8):
			_box(Vector3(0.0026, 0.018, 0.004), Vector3(px - 0.016 + i * 0.0046, 0.015, 0.052), Color(0.86, 0.72, 0.30), face, 0.9, 0.25)
		_box(Vector3(0.046, 0.009, 0.006), Vector3(px, -0.017, 0.052), Color(0.52, 0.53, 0.55), face, 0.6, 0.35)

	# link/activity LEDs
	_led_mat = StandardMaterial3D.new()
	_led_mat.albedo_color = Color(0.3, 0.8, 0.4)
	_led_mat.emission_enabled = true
	_led_mat.emission = Color(0.2, 1.0, 0.4)
	_led_mat.emission_energy_multiplier = 2.0
	for lx in [-0.066, -0.052]:
		var led := MeshInstance3D.new()
		var lbm := BoxMesh.new()
		lbm.size = Vector3(0.008, 0.008, 0.006)
		led.mesh = lbm
		led.position = Vector3(lx, -0.052, 0.060)
		led.material_override = _led_mat
		face.add_child(led)
	var label := Label3D.new()
	label.text = "LAN"
	label.font_size = 28
	label.pixel_size = 0.0013
	label.position = Vector3(0.0, -0.052, 0.063)
	label.modulate = Color(0.22, 0.24, 0.28)
	face.add_child(label)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.22, 0.17, 0.11)
	col.shape = bs
	col.position = Vector3(0, 0, 0.05)
	add_child(col)

func get_prompt() -> String:
	var action := "Załóż" if faceplate_off else "Zdejmij"
	return "[E] %s osłonę gniazda  |  [R] Zabierz gniazdo LAN" % action

func interact(_actor: Node) -> void:
	faceplate_off = not faceplate_off
	_animate_face(faceplate_off)

func remove_item(_actor: Node = null) -> void:
	var g := _game
	if g != null and g.held_device != "":
		_msg("Najpierw odłóż trzymany przedmiot")
		return
	# take the socket off the trunking and into the player's hand
	if g:
		if trunk and is_instance_valid(trunk) and trunk.has_method("detach_socket"):
			trunk.detach_socket(self)
		g.held_device = "lan_socket"
		g._update_held()
		_msg("Zdjąłeś gniazdo LAN do ręki (2×RJ45)")
	queue_free()

func _animate_face(open: bool) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if open:
		tw.tween_property(_face_pivot, "position", Vector3(0, -0.06, 0.16), 0.32)
		tw.parallel().tween_property(_face_pivot, "rotation:x", deg_to_rad(-12.0), 0.32)
	else:
		tw.tween_property(_face_pivot, "position", Vector3.ZERO, 0.32)
		tw.parallel().tween_property(_face_pivot, "rotation:x", 0.0, 0.32)

func _msg(text: String) -> void:
	if _game and _game.has_method("_message"):
		_game._message(text)
