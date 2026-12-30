extends Node3D
## Rack server with a common service interface for modular 1U to 4U chassis.
const Hardware := preload("res://scripts/hardware.gd")
const PcModel := preload("res://scripts/pc_model.gd")
const PartScript := preload("res://scripts/server_part.gd")
const ModelLib := preload("res://scripts/model_library.gd")
const R2_CENTER_Y := -0.03
const DomainScripts := preload("res://scripts/domain_scripts.gd")
const Power := preload("res://scripts/device_power.gd")
const POWER_BUTTON := Vector3(-0.216, R2_CENTER_Y+0.030, 0.323)
const MachineAudio := preload("res://scripts/machine_audio.gd")
const Post := preload("res://scripts/post_codes.gd")
enum Phase { OFF, TEST, READY, RETRY }
signal boot_changed
var phase := Phase.OFF
var last_code := ""
var desktop: SubViewport
var ejected_media := {}
var startup := {}
var bios: SubViewport
var bios_settings := {}
var post_history: Array[Dictionary] = []
var _lost_supply := false
var _cycle: Tween
var _audio: MachineAudio
var case_id := "server"
var height := 0.0875
var deck_scale := 1.0

const BENCH_HINT := "Pokrywę można zdjąć tylko na stole roboczym"
const GPU_HINT := "Najpierw wyjmij wszystkie karty graficzne z G4"
const TOOL_HINT := "Najpierw weź śrubokręt ze stołu roboczego w magazynie"
const DIMM_OFFSETS := [-0.072, -0.064, -0.056, -0.048, 0.048, 0.056, 0.064, 0.072]
const M2_SLOTS := ["m2_0", "m2_1", "m2_2", "m2_3"]
const CPU_COOLERS := {"cpu": "cooler", "cpu2": "cooler2"}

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


func _ready() -> void:
	add_to_group("system_hosts")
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
	return Hardware.label_of(t)


static func _attach_glb_component(root: Node3D, t: String) -> bool:
	var model := ModelLib.make(t)
	if model == null:
		return false
	root.add_child(model)
	return true


# ------------------------------------------------------------------ components (loose visuals, origin = bottom centre)
static func make_component_visual(t: String) -> Node3D:
	if t in Hardware.Kit.DEVICES:
		return Hardware.Kit.model(t)
	if t in Hardware.PC.PARTS:
		return PcModel.component(t)
	var root := Node3D.new()
	root.name = t
	if _attach_glb_component(root, t):
		return root
	match Hardware.kind(t):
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
		"nvme_card":
			_box(root, Vector3(0.106, 0.002, 0.176), Vector3.ZERO, Color("103f4a"))
			for i in M2_SLOTS.size():
				_box(root, Vector3(0.022, 0.005, 0.006), Vector3(-0.039 + i * 0.026, 0.003, -0.026), Color("171b20"))
		"nvme":
			_box(root, Vector3(0.022, 0.002, 0.080), Vector3.ZERO, Color("152e39"))
			_box(root, Vector3(0.019, 0.002, 0.061), Vector3(0, 0.002, 0), Color("244568"))
		"ram":
			_comp_ram(root)
		"nic":
			_comp_nic(root, t)
		"psu", "psu1":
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
	return root


static func _comp_motherboard(root: Node3D, variant := 0) -> void:
	var pcb_col := Color(0.05, 0.20, 0.13)
	var accent := Color(0.20, 0.34, 0.52)
	if variant == 2:
		pcb_col = Color(0.10, 0.10, 0.16)
		accent = Color(0.55, 0.16, 0.14)
	_box(root, Vector3(0.33, 0.003, 0.372), Vector3(0, 0.0015, 0), pcb_col, 0.1, 0.6)
	# rear IO cluster (server z=-0.17 rel. centre)
	_box(root, Vector3(0.20, 0.020, 0.005), Vector3(-0.01, 0.010, -0.168), Color(0.45, 0.46, 0.48), 0.7, 0.35)
	for px in [-0.075, -0.025, 0.025]:
		_box(root, Vector3(0.018, 0.014, 0.006), Vector3(px, 0.010, -0.171), Color(0.08, 0.08, 0.09), 0.2, 0.5)
	for x in [-0.085, 0.085]:
		_box(root, Vector3(0.070, 0.004, 0.070), Vector3(x, 0.004, 0.092), Color(0.04, 0.04, 0.05), 0.2, 0.5)
		_box(root, Vector3(0.050, 0.002, 0.050), Vector3(x, 0.007, 0.092), Color(0.45, 0.38, 0.12) if variant != 2 else Color(0.62, 0.62, 0.65), 0.8, 0.35)
		_box(root, Vector3(0.105, 0.010, 0.016), Vector3(x, 0.008, 0), accent, 0.6, 0.4)
		for offset in DIMM_OFFSETS:
			_box(root, Vector3(0.006, 0.006, 0.140), Vector3(x + offset, 0.005, 0.092), Color(0.05, 0.05, 0.07), 0.2, 0.5)
			for z in [0.023, 0.161]:
				_box(root, Vector3(0.006, 0.009, 0.004), Vector3(x + offset, 0.007, z), accent, 0.4, 0.5)
	# PCIe x16 slots (long, front-back) under the riser cards
	for px in [-0.05, 0.03]:
		_box(root, Vector3(0.004, 0.008, 0.110), Vector3(px, 0.005, -0.07), Color(0.06, 0.06, 0.08), 0.2, 0.5)
		_box(root, Vector3(0.010, 0.004, 0.090), Vector3(px, 0.004, -0.07), Color(0.16, 0.16, 0.18), 0.3, 0.5)
	# chipset heatsink
	_box(root, Vector3(0.070, 0.010, 0.070), Vector3(-0.06, 0.008, -0.10), accent, 0.6, 0.4)
	for i in range(4):
		_box(root, Vector3(0.070, 0.004, 0.006), Vector3(-0.06, 0.015, -0.13 + i * 0.02), accent.lightened(0.25), 0.6, 0.4)
	_box(root, Vector3(0.022, 0.003, 0.082), Vector3(-0.029, 0.004, -0.078), Color(0.06, 0.06, 0.08), 0.3, 0.5)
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


