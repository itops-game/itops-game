extends StaticBody3D

const DeviceFactory := preload("res://scripts/device_factory.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")

const OFFICE_SHELF := [
	"pc_dt4", "pc_dt4", "pc_dt5", "pc_dt5", "pc_hv4", "pc_hv4", "pc_hv5", "pc_hv5",
	"server1", "server", "server3", "server4", "server_gpu", "server", "server_gpu", "pc_r4",
	"pdu_eu", "pdu_iec", "cord_pc", "cord_rack", "cord_ups", "power_socket", "lan_socket", "receiver",
	"reel5e", "reel6a", "reel7", "reel8", "patch5e", "patch6a", "patch7", "patch8",
	"anchors", "rj45", "flash", "console_usb", "wifi_usb", "monitor", "keyboard", "mouse",
	"ap_nuvio", "ap_klynt", "ap_lunera", "ap_straton", "vga", "hdmi", "rack_shelf", "usb_ab",
	"paper_a4", "cord_heavy", "cord_dc", "kvm", "kvm16", "kvm32", "toner410", "pc_r5",
	"duct20s", "duct20", "duct40", "duct40l", "duct", "duct60l", "duct90", "duct90l",
]
const SERVER_SHELF := [
	"psu", "psu1200", "psu1600", "psu2400", "fan", "paste", "hdd_sled", "ssd_adapter",
	"motherboard_v4", "cpu_v16", "cpu_v24", "cooler_vfan", "motherboard", "cpu", "cpu_v48", "cooler",
	"motherboard_o4", "cpu_o24", "cpu_o32", "cooler_ofan", "motherboard_amd", "cpu_amd", "cpu_o96", "cooler_ox",
	"ram4_16", "ram4_32", "ram4_64", "ram", "ram5_64", "ram5_128", "nvme_card", "nvme1",
	"hdd4", "hdd", "hdd22", "ssd1", "ssd", "ssd8", "nvme", "nvme4",
	"nic", "nic25", "nic10", "nic_sfp", "nic_sfp10", "nic_sfp25", "toner820_c", "toner820_m",
	"gpu_v50", "gpu_v60", "gpu", "gpu_v80", "gpu_x", "gpu_v100", "toner820_y", "toner820_k",
	"gpu_i20", "gpu_p", "gpu_i60", "gpu_px", "gpu_i100", "gpu_i120", "guide1", "guide2",
]

var columns := 8
var _catalog: Array[String] = []
const BANK_ROWS := 5
const BANK_GAP := 0.095
const Hardware := DeviceFactory.Hardware
var shelf_id := "A"
var items: Array[String] = []
const STOCK := {
	"guide1": 4, "guide2": 3,
	"paper_a4": 48, "toner410": 12, "toner820_c": 12, "toner820_m": 12, "toner820_y": 12, "toner820_k": 12,
	"cord_pc": 16, "cord_rack": 16, "cord_ups": 4, "cord_heavy": 4, "cord_dc": 8,
	"console_usb": 8, "usb_ab": 8, "kvm": 2, "kvm16": 2, "kvm32": 2, "rack_shelf": 4, "vga": 4, "hdmi": 4, "monitor": 2, "keyboard": 2, "mouse": 2, "anchors": 20, "rj45": 24, "power_socket": 4, "usb": 2, "ram": 8, "cpu": 2, "nic": 2, "fan": 4, "nvme": 3,
	"sata": 3, "hdd_sled": 12, "ssd_adapter": 12, "hdd": 4, "ssd": 4, "gpu": 6, "psu": 4, "cooler": 2, "paste": 12, "lan_socket": 12}
var row_step := 0.39
var counts: Array[int] = []
const Ports := preload("res://scripts/port_map.gd")
const CUT_CM := 3
const REELS := ["reel5e","reel6a","reel7","reel8"]

var _tags: Array[Label3D] = []
var _stored_servers := {}
var _media_stack := {}
var length := 4.4
var _item_root: Node3D
var _item_nodes: Array[Node3D] = []

