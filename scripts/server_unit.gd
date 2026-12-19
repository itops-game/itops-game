extends Node3D
## Realistyczny, otwieralny serwer 1U z wnetrzem: plyta glowna, CPU, chlodzenie,
## RAM, karty NIC/RAID, zasilacz, wentylatory, SSD oraz HDD w sankach.
## Gniazda sa osobnymi StaticBody (server_part.gd), wiec gracz celuje w konkretne
## miejsce i klawiszem [E] montuje/wyjmuje komponent trzymany w rece.

const PartScript := preload("res://scripts/server_part.gd")
const ModelLib := preload("res://scripts/model_library.gd")
const S := Vector3(0.483, 0.06, 0.659)
const R2_SCALE_Y := 0.06 / 0.0875
const R2_CENTER_Y := -0.03

const LABELS := {
	"motherboard": "Płyta główna",
	"motherboard_dual": "Płyta główna 2×CPU",
	"motherboard_amd": "Płyta główna AMD",
	"cpu": "Procesor",
	"cpu_amd": "Procesor AMD",
	"cooler": "Chłodzenie CPU",
	"ram": "RAM",
	"nic": "Kartę sieciową",
	"raid": "Kontroler RAID",
	"psu": "Zasilacz",
	"fan": "Wentylator",
	"ssd": "SSD",
	"hdd": "Dysk HDD",
	"hdd_sled": "Sanki HDD",
	"paste": "Pasta termoprzewodząca",
	"atx_power": "Kabel ATX 24-pin",
	"cpu_power": "Kabel zasilania CPU 8-pin",
	"fan_cable": "Kabel wentylatora",
	"sata_power": "Kabel zasilania SATA",
	"sata_data": "Kabel danych SATA/SAS",
}

const CABLE_DEFS := {
	"atx_power": [["psu_out", "psu1_out"], ["mb_atx"]],
	"cpu_power": [["psu_out2", "psu1_out2"], ["mb_cpu8"]],
	"fan_cable": [["mb_fan_header0", "mb_fan_header1", "mb_fan_header2"], ["fan0_conn", "fan1_conn", "fan2_conn", "fan3_conn"]],
	"sata_power": [["psu_out3", "psu1_out3"], ["backplane_power"]],
	"sata_data": [["raid_sas", "mb_sata"], ["backplane_data"]],
}

const CABLE_COLORS := {
	"atx_power": Color(0.08, 0.08, 0.09),
	"cpu_power": Color(0.08, 0.08, 0.09),
	"fan_cable": Color(0.85, 0.75, 0.20),
	"sata_power": Color(0.70, 0.10, 0.08),
	"sata_data": Color(0.10, 0.30, 0.70),
}

var _lid_pivot: Node3D
var _lid_body: StaticBody3D
var _chassis_body: StaticBody3D
var _lid_open := false
var _lid_detached := false
var _lid_tween: Tween
var _interactive := true
var _loose_context := false
var _parts := {}
var _slots := {}
var _all_parts: Array = []
var _cables := {}
var _cable_root: Node3D


func _ready() -> void:
	_refresh_chassis_layer()


# ------------------------------------------------------------------ helpers
static func _mat(color: Color, metallic := 0.2, roughness := 0.55, emission := Color(0, 0, 0)) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = color
	m.metallic = metallic
	m.roughness = roughness
	if emission != Color(0, 0, 0):
		m.emission_enabled = true
		m.emission = emission
		m.emission_energy_multiplier = 2.0
	return m


static func _box(parent: Node, size: Vector3, pos: Vector3, color: Color, metallic := 0.2, roughness := 0.55, emission := Color(0, 0, 0), rot := Vector3.ZERO) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.rotation_degrees = rot
	m.material_override = _mat(color, metallic, roughness, emission)
	parent.add_child(m)
	return m


static func _cyl(parent: Node, radius: float, height: float, pos: Vector3, color: Color, rot := Vector3.ZERO, segments := 16, metallic := 0.6, roughness := 0.4) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = segments
	m.mesh = cm
	m.position = pos
	m.rotation_degrees = rot
	m.material_override = _mat(color, metallic, roughness)
	parent.add_child(m)
	return m


static func label_of(t: String) -> String:
	return LABELS.get(t, t)


static func _attach_glb_component(root: Node3D, t: String) -> bool:
	var kind := ""
	match t:
		"motherboard", "motherboard_dual", "motherboard_amd":
			kind = "motherboard"
		"cpu", "cpu_amd":
			kind = "cpu"
		"cooler":
			kind = "cooler"
		"ram":
			kind = "ram"
		"fan":
			kind = "fan"
		"psu":
			kind = "psu"
		"ssd":
			kind = "ssd"
		"hdd":
			kind = "hdd"
		"hdd_sled":
			kind = "hdd_sled"
		_:
			return false
	var model := ModelLib.make(kind)
	if model == null:
		return false
	root.add_child(model)
	return true


# ------------------------------------------------------------------ components (loose visuals, origin = bottom centre)
static func make_component_visual(t: String) -> Node3D:
	var root := Node3D.new()
	root.name = t
	if _attach_glb_component(root, t):
		return root
	match t:
		"motherboard":
			_comp_motherboard(root, 0)
		"motherboard_dual":
			_comp_motherboard(root, 1)
		"motherboard_amd":
			_comp_motherboard(root, 2)
		"cpu":
			_comp_cpu(root, false)
		"cpu_amd":
			_comp_cpu(root, true)
		"cooler":
			_comp_cooler(root)
		"ram":
			_comp_ram(root)
		"nic":
			_comp_pcie(root, true)
		"raid":
			_comp_pcie(root, false)
		"psu":
			_comp_psu(root)
		"fan":
			_comp_fan(root)
		"ssd":
			_comp_ssd(root)
		"hdd":
			_comp_hdd(root)
		"hdd_sled":
			_comp_sled(root)
		"paste":
			_comp_paste(root)
		"atx_power", "cpu_power", "fan_cable", "sata_power", "sata_data":
			_comp_cable(root, CABLE_COLORS.get(t, Color(0.08, 0.08, 0.09)))
	return root


