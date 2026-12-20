extends StaticBody3D

const DeviceFactory := preload("res://scripts/device_factory.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")

var items: Array[String] = [
	"server", "switch", "toolbox", "patch", "router",
	"rails", "lan_socket", "lan_socket", "psu", "psu",
	"ssd", "ssd", "hdd_sled", "hdd", "fan",
	"motherboard", "cpu", "cpu", "cooler", "ram",
	"motherboard_amd", "cpu_amd", "cpu_amd", "cooler", "ram",
	"nic", "gpu", "nvme", "raid", "paste",
	"fan", "fan", "ram", "ram", "paste",
]
var _stored_servers := {}
var length := 4.4
var _item_root: Node3D
var _item_nodes: Array[Node3D] = []

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build_frame()
	_item_root = Node3D.new()
	add_child(_item_root)
	_refresh_items()
	_build_decor()

func _mat(color: Color, metallic := 0.0, roughness := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _add(size: Vector3, pos: Vector3, color: Color, metallic := 0.0, roughness := 0.5) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = _mat(color, metallic, roughness)
	add_child(m)
	return m

func _build_frame() -> void:
	var steel := Color(0.30, 0.32, 0.36)
	var dark := Color(0.15, 0.16, 0.18)
	var shelf := Color(0.42, 0.43, 0.46)
	var yellow := Color(0.78, 0.62, 0.18)
	var half := length * 0.5
	for sx in [-1.0, 1.0]:
		_add(Vector3(0.055, 2.18, 0.56), Vector3(sx * (half - 0.03), 1.09, 0), steel, 0.5, 0.4)
		_add(Vector3(0.070, 0.06, 0.60), Vector3(sx * (half - 0.03), 0.03, 0), dark, 0.4, 0.5)
		for i in range(8):
			_add(Vector3(0.012, 0.012, 0.012), Vector3(sx * (half - 0.002), 0.35 + i * 0.22, 0.28), yellow)
	for row in range(7):
		var y := 0.16 + row * 0.28
		_add(Vector3(length, 0.035, 0.56), Vector3(0, y, 0), shelf, 0.45, 0.4)
		_add(Vector3(length - 0.04, 0.055, 0.02), Vector3(0, y + 0.030, 0.282), dark, 0.3, 0.5)
		_add(Vector3(length - 0.10, 0.006, 0.50), Vector3(0, y + 0.022, -0.01), Color(0.20, 0.21, 0.23), 0.2, 0.65)
	# perforated rear panel
	for i in range(9):
		_add(Vector3(0.46, 0.010, 0.006), Vector3(-1.8 + i * 0.45, 1.15, -0.276), Color(0.10, 0.11, 0.13), 0.2, 0.6)
	# top shelf lip and label plate
	_add(Vector3(length, 0.045, 0.60), Vector3(0, 2.19, 0), steel, 0.5, 0.4)
	var plate := _add(Vector3(0.92, 0.09, 0.022), Vector3(0, 2.16, 0.30), Color(0.12, 0.13, 0.15), 0.2, 0.5)
	var lb := Label3D.new()
	lb.text = "INWENTARZ"
	lb.font_size = 46
	lb.pixel_size = 0.0019
	lb.position = Vector3(0, 2.16, 0.316)
	lb.modulate = Color(1.0, 0.82, 0.38)
	add_child(lb)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, 2.2, 0.64)
	col.shape = bs
	col.position = Vector3(0, 1.1, 0)
	add_child(col)

func _build_decor() -> void:
	# dark backing makes the open shelving read as a storage unit
	_add(Vector3(4.28, 2.06, 0.018), Vector3(0, 1.10, -0.282), Color(0.18, 0.20, 0.23), 0.1, 0.8)