static func _comp_nic(root: Node3D, id: String) -> void:
	var spec: Dictionary = Hardware.PARTS[id]
	var copper: bool = spec.connector == "RJ45"
	var accent: Color = {"nic": Color("40da9a"), "nic25": Color("ffc348"), "nic10": Color("ff814b"),
		"nic_sfp": Color("53cde9"), "nic_sfp10": Color("539bff"), "nic_sfp25": Color("b497ff")}[id]
	var steel := Color("9ba9b7")
	var dark := Color("101822")
	_box(root, Vector3(0.088, 0.002, 0.145), Vector3(0, 0.004, -0.003), Color("10554c") if copper else Color("12395c"))
	_box(root, Vector3(0.091, 0.025, 0.003), Vector3(0, 0.012, -0.0785), steel, 0.65)
	_box(root, Vector3(0.003, 0.001, 0.060), Vector3(0.045, 0.004, 0.013), Color("d9a64a"))
	for i in spec.ports:
		var x: float = (i - (spec.ports - 1) * 0.5) * 0.020
		var port := Node3D.new()
		port.name = spec.connector + str(i + 1)
		port.position = Vector3(x, 0.013, -0.081)
		root.add_child(port)
		if copper:
			_box(port, Vector3(0.017, 0.015, 0.023), Vector3(0, 0, 0.009), Color("42515d"))
			_box(port, Vector3(0.013, 0.009, 0.001), Vector3(0, 0.001, -0.003), dark)
			_box(port, Vector3(0.006, 0.003, 0.001), Vector3(0, -0.004, -0.003), dark)
			for pin in 8:
				_box(port, Vector3(0.00055, 0.002, 0.0004), Vector3((pin - 3.5) * 0.0012, 0.004, -0.0035), Color("eeb958"))
		else:
			_box(port, Vector3(0.016, 0.011, 0.047), Vector3(0, -0.001, 0.019), steel, 0.6)
			_box(port, Vector3(0.014, 0.008, 0.001), Vector3(0, -0.001, -0.005), dark)
			_box(port, Vector3(0.012, 0.001, 0.001), Vector3(0, -0.004, -0.0055), accent)
			for vent in 4:
				_box(port, Vector3(0.009, 0.0005, 0.002), Vector3(0, 0.0045, 0.013 + vent * 0.006), dark)
		_box(port, Vector3(0.006, 0.0017, 0.002), Vector3(0, 0.009, 0), accent, 0.1, 0.5, accent)
	# Finned controller and printed speed strip face the service camera.
	_box(root, Vector3(0.052, 0.004, 0.045), Vector3(-0.006, 0.008, -0.002), dark)
	for fin in 10:
		_box(root, Vector3(0.0022, 0.008, 0.043), Vector3(-0.029 + fin * 0.005, 0.013, -0.002), steel if copper else dark, 0.4)
	for i in 3:
		_box(root, Vector3(0.012, 0.003, 0.012), Vector3(0.032, 0.007, -0.017 + i * 0.017), dark)
	_box(root, Vector3(0.079, 0.002, 0.024), Vector3(0, 0.006, 0.048), dark)
	_box(root, Vector3(0.079, 0.002, 0.003), Vector3(0, 0.006, 0.061), accent)
	var label := Label3D.new()
	label.text = "%d× %s   %sG" % [spec.ports, spec.connector, spec.speed]
	label.rotation.x = -PI / 2
	label.position = Vector3(0, 0.0075, 0.048)
	label.font_size = 44
	label.pixel_size = 0.0002
	label.outline_size = 0
	label.modulate = accent
	root.add_child(label)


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


# ------------------------------------------------------------------ build
func build(type := "server") -> void:
	case_id = type
	height = Hardware.units(type) * 0.04375
	# G4 has a lower I/O deck under six full-height cards.
	match type:
		"server1":
			deck_scale = 0.49
		"server_gpu":
			deck_scale = 0.70
	_build_chassis()
	_build_lid()
	_define_slots()
	_rebuild_all()


func fit_stock_build() -> void:
	var build := {"motherboard":"motherboard","cpu":"cpu","cooler":"cooler",
		"ram0":"ram5_64","ram1":"ram5_64","nvme":"nvme","bay0":"ssd1","bay1":"ssd1"}
	for i in 6:
		build["fan%d" % i] = "fan"
	for i in Hardware.CASES[case_id].psus:
		build["psu%d" % i] = "psu1600" if case_id=="server_gpu" else "psu"
	if case_id=="server_gpu":
		build.merge({"cpu2":"cpu","cooler2":"cooler","ram8":"ram5_64","ram9":"ram5_64"})
		for i in 6:
			build["gpu%d" % i] = "gpu_px"
	for slot in build:
		_slots[slot].erase("faulty")
		_slots[slot].erase("usage")
		_slots[slot].comp = build[slot]
		if slot in CPU_COOLERS:
			_slots[slot].paste = true
		_rebuild_slot(slot)

func set_interactive(v: bool) -> void:
	_interactive = v
	for p in _all_parts:
		if is_instance_valid(p):
			p.interactive = v
			p.collision_layer = 1 if v else 0
	_refresh_chassis_layer()


func set_loose_context(v: bool) -> void:
	_loose_context = v
	_refresh_chassis_layer()


func _refresh_chassis_layer() -> void:
	if is_instance_valid(_chassis_body):
		var mounted := get_parent()!=null and get_parent().has_method("use_server")
		_chassis_body.collision_layer = 1 if _interactive and (_loose_context or mounted) else 0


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
	var model := ModelLib.make(case_id)
	if model != null:
		model.position = Vector3(0, R2_CENTER_Y, 0)
		add_child(model)
	else:
		_build_chassis_shell()
	_build_chassis_pickup()
	_build_controls()

func _build_controls() -> void:
	set_meta("running",false)
	var strip := Node3D.new()
	strip.name = "FrontControls"
	strip.position = POWER_BUTTON
	add_child(strip)
	_box(strip,Vector3(0.016,0.038,0.006),Vector3(0,-0.009,-0.005),Color("263443"))
	_cyl(strip,0.0068,0.002,Vector3(0,0,-0.001),Color("71849a"),Vector3(90,0,0),32)
	_cyl(strip,0.0057,0.001,Vector3.ZERO,Color("141c28"),Vector3(90,0,0),32)
	# Broken ring and vertical stroke form the power symbol on the button.
	for i in 21:
		var angle := 0.7+i*(TAU-1.4)/20
		_box(strip,Vector3(0.001,0.0007,0.0003),Vector3(sin(angle)*0.003,cos(angle)*0.003,0.0006),Color.WHITE).rotation.z = -angle
	_box(strip,Vector3(0.0009,0.0042,0.0003),Vector3(0,0.002,0.0006),Color.WHITE)
	for i in 3:
		var lamp := _box(strip,Vector3(0.008,0.0028,0.001),Vector3(0,-0.011-i*0.006,-0.0015),Power.OFF)
		Power.indicator(lamp)
		lamp.name = ["PowerLED","RunLED","LinkLED"][i]

# Reference hourly risk at 100 hours of actual operation. Each part keeps its own clock.
const FAILURE_RATES := {"hdd":0.002,"ssd":0.0012,"sata":0.0012,"nvme":0.001,
	"cpu":0.00005,"motherboard":0.00008,"psu":0.00015,"ram":0.0001,
	"nic":0.00008,"gpu":0.0001,"nvme_card":0.00008,"wifi_pcie":0.00008}
# Integrated hazard. A new component starts at 10% of the reference rate.
# Wear climbs with use and the rate levels off at four times the reference.
static func exposure(hours: float) -> float:
	var ramp := minf(hours,3.9/0.009)
	return 0.1*ramp+0.0045*ramp*ramp+4.0*(hours-ramp)

func _process(delta: float) -> void:
	if not post_passed() or not Power.online(self): return
	for id in _slots:
		var s: Dictionary = _slots[id]
		if not s.comp or s.get("faulty",false): continue
		var chance: float = FAILURE_RATES.get(Hardware.kind(s.comp),0.0)
		if chance==0: continue
		if id.begins_with("psu") and not get_meta("live_psus",{}).has(id): continue
		if id in M2_SLOTS and not _dep_ok(id): continue
		if not s.has("usage"):
			# One draw per physical part. Moving a part never rolls a new lifetime.
			var limit := log(maxf(randf(),1e-12))/log(1.0-chance)
			s.usage = {"seconds":0.0,"limit":limit}
		s.usage.seconds += delta
		if exposure(s.usage.seconds/3600.0)>=s.usage.limit:
			fail_part(id)
			return