static func _comp_motherboard(root: Node3D, variant := 0) -> void:
	var pcb_col := Color(0.05, 0.20, 0.13)
	var accent := Color(0.20, 0.34, 0.52)
	if variant == 2:
		pcb_col = Color(0.10, 0.10, 0.16)
		accent = Color(0.55, 0.16, 0.14)
	_box(root, Vector3(0.26, 0.003, 0.34), Vector3(0, 0.0015, 0), pcb_col, 0.1, 0.6)
	# rear IO cluster (server z=-0.17 rel. centre)
	_box(root, Vector3(0.20, 0.020, 0.005), Vector3(-0.01, 0.010, -0.168), Color(0.45, 0.46, 0.48), 0.7, 0.35)
	for px in [-0.075, -0.025, 0.025]:
		_box(root, Vector3(0.018, 0.014, 0.006), Vector3(px, 0.010, -0.171), Color(0.08, 0.08, 0.09), 0.2, 0.5)
	# CPU socket(s): variant 0/2 = one socket, variant 1 = dual-CPU board
	var sockets := [[-0.03, 0.06]]
	if variant == 1:
		sockets = [[-0.03, 0.11], [-0.03, -0.03]]
	for sp in sockets:
		_box(root, Vector3(0.070, 0.004, 0.070), Vector3(sp[0], 0.004, sp[1]), Color(0.04, 0.04, 0.05), 0.2, 0.5)
		_box(root, Vector3(0.050, 0.002, 0.050), Vector3(sp[0], 0.007, sp[1]), Color(0.45, 0.38, 0.12) if variant != 2 else Color(0.62, 0.62, 0.65), 0.8, 0.35, Color(0, 0, 0), Vector3(0, 45.0 if variant == 2 else 0.0, 0))
		# VRM heatsinks beside the socket
		for vx in [-0.085, 0.025]:
			_box(root, Vector3(0.018, 0.010, 0.070), Vector3(sp[0] + vx, 0.008, sp[1]), accent, 0.6, 0.4)
			for fi in range(4):
				_box(root, Vector3(0.018, 0.003, 0.004), Vector3(sp[0] + vx, 0.014, sp[1] - 0.024 + fi * 0.016), accent.lightened(0.25), 0.6, 0.4)
	# DIMM slots (rel. x 0.055..0.115, z +0.07)
	for i in range(4):
		var dx := 0.055 + i * 0.02
		for sx in [-0.006, 0.006]:
			_box(root, Vector3(0.002, 0.010, 0.140), Vector3(dx + sx, 0.007, 0.07), Color(0.05, 0.05, 0.07), 0.2, 0.5)
		_box(root, Vector3(0.012, 0.006, 0.004), Vector3(dx, 0.006, 0.002), Color(0.55, 0.56, 0.58), 0.4, 0.5)
	# PCIe x16 slots (long, front-back) under the riser cards
	for px in [-0.05, 0.03]:
		_box(root, Vector3(0.004, 0.008, 0.110), Vector3(px, 0.005, -0.07), Color(0.06, 0.06, 0.08), 0.2, 0.5)
		_box(root, Vector3(0.010, 0.004, 0.090), Vector3(px, 0.004, -0.07), Color(0.16, 0.16, 0.18), 0.3, 0.5)
	# chipset heatsink
	_box(root, Vector3(0.070, 0.010, 0.070), Vector3(-0.06, 0.008, -0.10), accent, 0.6, 0.4)
	for i in range(4):
		_box(root, Vector3(0.070, 0.004, 0.006), Vector3(-0.06, 0.015, -0.13 + i * 0.02), accent.lightened(0.25), 0.6, 0.4)
	# M.2 slots (2x, front half of the board)
	for mx in [-0.09, -0.02]:
		_box(root, Vector3(0.022, 0.003, 0.082), Vector3(mx, 0.004, 0.13), Color(0.06, 0.06, 0.08), 0.3, 0.5)
		_box(root, Vector3(0.018, 0.002, 0.060), Vector3(mx, 0.006, 0.13), Color(0.10, 0.22, 0.30), 0.3, 0.5)
	# capacitors (two rows)
	for i in range(10):
		_cyl(root, 0.005, 0.011, Vector3(-0.10 + (i % 5) * 0.016, 0.008, -0.03 + (i / 5) * 0.045), Color(0.55, 0.56, 0.60), Vector3.ZERO, 10, 0.6, 0.35)
	# SATA/SAS data connectors along the front edge
	for i in range(4):
		_box(root, Vector3(0.014, 0.008, 0.006), Vector3(-0.06 + i * 0.028, 0.006, 0.162), Color(0.70, 0.72, 0.74), 0.4, 0.45)
	# 24-pin ATX + 8-pin CPU power (front edge)
	_box(root, Vector3(0.05, 0.012, 0.012), Vector3(-0.10, 0.009, 0.16), Color(0.85, 0.85, 0.85), 0.1, 0.5)
	_box(root, Vector3(0.032, 0.010, 0.010), Vector3(0.10, 0.008, 0.16), Color(0.85, 0.85, 0.85), 0.1, 0.5)
	# fan headers along the right edge
	for i in range(3):
		_box(root, Vector3(0.010, 0.006, 0.018), Vector3(0.125, 0.005, -0.08 + i * 0.08), Color(0.85, 0.85, 0.85), 0.1, 0.5)
	# corner mounting holes + silkscreen plates
	for cx in [-0.118, 0.118]:
		for cz in [-0.158, 0.158]:
			_cyl(root, 0.004, 0.004, Vector3(cx, 0.004, cz), Color(0.55, 0.56, 0.58), Vector3.ZERO, 10, 0.7, 0.35)
	_box(root, Vector3(0.07, 0.001, 0.025), Vector3(0.05, 0.0035, -0.12), Color(0.85, 0.85, 0.85), 0.1, 0.5)


static func _comp_cpu(root: Node3D, amd := false) -> void:
	_box(root, Vector3(0.055, 0.003, 0.055), Vector3(0, 0.0015, 0), Color(0.05, 0.28, 0.14) if not amd else Color(0.10, 0.10, 0.14), 0.2, 0.6)
	_box(root, Vector3(0.044, 0.004, 0.044), Vector3(0, 0.005, 0), Color(0.62, 0.63, 0.66) if not amd else Color(0.55, 0.32, 0.18), 0.85, 0.3)
	_box(root, Vector3(0.036, 0.0015, 0.036), Vector3(0, 0.0075, 0), Color(0.72, 0.73, 0.76) if not amd else Color(0.65, 0.42, 0.26), 0.85, 0.28)
	_cyl(root, 0.004, 0.001, Vector3(0.014, 0.0085, 0.014), Color(0.16, 0.42, 0.85) if not amd else Color(0.85, 0.16, 0.12), Vector3.ZERO, 10, 0.6, 0.4)
	for i in range(6):
		for sx in [-0.0245, 0.0245]:
			_box(root, Vector3(0.0015, 0.001, 0.004), Vector3(sx, 0.0008, -0.02 + i * 0.008), Color(0.55, 0.44, 0.14), 0.8, 0.35)


static func _comp_cooler(root: Node3D) -> void:
	var copper := Color(0.55, 0.30, 0.15)
	_box(root, Vector3(0.115, 0.004, 0.095), Vector3(0, 0.002, 0), copper, 0.8, 0.35)
	for i in range(7):
		_box(root, Vector3(0.115, 0.018, 0.003), Vector3(0, 0.013, -0.036 + i * 0.012), Color(0.62, 0.63, 0.66), 0.85, 0.3)
	for pz in [-0.030, 0.030]:
		_cyl(root, 0.003, 0.12, Vector3(0, 0.005, pz), copper, Vector3(0, 0, 90), 10, 0.85, 0.3)
	_box(root, Vector3(0.115, 0.003, 0.095), Vector3(0, 0.0235, 0), Color(0.10, 0.10, 0.12), 0.3, 0.5)
	for cx in [-0.048, 0.048]:
		for cz in [-0.038, 0.038]:
			_cyl(root, 0.005, 0.004, Vector3(cx, 0.004, cz), Color(0.35, 0.36, 0.39), Vector3.ZERO, 10, 0.7, 0.35)


static func _comp_ram(root: Node3D) -> void:
	_box(root, Vector3(0.008, 0.031, 0.133), Vector3(0, 0.0155, 0), Color(0.05, 0.25, 0.12), 0.15, 0.55)
	for i in range(8):
		for sx in [-0.005, 0.005]:
			_box(root, Vector3(0.002, 0.017, 0.011), Vector3(sx, 0.017, -0.049 + i * 0.014), Color(0.05, 0.05, 0.06), 0.2, 0.5)
	_box(root, Vector3(0.009, 0.004, 0.133), Vector3(0, 0.002, 0), Color(0.55, 0.44, 0.14), 0.8, 0.35)
	_box(root, Vector3(0.010, 0.012, 0.035), Vector3(0, 0.020, 0.045), Color(0.85, 0.85, 0.85), 0.1, 0.5)
	for i in range(4):
		_box(root, Vector3(0.0095, 0.003, 0.006), Vector3(0, 0.032, -0.045 + i * 0.03), Color(0.55, 0.44, 0.14), 0.8, 0.35)


static func _comp_fan(root: Node3D) -> void:
	_box(root, Vector3(0.040, 0.040, 0.028), Vector3(0, 0.020, 0), Color(0.08, 0.08, 0.10), 0.3, 0.55)
	_cyl(root, 0.009, 0.030, Vector3(0, 0.020, 0), Color(0.25, 0.25, 0.28), Vector3(90, 0, 0), 16, 0.4, 0.45)
	for i in range(7):
		var a := TAU * float(i) / 7.0
		var bp := Vector3(sin(a) * 0.0115, 0.020 + cos(a) * 0.0115, 0.015)
		_box(root, Vector3(0.007, 0.018, 0.002), bp, Color(0.32, 0.33, 0.36), 0.3, 0.5, Color(0, 0, 0), Vector3(0, 0, -rad_to_deg(a)))
	for cx in [-0.016, 0.016]:
		for cy in [0.004, 0.036]:
			_cyl(root, 0.003, 0.030, Vector3(cx, cy, 0), Color(0.35, 0.36, 0.39), Vector3(90, 0, 0), 8, 0.7, 0.35)
	_box(root, Vector3(0.010, 0.006, 0.008), Vector3(0, 0.040, -0.006), Color(0.85, 0.85, 0.85), 0.1, 0.5)


