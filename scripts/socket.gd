extends StaticBody3D

var plugged := false
var installed := true
var wired := true
var faceplate_off := false
var ports := 2
var trunk: Node = null

var _game: Node
var _led_mat: StandardMaterial3D
var _cable: Node3D
var _face_pivot: Node3D
var _wires: Node3D
var _terminals: Array = []
var _punch_tool: Node3D
var _spark: MeshInstance3D
var _home_pos := Vector3.ZERO
var _home_rot := Vector3.ZERO
var _tween: Tween

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_game = get_tree().get_first_node_in_group("game")
	_home_pos = position
	_home_rot = rotation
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

	# keystone punch-down terminals (T568B) hidden by the faceplate
	_wires = Node3D.new()
	add_child(_wires)
	var t568b := [Color(0.82,0.82,0.78), Color(0.72,0.36,0.12), Color(0.30,0.72,0.32), Color(0.16,0.30,0.72),
		Color(0.62,0.62,0.86), Color(0.16,0.62,0.24), Color(0.70,0.52,0.34), Color(0.55,0.40,0.28)]
	for i in t568b.size():
		var x := -0.032 + i * 0.0092
		var term := _box(Vector3(0.0068, 0.020, 0.010), Vector3(x, 0.020, 0.031), t568b[i], _wires, 0.7, 0.3)
		_terminals.append(term)
		_box(Vector3(0.0042, 0.030, 0.006), Vector3(x, -0.010, 0.031), t568b[i], _wires, 0.1, 0.55)
	_box(Vector3(0.090, 0.010, 0.008), Vector3(0, 0.040, 0.031), Color(0.48,0.49,0.52), _wires, 0.6, 0.35)

	# punch-down tool used for the wiring animation
	_punch_tool = Node3D.new()
	_punch_tool.visible = false
	add_child(_punch_tool)
	_box(Vector3(0.014, 0.070, 0.014), Vector3(0, 0.035, 0), Color(0.16, 0.17, 0.20), _punch_tool, 0.4, 0.4)
	_box(Vector3(0.022, 0.014, 0.022), Vector3(0, -0.006, 0), Color(0.55, 0.57, 0.60), _punch_tool, 0.7, 0.3)
	_box(Vector3(0.006, 0.020, 0.006), Vector3(0, -0.022, 0), Color(0.30, 0.31, 0.34), _punch_tool, 0.8, 0.25)
	_spark = MeshInstance3D.new()
	var sk := SphereMesh.new()
	sk.radius = 0.012
	sk.height = 0.024
	_spark.mesh = sk
	_spark.visible = false
	var skm := StandardMaterial3D.new()
	skm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	skm.albedo_color = Color(0.6, 0.95, 1.0)
	skm.emission_enabled = true
	skm.emission = Color(0.5, 0.9, 1.0)
	skm.emission_energy_multiplier = 4.0
	_spark.material_override = skm
	_punch_tool.add_child(_spark)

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

	# Cat6 patch cable
	_cable = Node3D.new()
	add_child(_cable)
	var jacket := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.006
	cm.height = 0.42
	cm.radial_segments = 10
	jacket.mesh = cm
	jacket.position = Vector3(0.0, -0.240, 0.070)
	jacket.material_override = _mat(Color(0.10, 0.22, 0.52), 0.05, 0.55)
	_cable.add_child(jacket)
	var plug := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.026, 0.018, 0.030)
	plug.mesh = pb
	plug.position = Vector3(0.0, -0.052, 0.060)
	plug.material_override = _mat(Color(0.80, 0.80, 0.78), 0.05, 0.45)
	_cable.add_child(plug)
	var clip := MeshInstance3D.new()
	var clb := BoxMesh.new()
	clb.size = Vector3(0.012, 0.010, 0.026)
	clip.mesh = clb
	clip.position = Vector3(0.0, -0.060, 0.060)
	clip.material_override = _mat(Color(0.70, 0.70, 0.68), 0.0, 0.5)
	_cable.add_child(clip)
	_cable.visible = plugged and wired

	_wires.visible = faceplate_off
	_led_mat.emission = Color(0.2, 1.0, 0.4) if wired else Color(1.0, 0.35, 0.12)
	_led_mat.emission_energy_multiplier = 2.0 if wired else 0.6

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.22, 0.17, 0.11)
	col.shape = bs
	col.position = Vector3(0, 0, 0.05)
	add_child(col)