func usage_text(id: String) -> String:
	var seconds := int(_slots[id].get("usage",{}).get("seconds",0))
	return "%d h %02d min" % [seconds/3600,(seconds%3600)/60]

func fail_part(id: String) -> void:
	if not _occupied(id) or _slots[id].get("faulty",false): return
	_slots[id].faulty = true
	var game := _game()
	var kind := Hardware.kind(_slots[id].comp)
	if not game or not game.get("field"): return
	var warning: String = "Awaria • "+get_meta("host_label",case_id)+" • "+target_label(id)
	game._message(warning)
	if startup.has("disk"): preload("res://scripts/os_media.gd").log_event(startup.disk,warning)
	if kind not in ["psu","nic","wifi_pcie"] and post_passed():
		set_meta("running",false)
		sync_power()
		set_meta("running",Post.can_start(self))
	Power.refresh(game.field.occupied)

func post_passed() -> bool:
	return phase==Phase.READY

func video_texture() -> Texture2D:
	if bios:
		return bios.get_texture()
	if not desktop:
		desktop = preload("res://scripts/host_desktop.gd").new()
		add_child(desktop)
	return desktop.local_texture()

func _clear_bios() -> void:
	if bios:
		bios.queue_free()
		bios = null

func medium(id: String) -> Dictionary:
	if not _slots[id].has("medium"):
		_slots[id].medium = {}
	return _slots[id].medium

func finish_bios(reboot: bool) -> void:
	if reboot: DomainScripts.stop(self)
	_clear_bios()
	if desktop:
		desktop.queue_free()
		desktop = null
	startup = {} if reboot else preload("res://scripts/os_media.gd").boot(self)
	if reboot:
		_audio.set_running(false)
		phase = Phase.OFF
	Power.refresh(_game().field.occupied)
	if not reboot: DomainScripts.start(self)
	boot_changed.emit()

func sync_power() -> void:
	if not Power.live(self):
		_lost_supply = true
	elif _lost_supply:
		_lost_supply = false
		if bios_settings.get("restore",false):
			set_meta("running",true)
	if not Post.can_start(self):
		set_meta("running",false)
	if not Power.online(self):
		if phase!=Phase.OFF:
			startup = {}
			_clear_bios()
			if desktop:
				desktop.queue_free()
				desktop = null
			if _cycle and _cycle.is_valid():
				_cycle.kill()
			_audio.set_running(false)
			phase = Phase.OFF
			last_code = ""
			boot_changed.emit()
		return
	if phase==Phase.OFF:
		_start_post()

func _start_fans(already_running := false) -> void:
	if not _audio:
		_audio = MachineAudio.new()
		_audio.name = "MachineAudio"
		add_child(_audio)
	_audio.set_running(true,bios_settings.get("fans",1),already_running)

func _start_post() -> void:
	phase = Phase.TEST
	last_code = ""
	_start_fans()
	_cycle = create_tween()
	_cycle.tween_interval(1.05 if case_id in Hardware.PC.CASES else 2.0)
	_cycle.tween_callback(_check_post)
	boot_changed.emit()

func _check_post() -> void:
	var result := Post.check(self)
	if result==Post.Result.INACTIVE:
		Power.refresh(_game().field.occupied)
		return
	last_code = Post.code(self,result)
	if case_id in Hardware.CASES:
		post_history.push_front({"time":Time.get_time_string_from_system(),"code":last_code,"result":result})
		if post_history.size()>32:
			post_history.pop_back()
	var duration := _audio.beep(last_code)
	_cycle = create_tween()
	_cycle.tween_interval(duration)
	_cycle.tween_callback(_finish_post.bind(result==Post.Result.OK))
	boot_changed.emit()

func _finish_post(passed: bool) -> void:
	phase = Phase.READY if passed else Phase.RETRY
	if passed:
		bios = preload("res://scripts/bios.gd").new()
		add_child(bios)
	else:
		_audio.set_running(false)
		_cycle = create_tween()
		_cycle.tween_interval(1.6)
		_cycle.tween_callback(_restart)
	Power.refresh(_game().field.occupied)
	boot_changed.emit()

func _restart() -> void:
	# Leave the power request latched during the pause. A button press or
	# complete loss of input cancels the timer in sync_power().
	phase = Phase.OFF
	Power.refresh(_game().field.occupied)

func refresh_status() -> void:
	var running := Power.online(self) and phase!=Phase.RETRY
	var strip := get_node("FrontControls")
	strip.get_node("PowerLED").material_override.albedo_color = Power.AMBER if Power.live(self) else Power.OFF
	strip.get_node("RunLED").material_override.albedo_color = Power.GREEN if running else Power.OFF
	var link: bool = not get_meta("links",{}).is_empty()
	strip.get_node("LinkLED").material_override.albedo_color = Color("31cbff") if running and link else Power.OFF

func power_status() -> String:
	if not Power.live(self):
		return "Brak zasilania"
	match phase:
		Phase.TEST: return "Test POST"
		Phase.RETRY: return "Błąd POST • restart"
		Phase.READY:
			if bios:
				return "POST OK • [%s] BIOS" % bios.key_label
			return "POST OK • pracuje"
	return "Czuwanie"

func press_power() -> String:
	if not Power.live(self):
		return "Brak napięcia. Sprawdź zasilacz i przewód zasilający"
	if not get_meta("running") and not Post.can_start(self):
		return "Sprawdź płytę główną na stole serwisowym"
	if get_meta("running"): DomainScripts.stop(self)
	set_meta("running",not get_meta("running"))
	Power.refresh(_game().field.occupied)
	return ""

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
	# The front bezel handles pickup on the floor and sliding in a rack.
	_chassis_body = PartScript.new()
	_chassis_body.slot_id = "chassis"
	_chassis_body.server = self
	_chassis_body.chassis_only_when_loose = true
	_chassis_body.position = Vector3(0, height * 0.5 + R2_CENTER_Y, 0.319)
	add_child(_chassis_body)
	var ccol := CollisionShape3D.new()
	var cbs := BoxShape3D.new()
	cbs.size = Vector3(0.483, height, 0.012)
	ccol.shape = cbs
	_chassis_body.add_child(ccol)
	_all_parts.append(_chassis_body)


func _closed_lid_position() -> Vector3:
	return Vector3(0, 0.0015, 0.314)


func _build_lid() -> void:
	_lid_pivot = Node3D.new()
	_lid_pivot.name = "LidPivot"
	_lid_pivot.position = Vector3(0, height + R2_CENTER_Y, -0.3195)
	add_child(_lid_pivot)
	_lid_body = PartScript.new()
	_lid_body.slot_id = "lid"
	_lid_body.server = self
	_lid_body.position = _closed_lid_position()
	_lid_pivot.add_child(_lid_body)
	var model := ModelLib.make("lid_" + case_id)
	if model != null:
		model.position = Vector3(0, -0.0011, 0.3195) - _lid_body.position
		_lid_body.add_child(model)
	else:
		_box(_lid_body, Vector3(0.44, 0.003, 0.628), Vector3.ZERO, Color(0.24, 0.25, 0.28), 0.55, 0.45)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.46, 0.010, 0.64)
	col.shape = bs
	_lid_body.add_child(col)
	_all_parts.append(_lid_body)