static func _comp_psu(root: Node3D) -> void:
	# slim redundant PSU module (one of two side-by-side at the rear)
	_box(root, Vector3(0.054, 0.038, 0.20), Vector3(0, 0.019, 0), Color(0.32, 0.33, 0.36), 0.65, 0.4)
	_box(root, Vector3(0.044, 0.002, 0.14), Vector3(0, 0.039, 0.01), Color(0.55, 0.60, 0.68), 0.4, 0.45)
	_cyl(root, 0.014, 0.004, Vector3(0, 0.019, -0.101), Color(0.08, 0.08, 0.09), Vector3(90, 0, 0), 20, 0.4, 0.5)
	_cyl(root, 0.005, 0.006, Vector3(0, 0.019, -0.102), Color(0.40, 0.41, 0.44), Vector3(90, 0, 0), 12, 0.6, 0.4)
	for i in range(6):
		var a := TAU * float(i) / 6.0
		_box(root, Vector3(0.003, 0.010, 0.002), Vector3(sin(a) * 0.010, 0.019 + cos(a) * 0.010, -0.103), Color(0.25, 0.26, 0.28), 0.5, 0.5, Color(0, 0, 0), Vector3(0, 0, -rad_to_deg(a)))
	_box(root, Vector3(0.035, 0.008, 0.03), Vector3(0, 0.042, -0.07), Color(0.10, 0.10, 0.12), 0.4, 0.5)
	_box(root, Vector3(0.016, 0.012, 0.006), Vector3(0.015, 0.010, -0.101), Color(0.05, 0.05, 0.06), 0.2, 0.5, Color(0.15, 0.9, 0.35))
	for i in range(5):
		_box(root, Vector3(0.002, 0.004, 0.12), Vector3(-0.028, 0.012 + i * 0.006, 0.01), Color(0.08, 0.08, 0.09), 0.4, 0.5)
	_box(root, Vector3(0.025, 0.001, 0.04), Vector3(0, 0.0388, 0.05), Color(0.85, 0.70, 0.15), 0.2, 0.5)
	for cx in [-0.020, 0.020]:
		for cz in [-0.08, 0.08]:
			_cyl(root, 0.0035, 0.002, Vector3(cx, 0.0385, cz), Color(0.35, 0.36, 0.39), Vector3.ZERO, 8, 0.7, 0.35)


static func _comp_pcie(root: Node3D, is_nic: bool) -> void:
	# riser posts + horizontal card + rear bracket
	for px in [-0.04, 0.04]:
		for pz in [-0.06, 0.06]:
			_box(root, Vector3(0.008, 0.012, 0.008), Vector3(px, 0.006, pz), Color(0.45, 0.46, 0.48), 0.6, 0.4)
	var pcb_col := Color(0.05, 0.16, 0.30) if is_nic else Color(0.06, 0.07, 0.12)
	_box(root, Vector3(0.11, 0.003, 0.16), Vector3(0, 0.014, 0), pcb_col, 0.2, 0.5)
	_box(root, Vector3(0.11, 0.034, 0.003), Vector3(0, 0.017, -0.0815), Color(0.55, 0.56, 0.58), 0.7, 0.35)
	if is_nic:
		for px in [-0.026, 0.026]:
			_box(root, Vector3(0.016, 0.013, 0.006), Vector3(px, 0.018, -0.084), Color(0.05, 0.05, 0.06), 0.2, 0.5)
			_box(root, Vector3(0.003, 0.003, 0.002), Vector3(px - 0.005, 0.026, -0.087), Color(0.15, 0.9, 0.35), 0.1, 0.5, Color(0.15, 0.9, 0.35))
			_box(root, Vector3(0.003, 0.003, 0.002), Vector3(px + 0.005, 0.026, -0.087), Color(0.15, 0.9, 0.35), 0.1, 0.5, Color(1.0, 0.65, 0.15))
		_box(root, Vector3(0.035, 0.008, 0.035), Vector3(-0.02, 0.020, 0.01), Color(0.08, 0.08, 0.10), 0.3, 0.5)
	else:
		_box(root, Vector3(0.055, 0.010, 0.070), Vector3(0, 0.020, -0.01), Color(0.45, 0.47, 0.50), 0.7, 0.35)
		for i in range(4):
			_box(root, Vector3(0.055, 0.004, 0.004), Vector3(0, 0.027, -0.04 + i * 0.02), Color(0.32, 0.34, 0.38), 0.7, 0.35)
		_box(root, Vector3(0.030, 0.008, 0.006), Vector3(-0.025, 0.018, -0.084), Color(0.08, 0.08, 0.10), 0.2, 0.5)
		_box(root, Vector3(0.030, 0.008, 0.006), Vector3(0.025, 0.018, -0.084), Color(0.08, 0.08, 0.10), 0.2, 0.5)
		_box(root, Vector3(0.035, 0.016, 0.045), Vector3(0.035, 0.024, 0.045), Color(0.10, 0.16, 0.42), 0.3, 0.5)
		for px in [-0.03, 0.03]:
			_box(root, Vector3(0.032, 0.008, 0.006), Vector3(px, 0.014, 0.081), Color(0.60, 0.61, 0.64), 0.7, 0.35)


static func _comp_ssd(root: Node3D) -> void:
	_box(root, Vector3(0.070, 0.007, 0.100), Vector3(0, 0.0035, 0), Color(0.10, 0.10, 0.12), 0.5, 0.45)
	_box(root, Vector3(0.058, 0.001, 0.082), Vector3(0, 0.0075, 0), Color(0.55, 0.62, 0.72), 0.4, 0.4)
	_box(root, Vector3(0.030, 0.004, 0.004), Vector3(0, 0.0035, -0.052), Color(0.55, 0.44, 0.14), 0.8, 0.35)
	for cx in [-0.028, 0.028]:
		for cz in [-0.04, 0.04]:
			_cyl(root, 0.0028, 0.0015, Vector3(cx, 0.0078, cz), Color(0.35, 0.36, 0.39), Vector3.ZERO, 8, 0.7, 0.35)


static func _comp_hdd(root: Node3D) -> void:
	_box(root, Vector3(0.102, 0.026, 0.147), Vector3(0, 0.013, 0), Color(0.50, 0.51, 0.54), 0.75, 0.35)
	_box(root, Vector3(0.090, 0.001, 0.120), Vector3(0, 0.0265, 0), Color(0.75, 0.78, 0.82), 0.3, 0.5)
	_box(root, Vector3(0.090, 0.0012, 0.030), Vector3(0, 0.0268, -0.04), Color(0.16, 0.34, 0.62), 0.3, 0.5)
	for sx in [-0.052, 0.052]:
		for pz in [-0.06, 0.06]:
			_cyl(root, 0.003, 0.002, Vector3(sx, 0.013, pz), Color(0.25, 0.25, 0.28), Vector3(0, 0, 90), 8, 0.7, 0.4)
	_box(root, Vector3(0.08, 0.010, 0.004), Vector3(0, 0.008, -0.0745), Color(0.05, 0.24, 0.12), 0.2, 0.5)
	_box(root, Vector3(0.03, 0.006, 0.002), Vector3(-0.02, 0.008, -0.077), Color(0.55, 0.44, 0.14), 0.8, 0.35)


static func _comp_sled(root: Node3D) -> void:
	# origin at the REAR bottom edge; carrier extends +z to the front faceplate
	_box(root, Vector3(0.112, 0.003, 0.160), Vector3(0, 0.0015, 0.08), Color(0.16, 0.17, 0.19), 0.6, 0.45)
	for sx in [-0.054, 0.054]:
		_box(root, Vector3(0.004, 0.026, 0.160), Vector3(sx, 0.014, 0.08), Color(0.30, 0.31, 0.34), 0.65, 0.4)
	_box(root, Vector3(0.070, 0.018, 0.008), Vector3(0, 0.012, 0.004), Color(0.05, 0.05, 0.06), 0.3, 0.5)
	_box(root, Vector3(0.112, 0.030, 0.004), Vector3(0, 0.015, 0.158), Color(0.22, 0.23, 0.26), 0.6, 0.4)
	_box(root, Vector3(0.055, 0.012, 0.010), Vector3(0, 0.015, 0.163), Color(0.08, 0.08, 0.10), 0.3, 0.5)
	_box(root, Vector3(0.012, 0.006, 0.002), Vector3(0.035, 0.020, 0.161), Color(0.15, 0.85, 0.90), 0.1, 0.4, Color(0.15, 0.85, 0.90))
	for sx in [-0.054, 0.054]:
		for pz in [0.03, 0.13]:
			_cyl(root, 0.003, 0.002, Vector3(sx, 0.020, pz), Color(0.60, 0.61, 0.64), Vector3(0, 0, 90), 8, 0.7, 0.35)


static func _comp_paste(root: Node3D) -> void:
	# thermal paste syringe standing on its cap (origin = bottom centre)
	_cyl(root, 0.009, 0.004, Vector3(0, 0.002, 0), Color(0.35, 0.36, 0.39), Vector3.ZERO, 16, 0.5, 0.45)
	_cyl(root, 0.0075, 0.045, Vector3(0, 0.026, 0), Color(0.85, 0.86, 0.88), Vector3.ZERO, 16, 0.2, 0.45)
	_cyl(root, 0.0078, 0.018, Vector3(0, 0.030, 0), Color(0.16, 0.42, 0.85), Vector3.ZERO, 16, 0.2, 0.5)
	_cyl(root, 0.0035, 0.016, Vector3(0, 0.026, 0), Color(0.75, 0.75, 0.78), Vector3.ZERO, 12, 0.4, 0.5)
	_cyl(root, 0.0012, 0.014, Vector3(0, 0.055, 0), Color(0.75, 0.75, 0.78), Vector3.ZERO, 8, 0.4, 0.5)
	_cyl(root, 0.0025, 0.020, Vector3(0, 0.068, 0), Color(0.25, 0.25, 0.28), Vector3.ZERO, 10, 0.4, 0.5)


