extends StaticBody3D

const DeviceFactory := preload("res://scripts/device_factory.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")

var items: Array[String] = ["server", "switch", "toolbox", "patch", "router", "rails", "lan_socket", "patchcord", "lan_socket", "motherboard", "cpu", "cooler", "ram", "ram", "nic", "raid", "psu", "fan", "fan", "ssd", "hdd_sled", "hdd", "motherboard_dual", "motherboard_amd", "cpu_amd", "paste", "atx_power", "cpu_power", "fan_cable", "fan_cable", "fan_cable", "fan_cable", "sata_power", "sata_data", "psu"]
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
	# cable reel and a small switch above the top shelf (kept clear of inventory rows)
	var reel := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.12
	tm.outer_radius = 0.20
	tm.rings = 22
	tm.ring_segments = 8
	reel.mesh = tm
	reel.position = Vector3(0.10, 2.00, 0.02)
	reel.rotation.x = deg_to_rad(90)
	reel.material_override = _mat(Color(0.06, 0.06, 0.07), 0.1, 0.6)
	add_child(reel)
	_add(Vector3(0.34, 0.06, 0.18), Vector3(0.12, 1.96, 0.02), Color(0.12, 0.13, 0.16), 0.3, 0.5)
	# hanging cable bundle on the side
	for i in range(3):
		_add(Vector3(0.025, 0.58 - i * 0.06, 0.025), Vector3(2.02, 1.10, -0.10 + i * 0.07), [Color(0.55, 0.16, 0.12), Color(0.12, 0.22, 0.52), Color(0.12, 0.42, 0.22)][i], 0.0, 0.65)
	_add(Vector3(0.60, 0.035, 0.05), Vector3(2.02, 1.41, -0.03), Color(0.28, 0.29, 0.32), 0.4, 0.45)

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
		elif type == "patchcord":
			var coil := MeshInstance3D.new()
			var tm2 := TorusMesh.new()
			tm2.inner_radius = 0.05
			tm2.outer_radius = 0.09
			tm2.rings = 20
			tm2.ring_segments = 8
			coil.mesh = tm2
			coil.position = Vector3(x, y + 0.02, z)
			coil.rotation.x = deg_to_rad(90)
			coil.material_override = _mat(Color(0.10, 0.22, 0.52), 0.05, 0.55)
			_item_root.add_child(coil)
			node = coil
		elif type in ["motherboard", "motherboard_dual", "motherboard_amd", "cpu", "cpu_amd", "cooler", "ram", "nic", "raid", "psu", "fan", "ssd", "hdd", "hdd_sled", "paste"]:
			var comp: Node3D = DeviceFactory.make_component(type)
			comp.position = Vector3(x, y + 0.02, z)
			var cs := 0.85 if type != "motherboard" else 0.75
			comp.scale = Vector3(cs, cs, cs)
			comp.rotation_degrees = Vector3(0, col * 6.0, 0)
			_item_root.add_child(comp)
			node = comp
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
		"patchcord":
			return "Patchcord RJ45"
		"motherboard":
			return "Płyta główna"
		"cpu":
			return "Procesor"
		"cooler":
			return "Chłodzenie CPU"
		"ram":
			return "RAM"
		"nic":
			return "Karta sieciowa"
		"raid":
			return "Kontroler RAID"
		"psu":
			return "Zasilacz"
		"fan":
			return "Wentylator"
		"ssd":
			return "SSD"
		"hdd":
			return "Dysk HDD"
		"motherboard_amd":
			return "Płyta główna AMD"
		"motherboard_dual":
			return "Płyta główna 2×CPU"
		"cpu_amd":
			return "Procesor AMD"
		"paste":
			return "Pasta termoprzewodząca"
		"atx_power":
			return "Kabel ATX 24-pin"
		"cpu_power":
			return "Kabel zasilania CPU 8-pin"
		"fan_cable":
			return "Kabel wentylatora"
		"sata_power":
			return "Kabel zasilania SATA"
		"sata_data":
			return "Kabel danych SATA/SAS"
		"hdd_sled":
			return "Sanki HDD"
	return t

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
		g.held_device = type
		g._update_held()
		g._message("Wziąłeś z magazynu: %s" % _label(type))
	_refresh_items()