func _mnt(p: Vector3) -> Vector3:
	return Vector3(p.x, p.y * deck_scale + R2_CENTER_Y, p.z)


func _define_slots() -> void:
	for i in 4:
		var pos := Vector3(-0.065 if i<2 else -0.043, -0.03+(0.025+(-0.006 if i%2==0 else 0.006))*deck_scale, -0.32)
		_add_slot("usb%d" % i,pos,Vector3(0,0,-0.012),Vector3(0.018,0.008*deck_scale,0.032),"usb")
	_add_slot("motherboard", _mnt(Vector3(-0.046, 0.01125, -0.12)), Vector3(0, 0.001, 0), Vector3(0.33, 0.003, 0.372), "motherboard")
	for cpu in CPU_COOLERS:
		var x := -0.131 if cpu == "cpu" else 0.039
		_add_slot(cpu, _mnt(Vector3(x, 0.017, -0.028)), Vector3(0, 0.002, 0), Vector3(0.080, 0.006, 0.085), "cpu")
		_add_slot(CPU_COOLERS[cpu], _mnt(Vector3(x, 0.02275, -0.028)), Vector3(0, 0.016, 0), Vector3(0.081, 0.033, 0.103), "cooler")
		for i in DIMM_OFFSETS.size():
			var index := i if cpu == "cpu" else i + 8
			_add_slot("ram%d" % index, _mnt(Vector3(x + DIMM_OFFSETS[i], 0.017, -0.028)), Vector3(0, 0.013, 0), Vector3(0.008, 0.027, 0.134), "ram")
	_add_slot("nic", _mnt(Vector3(-0.152, 0.04125, -0.242)), Vector3(0, 0.012, 0), Vector3(0.090, 0.025, 0.146), "nic")
	_add_slot("pcie", _mnt(Vector3(0.032, 0.04125, -0.220)), Vector3(0, 0.012, 0), Vector3(0.110, 0.037, 0.18), "pcie")
	_add_slot("nvme", _mnt(Vector3(-0.075, 0.018, -0.198)), Vector3(0, 0.002, 0), Vector3(0.023, 0.005, 0.080), "nvme")
	for i in M2_SLOTS.size():
		var pos := _mnt(Vector3(-0.007 + 0.026 * i, 0.04725, -0.207))
		_add_slot(M2_SLOTS[i], pos, Vector3(0, 0.002, 0), Vector3(0.024, 0.005, 0.080), "nvme")
	var spec: Dictionary = Hardware.CASES[case_id]
	for i in spec.psus:
		# Each stacked module has a separate strip for selection from above.
		var depth: float = 0.20 / spec.psus
		var strip: float = 0.1 - depth * (i + 0.5)
		var pos := Vector3(0.168, R2_CENTER_Y + 0.022 + 0.041 * i, -0.211)
		_add_slot("psu%d" % i, pos, Vector3(0, 0, strip), Vector3(0.086, 0.036, depth), "psu")
	# PCB centre at 115 mm, 55 mm pitch. The card extends to the left of the PCB.
	for i in spec.get("gpus", 0):
		var pos := Vector3(-0.165 + i * 0.055, R2_CENTER_Y + 0.115, -0.181)
		_add_slot("gpu%d" % i, pos, Vector3(-0.019, 0, 0), Vector3(0.044, 0.111, 0.262), "gpu")
	var fan_x := [-0.175, -0.105, -0.035, 0.035, 0.105, 0.175]
	for i in range(6):
		var pos := _mnt(Vector3(fan_x[i], 0.007, 0.107))
		if case_id == "server_gpu":
			# The G4 fan bank sits at the height of the vertical GPU cards.
			pos.y = R2_CENTER_Y + 0.078
		_add_slot("fan%d" % i, pos, Vector3(0, 0.032, 0.001), Vector3(0.068, 0.064, 0.064), "fan")
		if case_id == "server_gpu":
			# The six lower front intakes ship fitted, separate from the internal fan bank.
			var intake := "intake%d" % i
			_add_slot(intake, Vector3(fan_x[i], R2_CENTER_Y + 0.029, 0.282), Vector3(0, 0.032, 0.028), Vector3(0.068, 0.064, 0.018), "fan")
			_slots[intake].comp = "fan"
	# Number bays from the upper left, matching the front view. Only the handle is selectable.
	for i in spec.bays:
		var row: int = spec.units - 1 - int(i / 4)
		var pos := Vector3((i % 4 - 1.5) * 0.107, R2_CENTER_Y + 0.022 + 0.042 * row, 0.235)
		_add_slot("bay%d" % i, pos, Vector3(0, 0, 0.083), Vector3(0.104, 0.037, 0.014), "bay")


func is_deck_slot(id: String) -> bool:
	if id.begins_with("fan") and case_id == "server_gpu":
		return false
	return not (id.begins_with("psu") or id.begins_with("bay") or id.begins_with("intake") or id.begins_with("gpu") or id.begins_with("usb"))


func component_rotation(id: String) -> float:
	return PI * 0.5 if id.begins_with("gpu") else 0.0


func component_offset(id: String, type: String) -> Vector3:
	if id == "pcie" and Hardware.kind(type) == "nic":
		return Vector3(0, 0, -0.022)
	if id.begins_with("bay") and Hardware.kind(type) == "ssd":
		return Vector3(0, 0, -0.023)
	if id.begins_with("gpu") and Hardware.kind(type) == "gpu" and Hardware.PARTS[type].length_mm == 182:
		return Vector3(0, 0, -0.04)
	return Vector3.ZERO


func _add_slot(id: String, pos: Vector3, hit_off: Vector3, hit_size: Vector3, accept: String) -> void:
	if is_deck_slot(id):
		hit_off.y *= deck_scale
		hit_size.y *= deck_scale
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
	_slots[id] = {"visual": vr, "collision": col, "accept": accept, "comp": "", "pos": pos, "hit_off": hit_off, "hit_size": hit_size, "screw": 1.0, "paste": false}
	_all_parts.append(body)


func _rebuild_all() -> void:
	for id in _slots.keys():
		_rebuild_slot(id)


func _clear_visual(vr: Node3D) -> void:
	for c in vr.get_children():
		vr.remove_child(c)
		c.queue_free()


func needs_screws(id: String) -> bool:
	return id == "motherboard" or id.begins_with("cooler")


func missing_tool(id: String) -> bool:
	if not needs_screws(id) or not is_inside_tree():
		return false
	var g := _game()
	return g != null and not g.has_screwdriver


func screw_points(id: String) -> Array:
	if not needs_screws(id):
		return []
	var x := 0.156 if id == "motherboard" else 0.037
	var z := 0.175 if id == "motherboard" else 0.043
	var y := (0.002 if id == "motherboard" else 0.042) * deck_scale
	return [Vector3(-x, y, -z), Vector3(x, y, -z), Vector3(-x, y, z), Vector3(x, y, z)]


func _add_screw_heads(vr: Node3D, id: String, screw: float) -> void:
	var pts := screw_points(id)
	var n := int(round(clampf(screw, 0.0, 1.0) * 4.0))
	for i in range(mini(n, pts.size())):
		_cyl(vr, 0.004, 0.002, pts[i], Color(0.62, 0.63, 0.66), Vector3.ZERO, 10, 0.8, 0.3)