static func _comp_cable(root: Node3D, color: Color) -> void:
	# coiled loose cable with both connectors (origin = bottom centre)
	var coil := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.030
	tm.outer_radius = 0.042
	tm.rings = 24
	tm.ring_segments = 10
	coil.mesh = tm
	coil.position = Vector3(0, 0.010, 0)
	coil.material_override = _mat(color, 0.3, 0.5)
	root.add_child(coil)
	_box(root, Vector3(0.018, 0.010, 0.014), Vector3(0.040, 0.006, 0.010), Color(0.85, 0.85, 0.85), 0.2, 0.5)
	_box(root, Vector3(0.014, 0.008, 0.012), Vector3(-0.038, 0.006, -0.008), Color(0.10, 0.10, 0.12), 0.3, 0.5)


# ------------------------------------------------------------------ build
func build() -> void:
	_build_chassis()
	_build_lid()
	_define_slots()
	_rebuild_all()
	_rebuild_cables()


func set_interactive(v: bool) -> void:
	_interactive = v
	for p in _all_parts:
		if is_instance_valid(p):
			p.interactive = v
			if p == _chassis_body:
				p.collision_layer = 1 if (v and _loose_context) else 0
			else:
				p.collision_layer = 1 if v else 0


func set_loose_context(v: bool) -> void:
	_loose_context = v
	_refresh_chassis_layer()


func _refresh_chassis_layer() -> void:
	if is_instance_valid(_chassis_body):
		_chassis_body.collision_layer = 1 if (_interactive and _loose_context) else 0


func drop_loose_server(world_pos: Vector3, rot_y: float) -> void:
	var scene_root := get_tree().current_scene
	if scene_root == null:
		scene_root = get_tree().root
	if scene_root != null and get_parent() != scene_root:
		reparent(scene_root, false)
	visible = true
	rotation = Vector3(0.0, rot_y, 0.0)
	global_position = Vector3(world_pos.x, 0.03, world_pos.z)
	set_interactive(true)
	set_loose_context(true)


func _build_chassis() -> void:
	var model := ModelLib.make("server_body")
	if model != null:
		model.position = Vector3(0, R2_CENTER_Y, 0)
		add_child(model)
	else:
		_build_chassis_shell()
	_build_chassis_pickup()


func _build_chassis_shell() -> void:
	var shell := Color(0.20, 0.21, 0.24)
	var dark := Color(0.07, 0.07, 0.09)
	_box(self, Vector3(0.46, 0.002, 0.60), Vector3(0, -0.020, 0), dark, 0.5, 0.5)
	for sx in [-0.229, 0.229]:
		_box(self, Vector3(0.002, 0.042, 0.60), Vector3(sx, 0, 0), shell, 0.5, 0.5)
	# rear frame bars (leaving PSU + IO openings)
	_box(self, Vector3(0.46, 0.009, 0.004), Vector3(0, 0.0165, -0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.46, 0.009, 0.004), Vector3(0, -0.0165, -0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.030, 0.042, 0.004), Vector3(-0.215, 0, -0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.010, 0.042, 0.004), Vector3(0.085, 0, -0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.010, 0.042, 0.004), Vector3(0.145, 0, -0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.030, 0.042, 0.004), Vector3(0.215, 0, -0.298), shell, 0.5, 0.5)
	# front bezel frame (drive openings + right control panel)
	_box(self, Vector3(0.46, 0.009, 0.004), Vector3(0, 0.0165, 0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.46, 0.009, 0.004), Vector3(0, -0.0165, 0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.012, 0.042, 0.004), Vector3(-0.224, 0, 0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.020, 0.042, 0.004), Vector3(-0.107, 0, 0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.015, 0.042, 0.004), Vector3(0.0175, 0, 0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.015, 0.042, 0.004), Vector3(0.1025, 0, 0.298), shell, 0.5, 0.5)
	_box(self, Vector3(0.050, 0.042, 0.004), Vector3(0.205, 0, 0.298), Color(0.16, 0.17, 0.20), 0.5, 0.5)
	# front controls on the right panel
	_box(self, Vector3(0.008, 0.008, 0.004), Vector3(0.205, 0.008, 0.301), Color(0.1, 0.1, 0.1), 0.2, 0.5, Color(0.2, 1.0, 0.4))
	_box(self, Vector3(0.008, 0.008, 0.004), Vector3(0.205, -0.002, 0.301), Color(0.1, 0.1, 0.1), 0.2, 0.5, Color(0.2, 0.55, 1.0))
	_box(self, Vector3(0.020, 0.008, 0.004), Vector3(0.205, -0.012, 0.301), Color(0.05, 0.05, 0.06), 0.4, 0.4)
	# top front rail + side latch tabs
	_box(self, Vector3(0.46, 0.006, 0.020), Vector3(0, 0.018, 0.28), shell, 0.5, 0.5)


func _build_chassis_pickup() -> void:
	# front-bezel pickup body (only collides while the server lies loose)
	_chassis_body = PartScript.new()
	_chassis_body.slot_id = "chassis"
	_chassis_body.server = self
	_chassis_body.chassis_only_when_loose = true
	_chassis_body.position = Vector3(0, 0, 0.333)
	add_child(_chassis_body)
	var ccol := CollisionShape3D.new()
	var cbs := BoxShape3D.new()
	cbs.size = Vector3(0.483, 0.06, 0.012)
	ccol.shape = cbs
	_chassis_body.add_child(ccol)
	_all_parts.append(_chassis_body)


func _build_lid() -> void:
	_lid_pivot = Node3D.new()
	_lid_pivot.name = "LidPivot"
	_lid_pivot.position = Vector3(0, 0.03, -0.3195)
	add_child(_lid_pivot)
	var model := ModelLib.make("server_lid")
	if model != null:
		_lid_pivot.add_child(model)
	else:
		_box(_lid_pivot, Vector3(0.44, 0.003, 0.628), Vector3(0, 0.0015, 0.314), Color(0.24, 0.25, 0.28), 0.55, 0.45)
		for rx in [-0.12, 0.0, 0.12]:
			_box(_lid_pivot, Vector3(0.020, 0.004, 0.55), Vector3(rx, 0.004, 0.314), Color(0.30, 0.31, 0.34), 0.55, 0.45)
		_box(_lid_pivot, Vector3(0.090, 0.005, 0.030), Vector3(0, 0.004, 0.605), Color(0.10, 0.10, 0.12), 0.5, 0.45)
	_lid_body = PartScript.new()
	_lid_body.slot_id = "lid"
	_lid_body.server = self
	_lid_body.position = Vector3(0, 0.0015, 0.314)
	_lid_pivot.add_child(_lid_body)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.46, 0.010, 0.64)
	col.shape = bs
	_lid_body.add_child(col)
	_all_parts.append(_lid_body)


func _mnt(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y * R2_SCALE_Y + R2_CENTER_Y, p.z)