func _ready() -> void:
	if shelf_id == "C":
		columns = 4
		length = 2.26
		row_step = 0.235
		var brands := Hardware.NETWORK_LINES.keys()
		for first in range(0, brands.size(), columns):
			for row in BANK_ROWS:
				for col in columns:
					_catalog.append(Hardware.NETWORK_LINES[brands[first + col]][row])
		items.assign(_catalog)
	elif shelf_id=="B":
		row_step = 0.321
		items.assign(SERVER_SHELF)
	else:
		items.assign(OFFICE_SHELF)
	collision_layer = 1
	collision_mask = 0
	_build_frame()
	_item_root = Node3D.new()
	add_child(_item_root)
	_item_nodes.resize(items.size())
	_tags.resize(items.size())
	for i in items.size():
		var type := items[i]
		counts.append(8 if type in Hardware.Kit.DUCTS else STOCK.get(Hardware.kind(type), 0 if type == "" else 1))
		_refresh_cell(i)
		# The second R2 and G4 are complete, individually serviceable machines.
		if type in Hardware.CASES and items.find(type)!=i:
			var server = _item_nodes[i]
			server.fit_stock_build()
			_stored_servers[i] = server
			_tags[i].text += " · GOTOWY"
			_tags[i].pixel_size = minf(0.00113,0.022/_tags[i].text.length())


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
	var rows := ceili(float(items.size()) / columns)
	var height := _row_y(rows) + 0.08
	for sx in [-1.0, 1.0]:
		_add(Vector3(0.055, height - 0.02, 0.56), Vector3(sx * (half - 0.03), (height - 0.02) * 0.5, 0), steel, 0.5, 0.4)
		_add(Vector3(0.070, 0.06, 0.60), Vector3(sx * (half - 0.03), 0.03, 0), dark, 0.4, 0.5)
		for i in range(rows + 1):
			_add(Vector3(0.012, 0.012, 0.012), Vector3(sx * (half - 0.002), 0.35 + i * 0.22, 0.28), yellow)
	for row in range(rows):
		var y := _row_y(row)
		_add(Vector3(length, 0.035, 0.56), Vector3(0, y, 0), shelf, 0.45, 0.4)
		_add(Vector3(length - 0.04, 0.055, 0.02), Vector3(0, y + 0.030, 0.282), dark, 0.3, 0.5)
		_add(Vector3(length - 0.10, 0.006, 0.50), Vector3(0, y + 0.022, -0.01), Color(0.20, 0.21, 0.23), 0.2, 0.65)
	# perforated rear panel
	for i in range(columns + 1):
		_add(Vector3(0.46, 0.010, 0.006), Vector3((i - columns * 0.5) * 0.45, 1.15, -0.276), Color(0.10, 0.11, 0.13), 0.2, 0.6)
	# top shelf lip and label plate
	_add(Vector3(length, 0.045, 0.60), Vector3(0, height - 0.01, 0), steel, 0.5, 0.4)
	if shelf_id == "C":
		_brand_labels(height, 1)
		_brand_labels(_row_y(BANK_ROWS) - 0.031, 0)
	else:
		_add(Vector3(0.92, 0.09, 0.022), Vector3(0, height - 0.04, 0.30), Color(0.12, 0.13, 0.15), 0.2, 0.5)
		var lb := Label3D.new()
		lb.text = "A   /   PC + RACK" if shelf_id == "A" else "B   /   SERWERY"
		lb.font_size = 46
		lb.pixel_size = 0.0019
		lb.position = Vector3(0, height - 0.04, 0.316)
		lb.modulate = Color(1.0, 0.82, 0.38)
		add_child(lb)

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(length, height, 0.64)
	col.shape = bs
	col.position = Vector3(0, height * 0.5, 0)
	add_child(col)

	# dark backing makes the open shelving read as a storage unit
	_add(Vector3(length - 0.12, height - 0.14, 0.018), Vector3(0, height * 0.5, -0.282), Color(0.18, 0.20, 0.23), 0.1, 0.8)

func _row_y(row: int) -> float:
	if shelf_id == "A" and row > 2:
		return 0.16 + 2 * row_step + (row - 2) * 0.325
	var gap := BANK_GAP if shelf_id == "C" and row >= BANK_ROWS else 0.0
	return 0.16 + row * row_step + gap