func _rebuild_slot(id: String) -> void:
	var s: Dictionary = _slots[id]
	var vr: Node3D = s.visual
	_clear_visual(vr)
	if id.begins_with("gpu"):
		# Empty slots expose only the numbered latch, so the deck remains accessible.
		if _occupied(id):
			var length_m: float = Hardware.PARTS[s.comp].length_mm * 0.001
			s.collision.position = s.hit_off + component_offset(id, s.comp)
			s.collision.shape.size = Vector3(s.hit_size.x, s.hit_size.y, length_m)
		else:
			s.collision.position = Vector3(-0.018, 0.052, 0.137)
			s.collision.shape.size = Vector3(0.050, 0.008, 0.014)
	if id == "pcie":
		# The adapter sits below its four independently clickable drives.
		var adapter: bool = s.comp == "nvme_card"
		s.collision.position = Vector3.ZERO if adapter else s.hit_off
		s.collision.shape.size = Vector3(0.108, 0.003 * deck_scale, 0.18) if adapter else s.hit_size
		for bay in M2_SLOTS:
			_slots[bay].collision.disabled = not adapter
	# Empty cooler hitboxes must not intercept clicks on a processor.
	if id.begins_with("cooler"):
		s.collision.disabled = not _occupied(id)
	if id.begins_with("bay"):
		_build_bay(vr, id, s.comp)
		return
	if s.comp != "":
		var component := make_component_visual(s.comp)
		if is_deck_slot(id):
			component.scale.y = deck_scale
		component.rotation.z = component_rotation(id)
		component.position = component_offset(id, s.comp)
		vr.add_child(component)
		if id=="motherboard" and case_id in Hardware.CASES:
			# The original mesh labels this position USB-C. Fit the actual
			# HDMI socket to the board so it also comes off with the board.
			var jack := Node3D.new()
			jack.name = "HDMI"
			vr.add_child(jack)
			jack.position = Vector3(0.091,R2_CENTER_Y+0.023*deck_scale,-0.325)-s.pos
			jack.rotation.y = PI
			jack.scale.y = deck_scale
			PcModel._box(jack,0,-4,0,36,30,3,Color("3c4859"))
			PcModel._tag(jack,"HDMI",0,-13,1.8,6,Color.WHITE,true)
			PcModel.hdmi_socket(jack)
		if needs_screws(id):
			_add_screw_heads(vr, id, float(s.get("screw", 1.0)))
		if id in CPU_COOLERS and bool(s.get("paste", false)):
			_box(vr, Vector3(0.016, 0.001, 0.022), Vector3(0, 0.006 * deck_scale, 0), Color(0.72, 0.72, 0.74), 0.1, 0.6)
		return
	_empty_visual(id, vr)


func _empty_visual(id: String, vr: Node3D) -> void:
	if id == "motherboard":
		# The GLB chassis includes the I/O plate. Blank it until the board is fitted.
		var blank := Node3D.new()
		blank.name = "BlankIO"
		vr.add_child(blank)
		blank.position = Vector3(0,R2_CENTER_Y+0.021*deck_scale,-0.325)-_slots[id].pos
		blank.rotation.y = PI
		blank.scale.y = deck_scale
		PcModel._box(blank,0,0,0,232,39,3,Color("263443"))
		PcModel._tag(blank,"I/O   •   BRAK PŁYTY GŁÓWNEJ",0,0,1.8,8,Color("c0cedf"),true)
		for sx in [-0.12, 0.12]:
			_box(vr, Vector3(0.010, 0.008, 0.34), Vector3(sx, 0.004, 0), Color(0.30, 0.31, 0.34), 0.6, 0.4)
		for px in [-0.08, 0.0, 0.08]:
			for pz in [-0.12, 0.12]:
				_cyl(vr, 0.004, 0.010, Vector3(px, 0.005, pz), Color(0.55, 0.56, 0.58), Vector3.ZERO, 10, 0.7, 0.35)
	elif id.begins_with("psu"):
		_box(vr, Vector3(0.084, 0.024, 0.004), Vector3(0, 0, -0.100), Color(0.03, 0.03, 0.04), 0.2, 0.6)
	elif id.begins_with("fan"):
		_cyl(vr, 0.019, 0.002, Vector3(0, 0.020, -0.008), Color(0.03, 0.03, 0.04), Vector3(90, 0, 0), 20, 0.3, 0.6)
		_cyl(vr, 0.006, 0.004, Vector3(0, 0.020, -0.006), Color(0.16, 0.16, 0.18), Vector3(90, 0, 0), 12, 0.4, 0.5)
		for cx in [-0.016, 0.016]:
			for cy in [0.004, 0.036]:
				_cyl(vr, 0.0025, 0.003, Vector3(cx, cy, -0.008), Color(0.30, 0.31, 0.34), Vector3(90, 0, 0), 8, 0.6, 0.4)


func _build_bay(vr: Node3D, id: String, part: String) -> void:
	var kind := Hardware.kind(part)
	var text := "%02d" % (id.to_int() + 1)
	var color := Color("bdcbd9")
	if part == "":
		var blank := ModelLib.make("blank")
		if blank:
			blank.position.z = 0.079
			vr.add_child(blank)
		text += "   WOLNA"
	else:
		var carrier: String = Hardware.CARRIERS.get(kind, part)
		vr.add_child(make_component_visual(carrier))
		color = Color("4aeddf") if carrier == "hdd_sled" else Color("ffc06c")
		if kind in Hardware.CARRIERS:
			var drive := make_component_visual(part)
			drive.position = component_offset(id, part)
			vr.add_child(drive)
			text += "  %s  %s" % [kind.to_upper(), Hardware.PARTS[part].capacity]
		else:
			text += "  SANKI HDD" if carrier == "hdd_sled" else "  ADAPTER SSD"
	var z := 0.084 if part == "" else 0.0875
	_box(vr, Vector3(0.077, 0.014, 0.001), Vector3(-0.009, 0, z), Color("101921"))
	var tag := Label3D.new()
	tag.text = text
	tag.font_size = 46
	tag.pixel_size = 0.00018
	tag.modulate = color
	tag.position = Vector3(-0.009, 0, z + 0.0007)
	vr.add_child(tag)


func _bay_accepts(current: String, part: String) -> bool:
	if current == "":
		return part in Hardware.CARRIERS.values()
	return current == Hardware.CARRIERS.get(Hardware.kind(part), "")


func bay_hint(id: String) -> String:
	var current: String = _slots[id].comp
	var hint := "Wyjmij dysk, aby zmienić mocowanie"
	match current:
		"":
			hint = "Włóż sanki HDD 3,5″ lub adapter SSD 2,5″"
		"hdd_sled":
			hint = "Włóż HDD 3,5″"
		"ssd_adapter":
			hint = "Włóż SSD 2,5″"
	return target_label(id) + "  ·  " + hint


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
	if needs_screws(id):
		return float(_slots[id].get("screw", 1.0)) >= 1.0
	return true


func lan_port_count() -> int:
	var total := 0
	for count in network_ports().values():
		total += count
	return total