func _define_slots() -> void:
	_add_slot("motherboard", _mnt(Vector3(-0.046, 0.01125, -0.12)), Vector3(0, 0.0075, 0), Vector3(0.33, 0.018, 0.372), "motherboard")
	_add_slot("cpu", _mnt(Vector3(-0.131, 0.017, -0.028)), Vector3(0, 0.002, 0), Vector3(0.060, 0.006, 0.068), "cpu")
	_add_slot("cooler", _mnt(Vector3(-0.131, 0.02275, -0.028)), Vector3(0, 0.0187, 0), Vector3(0.085, 0.039, 0.103), "cooler")
	var dimm_x := [-0.197, -0.185, -0.077, -0.065, -0.027, -0.015, 0.093, 0.105]
	for i in range(8):
		_add_slot("ram%d" % i, _mnt(Vector3(dimm_x[i], 0.017, -0.028)), Vector3(0, 0.013, 0), Vector3(0.012, 0.027, 0.134), "ram")
	_add_slot("nic", _mnt(Vector3(0.060, 0.030, -0.210)), Vector3(0, 0.016, 0), Vector3(0.120, 0.034, 0.180), "nic")
	_add_slot("raid", _mnt(Vector3(-0.100, 0.030, -0.210)), Vector3(0, 0.016, 0), Vector3(0.120, 0.034, 0.180), "raid")
	_add_slot("psu0", _mnt(Vector3(0.168, 0.022, -0.211)), Vector3(0, 0, 0.045), Vector3(0.089, 0.027, 0.150), "psu")
	_add_slot("psu1", _mnt(Vector3(0.168, 0.063, -0.211)), Vector3(0, 0, -0.045), Vector3(0.089, 0.027, 0.150), "psu")
	var fan_x := [-0.175, -0.105, -0.035, 0.035, 0.105, 0.175]
	for i in range(6):
		_add_slot("fan%d" % i, _mnt(Vector3(fan_x[i], 0.007, 0.107)), Vector3(0, 0.025, 0.001), Vector3(0.068, 0.052, 0.064), "fan")
	var drive_x := [-0.1515, -0.0505, 0.0505, 0.1515]
	_add_slot("ssd0", _mnt(Vector3(drive_x[0], 0.062, 0.235)), Vector3(0, 0.0205, 0.006), Vector3(0.100, 0.004, 0.165), "ssd")
	_add_slot("ssd1", _mnt(Vector3(drive_x[1], 0.062, 0.235)), Vector3(0, 0.0205, 0.006), Vector3(0.100, 0.004, 0.165), "ssd")
	_add_slot("hddbay0", _mnt(Vector3(drive_x[2], 0.062, 0.235)), Vector3(0, 0.0205, 0), Vector3(0.112, 0.004, 0.165), "hdd_sled")
	_add_slot("hddbay1", _mnt(Vector3(drive_x[3], 0.062, 0.235)), Vector3(0, 0.0205, 0), Vector3(0.112, 0.004, 0.165), "hdd_sled")


func _add_slot(id: String, pos: Vector3, hit_off: Vector3, hit_size: Vector3, accept: String) -> void:
	var body: StaticBody3D = PartScript.new()
	body.slot_id = id
	body.server = self
	body.position = pos
	add_child(body)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = hit_size
	col.shape = bs
	col.position = hit_off
	body.add_child(col)
	var vr := Node3D.new()
	vr.name = "visual"
	body.add_child(vr)
	_parts[id] = body
	_slots[id] = {"visual": vr, "accept": accept, "comp": "", "state": "empty", "pos": pos, "hit_off": hit_off, "hit_size": hit_size, "screw": 1.0, "paste": false}
	_all_parts.append(body)


func _rebuild_all() -> void:
	for id in _slots.keys():
		_rebuild_slot(id)


func _clear_visual(vr: Node3D) -> void:
	for c in vr.get_children():
		vr.remove_child(c)
		c.queue_free()


func _add_screw_heads(vr: Node3D, id: String, screw: float) -> void:
	var pts: Array = []
	if id == "motherboard":
		pts = [Vector3(-0.15, 0.016, -0.17), Vector3(0.15, 0.016, -0.17), Vector3(-0.15, 0.016, 0.17), Vector3(0.15, 0.016, 0.17)]
	else:
		pts = [Vector3(-0.020, 0.013, -0.09), Vector3(0.020, 0.013, -0.09), Vector3(-0.020, 0.013, 0.09), Vector3(0.020, 0.013, 0.09)]
	var n := int(round(clampf(screw, 0.0, 1.0) * 4.0))
	for i in range(mini(n, pts.size())):
		_cyl(vr, 0.005, 0.003, pts[i], Color(0.62, 0.63, 0.66), Vector3.ZERO, 10, 0.8, 0.3)


func _rebuild_slot(id: String) -> void:
	var s: Dictionary = _slots[id]
	var vr: Node3D = s.visual
	_clear_visual(vr)
	if id.begins_with("hddbay"):
		if s.state == "sled":
			vr.add_child(make_component_visual("hdd_sled"))
		elif s.state == "hdd":
			vr.add_child(make_component_visual("hdd"))
		else:
			_empty_bay(vr, id)
		return
	if s.comp != "":
		vr.add_child(make_component_visual(s.comp))
		if id == "motherboard" or id.begins_with("psu"):
			_add_screw_heads(vr, id, float(s.get("screw", 1.0)))
		if id == "cpu" and bool(s.get("paste", false)):
			_box(vr, Vector3(0.016, 0.001, 0.022), Vector3(0, 0.0043, 0), Color(0.72, 0.72, 0.74), 0.1, 0.6)
		return
	_empty_visual(id, vr)


func _empty_visual(id: String, vr: Node3D) -> void:
	var dark := Color(0.05, 0.05, 0.06)
	if id == "motherboard":
		for sx in [-0.12, 0.12]:
			_box(vr, Vector3(0.010, 0.008, 0.34), Vector3(sx, 0.004, 0), Color(0.30, 0.31, 0.34), 0.6, 0.4)
		for px in [-0.08, 0.0, 0.08]:
			for pz in [-0.12, 0.12]:
				_cyl(vr, 0.004, 0.010, Vector3(px, 0.005, pz), Color(0.55, 0.56, 0.58), Vector3.ZERO, 10, 0.7, 0.35)
	elif id == "cpu":
		_box(vr, Vector3(0.070, 0.002, 0.070), Vector3(0, 0.001, 0), dark, 0.3, 0.5)
		_box(vr, Vector3(0.050, 0.001, 0.050), Vector3(0, 0.0025, 0), Color(0.35, 0.28, 0.10), 0.8, 0.35)
	elif id == "cooler":
		pass  # cooler mounts directly on the CPU package
	elif id.begins_with("ram"):
		for sx in [-0.006, 0.006]:
			_box(vr, Vector3(0.002, 0.004, 0.140), Vector3(sx, 0.002, 0), dark, 0.3, 0.5)
	elif id == "nic" or id == "raid":
		_box(vr, Vector3(0.090, 0.003, 0.010), Vector3(0, 0.0015, 0.06), dark, 0.3, 0.5)
		for px in [-0.04, 0.04]:
			_box(vr, Vector3(0.008, 0.006, 0.008), Vector3(px, 0.003, -0.06), Color(0.45, 0.46, 0.48), 0.6, 0.4)
	elif id.begins_with("psu"):
		_box(vr, Vector3(0.049, 0.034, 0.006), Vector3(0, 0.019, -0.097), Color(0.03, 0.03, 0.04), 0.2, 0.6)
	elif id.begins_with("fan"):
		_cyl(vr, 0.019, 0.002, Vector3(0, 0.020, -0.008), Color(0.03, 0.03, 0.04), Vector3(90, 0, 0), 20, 0.3, 0.6)
		_cyl(vr, 0.006, 0.004, Vector3(0, 0.020, -0.006), Color(0.16, 0.16, 0.18), Vector3(90, 0, 0), 12, 0.4, 0.5)
		for cx in [-0.016, 0.016]:
			for cy in [0.004, 0.036]:
				_cyl(vr, 0.0025, 0.003, Vector3(cx, cy, -0.008), Color(0.30, 0.31, 0.34), Vector3(90, 0, 0), 8, 0.6, 0.4)


func _empty_bay(vr: Node3D, id: String) -> void:
	if id.begins_with("hddbay"):
		_box(vr, Vector3(0.088, 0.002, 0.150), Vector3(0, 0.006, 0.006), Color(0.06, 0.06, 0.07), 0.3, 0.6)
	else:
		_box(vr, Vector3(0.064, 0.002, 0.096), Vector3(0, 0.001, 0), Color(0.08, 0.08, 0.10), 0.3, 0.5)


# ------------------------------------------------------------------ logic
func _game() -> Node:
	return get_tree().get_first_node_in_group("game")


func _held_type() -> String:
	var g = _game()
	return str(g.get("held_device")) if g != null else ""


func _occupied(id: String) -> bool:
	return str(_slots[id].comp) != ""


func _secured(id: String) -> bool:
	if not _occupied(id):
		return false
	if id == "motherboard" or id.begins_with("psu"):
		return float(_slots[id].get("screw", 1.0)) >= 1.0
	return true


func _dep_ok(id: String) -> bool:
	if id == "cpu" or id == "nic" or id == "raid" or id.begins_with("ram"):
		return _secured("motherboard")
	if id == "cooler":
		return _occupied("cpu") and bool(_slots["cpu"].get("paste", false))
	return true


func _dep_name(id: String) -> String:
	if id == "cooler":
		if not _occupied("cpu"):
			return "Procesor"
		return "Pasta termoprzewodząca"
	if id == "cpu" or id == "nic" or id == "raid" or id.begins_with("ram"):
		if _occupied("motherboard") and not _secured("motherboard"):
			return "Przykręcona płyta główna"
	return "Płyta główna"


