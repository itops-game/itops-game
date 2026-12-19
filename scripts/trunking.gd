extends StaticBody3D

signal toggled(open: bool)

var length := 4.0
var cables := 0
var sockets: Array = []
var _open := false
var _pivot: Node3D
var _cover: Node3D
var _cable_root: Node3D
var _game: Node

const CABLE_COLORS := [
	Color(0.10, 0.28, 0.62), Color(0.10, 0.44, 0.62), Color(0.12, 0.50, 0.24),
	Color(0.72, 0.68, 0.58), Color(0.55, 0.20, 0.55), Color(0.20, 0.55, 0.50),
	Color(0.62, 0.32, 0.12), Color(0.38, 0.38, 0.42),
]

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build()
	_game = get_tree().get_first_node_in_group("game")

func _mat(color: Color, metallic: float, roughness: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _build() -> void:
	var base_col := Color(0.52, 0.55, 0.59)
	var edge_col := Color(0.34, 0.36, 0.40)
	var inner := Color(0.20, 0.22, 0.25)

	var base := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(length, 0.135, 0.052)
	base.mesh = bb
	base.position = Vector3(0, 0, 0.026)
	base.material_override = _mat(base_col, 0.25, 0.45)
	add_child(base)

	for ex in [-1.0, 1.0]:
		var cap := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(0.035, 0.155, 0.075)
		cap.mesh = cb
		cap.position = Vector3(ex * (length * 0.5 - 0.018), 0, 0.032)
		cap.material_override = _mat(edge_col, 0.5, 0.35)
		add_child(cap)

	var gutter := MeshInstance3D.new()
	var gb := BoxMesh.new()
	gb.size = Vector3(length - 0.06, 0.012, 0.044)
	gutter.mesh = gb
	gutter.position = Vector3(0, -0.062, 0.034)
	gutter.material_override = _mat(inner, 0.1, 0.65)
	add_child(gutter)

	# structured cabling (rebuilt from `cables`) hidden until the cover is removed
	_cable_root = Node3D.new()
	_cable_root.visible = false
	add_child(_cable_root)
	_rebuild_cables()

	# front cover is a separate panel that can be pulled off
	_pivot = Node3D.new()
	_pivot.position = Vector3.ZERO
	add_child(_pivot)

	_cover = Node3D.new()
	_pivot.add_child(_cover)
	var cover := MeshInstance3D.new()
	var cvb := BoxMesh.new()
	cvb.size = Vector3(length, 0.135, 0.020)
	cover.mesh = cvb
	cover.position = Vector3(0, 0, 0.062)
	cover.material_override = _mat(Color(0.60, 0.62, 0.66), 0.25, 0.38)
	_cover.add_child(cover)
	var lip := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(length - 0.02, 0.018, 0.016)
	lip.mesh = lb
	lip.position = Vector3(0, -0.056, 0.058)
	lip.material_override = _mat(edge_col, 0.35, 0.4)
	_cover.add_child(lip)
	for i in range(4):
		var catch := MeshInstance3D.new()
		var kb := BoxMesh.new()
		kb.size = Vector3(0.03, 0.012, 0.020)
		catch.mesh = kb
		catch.position = Vector3(-length * 0.36 + i * (length * 0.24), 0.062, 0.050)
		catch.material_override = _mat(edge_col, 0.4, 0.4)
		_cover.add_child(catch)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, 0.16, 0.12)
	col.shape = bs
	col.position = Vector3(0, 0, 0.05)
	add_child(col)

func _rebuild_cables() -> void:
	for c in _cable_root.get_children():
		c.queue_free()
	for i in cables:
		var cable := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.008
		cm.bottom_radius = 0.008
		cm.height = length - 0.10
		cm.radial_segments = 8
		cable.mesh = cm
		cable.rotation.z = deg_to_rad(90)
		cable.position = Vector3(0, -0.038 + (i % 3) * 0.024, 0.058 + (i % 4) * 0.003)
		cable.material_override = _mat(CABLE_COLORS[i % CABLE_COLORS.size()], 0.05, 0.55)
		_cable_root.add_child(cable)

func set_cable_count(n: int) -> void:
	cables = maxi(0, n)
	_rebuild_cables()

func add_cable(n := 1) -> void:
	set_cable_count(cables + n)

func cable_count() -> int:
	return cables

func port_total() -> int:
	var t := 0
	for s in sockets:
		if is_instance_valid(s):
			t += int(s.ports)
	return t

func is_open() -> bool:
	return _open

func toggle() -> void:
	_open = not _open
	if _open:
		_cable_root.visible = true
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	var target := Vector3(0, -1.42, 0.09) if _open else Vector3.ZERO
	tw.tween_property(_cover, "position", target, 0.5)
	tw.parallel().tween_property(_cover, "rotation:x", deg_to_rad(84.0) if _open else 0.0, 0.5)
	if not _open:
		tw.tween_callback(func(): _cable_root.visible = false)
	if _game and _game.has_method("set_trunking_open"):
		_game.set_trunking_open(self, _open)
	toggled.emit(_open)

func socket_offset(i: int) -> float:
	if i == 0:
		return 0.0
	var side := 1.0 if i % 2 == 1 else -1.0
	return side * (0.30 * float((i + 1) / 2))

func mount_socket(sock: Node3D) -> void:
	var idx := sockets.size()
	sockets.append(sock)
	add_child(sock)
	sock.position = Vector3(socket_offset(idx), 0.0, 0.078)
	sock.rotation.y = 0.0
	add_cable(int(sock.ports))

func detach_socket(sock: Node3D) -> void:
	sockets.erase(sock)
	set_cable_count(cables - int(sock.ports))

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if g and g.held_device == "lan_socket":
		if cables + 2 <= CABLE_COLORS.size():
			return "[E] Domontuj gniazdo LAN (2×RJ45) na maskownicy"
		return "Brak wolnych par w maskownicy"
	return "[E] Załóż maskownicę" if _open else "[E] Zdejmij maskownicę"

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g and g.held_device == "lan_socket" and g.has_method("mount_socket_on"):
		g.mount_socket_on(self)
		return
	toggle()