func network_ports() -> Dictionary:
	var counts := {"RJ45": 1}
	for slot in ["nic", "pcie"]:
		var id: String = _slots[slot].comp
		if Hardware.kind(id) == "nic":
			var spec: Dictionary = Hardware.PARTS[id]
			counts[spec.connector] = counts.get(spec.connector, 0) + spec.ports
	return counts


func gpu_count() -> int:
	var count := 0
	for i in Hardware.CASES[case_id].get("gpus", 0):
		if _occupied("gpu%d" % i):
			count += 1
	return count


func gpu_blocks(id: String) -> bool:
	return case_id == "server_gpu" and (id in CPU_COOLERS or id.begins_with("cooler") or id.begins_with("ram")) and gpu_count() > 0


func _board_part(id: String) -> bool:
	return id.begins_with("usb") or id in CPU_COOLERS or id in ["nic", "pcie", "nvme"] or id.begins_with("gpu") or id.begins_with("ram")


func _cooler_brand(id: String) -> String:
	var cpu: String = CPU_COOLERS.find_key(id)
	return Hardware.part(_slots[cpu].comp).get("brand", "")


func _board() -> Dictionary:
	return Hardware.part(_slots.motherboard.comp)


func installed_total(field: String, kind := "") -> int:
	var total := 0
	if field == "gb" and kind == "":
		kind = "ram"
	for slot in _slots.values():
		var part: Dictionary = Hardware.part(slot.comp)
		if kind != "" and part.get("kind") != kind:
			continue
		total += int(part.get(field, 0))
	return total


func _dep_ok(id: String) -> bool:
	if id in M2_SLOTS:
		return _slots.pcie.comp == "nvme_card" and not _slots.pcie.get("faulty",false)
	if _board_part(id):
		return _secured("motherboard")
	if id.begins_with("cooler"):
		var cpu: String = CPU_COOLERS.find_key(id)
		return _occupied(cpu) and _slots[cpu].paste
	return true


func _dep_name(id: String) -> String:
	if id in M2_SLOTS:
		return label_of("nvme_card")
	if id.begins_with("cooler"):
		return "Pasta termoprzewodząca" if _occupied(CPU_COOLERS.find_key(id)) else "Procesor"
	return "Przykręcona płyta główna" if _occupied("motherboard") else "Płyta główna"


func _required(id: String) -> String:
	if id.begins_with("cooler"):
		return "Chłodzenie " + _cooler_brand(id)
	if id in CPU_COOLERS:
		return "CPU " + str(_board().get("socket", ""))
	if id.begins_with("ram"):
		return "RAM DDR%d" % _board().get("ddr", 0)
	if id == "motherboard":
		return "Płyta Velqiron lub Orvexa"
	if id == "nic":
		return "Karta sieciowa"
	if id == "pcie":
		return "Karta LAN lub NVMe" if case_id in ["server1", "server_gpu"] else "GPU 182 mm, karta LAN lub NVMe"
	if id.begins_with("gpu"):
		return "Karta graficzna"
	return str(_slots[id].accept).to_upper() if _slots[id].accept in ["nvme", "psu"] else label_of(_slots[id].accept)


func _accepts(slot_id: String, t: String) -> bool:
	if slot_id.begins_with("usb"):
		return t in ["flash","wifi_usb"]
	if not Hardware.PARTS.has(t):
		return false
	var part: Dictionary = Hardware.PARTS[t]
	if slot_id.begins_with("cooler"):
		return part.kind == "cooler" and part.brand == _cooler_brand(slot_id)
	if slot_id in CPU_COOLERS:
		return part.kind == "cpu" and part.socket == _board().get("socket") and part.ddr == _board().get("ddr")
	if slot_id.begins_with("ram"):
		return part.kind == "ram" and part.ddr == _board().get("ddr")
	if slot_id == "pcie":
		return part.kind in ["nic", "nvme_card"] or (part.kind == "gpu" and part.length_mm == 182 and case_id not in ["server1", "server_gpu"])
	return part.kind == _slots[slot_id].accept


func candidate_slots(t: String) -> Array:
	var out: Array = []
	var kind := Hardware.kind(t)
	if case_id == "server_gpu" and kind in ["cpu", "ram", "cooler", "paste"] and gpu_count() > 0:
		return out
	if kind == "gpu" and case_id == "server_gpu" and loose_part_hint() != "":
		return out
	for id in _slots:
		if id.begins_with("bay"):
			if _bay_accepts(_slots[id].comp, t):
				out.append(id)
			continue
		if t == "paste":
			if id in CPU_COOLERS and _occupied(id) and not _slots[id].paste and not _occupied(CPU_COOLERS[id]):
				out.append(id)
			continue
		if _accepts(id, t) and not _occupied(id) and _dep_ok(id):
			out.append(id)
	return out


func find_install_slot(t: String) -> String:
	var cands := candidate_slots(t)
	return str(cands[0]) if not cands.is_empty() else ""


func install_block_reason(t: String) -> String:
	if t in Hardware.PC.PARTS or t in Hardware.Kit.DEVICES:
		return "Ta część jest przeznaczona do komputera PC"
	var kind := Hardware.kind(t)
	if case_id == "server_gpu" and kind in ["cpu", "ram", "cooler", "paste"] and gpu_count() > 0:
		return GPU_HINT
	if kind in ["paste", "cooler"]:
		if not _occupied("cpu") and not _occupied("cpu2"):
			return "Najpierw zamontuj procesor"
		if t == "paste":
			return "Pasta jest już nałożona"
		if Hardware.PARTS[t].brand != _board().brand:
			return "Ten procesor wymaga chłodzenia %s" % _board().brand
		for cpu in CPU_COOLERS:
			if _occupied(cpu) and _slots[cpu].paste and not _occupied(CPU_COOLERS[cpu]):
				return ""
		if not candidate_slots("paste").is_empty():
			return "Najpierw nałóż pastę termoprzewodzącą na CPU"
	if kind in Hardware.CARRIERS:
		return "Najpierw włóż do zatoki %s" % label_of(Hardware.CARRIERS[kind]).to_lower()
	if t in Hardware.CARRIERS.values():
		return "Brak wolnej zatoki 3,5″"
	if kind in ["cpu", "ram", "nic", "gpu", "nvme_card", "nvme"]:
		if not _occupied("motherboard"):
			return "Najpierw zamontuj płytę główną"
		if not _secured("motherboard"):
			return "Najpierw przykręć płytę główną"
		if kind == "cpu" and not _accepts("cpu", t):
			return "Niezgodna podstawka %s. Płyta wymaga %s." % [Hardware.PARTS[t].socket, _board().socket]
		if kind == "ram" and not _accepts("ram0", t):
			return "Płyta wymaga DDR%d. Wybrano DDR%d." % [_board().ddr, Hardware.PARTS[t].ddr]
		if kind == "gpu":
			if case_id == "server1":
				return "Obudowa 1U nie mieści pełnowymiarowej karty GPU"
			if case_id != "server_gpu" and Hardware.PARTS[t].length_mm > 182:
				return "Karta 262 mm wymaga obudowy G4 GPU"
			if case_id == "server_gpu":
				if loose_part_hint() != "":
					return "Przed montażem GPU przykręć chłodzenie CPU"
				return "Wszystkie miejsca GPU są zajęte"
		if kind in ["nic", "gpu", "nvme_card"] and _occupied("pcie"):
			return "Gniazdo PCIe jest zajęte przez %s" % label_of(_slots.pcie.comp)
		if kind == "nvme" and _occupied("nvme") and _slots.pcie.comp != "nvme_card":
			return "Gniazdo M.2 jest zajęte. Zamontuj kartę PCIe 4× NVMe."
	return "Brak wolnego gniazda: %s" % label_of(t)