# Fit the tilted model above the shelf lip using its actual mesh bounds.
func _display_part(type: String, pos: Vector3) -> Node3D:
	var stand := Node3D.new()
	stand.position = pos + Vector3(0, 0.095, 0.025)
	_item_root.add_child(stand)
	var comp := DeviceFactory.make_component(type)
	stand.add_child(comp)
	comp.rotation_degrees.x = 57.0
	if type in ["ram", "nvme", "nic", "gpu", "raid"]:
		comp.rotate_object_local(Vector3.UP, PI * 0.5)
	if type == "ram":
		comp.rotate_object_local(Vector3.BACK, PI * 0.5)
	var bounds := AABB()
	for mesh in comp.find_children("*", "MeshInstance3D", true, false):
		var local: Transform3D = stand.global_transform.affine_inverse() * mesh.global_transform
		var box: AABB = local * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_surface() else box
	var factor := minf(2.2, minf(0.19 / maxf(bounds.size.y, 0.001), 0.42 / maxf(bounds.size.x, 0.001)))
	comp.scale = Vector3.ONE * factor
	comp.position = -bounds.get_center() * factor
	var bottom := -bounds.size.y * factor * 0.5
	var base := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(maxf(0.15, bounds.size.x * factor + 0.03), 0.124 + bottom, 0.21)
	base.mesh = shape
	base.material_override = _mat(Color(0.085, 0.11, 0.14), 0.3, 0.5)
	base.position.y = bottom - shape.size.y * 0.5
	stand.add_child(base)
	return stand


func _refresh_items() -> void:
	for c in _item_root.get_children():
		c.queue_free()
	_item_nodes.clear()
	for i in items.size():
		var type := items[i]
		var row := i / 5
		var col := i % 5
		var x := -1.70 + col * 0.85
		var y := 0.215 + row * 0.28
		var z := 0.06
		if type == "":
			_item_nodes.append(null)
			continue
		var node: Node3D = null
		if type == "toolbox":
			node = _build_toolbox(Vector3(x, y, z))
		elif type == "rails":
			var r: Node3D = RailsFactory.make()
			r.position = Vector3(x, y + 0.035, z)
			r.scale = Vector3(0.80, 0.80, 0.80)
			r.rotation_degrees = Vector3(0, col * 8.0, 0)
			_item_root.add_child(r)
			node = r
		elif type == "lan_socket":
			var pl := MeshInstance3D.new()
			var pb2 := BoxMesh.new()
			pb2.size = Vector3(0.16, 0.12, 0.03)
			pl.mesh = pb2
			pl.position = Vector3(x, y + 0.07, z)
			pl.rotation_degrees = Vector3(0, col * 6.0, 0)
			pl.material_override = _mat(Color(0.88, 0.89, 0.91), 0.1, 0.35)
			_item_root.add_child(pl)
			node = pl
		elif type in DeviceFactory.COMPONENT_TYPES:
			node = _display_part(type, Vector3(x, y, z))
		else:
			var d: Node3D = DeviceFactory.make(type)
			d.position = Vector3(x, y + 0.048, z)
			d.scale = Vector3(0.82, 0.82, 0.82)
			d.rotation_degrees = Vector3(0, col * 6.0, 0)
			_item_root.add_child(d)
			if d.has_method("set_interactive"):
				d.set_interactive(false)
			node = d
		_item_nodes.append(node)
		var tag := Label3D.new()
		tag.text = _label(type)
		tag.font_size = 30
		tag.pixel_size = 0.00115
		tag.outline_size = 4
		tag.position = Vector3(x, y - 0.025, 0.295)
		tag.modulate = Color(0.77, 0.91, 1.0)
		if type.begins_with("cpu") or type.begins_with("motherboard"):
			tag.modulate = Color(1.0, 0.63, 0.32) if type.ends_with("_amd") else Color(0.35, 0.84, 1.0)
		_item_root.add_child(tag)