func _brand_labels(height: float, bank: int) -> void:
	for i in columns:
		var brand: String = Hardware.NETWORK_LINES.keys()[bank * columns + i]
		var accent: Color = Hardware.BRAND_COLORS[brand]
		var x := _cell_position(i).x
		_add(Vector3(0.515, 0.087, 0.021), Vector3(x, height - 0.04, 0.3), Color("172232"))
		_add(Vector3(0.515, 0.007, 0.022), Vector3(x, height, 0.3), accent)
		var title := Label3D.new()
		title.text = brand.to_upper()
		title.modulate = accent
		title.font_size = 44
		title.pixel_size = 0.00125
		title.position = Vector3(x, height - 0.04, 0.315)
		add_child(title)

func _display_network(type: String, pos: Vector3) -> Node3D:
	var stand := Node3D.new()
	stand.position = pos + Vector3.UP * 0.095
	_item_root.add_child(stand)
	var model := DeviceFactory.make(type)
	var size: Vector3 = Hardware.NETWORK[type].mm * 0.001
	var factor := minf(1.0, minf(0.465 / size.z, 0.445 / size.x))
	if shelf_id == "A":
		factor = minf(factor, 0.39 / size.x)
	model.scale = Vector3.ONE * factor
	model.position.z = 0.245 - stand.position.z - size.z * factor * 0.5
	stand.add_child(model)
	var base := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = Vector3(size.x * factor, 0.125 - size.y * factor * 0.5, size.z * factor)
	base.mesh = shape
	base.material_override = _mat(Color("212d3a"), 0.3)
	base.position = Vector3(0, -0.125 + shape.size.y * 0.5, model.position.z)
	stand.add_child(base)
	var info := Label3D.new()
	info.text = Hardware.network_specs(type)
	info.font_size = 36
	info.outline_size = 0
	info.pixel_size = minf(0.0007, shape.size.x * 0.04 / info.text.length())
	info.modulate = Color("bed0e2")
	info.position = Vector3(0, base.position.y, model.position.z + shape.size.z * 0.5 + 0.001)
	stand.add_child(info)
	return stand

# Fit the tilted model above the shelf lip using its actual mesh bounds.
func _display_part(type: String, pos: Vector3) -> Node3D:
	var stand := Node3D.new()
	stand.position = pos + Vector3(0, 0.095, 0.091 if Hardware.kind(type) in ["gpu", "nic"] or type in Hardware.PC.PARTS else 0.025)
	_item_root.add_child(stand)
	var comp := DeviceFactory.make_component(type)
	stand.add_child(comp)
	comp.rotation_degrees.x = 102.0 if Hardware.kind(type) == "gpu" else 57.0
	if type in Hardware.PC.PARTS:
		match Hardware.kind(type):
			"gpu":
				comp.rotation_degrees = Vector3(0,-90,0)
			"fan":
				comp.rotation_degrees = Vector3.ZERO
			"ram":
				comp.rotation_degrees = Vector3(45,90,0)
			_:
				comp.rotation_degrees.x = 72
	elif Hardware.kind(type) == "nic":
		comp.rotation_degrees.x = 97
	elif Hardware.kind(type) in ["ram", "nvme", "gpu", "nvme_card"]:
		comp.rotate_object_local(Vector3.UP, PI * 0.5)
	if Hardware.kind(type) == "ram":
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


func _cell_position(i: int) -> Vector3:
	var x := (i % columns - (columns - 1) * 0.5) * 0.525
	# Keep both low rows on A clear of the bench and the perpendicular cabinet.
	if shelf_id == "A" and i < columns * 2:
		x = -1.76 + (i % columns) * 0.42
	return Vector3(x, _row_y(i / columns) + 0.055, 0.235 if shelf_id == "C" else 0.09)