func install_into(slot_id: String, t: String, media := {}) -> bool:
	if missing_tool(slot_id) or t == "paste" or not candidate_slots(t).has(slot_id):
		return false
	var s: Dictionary = _slots[slot_id]
	s.erase("faulty")
	if media.get("part_failed",false): s.faulty = true
	s.erase("usage")
	if media.has("part_usage"): s.usage = media.part_usage
	s.comp = t
	if t=="flash" or Post.is_disk(self,slot_id):
		s.medium = media
	s.unscrewing = false
	s.screw = 0.0 if needs_screws(slot_id) else 1.0
	if slot_id in CPU_COOLERS:
		s.paste = false
	_rebuild_slot(slot_id)
	return true


func take_out(slot_id: String) -> String:
	ejected_media = {}
	if not _slots.has(slot_id) or missing_tool(slot_id):
		return ""
	var s: Dictionary = _slots[slot_id]
	if s.comp == "":
		return ""
	if needs_screws(slot_id) and float(s.get("screw", 1.0)) > 0.0:
		return ""
	if _removal_blocker(slot_id) != "":
		return ""
	var t: String = s.comp
	ejected_media = s.get("medium",{})
	if s.get("faulty",false): ejected_media.part_failed = true
	if s.has("usage"):
		ejected_media.part_usage = s.usage
		s.erase("usage")
	s.erase("medium")
	if slot_id=="motherboard":
		bios_settings.clear()
		post_history.clear()
	s.erase("faulty")
	# Removing a drive leaves its reusable carrier installed.
	s.comp = Hardware.CARRIERS.get(Hardware.kind(t), "") if slot_id.begins_with("bay") else ""
	s.screw = 1.0
	if slot_id in CPU_COOLERS:
		s.paste = false
	_rebuild_slot(slot_id)
	if desktop and slot_id.begins_with("usb"):
		desktop.system.tick(0.0)
		desktop._sync_view()
	return t


func apply_paste(slot_id: String = "cpu") -> bool:
	if not candidate_slots("paste").has(slot_id):
		return false
	_slots[slot_id].paste = true
	_rebuild_slot(slot_id)
	return true


func set_slot_screw(slot_id: String, v: float) -> bool:
	if not needs_screws(slot_id) or not _slots.has(slot_id) or missing_tool(slot_id) or gpu_blocks(slot_id):
		return false
	var s: Dictionary = _slots[slot_id]
	var prev_n := int(round(float(s.get("screw", 1.0)) * 4.0))
	s.screw = clampf(v, 0.0, 1.0)
	if s.screw >= 1.0:
		s.unscrewing = false
	var new_n := int(round(float(s.screw) * 4.0))
	if new_n != prev_n or float(s.screw) >= 1.0 or float(s.screw) <= 0.0:
		_rebuild_slot(slot_id)
	return float(s.screw) >= 1.0


func _removal_blocker(id: String) -> String:
	if gpu_blocks(id):
		return "wszystkie karty graficzne z G4"
	if id == "motherboard":
		for slot in _slots:
			if _board_part(slot) and _occupied(slot):
				return label_of(_slots[slot].comp)
	elif id == "pcie":
		for bay in M2_SLOTS:
			if _occupied(bay):
				return "Dysk NVMe z karty (M.2 %d)" % (M2_SLOTS.find(bay) + 1)
	elif id in CPU_COOLERS and _occupied(CPU_COOLERS[id]):
		return "Chłodzenie CPU"
	return ""


func target_label(id: String) -> String:
	if _slots.has(id) and _slots[id].get("faulty",false): return "USZKODZONY • "+label_of(_slots[id].comp)
	return _target_name(id)

func _target_name(id: String) -> String:
	if id.begins_with("usb"):
		return "USB-A tył %d" % (id.to_int()+1)
	if id in CPU_COOLERS or id.begins_with("cooler"):
		return "CPU 2" if id.ends_with("2") else "CPU 1"
	if id == "motherboard":
		return "Płyta główna"
	if id == "nvme":
		return "M.2 na płycie"
	for prefix in ["fan", "psu"]:
		if id.begins_with(prefix):
			return "%s %d" % [_slot_label(id), id.to_int() + 1]
	return _slot_label(id)


func _slot_label(id: String) -> String:
	if id in M2_SLOTS:
		return "M.2 %d na karcie" % (M2_SLOTS.find(id) + 1)
	if id.begins_with("ram"):
		return "RAM %d" % (id.to_int() + 1)
	if id.begins_with("fan"):
		return "Wentylator"
	if id.begins_with("bay"):
		return "Zatoka %02d" % (id.to_int() + 1)
	if id.begins_with("intake"):
		return "Wentylator przedni %02d" % (id.to_int() + 1)
	if id.begins_with("psu"):
		return "PSU"
	if id in CPU_COOLERS or id.begins_with("cooler"):
		return target_label(id)
	if id == "nic":
		return "Karta sieciowa"
	if id == "pcie":
		return "PCIe"
	if id.begins_with("gpu"):
		return "GPU %d" % (1 + id.to_int())
	if id == "motherboard":
		return "płyty głównej"
	return label_of(id)


func is_lid_open() -> bool:
	return _lid_open or _lid_detached


func loose_part_hint() -> String:
	for id in _slots:
		if needs_screws(id) and _occupied(id) and not _secured(id):
			var part := label_of(_slots[id].comp)
			if id.begins_with("cooler"):
				part += " 2" if id == "cooler2" else " 1"
			return "Dokręć śruby przed zamknięciem pokrywy — %s" % part
	return ""


func set_lid(open_it: bool) -> bool:
	if open_it and not _on_service_bench():
		return false
	if not open_it and loose_part_hint() != "":
		return false
	if open_it == _lid_open:
		return true
	if _lid_detached:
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
	if not _on_service_bench() or _lid_body == null or _lid_pivot == null or _lid_detached:
		return false
	if _lid_tween != null and _lid_tween.is_valid():
		_lid_tween.kill()
	var bench_node := get_parent()
	if bench_node == null or not (bench_node is Node3D):
		return false
	var bench3d := bench_node as Node3D
	# miejsce obok serwera na stole (w lokalnym ukladzie stolu, +X)
	var srv_local: Vector3 = bench3d.to_local(global_position)
	var target_local := Vector3(srv_local.x + 0.79, 0.005, srv_local.z)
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
	if loose_part_hint() != "":
		return false
	if _lid_body == null or _lid_pivot == null or not _lid_detached:
		return false
	if _lid_tween != null and _lid_tween.is_valid():
		_lid_tween.kill()
	if _lid_body.get_parent() != _lid_pivot:
		var old_parent = _lid_body.get_parent()
		if old_parent != null:
			old_parent.remove_child(_lid_body)
		_lid_pivot.add_child(_lid_body)
	_lid_body.position = _closed_lid_position()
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
	return sc != null and str(sc.resource_path).ends_with("service_bench.gd") and p.get("placed_server") == self