func _build_toolbox(pos: Vector3) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	_item_root.add_child(root)
	var b := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(0.52, 0.18, 0.28)
	b.mesh = bb
	b.position = Vector3(0, 0.09, 0)
	b.material_override = _mat(Color(0.55, 0.12, 0.11), 0.35, 0.45)
	root.add_child(b)
	var lid := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(0.54, 0.045, 0.30)
	lid.mesh = lb
	lid.position = Vector3(0, 0.20, 0)
	lid.material_override = _mat(Color(0.34, 0.07, 0.07), 0.4, 0.5)
	root.add_child(lid)
	var handle := MeshInstance3D.new()
	var hb := BoxMesh.new()
	hb.size = Vector3(0.14, 0.035, 0.04)
	handle.mesh = hb
	handle.position = Vector3(0, 0.245, 0)
	handle.material_override = _mat(Color(0.10, 0.10, 0.11), 0.6, 0.35)
	root.add_child(handle)
	return root

func _label(t: String) -> String:
	match t:
		"server":
			return "Serwer 1U"
		"switch":
			return "Switch 24-port"
		"patch":
			return "Panel krosowy"
		"router":
			return "Router"
		"rails":
			return "Szyny montażowe"
		"toolbox":
			return "Skrzynka narzędzi"
		"lan_socket":
			return "Gniazdo LAN 2×RJ45"
	return DeviceFactory.ServerUnitScript.label_of(t)

func _aimed_index() -> int:
	# zwraca indeks przedmiotu, na ktory patrzy gracz (srodek ekranu)
	var g = get_tree().get_first_node_in_group("game")
	if g == null or not is_instance_valid(g.player):
		return -1
	var cam = g.player.get("cam")
	if cam == null or not is_instance_valid(cam):
		return -1
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	var best := -1
	var best_dot := 0.972
	for i in _item_nodes.size():
		var n = _item_nodes[i]
		if not is_instance_valid(n):
			continue
		var d: Vector3 = n.global_position - origin
		var dist := d.length()
		if dist < 0.12:
			return i
		var dot: float = fwd.dot(d / dist)
		if dot > best_dot:
			best_dot = dot
			best = i
	return best

func _any_items() -> bool:
	for t in items:
		if str(t) != "":
			return true
	return false

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if g == null:
		return ""
	if g.held_device == "side_panel":
		return "Panel boczny odłóż przy szafie ([Q])"
	if g.held_device != "":
		return "[E] Odłóż %s na półkę" % g.device_label(g.held_device)
	if not _any_items():
		return "Półki magazynowe (puste)"
	var idx := _aimed_index()
	if idx < 0:
		return "Wyceluj w przedmiot i naciśnij [E], aby go wziąć"
	return "[E] Weź z półki: %s" % _label(items[idx])

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g == null:
		return
	if g.held_device == "side_panel":
		g._message("Panelu bocznego nie odłożysz na półkę — odłóż go ([Q]) przy szafie")
		return
	if g.held_device != "":
		var t: String = g.held_device
		var free_idx := -1
		for i in items.size():
			if items[i] == "":
				free_idx = i
				break
		if free_idx >= 0:
			items[free_idx] = t
		elif items.size() < 35:
			items.append(t)
		else:
			g._message("Brak miejsca na półce")
			return
		if t == "server" and is_instance_valid(g._held_server_node):
			_stored_servers[free_idx if free_idx >= 0 else items.size() - 1] = g._held_server_node
			g._held_server_node = null
		g.held_device = ""
		g._update_held()
		g._message("Odłożono %s na półkę magazynową" % _label(t))
		_refresh_items()
		return
	if not _any_items():
		g._message("Półki są puste")
		return
	var idx := _aimed_index()
	if idx < 0:
		g._message("Nie celujesz w żaden przedmiot")
		return
	var type: String = items[idx]
	items[idx] = ""
	if type == "toolbox":
		g.has_screwdriver = true
		g._update_held()
		g._message("Wziąłeś skrzynkę narzędzi (śrubokręt)")
	else:
		if type == "server":
			g._held_server_node = _stored_servers.get(idx)
			_stored_servers.erase(idx)
		g.held_device = type
		g._update_held()
		g._message("Wziąłeś z magazynu: %s" % _label(type))
	_refresh_items()
