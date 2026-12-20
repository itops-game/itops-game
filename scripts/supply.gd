extends StaticBody3D

signal interacted(supply)

const DeviceFactory := preload("res://scripts/device_factory.gd")

const ORDER := ["server", "switch", "router", "patch", "server"]
var cursor := 0
var _stock_nodes: Array[Node3D] = []
var _restocking := false

func _ready() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(1.3, 0.95, 0.65)
	col.shape = bs
	col.position.y = 0.475
	add_child(col)

	# cabinet
	_part(Vector3(1.3, 0.9, 0.65), Vector3(0, 0.45, 0), Color(0.20, 0.21, 0.24))
	_part(Vector3(1.34, 0.06, 0.69), Vector3(0, 0.93, 0), Color(0.14, 0.14, 0.16))
	_part(Vector3(1.06, 0.03, 0.64), Vector3(0, 0.975, 0), Color(0.30, 0.31, 0.34))

	_build_stock()

	var lb := Label3D.new()
	lb.text = "ZAPAS SPRZETU"
	lb.font_size = 40
	lb.pixel_size = 0.002
	lb.position = Vector3(0, 1.5, 0.36)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = Color(1.0, 0.92, 0.6)
	add_child(lb)

func _part(size: Vector3, pos: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.3
	mat.roughness = 0.6
	m.material_override = mat
	add_child(m)

func _build_stock() -> void:
	for n in _stock_nodes:
		if is_instance_valid(n):
			n.queue_free()
	_stock_nodes.clear()
	var n := ORDER.size()
	var base := 1.0
	for i in range(n - 1, -1, -1):
		var type: String = ORDER[(cursor + i) % ORDER.size()]
		var d: Node3D = DeviceFactory.make(type)
		if type in DeviceFactory.Hardware.CASES:
			d.set_interactive(false)
			d.position.y = base + 0.03
			base += d.height * 0.95 + 0.005
		else:
			d.position.y = base + 0.021
			base += 0.047
		d.scale = Vector3(0.94, 0.95, 0.94)
		add_child(d)
		_stock_nodes.append(d)

func offer() -> String:
	if _stock_nodes.is_empty():
		return ""
	return ORDER[cursor % ORDER.size()]

func take() -> String:
	if _stock_nodes.is_empty():
		return ""
	var t: String = ORDER[cursor % ORDER.size()]
	cursor += 1
	var top: Node3D = _stock_nodes.pop_back()
	if is_instance_valid(top):
		var tw := create_tween()
		tw.tween_property(top, "position:y", top.position.y + 0.16, 0.18)
		tw.parallel().tween_property(top, "scale", top.scale * 0.55, 0.18)
		tw.tween_callback(top.queue_free)
	if _stock_nodes.is_empty() and not _restocking:
		_restocking = true
		get_tree().create_timer(5.0).timeout.connect(_restock)
	return t

func _restock() -> void:
	_restocking = false
	_build_stock()

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if g and g.held_device != "":
		return "Odloz trzymane urzadzenie (Q), aby wziac kolejne"
	if _stock_nodes.is_empty():
		return "Dostawa sprzetu w drodze..."
	return "[E] Wez urzadzenie (%s)" % _label(offer())

func _label(t: String) -> String:
	match t:
		"server":
			return DeviceFactory.Hardware.label_of(t)
		"switch":
			return "Switch 24-port"
		"patch":
			return "Panel krosowy"
		"router":
			return "Router"
	return t

func interact(_actor: Node) -> void:
	interacted.emit(self)
