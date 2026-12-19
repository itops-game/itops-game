extends StaticBody3D

const DeviceFactory := preload("res://scripts/device_factory.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")

var device_type := ""
var _label := ""

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build()
	_build_marker()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	if device_type == "lan_socket":
		bs.size = Vector3(0.24, 0.06, 0.20)
		col.position = Vector3(0, 0.03, 0)
	elif device_type == "patchcord":
		bs.size = Vector3(0.28, 0.05, 0.28)
		col.position = Vector3(0, 0.02, 0)
	elif device_type in ["motherboard", "motherboard_dual", "motherboard_amd", "cpu", "cpu_amd", "cooler", "ram", "nic", "raid", "psu", "fan", "ssd", "hdd", "hdd_sled", "paste", "atx_power", "cpu_power", "fan_cable", "sata_power", "sata_data"]:
		bs.size = Vector3(0.34, 0.10, 0.34)
		col.position = Vector3(0, 0.05, 0)
	else:
		bs.size = Vector3(0.52, 0.18, 0.72)
		col.position = Vector3(0, 0.09, 0)
	col.shape = bs
	add_child(col)

func _build() -> void:
	if device_type == "rails":
		var r: Node3D = RailsFactory.make()
		r.position.y = 0.055
		r.scale = Vector3(0.85, 0.85, 0.85)
		r.rotation_degrees = Vector3(0, 12, 0)
		add_child(r)
		_label = "Szyny montażowe"
	elif device_type == "lan_socket":
		_build_lan_socket()
		_label = "Gniazdo LAN 2×RJ45"
	elif device_type == "patchcord":
		_build_patchcord()
		_label = "Patchcord RJ45"
	elif device_type in ["motherboard", "motherboard_dual", "motherboard_amd", "cpu", "cpu_amd", "cooler", "ram", "nic", "raid", "psu", "fan", "ssd", "hdd", "hdd_sled", "paste", "atx_power", "cpu_power", "fan_cable", "sata_power", "sata_data"]:
		var comp: Node3D = DeviceFactory.make_component(device_type)
		comp.position.y = 0.02
		var cs := 0.85 if device_type != "motherboard" else 0.75
		comp.scale = Vector3(cs, cs, cs)
		comp.rotation_degrees = Vector3(0, -14, 0)
		add_child(comp)
		_label = _device_label(device_type)
	else:
		var d: Node3D = DeviceFactory.make(device_type)
		d.position.y = 0.105
		d.scale = Vector3(0.9, 0.9, 0.9)
		d.rotation_degrees = Vector3(0, -14, 0)
		add_child(d)
		if d.has_method("set_interactive"):
			d.set_interactive(false)
		_label = _device_label(device_type)

func _mat(color: Color, metallic := 0.0, roughness := 0.5) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	return m

func _add_box(size: Vector3, pos: Vector3, color: Color, rot := Vector3.ZERO) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.rotation_degrees = rot
	m.material_override = _mat(color, 0.1, 0.4)
	add_child(m)

func _build_lan_socket() -> void:
	# faceplate lying flat on the floor
	_add_box(Vector3(0.20, 0.022, 0.15), Vector3(0, 0.011, 0), Color(0.87, 0.88, 0.90))
	for px in [-0.035, 0.035]:
		_add_box(Vector3(0.045, 0.010, 0.038), Vector3(px, 0.024, 0.005), Color(0.10, 0.10, 0.12))
	# loose cable tail
	var cable := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.006
	cm.bottom_radius = 0.006
	cm.height = 0.12
	cm.radial_segments = 8
	cable.mesh = cm
	cable.rotation_degrees = Vector3(0, 0, 90)
	cable.position = Vector3(0.14, 0.008, 0.0)
	cable.material_override = _mat(Color(0.10, 0.22, 0.52), 0.05, 0.55)
	add_child(cable)

func _build_patchcord() -> void:
	var coil := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.07
	tm.outer_radius = 0.12
	tm.rings = 24
	tm.ring_segments = 8
	coil.mesh = tm
	coil.rotation_degrees = Vector3(90, 0, 0)
	coil.position = Vector3(0, 0.014, 0)
	coil.material_override = _mat(Color(0.10, 0.22, 0.52), 0.05, 0.55)
	add_child(coil)
	_add_box(Vector3(0.028, 0.018, 0.040), Vector3(0.0, 0.014, 0.10), Color(0.80, 0.80, 0.78))

func _build_marker() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.20
	tm.outer_radius = 0.24
	tm.rings = 30
	tm.ring_segments = 8
	ring.mesh = tm
	ring.position.y = 0.012
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.72, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.62, 1.0)
	mat.emission_energy_multiplier = 1.1
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	add_child(ring)

func _device_label(t: String) -> String:
	match t:
		"server":
			return "Serwer 1U"
		"switch":
			return "Switch 24-port"
		"patch":
			return "Panel krosowy"
		"router":
			return "Router"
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

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if g != null and g.held_device != "":
		return "Odłóż trzymane (Q), aby podnieść %s" % _label
	return "[E] Podnieś %s" % _label

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g == null:
		return
	if g.held_device != "":
		g._message("Najpierw odłóż trzymane urządzenie (Q)")
		return
	g.held_device = device_type
	g._update_held()
	g._message("Podniesiono: %s" % _label)
	print("[ITOps] pickup: ", device_type)
	queue_free()