func _refresh_cell(i: int, highlight := false) -> void:
	for old in [_item_nodes[i], _tags[i]]:
		if is_instance_valid(old) and old.get_parent() == _item_root:
			_item_root.remove_child(old)
			old.queue_free()
	var type := items[i]
	var pos := _cell_position(i)
	var x := pos.x
	var y := pos.y
	var z := pos.z
	var node: Node3D
	if type == "":
		node = Node3D.new()
		node.position = pos + Vector3.UP * 0.095
		_item_root.add_child(node)
	elif type in Hardware.ACCESS_POINTS:
		node = DeviceFactory.make(type)
		node.position = pos + Vector3(0, 0.088, 0.106)
		node.scale = Vector3.ONE * (0.18 / Hardware.ACCESS_POINTS[type].diameter)
		_item_root.add_child(node)
	elif type == "rails":
		var r: Node3D = RailsFactory.make()
		r.position = Vector3(x, y + 0.035, z)
		r.scale = Vector3.ONE * 0.57
		_item_root.add_child(r)
		node = r
	elif type in Hardware.Kit.ITEMS:
		var extent := 0.355 if type in ["monitor","keyboard"] else (0.12 if type in ["receiver","flash","wifi_usb","rj45","mouse"] else 0.22)
		if type in Hardware.Kit.DUCTS:
			extent = 0.17 + Hardware.Kit.duct_cm(type,top_media(i)) * 0.00127
		var cm := remaining_cm(i) if type in REELS else Hardware.Kit.FULL_REEL_CM
		node = Hardware.Kit.display(type,extent,top_media(i).get("cut_end",-1),cm,top_media(i).get("duct_cm",0))
		var size: Vector3 = node.get_meta("size")
		node.position = pos + Vector3(0, 0.105, 0.08)
		Hardware.Kit._box(node, 0, -67.5 - size.y * 250, 0, maxf(150, size.x * 1000), 135 - size.y * 500, 198, Hardware.Kit.INK)
		_item_root.add_child(node)
	elif type in Hardware.NETWORK:
		node = _display_network(type, pos)
	elif Hardware.is_part(type):
		node = _display_part(type, Vector3(x, y, z))
	else:
		var d: Node3D = _stored_servers.get(i)
		if is_instance_valid(d):
			d.reparent(_item_root, false)
			d.visible = true
		else:
			d = DeviceFactory.PcUnit.PcModel.shell(type) if type in Hardware.PC.CASES else DeviceFactory.make(type)
			_item_root.add_child(d)
		d.scale = Vector3.ONE * 0.76
		d.position = Vector3(x, y + 0.055, 0.025)
		if type in Hardware.PC.RACK:
			d.rotation = Vector3.ZERO
			d.scale = Vector3.ONE*0.68
		elif type in Hardware.PC.CASES:
			d.rotation.z = -PI/2
			d.position = Vector3(x-0.049, y+0.183, 0.062)
		if d.has_method("set_interactive"):
			d.set_interactive(false)
		node = d
	_item_nodes[i] = node
	var tag := Label3D.new()
	tag.text = stock_label(i) + (" ×%d" % counts[i] if counts[i] > 1 else "")
	if type in Hardware.NETWORK:
		var spec: Dictionary = Hardware.NETWORK[type]
		tag.text = "%s %s" % [Hardware.NET_NAMES[spec.kind], spec.model]
		if counts[i] > 1:
			tag.text += " ×%d" % counts[i]
		tag.modulate = Hardware.BRAND_COLORS[Hardware.network_brand(type)]
	if type in Hardware.ACCESS_POINTS:
		tag.text = "AP " + Hardware.ACCESS_POINTS[type].model
		if counts[i] > 1:
			tag.text += " ×%d" % counts[i]
	elif Hardware.kind(type) == "nic":
		tag.text = "NIC " + tag.text
	tag.font_size = 30
	var label_width := 0.022 if shelf_id == "A" and i < columns * 2 else 0.026
	tag.pixel_size = minf(0.00113, label_width / tag.text.length())
	tag.outline_size = 4
	tag.position = Vector3(x, y - 0.025, 0.295)
	if type in Hardware.CASES:
		# The support stays with the shelf label when a server is picked up.
		Hardware.Kit._box(tag,0,26,-270,322,62,414,Hardware.Kit.INK)
	if type not in Hardware.NETWORK:
		tag.modulate = Color(0.77, 0.91, 1.0)
	if type == "":
		if shelf_id == "C":
			tag.text = "— %s —" % Hardware.NETWORK[_catalog[i]].model
			tag.pixel_size = minf(0.00113, label_width / tag.text.length())
		tag.modulate = Color(0.52, 0.62, 0.68)
	elif type in Hardware.PC.CASES or type in Hardware.PC.PARTS:
		var spec: Dictionary = Hardware.PC.CASES.get(type,Hardware.part(type))
		tag.modulate = DeviceFactory.PcUnit.PcModel.ACCENTS[spec.line]
	elif Hardware.kind(type) in ["cpu", "motherboard", "cooler"]:
		tag.modulate = Color(1.0, 0.63, 0.32) if Hardware.part(type).brand == "Orvexa" else Color(0.35, 0.84, 1.0)
	_item_root.add_child(tag)

	_tags[i] = tag
	if highlight:
		var color := tag.modulate
		tag.modulate = Color(0.35, 1.0, 0.50)
		var pulse := tag.create_tween()
		pulse.tween_interval(2.0)
		pulse.tween_property(tag, "modulate", color, 0.45)