func part_prompt(part: Node) -> String:
	var id: String = part.slot_id
	var g = _game()
	var held := _held_type()
	if Hardware.kind(held) == "cooler" and id in CPU_COOLERS:
		id = CPU_COOLERS[id]
	if not _on_service_bench():
		if _loose_context:
			return "[E] Weź " + label_of(case_id) + " na stół roboczy" if held == "" else "Odłóż trzymane (Q), aby wziąć serwer"
		if get_parent().has_method("server_prompt"):
			return get_parent().server_prompt(self)
		return BENCH_HINT
	if id == "lid":
		if g == null or not bool(g.get("service_active")):
			return "[E] Serwisuj serwer   |   [R] Zabierz serwer"
		if _lid_detached:
			return "Pokrywa zdjęta — leży obok serwera"
		return "[E] Zamknij pokrywę serwera" if _lid_open else "[E] Otwórz pokrywę serwera"
	if id == "chassis":
		return ""
	if not is_lid_open():
		return "Otwórz pokrywę serwera"
	if gpu_blocks(id):
		return GPU_HINT
	if missing_tool(id) and (_occupied(id) or _accepts(id, held)):
		return TOOL_HINT
	var s: Dictionary = _slots[id]
	if id.begins_with("bay"):
		if held != "" and _bay_accepts(s.comp, held):
			return "[E] %s  ·  %s" % [target_label(id), label_of(held)]
		if held == "" and s.comp != "":
			return "[E] Wyjmij " + label_of(s.comp)
		return bay_hint(id)
	if held == "paste":
		if id in CPU_COOLERS and _occupied(id):
			if _occupied(CPU_COOLERS[id]):
				return "Chłodzenie jest już zamontowane"
			if bool(s.get("paste", false)):
				return "Pasta już nałożona"
			return "[E] Nałóż pastę termoprzewodzącą"
		return "Pasta służy tylko na procesor"
	if s.comp != "":
		var blocker := _removal_blocker(id)
		if blocker != "":
			return "Najpierw wyjmij: %s" % blocker
		var lbl: String = label_of(s.comp)
		if needs_screws(id):
			if held != "":
				return "Odłóż trzymane (Q), aby obsługiwać śruby: %s" % lbl
			var sc := float(s.get("screw", 1.0))
			if sc < 1.0 and not s.get("unscrewing", false):
				return "[E] Przykręć: %s (%d%%)" % [lbl, int(round(sc * 100.0))]
			return "[E] Odkręć: %s" % lbl
		return "[E] Wyjmij: %s" % lbl if held == "" else "Odłóż trzymane (Q), aby wyjąć: %s" % lbl
	if not _dep_ok(id):
		return "Puste gniazdo %s — najpierw zamontuj: %s" % [_slot_label(id), _dep_name(id)]
	if _accepts(id, held):
		return "[E] Zainstaluj: %s" % _label_of(held)
	if held != "":
		return "W ręku: %s — potrzebny: %s" % [_label_of(held), _required(id)]
	return "Puste gniazdo %s (potrzebny: %s)" % [_slot_label(id), _required(id)]


func _label_of(t: String) -> String:
	return Hardware.label_of(t)


func part_interact(part: Node, _actor: Node) -> void:
	var g = _game()
	var id: String = part.slot_id
	var held := _held_type()
	if Hardware.kind(held) == "cooler" and id in CPU_COOLERS:
		id = CPU_COOLERS[id]
	if not _on_service_bench():
		if not _loose_context:
			if g != null:
				g._message(BENCH_HINT)
			return
		id = "chassis"
	if id == "lid":
		if g == null or not bool(g.get("service_active")):
			if g != null and g.has_method("enter_service_mode"):
				g.enter_service_mode(self)
			return
		if _lid_open and loose_part_hint() != "":
			if g != null:
				g._message(loose_part_hint())
			return
		if not toggle_lid():
			if g != null:
				g._message("Pokrywa leży na stole roboczym")
			return
		if g != null:
			g._message("Otwarto pokrywę serwera" if _lid_open else "Zamknięto pokrywę serwera")
		return
	if id == "chassis":
		if get_meta("wired",0)>0:
			g._message("Najpierw odepnij przewody [T]")
			return
		if g == null or not _loose_context:
			return
		if held != "":
			g._message("Najpierw odłóż trzymane (Q)")
			return
		if loose_part_hint() != "":
			g._message(loose_part_hint())
			return
		if _lid_open:
			set_lid(false)
		visible = false
		var scene_root := get_tree().current_scene
		if scene_root != null and get_parent() != scene_root:
			reparent(scene_root, false)
		position = Vector3(0, -5, 0)
		rotation = Vector3.ZERO
		set_interactive(false)
		set_loose_context(false)
		g.held_device = case_id
		g._held_server_node = self
		g._update_held()
		g._message("W ręku — " + label_of(case_id))
		return
	if not is_lid_open():
		if g != null:
			g._message("Otwórz pokrywę serwera")
		return
	if gpu_blocks(id):
		g._message(GPU_HINT)
		return
	if missing_tool(id) and (_occupied(id) or _accepts(id, held)):
		g._message(TOOL_HINT)
		return
	var s: Dictionary = _slots[id]
	if held == "paste":
		if id not in CPU_COOLERS:
			g._message("Pastę termoprzewodzącą nakłada się tylko na procesor")
			return
		if apply_paste(id):
			_clear_hand()
			g._message("Nałożono pastę termoprzewodzącą na CPU")
		else:
			g._message(install_block_reason("paste"))
		return
	if id.begins_with("bay"):
		if held == "" and _occupied(id):
			_give_to_hand(take_out(id))
		elif held != "" and install_into(id, held, g.held_media):
			_clear_hand()
			g._message("Zamontowano %s  ·  %s" % [label_of(held), target_label(id)])
		else:
			g._message(bay_hint(id))
		return
	if s.comp != "":
		var blocker := _removal_blocker(id)
		if blocker != "":
			g._message("Najpierw wyjmij: %s" % blocker)
			return
		if held != "":
			g._message("Najpierw odłóż trzymane (Q)")
			return
		if needs_screws(id):
			var cur := float(s.get("screw", 1.0))
			var lbl2: String = label_of(s.comp)
			if cur >= 1.0 or s.get("unscrewing", false):
				s.unscrewing = true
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
		_give_to_hand(take_out(id))
		return
	if not _dep_ok(id):
		g._message("Najpierw zamontuj: %s" % _dep_name(id))
		return
	if not _accepts(id, held):
		if held == "":
			g._message("Puste gniazdo — potrzebny: %s" % _required(id))
		else:
			g._message("W ręku: %s — potrzebny: %s" % [_label_of(held), _required(id)])
		return
	var t2: String = held
	if not install_into(id, t2, g.held_media):
		g._message(install_block_reason(t2))
		return
	_clear_hand()
	if needs_screws(id):
		g._message("Położono %s — przykręć śruby ([E] na komponencie)" % label_of(t2))
	else:
		g._message("Zainstalowano: %s" % label_of(t2))


func _give_to_hand(t: String) -> void:
	var g = _game()
	if g == null:
		return
	g.held_device = t
	g.held_media = ejected_media
	g._update_held()
	g._message("Wyjęto: %s" % label_of(t))


func _clear_hand() -> void:
	var g = _game()
	if g == null:
		return
	g.held_device = ""
	g._update_held()