func _animate_punchdown() -> void:
	if _punch_tool == null:
		return
	_punch_tool.visible = true
	_punch_tool.position = Vector3(-0.045, 0.10, 0.085)
	if _spark:
		_spark.visible = true
	var tw := create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	for i in range(8):
		var x := -0.032 + i * 0.0092
		tw.tween_property(_punch_tool, "position", Vector3(x, -0.010, 0.062), 0.06)
		tw.tween_property(_punch_tool, "position", Vector3(x, 0.070, 0.090), 0.06)
		tw.parallel().tween_property(_spark, "scale", Vector3.ONE * (1.6 if i % 2 == 0 else 0.5), 0.12)
	tw.tween_callback(func():
		_punch_tool.visible = false
		if _spark:
			_spark.visible = false
			_spark.scale = Vector3.ONE)
	# terminals flash as each wire is punched down
	for i in _terminals.size():
		var term: MeshInstance3D = _terminals[i]
		if is_instance_valid(term):
			var t2 := create_tween()
			t2.tween_interval(i * 0.05)
			t2.tween_property(term, "scale", Vector3(1.6, 1.6, 1.6), 0.08)
			t2.tween_property(term, "scale", Vector3.ONE, 0.16)

func _trunk_open() -> bool:
	return _game != null and _game.has_method("trunking_is_open") and _game.trunking_is_open()

func _trunk_has_cables() -> bool:
	return _game != null and _game.has_method("trunk_cable_count") and _game.trunk_cable_count() >= ports

func get_prompt() -> String:
	if not wired:
		if _trunk_open() and _trunk_has_cables():
			return "[E] Zarób przewody (punch-down)  |  [R] Zabierz gniazdo do ręki"
		return "[E] Otwórz maskownicę / dodaj kabel  |  [R] Zabierz gniazdo do ręki"
	if faceplate_off:
		return "[E] Załóż maskownicę  |  [R] Zabierz gniazdo do ręki"
	if plugged:
		return "[E] Wypnij patchcord  |  [R] Zabierz gniazdo do ręki"
	return "[E] Wepnij patchcord (musisz mieć go w ręce)  |  [R] Zabierz gniazdo do ręki"

func interact(_actor: Node) -> void:
	var g := _game
	if not wired:
		if not _trunk_open():
			_msg("Najpierw zdejmij maskownicę nad gniazdem [E]")
			return
		if not _trunk_has_cables():
			_msg("W maskownicy brakuje kabli - dodaj kabel dla każdego RJ45")
			return
		wired = true
		faceplate_off = true
		_wires.visible = true
		_animate_punchdown()
		_led_mat.emission = Color(0.2, 1.0, 0.4)
		_led_mat.emission_energy_multiplier = 2.0
		_msg("Przewody zarobione w gnieździe")
		return
	if faceplate_off:
		faceplate_off = false
		_wires.visible = false
		_animate_face(false)
		_msg("Maskownica założona")
		return
	if plugged:
		plugged = false
		_cable.visible = false
		if g:
			g.held_device = "patchcord"
			g._update_held()
		_msg("Patchcord wypięty - trzymasz go w ręce")
		return
	if g == null or g.held_device != "patchcord":
		_msg("Potrzebujesz patchcordu w ręce, aby wpiąć go do gniazda")
		return
	g.held_device = ""
	g._update_held()
	plugged = true
	_cable.visible = true
	_msg("Patchcord wpięty do gniazda")

func remove_item(_actor: Node = null) -> void:
	var g := _game
	if not installed:
		_install()
		return
	# take the socket off the trunking and into the player's hand
	if g:
		if trunk and is_instance_valid(trunk) and trunk.has_method("detach_socket"):
			trunk.detach_socket(self)
		g.held_device = "lan_socket"
		g._update_held()
		_msg("Zdjąłeś gniazdo LAN do ręki (2×RJ45)")
	queue_free()

func _install() -> void:
	installed = true
	faceplate_off = false
	_wires.visible = false
	_animate_demount(false)
	_animate_face(false)
	if wired:
		_led_mat.emission = Color(0.2, 1.0, 0.4)
		_led_mat.emission_energy_multiplier = 2.0
	_msg("Moduł LAN wciśnięty w ramkę")

func _animate_demount(out: bool) -> void:
	if _tween and _tween.is_valid():
		_tween.kill()
	var target_pos := _home_pos + Vector3(0, -0.10, 0.14) if out else _home_pos
	var target_rot := _home_rot + Vector3(deg_to_rad(10.0), 0, deg_to_rad(5.0)) if out else _home_rot
	_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_tween.tween_property(self, "position", target_pos, 0.32)
	_tween.parallel().tween_property(self, "rotation", target_rot, 0.32)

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