func _label(t: String) -> String:
	match t:
		"":
			return "— wolne —"
		"rails":
			return "Szyny montażowe"
		"lan_socket":
			return "Gniazdo LAN 2×RJ45"
	return DeviceFactory.ServerUnitScript.label_of(t)

func _aimed_index(returning := false) -> int:
	var g = get_tree().get_first_node_in_group("game")
	if g == null or not is_instance_valid(g.player):
		return -1
	var cam = g.player.get("cam")
	if cam == null or not is_instance_valid(cam):
		return -1
	var origin: Vector3 = cam.global_position
	var fwd: Vector3 = -cam.global_transform.basis.z
	# Returns on C go back to the product label, even with multiple gaps.
	if returning and shelf_id == "C":
		return _catalog.find(g.held_device)
	var best := -1
	var best_dot := -1.0 if returning else 0.972
	for i in items.size():
		if returning and items[i] != "" and (items[i] != g.held_device or Hardware.is_unit(items[i])):
			continue
		var d := to_global(_cell_position(i) + Vector3.UP * 0.095) - origin
		var dot := fwd.dot(d.normalized())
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
	if g.held_device=="printed_a4":
		return "Włóż wydruk do podajnika Vela Color 820 lub odłóż [Q]"
	if g.held_device=="tester": return "[E] Zmierz patchcord na wierzchu stosu"
	if g.held_device == "crimper" and shelf_id == "A":
		return _crimp_prompt(g)
	if g.held_device in Hardware.Kit.TOOLS:
		return "Narzędzia odłóż na uchwyt przy stole roboczym"
	if g.held_device == "side_panel":
		return "Panel szafy odłóż przy szafie ([Q])"
	if g.held_device != "":
		var target := _aimed_index(true)
		if target < 0:
			return "Części i punkty dostępowe odłóż na regał A lub B" if shelf_id == "C" else "Brak wolnych miejsc na półkach"
		return "[E / Q] Odłóż %s  ·  %s" % [g.device_label(g.held_device), _address(target)]
	if not _any_items():
		return "Półki magazynowe (puste)"
	var idx := _aimed_index()
	if idx < 0 or items[idx] == "":
		return "Wyceluj w przedmiot i naciśnij [E], aby go wziąć"
	if items[idx] in Hardware.CASES:
		var state := "do złożenia"
		if _stored_servers.has(idx):
			var server = _stored_servers[idx]
			state = "%d GB RAM · %d W" % [server.installed_total("gb"),server.installed_total("watts")]
		return "[E] Weź %s · %s" % [_label(items[idx]),state]
	if items[idx] in Hardware.PC.CASES:
		var pc: Dictionary = Hardware.PC.CASES[items[idx]]
		var info := "ATX · do własnej konfiguracji" if pc.line == "ATX" else "OEM · DDR%d" % pc.ddr
		if items[idx] in Hardware.PC.RACK: info = "ATX · DDR%d · montaż na szynach" % pc.ddr
		if _stored_servers.has(idx):
			var unit = _stored_servers[idx]
			info += " · %d GB RAM · %d W" % [unit.installed_total("gb"),unit.installed_total("watts")]
		return "[E] Weź %s · %s" % [pc.label,info]
	if items[idx] in REELS:
		return "[E] Weź %s · pozostało %s" % [_label(items[idx]),Hardware.Kit.distance_text(remaining_cm(idx))]
	if items[idx] in Hardware.ACCESS_POINTS:
		return "[E] Weź %s · %s" % [_label(items[idx]), Hardware.SEGMENTS[Hardware.ACCESS_POINTS[items[idx]].tier]]
	if items[idx] in Hardware.NETWORK:
		var spec: Dictionary = Hardware.NETWORK[items[idx]]
		var mount: String = "półka S300" if Hardware.needs_tray(items[idx]) else ("uszy 19″" if Hardware.needs_ears(items[idx]) else Hardware.SEGMENTS[spec.tier])
		return "[E] Weź %s · %s · %dU" % [_label(items[idx]), mount, Hardware.units(items[idx])]
	return "[E] Weź z półki: %s   ·   %d szt." % [stock_label(idx), counts[idx]]

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g == null:
		return
	if g.held_device=="printed_a4":
		g._message("Wydruk odłóż [Q] lub włóż do skanera")
		return
	if g.held_device=="tester":
		var idx := _aimed_index()
		if idx>=0 and items[idx] in Hardware.CABLE_MBPS:
			if top_media(idx).has("cut_end"): g._message("Przed pomiarem zaciśnij brakujący wtyk RJ45")
			else: g.field.cabling.show_board("patch_test",self,idx)
		else: g._message("Wyceluj w patchcord na półce")
		return
	if g.held_device == "crimper" and shelf_id == "A":
		_crimp(g)
		return
	if g.held_device in Hardware.Kit.TOOLS:
		g._message("Narzędzia odłóż na uchwyt przy stole roboczym")
		return
	if g.held_device == "side_panel":
		g._message("Panelu szafy nie odłożysz na półkę — odłóż go ([Q]) przy szafie")
		return
	if g.held_device != "":
		var t: String = g.held_device
		var free_idx := _aimed_index(true)
		if free_idx < 0:
			g._message("Części i punkty dostępowe odłóż na regał A lub B" if shelf_id == "C" else "Brak miejsca na półce")
			return
		items[free_idx] = t
		counts[free_idx] += 1
		_media_stack[Vector2i(free_idx,counts[free_idx])] = g.held_media
		if Hardware.is_unit(t) and is_instance_valid(g._held_server_node):
			_stored_servers[free_idx] = g._held_server_node
			g._held_server_node = null
		_refresh_cell(free_idx, true)
		g.held_device = ""
		g._update_held()
		g._message("Odłożono %s  ·  %s" % [stock_label(free_idx), _address(free_idx)])
		return
	if not _any_items():
		g._message("Półki są puste")
		return
	var idx := _aimed_index()
	if idx < 0 or items[idx] == "":
		g._message("Nie celujesz w żaden przedmiot")
		return
	var type: String = items[idx]
	counts[idx] -= 1
	if counts[idx] == 0:
		items[idx] = ""
	if Hardware.is_unit(type):
		g._held_server_node = _stored_servers.get(idx)
		_stored_servers.erase(idx)
		if is_instance_valid(g._held_server_node):
			g._held_server_node.scale = Vector3.ONE
			g._carry_server(g._held_server_node)
	g.held_device = type
	var key := Vector2i(idx,counts[idx]+1)
	g.held_media = _media_stack.get(key,{})
	_media_stack.erase(key)
	g._update_held()
	g._message("Wziąłeś z magazynu: %s" % g.device_label(type))
	_refresh_cell(idx)