func _accepts(slot_id: String, t: String) -> bool:
	if slot_id == "motherboard":
		return t in ["motherboard", "motherboard_dual", "motherboard_amd"]
	if slot_id == "cpu":
		return t in ["cpu", "cpu_amd"]
	if slot_id == "cooler":
		return t == "cooler"
	if slot_id.begins_with("ram"):
		return t == "ram"
	if slot_id.begins_with("fan"):
		return t == "fan"
	if slot_id.begins_with("ssd"):
		return t == "ssd"
	return t == str(_slots[slot_id].accept)


func candidate_slots(t: String) -> Array:
	var out: Array = []
	for id in _slots.keys():
		if id.begins_with("hddbay"):
			var st: String = str(_slots[id].state)
			if t == "hdd_sled" and st == "empty":
				out.append(id)
			elif t == "hdd" and st == "sled":
				out.append(id)
			continue
		if not _accepts(id, t):
			continue
		if str(_slots[id].comp) != "":
			continue
		if t == "paste":
			if id == "cpu" and _occupied("cpu") and not bool(_slots["cpu"].get("paste", false)) and not _occupied("cooler"):
				out.append(id)
			continue
		if _dep_ok(id):
			out.append(id)
	return out


func find_install_slot(t: String) -> String:
	if t == "paste":
		return "cpu" if candidate_slots(t).has("cpu") else ""
	var cands := candidate_slots(t)
	return str(cands[0]) if not cands.is_empty() else ""


func install_block_reason(t: String) -> String:
	if t == "paste":
		if not _occupied("cpu"):
			return "Najpierw zamontuj procesor"
		if _occupied("cooler"):
			return "Chłodzenie jest już zamontowane"
		if bool(_slots["cpu"].get("paste", false)):
			return "Pasta jest już nałożona"
		return "Brak miejsca na pastę"
	if t == "hdd":
		return "Najpierw włóż sanki HDD do wnęki"
	if t == "hdd_sled":
		return "Brak wolnej wnęki HDD"
	if t == "cooler" and _occupied("cpu") and not bool(_slots["cpu"].get("paste", false)):
		return "Najpierw nałóż pastę termoprzewodzącą na CPU"
	if t in ["cpu", "cpu_amd", "ram", "nic", "raid"]:
		if not _occupied("motherboard"):
			return "Najpierw zamontuj płytę główną"
		if not _secured("motherboard"):
			return "Najpierw przykręć płytę główną"
	return "Brak wolnego gniazda: %s" % LABELS.get(t, t)


func install_into(slot_id: String, t: String) -> bool:
	if not _slots.has(slot_id):
		return false
	var s: Dictionary = _slots[slot_id]
	if slot_id.begins_with("hddbay"):
		if t == "hdd_sled":
			s.state = "sled"
			s.comp = "hdd_sled"
		elif t == "hdd":
			s.state = "hdd"
			s.comp = "hdd"
		else:
			return false
	else:
		s.comp = t
		s.screw = 0.0 if (slot_id == "motherboard" or slot_id.begins_with("psu")) else 1.0
		if slot_id == "cpu":
			s.paste = false
	_rebuild_slot(slot_id)
	return true


func take_out(slot_id: String) -> String:
	if not _slots.has(slot_id):
		return ""
	var s: Dictionary = _slots[slot_id]
	if slot_id.begins_with("hddbay"):
		if s.state == "hdd":
			s.state = "sled"
			s.comp = ""
			_rebuild_slot(slot_id)
			return "hdd"
		if s.state == "sled":
			s.state = "empty"
			s.comp = ""
			_rebuild_slot(slot_id)
			return "hdd_sled"
		return ""
	if s.comp == "":
		return ""
	if (slot_id == "motherboard" or slot_id.begins_with("psu")) and float(s.get("screw", 1.0)) >= 1.0:
		return ""
	if _removal_blocker(slot_id) != "":
		return ""
	var t: String = s.comp
	s.comp = ""
	s.screw = 1.0
	if slot_id == "cpu":
		s.paste = false
	_rebuild_slot(slot_id)
	return t


func apply_paste() -> bool:
	if not _occupied("cpu") or bool(_slots["cpu"].get("paste", false)) or _occupied("cooler"):
		return false
	_slots["cpu"].paste = true
	_rebuild_slot("cpu")
	return true


func set_slot_screw(slot_id: String, v: float) -> bool:
	if not _slots.has(slot_id):
		return false
	var s: Dictionary = _slots[slot_id]
	var prev_n := int(round(float(s.get("screw", 1.0)) * 4.0))
	s.screw = clampf(v, 0.0, 1.0)
	var new_n := int(round(float(s.screw) * 4.0))
	if new_n != prev_n or float(s.screw) >= 1.0 or float(s.screw) <= 0.0:
		_rebuild_slot(slot_id)
	return float(s.screw) >= 1.0


func cable_endpoint_ids(t: String) -> Array:
	var out: Array = []
	for grp in CABLE_DEFS.get(t, []):
		for ep in grp:
			out.append(ep)
	return out


func endpoint_pos(ep: String) -> Vector3:
	match ep:
		"psu_out":
			return Vector3(0.140, -0.012, -0.325)
		"psu_out2":
			return Vector3(0.148, -0.018, -0.325)
		"psu_out3":
			return Vector3(0.156, -0.022, -0.325)
		"psu1_out":
			return Vector3(0.176, 0.018, -0.325)
		"psu1_out2":
			return Vector3(0.184, 0.012, -0.325)
		"psu1_out3":
			return Vector3(0.192, 0.008, -0.325)
		"mb_atx":
			return Vector3(0.100, -0.004, 0.040)
		"mb_cpu8":
			return Vector3(-0.030, -0.004, 0.045)
		"mb_sata":
			return Vector3(-0.150, -0.004, 0.040)
		"raid_sas":
			return Vector3(-0.100, 0.022, -0.140)
		"backplane_power":
			return Vector3(0.0, -0.012, 0.160)
		"backplane_data":
			return Vector3(0.0, 0.012, 0.160)
		"mb_fan_header0":
			return Vector3(0.100, -0.004, -0.190)
		"mb_fan_header1":
			return Vector3(0.100, -0.004, -0.110)
		"mb_fan_header2":
			return Vector3(0.100, -0.004, -0.030)
	if ep.begins_with("fan") and ep.ends_with("_conn"):
		var idx := int(ep.trim_prefix("fan").trim_suffix("_conn"))
		var fan_x := [-0.175, -0.105, -0.035, 0.035, 0.105, 0.175]
		var fx: float = fan_x[idx] if idx >= 0 and idx < fan_x.size() else 0.0
		return Vector3(fx, 0.0, 0.075)
	return Vector3.ZERO


func endpoint_label(ep: String) -> String:
	match ep:
		"psu_out", "psu_out2", "psu_out3":
			return "Zasilacz 1"
		"psu1_out", "psu1_out2", "psu1_out3":
			return "Zasilacz 2"
		"mb_atx":
			return "Płyta: ATX 24-pin"
		"mb_cpu8":
			return "Płyta: CPU 8-pin"
		"mb_sata":
			return "Płyta: SATA"
		"raid_sas":
			return "RAID: SAS"
		"backplane_power":
			return "Backplane: zasilanie dysków"
		"backplane_data":
			return "Backplane: dane"
	if ep.begins_with("mb_fan_header"):
		return "Płyta: fan header"
	if ep.begins_with("fan") and ep.ends_with("_conn"):
		return "Wentylator %s" % (int(ep.trim_prefix("fan").trim_suffix("_conn")) + 1)
	return ep


func endpoint_available(ep: String) -> bool:
	if ep.begins_with("psu1_"):
		return _secured("psu1")
	if ep.begins_with("psu_out"):
		return _secured("psu0")
	if ep == "mb_atx" or ep == "mb_cpu8" or ep == "mb_sata" or ep.begins_with("mb_fan_header"):
		return _secured("motherboard")
	if ep == "raid_sas":
		return _occupied("raid")
	if ep.begins_with("backplane"):
		return true
	if ep.begins_with("fan") and ep.ends_with("_conn"):
		return _occupied(ep.trim_suffix("_conn"))
	return false


func cable_key(t: String, ep_a: String, ep_b: String) -> String:
	var defs: Array = CABLE_DEFS.get(t, [])
	if defs.size() < 2:
		return ""
	var g0: Array = defs[0]
	var g1: Array = defs[1]
	if g0.has(ep_a) and g1.has(ep_b):
		return t + ":" + str(ep_b)
	if g1.has(ep_a) and g0.has(ep_b):
		return t + ":" + str(ep_a)
	return ""