func _address(index: int) -> String:
	return "szafka %s, półka %d od dołu, miejsce %d" % [shelf_id, index / columns + 1, index % columns + 1]

# Reserve materials only at the last step. Taking a spool away cancels the job.
func _crimp_prompt(g: Node) -> String:
	var i := _aimed_index()
	if i>=0 and items[i] in Hardware.CABLE_MBPS:
		var action := "Dokończ zarabianie" if top_media(i).has("cut_end") else "Wymień wtyk RJ45"
		return "[E] %s · %s · zapas wtyków %d" % [action,stock_label(i),plug_count()]
	if i < 0 or items[i] not in REELS:
		return "Zaciskarka · wyceluj w patchcord lub szpulę na regale A"
	return "[E] Wybierz długość patchcordu · na szpuli %s" % Hardware.Kit.distance_text(remaining_cm(i))

func _crimp(g: Node) -> void:
	var i := _aimed_index()
	if i>=0 and items[i] in Hardware.CABLE_MBPS:
		if plug_count()==0:
			g._message("Potrzebny nowy wtyk RJ45 na regale A")
			return
		g.field.cabling.show_board("repair",self,i)
		return
	if i < 0 or items[i] not in REELS:
		g._message(_crimp_prompt(g))
		return
	var reel := items[i]
	var patch := reel.replace("reel","patch")
	var plugs := items.find("rj45")
	var target := items.find(patch)
	if target < 0:
		target = items.find("")
	if target < 0:
		g._message("Zwolnij miejsce na patchcord na regale A")
		return
	if plugs < 0 or counts[plugs] < 2:
		g._message("Potrzebne dwa wtyki RJ45 na regale A")
		return
	if remaining_cm(i)<=0:
		g._message("Za mało przewodu na szpuli")
		return
	g.field.cabling.show_board("plug",self,i)