func connect_cables(t: String, ep_a: String, ep_b: String) -> bool:
	var key := cable_key(t, ep_a, ep_b)
	if key == "" or _cables.has(key):
		return false
	if not endpoint_available(ep_a) or not endpoint_available(ep_b):
		return false
	_cables[key] = {"type": t, "a": endpoint_pos(ep_a), "b": endpoint_pos(ep_b)}
	_rebuild_cables()
	return true


func is_cable_connected(key: String) -> bool:
	return _cables.has(key)


func _rebuild_cables() -> void:
	if _cable_root == null:
		_cable_root = Node3D.new()
		_cable_root.name = "Cables"
		add_child(_cable_root)
	for c in _cable_root.get_children():
		_cable_root.remove_child(c)
		c.queue_free()
	for key in _cables.keys():
		var cd: Dictionary = _cables[key]
		var col: Color = CABLE_COLORS.get(cd.type, Color(0.08, 0.08, 0.09))
		var rad := 0.0018 if cd.type == "fan_cable" else 0.0028
		_cable_tube(_cable_root, cd.a, cd.b, col, rad)


func _cable_tube(parent: Node, a: Vector3, b: Vector3, color: Color, radius: float) -> void:
	var pts: Array = []
	var seg := 12
	var sag := clampf(a.distance_to(b) * 0.18, 0.004, 0.030)
	for i in range(seg + 1):
		var tt := float(i) / float(seg)
		var p: Vector3 = a.lerp(b, tt)
		p.y -= sin(tt * PI) * sag
		p.y = maxf(p.y, -0.026)
		pts.append(p)
	for i in range(seg):
		var p0: Vector3 = pts[i]
		var p1: Vector3 = pts[i + 1]
		var dir: Vector3 = p1 - p0
		var len := dir.length()
		if len < 0.0001:
			continue
		var mi := _cyl(parent, radius, len, (p0 + p1) * 0.5, color, Vector3.ZERO, 8, 0.2, 0.6)
		var up_hint := Vector3.FORWARD if absf(dir.normalized().y) > 0.9 else Vector3.UP
		mi.basis = Basis.looking_at(dir.normalized(), up_hint) * Basis(Vector3.RIGHT, deg_to_rad(-90.0))


func make_cable_preview(a: Vector3, b: Vector3, color: Color, radius: float) -> Node3D:
	var root := Node3D.new()
	_cable_tube(root, a, b, color, radius)
	return root


func _removal_blocker(id: String) -> String:
	if id == "motherboard":
		if _occupied("cooler"):
			return "Chłodzenie CPU"
		if _occupied("cpu"):
			return "Procesor"
		for i in range(8):
			if _occupied("ram%d" % i):
				return "RAM"
		if _occupied("nic"):
			return "Kartę sieciową"
		if _occupied("raid"):
			return "Kontroler RAID"
	elif id == "cpu" and _occupied("cooler"):
		return "Chłodzenie CPU"
	return ""


func _slot_label(id: String) -> String:
	if id.begins_with("ram"):
		return "RAM"
	if id.begins_with("fan"):
		return "Wentylator"
	if id.begins_with("ssd"):
		return "SSD"
	if id.begins_with("hddbay"):
		return "HDD"
	return LABELS.get(id, id)


func _in_rack_not_slid() -> bool:
	var p := get_parent()
	if p == null:
		return false
	var sc = p.get_script()
	if sc and str(sc.resource_path).ends_with("rack.gd"):
		return p.get("sliding") != true
	return false


func is_lid_open() -> bool:
	return _lid_open or _lid_detached


func set_lid(open_it: bool) -> bool:
	if open_it == _lid_open:
		return true
	if _lid_detached:
		return false
	if open_it and _in_rack_not_slid():
		return false
	_lid_open = open_it
	if _lid_tween != null and _lid_tween.is_valid():
		_lid_tween.kill()
	_lid_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_lid_tween.tween_property(_lid_pivot, "rotation:x", deg_to_rad(-105.0) if _lid_open else 0.0, 0.45)
	var p := get_parent()
	if p != null and p.has_method("refresh_door_block"):
		p.refresh_door_block()
	return true


func service_detach_lid() -> bool:
	if _lid_body == null or _lid_pivot == null or _lid_detached:
		return false
	if _lid_tween != null and _lid_tween.is_valid():
		_lid_tween.kill()
	var bench_node := get_parent()
	if bench_node == null or not (bench_node is Node3D):
		return false
	var bench3d := bench_node as Node3D
	# miejsce obok serwera na stole (w lokalnym ukladzie stolu, +X)
	var srv_local: Vector3 = bench3d.to_local(global_position)
	var target_local := Vector3(srv_local.x + 0.62, 0.035, srv_local.z)
	var target_world: Vector3 = bench3d.to_global(target_local)
	if _lid_body.get_parent() != bench3d:
		_lid_body.reparent(bench3d, false)
	_lid_body.global_position = target_world
	_lid_body.rotation = Vector3.ZERO
	_lid_body.visible = true
	_lid_body.collision_layer = 1
	_lid_detached = true
	_lid_open = false
	_lid_pivot.rotation = Vector3.ZERO
	return true


func service_attach_lid() -> bool:
	if _lid_body == null or _lid_pivot == null or not _lid_detached:
		return false
	if _lid_tween != null and _lid_tween.is_valid():
		_lid_tween.kill()
	if _lid_body.get_parent() != _lid_pivot:
		var old_parent = _lid_body.get_parent()
		if old_parent != null:
			old_parent.remove_child(_lid_body)
		_lid_pivot.add_child(_lid_body)
	_lid_body.position = Vector3(0, 0.0015, 0.314)
	_lid_body.rotation = Vector3.ZERO
	_lid_body.visible = true
	_lid_body.collision_layer = 1 if _interactive else 0
	_lid_detached = false
	_lid_open = false
	_lid_pivot.rotation = Vector3.ZERO
	var p := get_parent()
	if p != null and p.has_method("refresh_door_block"):
		p.refresh_door_block()
	return true


func toggle_lid() -> bool:
	return set_lid(not _lid_open)


func _on_service_bench() -> bool:
	var p := get_parent()
	if p == null:
		return false
	var sc = p.get_script()
	return sc != null and str(sc.resource_path).ends_with("service_bench.gd")


func _legacy_find_install_slot(t: String) -> String:
	match t:
		"motherboard":
			return "motherboard" if not _occupied("motherboard") else ""
		"cpu":
			return "cpu" if _occupied("motherboard") and not _occupied("cpu") else ""
		"cooler":
			return "cooler" if _occupied("cpu") and not _occupied("cooler") else ""
		"ram":
			if not _occupied("motherboard"):
				return ""
			for i in range(4):
				if not _occupied("ram%d" % i):
					return "ram%d" % i
			return ""
		"nic":
			return "nic" if _occupied("motherboard") and not _occupied("nic") else ""
		"raid":
			return "raid" if _occupied("motherboard") and not _occupied("raid") else ""
		"psu":
			return "psu" if not _occupied("psu") else ""
		"fan":
			for i in range(4):
				if not _occupied("fan%d" % i):
					return "fan%d" % i
			return ""
		"ssd":
			for i in range(2):
				if not _occupied("ssd%d" % i):
					return "ssd%d" % i
			return ""
		"hdd_sled":
			for i in range(2):
				if _slots["hddbay%d" % i].state == "empty":
					return "hddbay%d" % i
			return ""
		"hdd":
			for i in range(2):
				if _slots["hddbay%d" % i].state == "sled":
					return "hddbay%d" % i
			return ""
	return ""


func _legacy_install_block_reason(t: String) -> String:
	if t == "hdd":
		return "Najpierw włóż sanki HDD do wnęki"
	if t == "hdd_sled":
		return "Brak wolnej wnęki HDD"
	if t == "cooler" and not _occupied("cpu"):
		return "Najpierw zamontuj: Procesor"
	if t in ["cpu", "ram", "nic", "raid"] and not _occupied("motherboard"):
		return "Najpierw zamontuj: Płyta główna"
	return "Brak wolnego gniazda: %s" % LABELS.get(t, t)


func _legacy_install_into(slot_id: String, t: String) -> bool:
	if not _slots.has(slot_id):
		return false
	var s: Dictionary = _slots[slot_id]
	if slot_id.begins_with("hddbay"):
		if t == "hdd_sled":
			s.state = "sled"
			s.comp = "hdd_sled"
		elif t == "hdd":
			s.state = "hdd"
			s.comp = "hdd"
		else:
			return false
	else:
		s.comp = t
	_rebuild_slot(slot_id)
	return true


func _legacy_take_out(slot_id: String) -> String:
	if not _slots.has(slot_id):
		return ""
	var s: Dictionary = _slots[slot_id]
	if slot_id.begins_with("hddbay"):
		if s.state == "hdd":
			s.state = "sled"
			s.comp = ""
			_rebuild_slot(slot_id)
			return "hdd"
		if s.state == "sled":
			s.state = "empty"
			s.comp = ""
			_rebuild_slot(slot_id)
			return "hdd_sled"
		return ""
	if s.comp == "":
		return ""
	if _removal_blocker(slot_id) != "":
		return ""
	var t: String = s.comp
	s.comp = ""
	_rebuild_slot(slot_id)
	return t


func part_prompt(part: Node) -> String:
	var id: String = part.slot_id
	var g = _game()
	var held := _held_type()
	if id == "lid":
		if _on_service_bench() and (g == null or not bool(g.get("service_active"))):
			return "[E] Serwisuj serwer na stole roboczym"
		if _in_rack_not_slid():
			return "Wysuń serwer [E], aby otworzyć pokrywę"
		if _lid_detached:
			return "Pokrywa zdjęta — leży obok serwera"
		return "[E] Zamknij pokrywę serwera" if _lid_open else "[E] Otwórz pokrywę serwera"
	if id == "chassis":
		if not _loose_context:
			return ""
		return "[E] Weź serwer" if held == "" else "Odłóż trzymane (Q), aby wziąć serwer"
	if not is_lid_open():
		return "Otwórz pokrywę serwera"
	var s: Dictionary = _slots[id]
	if id.begins_with("hddbay"):
		if s.state == "hdd":
			return "[E] Wyjmij HDD" if held == "" else "Odłóż trzymane (Q), aby wyjąć HDD"
		if s.state == "sled":
			if held == "hdd":
				return "[E] Zainstaluj HDD w sankach"
			if held == "":
				return "[E] Wyjmij puste sanki HDD"
			return "W ręku: %s — potrzebny HDD" % _label_of(held)
		if held == "hdd_sled":
			return "[E] Zainstaluj sanki HDD"
		return "Pusta wnęka HDD — włóż najpierw sanki"
	if held == "paste":
		if id == "cpu" and _occupied("cpu"):
			if _occupied("cooler"):
				return "Chłodzenie jest już zamontowane"
			if bool(s.get("paste", false)):
				return "Pasta już nałożona"
			return "[E] Nałóż pastę termoprzewodzącą"
		return "Pasta służy tylko na procesor"
	if s.comp != "":
		var blocker := _removal_blocker(id)
		if blocker != "":
			return "Najpierw wyjmij: %s" % blocker
		var lbl: String = LABELS.get(s.comp, s.comp)
		if id == "motherboard" or id.begins_with("psu"):
			if held != "":
				return "Odłóż trzymane (Q), aby obsługiwać śruby: %s" % lbl
			var sc := float(s.get("screw", 1.0))
			if sc < 1.0:
				return "[E] Przykręć: %s (%d%%)" % [lbl, int(round(sc * 100.0))]
			return "[E] Odkręć: %s" % lbl
		return "[E] Wyjmij: %s" % lbl if held == "" else "Odłóż trzymane (Q), aby wyjąć: %s" % lbl
	if not _dep_ok(id):
		return "Puste gniazdo %s — najpierw zamontuj: %s" % [_slot_label(id), _dep_name(id)]
	if _accepts(id, held):
		return "[E] Zainstaluj: %s" % _label_of(held)
	if held != "":
		return "W ręku: %s — potrzebny: %s" % [_label_of(held), LABELS.get(s.accept, s.accept)]
	return "Puste gniazdo %s (potrzebny: %s)" % [_slot_label(id), LABELS.get(s.accept, s.accept)]


func _label_of(t: String) -> String:
	return LABELS.get(t, t)


func part_interact(part: Node, _actor: Node) -> void:
	var g = _game()
	var id: String = part.slot_id
	var held := _held_type()
	if id == "lid":
		if _on_service_bench() and (g == null or not bool(g.get("service_active"))):
			if g != null and g.has_method("enter_service_mode"):
				g.enter_service_mode(self)
			return
		if not toggle_lid():
			if g != null:
				g._message("Wysuń serwer po szynach [E], aby otworzyć pokrywę")
			return
		if g != null:
			g._message("Otwarto pokrywę serwera" if _lid_open else "Zamknięto pokrywę serwera")
		return
	if id == "chassis":
		if g == null:
			return
		if held != "":
			g._message("Najpierw odłóż trzymane (Q)")
			return
		visible = false
		var scene_root := get_tree().current_scene
		if scene_root != null and get_parent() != scene_root:
			reparent(scene_root, false)
		position = Vector3(0, -5, 0)
		rotation = Vector3.ZERO
		set_interactive(false)
		set_loose_context(false)
		g.held_device = "server"
		g._held_server_node = self
		g._update_held()
		g._message("Wziąłeś serwer")
		return
	if not is_lid_open():
		if g != null:
			g._message("Otwórz pokrywę serwera")
		return
	var s: Dictionary = _slots[id]
	if held == "paste":
		if id != "cpu":
			g._message("Pastę termoprzewodzącą nakłada się tylko na procesor")
			return
		if apply_paste():
			_clear_hand()
			g._message("Nałożono pastę termoprzewodzącą na CPU")
		else:
			g._message(install_block_reason("paste"))
		return
	if held in ["atx_power", "cpu_power", "fan_cable", "sata_power", "sata_data"]:
		g._message("Kable podłącza się w trybie serwisowym na stole roboczym")
		return
	if id.begins_with("hddbay"):
		if s.state == "hdd":
			if held != "":
				g._message("Najpierw odłóż trzymane (Q)")
				return
			s.state = "sled"
			s.comp = ""
			_rebuild_slot(id)
			_give_to_hand("hdd")
			return
		if s.state == "sled":
			if held == "hdd":
				s.state = "hdd"
				s.comp = "hdd"
				_clear_hand()
				_rebuild_slot(id)
				g._message("Zainstalowano HDD w sankach")
			elif held == "":
				s.state = "empty"
				s.comp = ""
				_rebuild_slot(id)
				_give_to_hand("hdd_sled")
			else:
				g._message("W ręku: %s — potrzebny HDD" % _label_of(held))
			return
		if held == "hdd_sled":
			s.state = "sled"
			s.comp = "hdd_sled"
			_clear_hand()
			_rebuild_slot(id)
			g._message("Zainstalowano sanki HDD")
		elif held == "hdd":
			g._message("Najpierw włóż sanki HDD do wnęki")
		else:
			g._message("Wnęka HDD jest pusta — włóż sanki HDD")
		return
	if s.comp != "":
		var blocker := _removal_blocker(id)
		if blocker != "":
			g._message("Najpierw wyjmij: %s" % blocker)
			return
		if held != "":
			g._message("Najpierw odłóż trzymane (Q)")
			return
		if id == "motherboard" or id.begins_with("psu"):
			var cur := float(s.get("screw", 1.0))
			var lbl2: String = LABELS.get(str(s.comp), str(s.comp))
			if cur >= 1.0:
				var nv := cur - 0.25
				set_slot_screw(id, nv)
				if nv <= 0.0:
					var tt := take_out(id)
					if tt != "":
						_give_to_hand(tt)
				else:
					g._message("Odkręcanie %s: %d%%" % [lbl2, int(round(nv * 100.0))])
			else:
				var done := set_slot_screw(id, cur + 0.25)
				g._message("Przykręcono: %s" % lbl2 if done else "Przykręcanie %s: %d%%" % [lbl2, int(round(float(s.get("screw", 0.0)) * 100.0))])
			return
		var t: String = s.comp
		s.comp = ""
		_rebuild_slot(id)
		_give_to_hand(t)
		return
	if not _dep_ok(id):
		g._message("Najpierw zamontuj: %s" % _dep_name(id))
		return
	if not _accepts(id, held):
		if held == "":
			g._message("Puste gniazdo — potrzebny: %s" % LABELS.get(s.accept, s.accept))
		else:
			g._message("W ręku: %s — potrzebny: %s" % [_label_of(held), LABELS.get(s.accept, s.accept)])
		return
	var t2: String = held
	install_into(id, t2)
	_clear_hand()
	if id == "motherboard" or id.begins_with("psu"):
		g._message("Położono %s — przykręć śruby ([E] na komponencie)" % LABELS.get(t2, t2))
	else:
		g._message("Zainstalowano: %s" % LABELS.get(t2, t2))


func _give_to_hand(t: String) -> void:
	var g = _game()
	if g == null:
		return
	g.held_device = t
	g._update_held()
	g._message("Wyjęto: %s" % LABELS.get(t, t))


func _clear_hand() -> void:
	var g = _game()
	if g == null:
		return
	g.held_device = ""
	g._update_held()