func remaining_cm(i: int) -> int:
	var game := get_tree().get_first_node_in_group("game")
	return game.reel_remaining(items[i]) if game else Hardware.Kit.FULL_REEL_CM

func top_media(i: int) -> Dictionary:
	return _media_stack.get(Vector2i(i,counts[i]),{})

func stock_label(i: int) -> String:
	if items[i] in Hardware.Kit.DUCTS: return Hardware.Kit.duct_label(items[i],top_media(i))
	if items[i] in REELS: return _label(items[i])+" · "+Hardware.Kit.distance_text(remaining_cm(i))
	return Ports.patch_label(items[i],top_media(i)) if items[i] in Hardware.CABLE_MBPS else _label(items[i])

func plug_count() -> int:
	var plugs := items.find("rj45")
	return counts[plugs] if plugs>=0 else 0

func patch_cm(i: int) -> int:
	return Ports.length_cm(items[i],top_media(i))

# A cut is permanent, even when the player leaves before crimping the replacement.
func cut_plug(i: int,side: int) -> String:
	if items[i] not in Hardware.CABLE_MBPS or side not in [0,1] or top_media(i).has("cut_end"):
		return "Wybierz przewód z dwoma wtykami"
	if not plug_count(): return "Potrzebny nowy wtyk RJ45"
	if patch_cm(i)<=CUT_CM: return "Za mało przewodu na kolejne cięcie"
	var layout := patch_layout(i).duplicate(true)
	layout[side] = []
	_media_stack[Vector2i(i,counts[i])] = {"pinout":layout,"length_cm":patch_cm(i)-CUT_CM,"cut_end":side}
	_refresh_cell(i)
	return ""

func replace_plug(i: int,side: int,pins: Array) -> bool:
	var media := top_media(i)
	if items[i] not in Hardware.CABLE_MBPS or side not in [0,1] or media.get("cut_end",-1)!=side: return false
	if pins.size()!=8 or not plug_count(): return false
	var plugs := items.find("rj45")
	media.pinout[side] = pins.duplicate()
	media.erase("cut_end")
	_media_stack.erase(Vector2i(plugs,counts[plugs]))
	counts[plugs] -= 1
	if not counts[plugs]: items[plugs] = ""
	_refresh_cell(plugs)
	_refresh_cell(i,true)
	return true

func patch_layout(i: int) -> Array:
	return top_media(i).get("pinout",preload("res://scripts/wire_map.gd").FACTORY)

func complete_patch(g: Node,i: int,layout: Array,cm: int) -> bool:
	var reel := items[i]
	if reel not in REELS: return false
	var patch := reel.replace("reel","patch")
	var plugs := items.find("rj45")
	var target := items.find(patch)
	if target<0: target = items.find("")
	if target<0 or plugs<0 or counts[plugs]<2: return false
	if not g.use_cable(reel,cm): return false
	counts[plugs] -= 2
	if counts[plugs] == 0:
		items[plugs] = ""
	items[target] = patch
	counts[target] += 1
	_media_stack[Vector2i(target,counts[target])] = {"pinout":layout,"length_cm":cm}
	_refresh_cell(i)
	_refresh_cell(plugs)
	_refresh_cell(target,true)
	g._message("Gotowe · %s · na szpuli zostało %s" % [stock_label(target),Hardware.Kit.distance_text(remaining_cm(i))])
	return true
