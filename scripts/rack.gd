extends StaticBody3D

signal interacted(rack)

const DeviceFactory := preload("res://scripts/device_factory.gd")
const DoorScript := preload("res://scripts/door.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")
const SidePanelScript := preload("res://scripts/side_panel.gd")

const Hardware := DeviceFactory.Hardware
const W := 0.6
const D := 0.9
const H := 2.2
const SLOT_COUNT := 42
const SLOT_H := 0.04445
const SLOT_BASE := 0.14
const DEVICE_Z := 0.1

var slots: Array = []
var rack_name := "RACK"
var _door: Node = null
var rail_slots := {}
var last_rail_slot := -1
var last_device: Node3D = null
var last_slot := -1
var last_type := ""
var sliding := false
var _slide_tween: Tween
var _mats := {}
var wheels_unlocked := false
var _wheel_tween: Tween
var _home_z := 0.0
var _brake_meshes: Array[MeshInstance3D] = []
var _side_skin := {}

func _ready() -> void:
	slots.resize(SLOT_COUNT)
	for i in range(SLOT_COUNT):
		slots[i] = null
	_home_z = position.z
	_build_cabinet()
	_build_label()

func _build_cabinet() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(W, H, D)
	col.shape = bs
	col.position.y = H * 0.5
	add_child(col)

	var dark := Color(0.07, 0.07, 0.08)
	var metal := Color(0.14, 0.15, 0.17)

	# heavy-duty swivel casters with visible forks and brake pedals
	for fx in [-0.235, 0.235]:
		for fz in [-0.395, 0.395]:
			var plate := _part(Vector3(0.085, 0.020, 0.070), Vector3(fx, 0.093, fz), Color(0.24, 0.25, 0.28))
			plate.material_override = _rmat(Color(0.24, 0.25, 0.28))
			_part(Vector3(0.030, 0.052, 0.030), Vector3(fx, 0.070, fz), Color(0.30, 0.31, 0.34))
			for fork_x in [-0.030, 0.030]:
				_part(Vector3(0.012, 0.075, 0.060), Vector3(fx + fork_x, 0.043, fz), Color(0.34, 0.35, 0.38))
			var wheel := MeshInstance3D.new()
			var wc := CylinderMesh.new()
			wc.top_radius = 0.058
			wc.bottom_radius = 0.058
			wc.height = 0.040
			wc.radial_segments = 20
			wheel.mesh = wc
			wheel.rotation.z = deg_to_rad(90.0)
			wheel.position = Vector3(fx, 0.058, fz)
			wheel.material_override = _rmat(Color(0.030, 0.030, 0.035))
			add_child(wheel)
			var tread := MeshInstance3D.new()
			var tc := CylinderMesh.new()
			tc.top_radius = 0.058
			tc.bottom_radius = 0.058
			tc.height = 0.012
			tc.radial_segments = 20
			tread.mesh = tc
			tread.rotation.z = deg_to_rad(90.0)
			tread.position = Vector3(fx, 0.058, fz)
			tread.material_override = _rmat(Color(0.11, 0.11, 0.12))
			add_child(tread)
			var hub := MeshInstance3D.new()
			var hc := CylinderMesh.new()
			hc.top_radius = 0.022
			hc.bottom_radius = 0.022
			hc.height = 0.044
			hc.radial_segments = 14
			hub.mesh = hc
			hub.rotation.z = deg_to_rad(90.0)
			hub.position = Vector3(fx, 0.058, fz)
			hub.material_override = _rmat(Color(0.52, 0.53, 0.56))
			add_child(hub)
			var brake := _part(Vector3(0.024, 0.016, 0.075), Vector3(fx + (0.046 if fx > 0 else -0.046), 0.088, fz), Color(0.58, 0.12, 0.10))
			_brake_meshes.append(brake)
			var pedal := _part(Vector3(0.016, 0.010, 0.055), Vector3(fx + (0.046 if fx > 0 else -0.046), 0.070, fz + 0.045), Color(0.62, 0.14, 0.11))
			_brake_meshes.append(pedal)
	# plinth + top
	_part(Vector3(W, 0.05, D), Vector3(0, 0.10, 0), dark)
	_part(Vector3(W, 0.06, D), Vector3(0, H - 0.03, 0), metal)
	# deep front door frame: the door sits ~15 cm ahead of the front uprights
	var frame_z0 := D * 0.5
	var frame_z1 := D * 0.5 + 0.15
	var frame_zc := (frame_z0 + frame_z1) * 0.5
	var frame_d := frame_z1 - frame_z0
	for sx in [-1.0, 1.0]:
		_part(Vector3(0.04, H, frame_d), Vector3(sx * (W * 0.5 - 0.02), H * 0.5, frame_zc), metal)
	_part(Vector3(W, 0.06, frame_d), Vector3(0, H - 0.03, frame_zc), metal)
	_part(Vector3(W, 0.05, frame_d), Vector3(0, 0.10, frame_zc), dark)
	# back + inner back liner (structural, stays)
	_part(Vector3(W - 0.02, H - 0.1, 0.02), Vector3(0, H * 0.5, -D * 0.5 + 0.01), Color(0.06, 0.06, 0.07))
	_part(Vector3(W - 0.08, H - 0.16, 0.02), Vector3(0, H * 0.5, -D * 0.5 + 0.015), Color(0.11, 0.12, 0.14))
	# vertical corner posts (frame) so the rack keeps its shape when a side is open
	for sx in [-1.0, 1.0]:
		for dz in [-1.0, 1.0]:
			_part(Vector3(0.022, H, 0.022), Vector3(sx * (W * 0.5 - 0.011), H * 0.5, dz * (D * 0.5 - 0.011)), metal)
	# the side skin is part of the removable panel -> hidden while the panel is off
	# (so taking the panel off reveals the open interior instead of a bare wall)
	_side_skin = {}
	for sx in [-1.0, 1.0]:
		var wall := _part(Vector3(0.02, H, D), Vector3(sx * (W * 0.5 - 0.01), H * 0.5, 0), metal)
		var liner := _part(Vector3(0.014, H - 0.2, D - 0.12), Vector3(sx * (W * 0.5 - 0.03), H * 0.5, 0.0), Color(0.10, 0.11, 0.13))
		_side_skin[sx] = [wall, liner]

	# front mounting rails
	for sx in [-0.24, 0.24]:
		_part(Vector3(0.035, H - 0.14, 0.03), Vector3(sx, H * 0.5, D * 0.5 - 0.02), Color(0.21, 0.21, 0.23))
	# U tick marks on the rails (every 2U)
	var tick_z := D * 0.5 - 0.038
	var tick_xf: Array[Transform3D] = []
	for i in range(0, SLOT_COUNT, 2):
		var y := SLOT_BASE + SLOT_H * (i + 0.5)
		tick_xf.append(Transform3D(Basis(), Vector3(-0.24, y, tick_z)))
		tick_xf.append(Transform3D(Basis(), Vector3(0.24, y, tick_z)))
	_mm(Vector3(0.02, 0.008, 0.012), tick_xf, Color(0.5, 0.5, 0.52))

	# cage-nut mounting points, aligned with the ear screws (slot centre +/-0.016):
	# an installed ear plate fully covers its pair, empty slots show the holes
	var cage_xf: Array[Transform3D] = []
	var hole_xf: Array[Transform3D] = []
	for sx in [-0.24, 0.24]:
		for i in range(SLOT_COUNT):
			var cy := SLOT_BASE + SLOT_H * (i + 0.5)
			for dy in [-0.016, 0.016]:
				cage_xf.append(Transform3D(Basis(), Vector3(sx, cy + dy, D * 0.5 - 0.003)))
				hole_xf.append(Transform3D(Basis(), Vector3(sx, cy + dy, D * 0.5 - 0.0005)))
	_mm(Vector3(0.019, 0.020, 0.004), cage_xf, Color(0.30, 0.31, 0.34))
	_mm(Vector3(0.008, 0.007, 0.007), hole_xf, Color(0.035, 0.035, 0.045))

	# rear mounting frame - the same stelaz as at the front, mirrored at the back:
	# uprights, U tick marks and cage-nut strips/holes on the accessible inner face.
	for sx in [-0.24, 0.24]:
		_part(Vector3(0.035, H - 0.14, 0.03), Vector3(sx, H * 0.5, -D * 0.5 + 0.02), Color(0.21, 0.21, 0.23))
	var rtick_xf: Array[Transform3D] = []
	for i in range(0, SLOT_COUNT, 2):
		var ry := SLOT_BASE + SLOT_H * (i + 0.5)
		rtick_xf.append(Transform3D(Basis(), Vector3(-0.24, ry, -D * 0.5 + 0.038)))
		rtick_xf.append(Transform3D(Basis(), Vector3(0.24, ry, -D * 0.5 + 0.038)))
	_mm(Vector3(0.02, 0.008, 0.012), rtick_xf, Color(0.5, 0.5, 0.52))
	var rcage_xf: Array[Transform3D] = []
	var rhole_xf: Array[Transform3D] = []
	for sx in [-0.24, 0.24]:
		for i in range(SLOT_COUNT):
			var rcy := SLOT_BASE + SLOT_H * (i + 0.5)
			for dy in [-0.016, 0.016]:
				rcage_xf.append(Transform3D(Basis(), Vector3(sx, rcy + dy, -D * 0.5 + 0.037)))
				rhole_xf.append(Transform3D(Basis(), Vector3(sx, rcy + dy, -D * 0.5 + 0.0405)))
	_mm(Vector3(0.019, 0.020, 0.004), rcage_xf, Color(0.30, 0.31, 0.34))
	_mm(Vector3(0.008, 0.007, 0.007), rhole_xf, Color(0.035, 0.035, 0.045))

	# top ventilation grille
	var grille_xf: Array[Transform3D] = []
	for i in range(6):
		grille_xf.append(Transform3D(Basis(), Vector3(0, H - 0.14 - i * 0.022, D * 0.5 - 0.02)))
	_mm(Vector3(0.4, 0.012, 0.012), grille_xf, Color(0.03, 0.03, 0.04))


	# front glass door
	var door = DoorScript.new()
	door.width = W - 0.05
	door.height = H - 0.12
	door.thickness = 0.018
	door.closed_deg = 0.0
	door.open_deg = -88.0
	door.is_glass = true
	door.position = Vector3(-W * 0.5 + 0.03, 0.06, D * 0.5 + 0.16)
	add_child(door)
	_door = door

	# power LED strip on top front
	var led := MeshInstance3D.new()
	var lb := BoxMesh.new()
	lb.size = Vector3(W - 0.12, 0.02, 0.02)
	led.mesh = lb
	led.position = Vector3(0, H - 0.075, D * 0.5 - 0.01)
	var lmat := StandardMaterial3D.new()
	lmat.albedo_color = Color(0.2, 0.8, 0.4)
	lmat.emission_enabled = true
	lmat.emission = Color(0.2, 1.0, 0.5)
	lmat.emission_energy_multiplier = 2.5
	led.material_override = lmat
	add_child(led)

	var glow := OmniLight3D.new()
	glow.position = Vector3(0, H - 0.2, D * 0.5 + 0.25)
	glow.light_color = Color(0.3, 1.0, 0.5)
	glow.light_energy = 0.35
	glow.omni_range = 1.6
	add_child(glow)

	var inner := OmniLight3D.new()
	inner.position = Vector3(0, H - 0.4, 0.1)
	inner.light_color = Color(0.72, 0.82, 0.98)
	inner.light_energy = 0.75
	inner.omni_range = 2.3
	inner.shadow_enabled = false
	add_child(inner)

	var ilmat := StandardMaterial3D.new()
	ilmat.albedo_color = Color(0.85, 0.92, 1.0)
	ilmat.emission_enabled = true
	ilmat.emission = Color(0.7, 0.85, 1.0)
	ilmat.emission_energy_multiplier = 0.7
	for lx in [-W * 0.5 + 0.032, W * 0.5 - 0.032]:
		var ilamp := MeshInstance3D.new()
		var ib := BoxMesh.new()
		ib.size = Vector3(0.012, H - 0.8, 0.012)
		ilamp.mesh = ib
		ilamp.position = Vector3(lx, H * 0.5, 0.27)
		ilamp.material_override = ilmat
		add_child(ilamp)

	# removable lockable side panels
	for sx in [-1.0, 1.0]:
		var panel = SidePanelScript.new()
		panel.side = sx
		panel.position = Vector3(sx * (W * 0.5 + 0.014), H * 0.5, 0.0)
		panel.rack_side_parts = _side_skin[sx]
		add_child(panel)

func _build_label() -> void:
	var lb := Label3D.new()
	lb.text = rack_name
	lb.font_size = 56
	lb.pixel_size = 0.0022
	lb.position = Vector3(0, H + 0.05, D * 0.5)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = Color(0.85, 1.0, 0.9)
	add_child(lb)

func _part(size: Vector3, pos: Vector3, color: Color) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	m.material_override = _rmat(color)
	if maxf(size.x, maxf(size.y, size.z)) < 0.18:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)
	return m

func _rmat(color: Color) -> StandardMaterial3D:
	var key := color.to_html(false)
	if _mats.has(key):
		return _mats[key]
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.35
	mat.roughness = 0.55
	_mats[key] = mat
	return mat

func _mm(size: Vector3, xforms: Array[Transform3D], color: Color) -> void:
	var b := BoxMesh.new()
	b.size = size
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = b
	mm.instance_count = xforms.size()
	for i in xforms.size():
		mm.set_instance_transform(i, xforms[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = _rmat(color)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func toggle_wheels() -> void:
	wheels_unlocked = not wheels_unlocked
	if _wheel_tween and _wheel_tween.is_valid():
		_wheel_tween.kill()
	var target_z := _home_z + 1.60 if wheels_unlocked else _home_z
	_wheel_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_wheel_tween.tween_property(self, "position:z", target_z, 0.9)
	var brake_col := Color(0.30, 0.72, 0.35) if wheels_unlocked else Color(0.58, 0.12, 0.10)
	for b in _brake_meshes:
		if is_instance_valid(b):
			b.material_override = _rmat(brake_col)
	var g := get_tree().get_first_node_in_group("game")
	if g and g.has_method("_message"):
		g._message("Kółka odblokowane - szafa odsunięta od ściany" if wheels_unlocked else "Kółka zablokowane - szafa wróciła pod ścianę")

func is_door_open() -> bool:
	return _door != null and _door.is_open

func toggle_door() -> void:
	if _door:
		_door.interact(null)

func slot_count() -> int:
	return SLOT_COUNT

func free_slots() -> int:
	var n := 0
	for s in slots:
		if s == null:
			n += 1
	return n

func slot_y(i: int) -> float:
	return SLOT_BASE + SLOT_H * (i + 0.5)

func is_slot_free(i: int) -> bool:
	return i >= 0 and i < SLOT_COUNT and slots[i] == null

func first_free_from_top() -> int:
	for i in range(SLOT_COUNT - 1, -1, -1):
		if slots[i] == null:
			return i
	return -1

func first_free_no_rails() -> int:
	# slota z szynami nie wolno zajmowac urzadzeniem na uszach (router/switch/patch)
	for i in range(SLOT_COUNT - 1, -1, -1):
		if slots[i] == null and not rail_slots.has(i):
			return i
	return -1

func _type_label(t: String) -> String:
	match t:
		"switch":
			return "Switch 24-port"
		"patch":
			return "Panel krosowy"
		"router":
			return "Router"
	return Hardware.label_of(t)

func has_rails(slot: int) -> bool:
	return rail_slots.has(slot)

func fits(type: String, slot: int) -> bool:
	var span := Hardware.units(type)
	for i in range(slot, slot + span):
		if not is_slot_free(i) or (rail_slots.has(i) and (i != slot or type not in Hardware.CASES)):
			return false
	return true

func device_y(type: String, slot: int) -> float:
	# The server origin sits 30 mm above its base. Rails mark the bottom U.
	return SLOT_BASE + SLOT_H * slot + 0.030 if type in Hardware.CASES else slot_y(slot)

func first_install_slot() -> int:
	# Suggest a position with headroom for the largest available chassis.
	for span in [4, 3, 2, 1]:
		for i in range(SLOT_COUNT - span, -1, -1):
			var clear := true
			for j in range(i, i + span):
				if not is_slot_free(j) or rail_slots.has(j):
					clear = false
					break
			if clear:
				return i
	return -1

func best_rail_slot(type := "server") -> int:
	for i in range(SLOT_COUNT - 1, -1, -1):
		if rail_slots.has(i) and fits(type, i):
			return i
	return -1

func free_rail_count(type := "server") -> int:
	var n := 0
	for i in rail_slots:
		if fits(type, i):
			n += 1
	return n

func install_rails(slot: int) -> bool:
	if slot < 0 or slot >= SLOT_COUNT or slots[slot] != null or rail_slots.has(slot):
		return false
	var rails: Node3D = RailsFactory.make()
	rails.position = Vector3(0.0, slot_y(slot), 0.02)
	add_child(rails)
	rail_slots[slot] = rails
	last_rail_slot = slot
	RailsFactory.add_screws(rails)
	print("[ITOps] rack ", rack_name, ": szyny na U", slot + 1)
	return true

func has_any_rails() -> bool:
	return not rail_slots.is_empty()

func remove_rails(slot: int) -> bool:
	if not rail_slots.has(slot) or not is_slot_free(slot):
		return false
	var r = rail_slots[slot]
	rail_slots.erase(slot)
	if is_instance_valid(r):
		r.queue_free()
	if last_rail_slot == slot:
		last_rail_slot = -1
	var g := get_tree().get_first_node_in_group("game")
	if g != null:
		g._message("Zdjęto szyny montażowe z U%d" % (slot + 1))
	print("[ITOps] rack ", rack_name, ": zdjeto szyny z U", slot + 1)
	return true

func register_device(dev: Node3D, type: String, slot: int) -> void:
	if dev == null or not fits(type, slot):
		return
	if dev.get_parent() != self:
		dev.reparent(self)
	var z := DEVICE_Z if type in Hardware.CASES else D * 0.5 - 0.30
	dev.position = Vector3(0, device_y(type, slot), z)
	dev.set_meta("device_type", type)
	if dev.has_method("set_interactive"):
		dev.set_interactive(true)
	if dev.has_method("set_loose_context"):
		dev.set_loose_context(false)
	for i in range(slot, slot + Hardware.units(type)):
		slots[i] = dev
	last_device = dev
	last_slot = slot
	last_type = type
	sliding = false
	if type in Hardware.CASES:
		_attach_slide_rails(dev)
	print("[ITOps] rack ", rack_name, ": ", type, " w U", slot + 1)

func _attach_slide_rails(dev: Node3D) -> void:
	if dev.has_node("SlideRails"):
		return
	var rails := Node3D.new()
	rails.name = "SlideRails"
	rails.position.y = SLOT_H * 0.5 - 0.030
	dev.add_child(rails)
	# Keep the moving rails behind the front ears and against the case sides.
	var length := 0.58
	var metal := StandardMaterial3D.new()
	metal.albedo_color = Color(0.62, 0.64, 0.68)
	metal.metallic = 0.85
	metal.roughness = 0.3
	var accent := StandardMaterial3D.new()
	accent.albedo_color = Color(0.15, 0.38, 0.72)
	accent.metallic = 0.5
	accent.roughness = 0.35
	for sx in [-1.0, 1.0]:
		var rail := MeshInstance3D.new()
		var rb := BoxMesh.new()
		rb.size = Vector3(0.016, 0.030, length)
		rail.mesh = rb
		rail.position = Vector3(sx * 0.228, 0.0, 0.0)
		rail.material_override = metal
		rails.add_child(rail)
		var tip := MeshInstance3D.new()
		var tb := BoxMesh.new()
		tb.size = Vector3(0.020, 0.034, 0.035)
		tip.mesh = tb
		tip.position = Vector3(sx * 0.228, 0.0, length * 0.5)
		tip.material_override = accent
		rails.add_child(tip)
		var tab := MeshInstance3D.new()
		var ab := BoxMesh.new()
		ab.size = Vector3(0.026, 0.043, 0.060)
		tab.mesh = ab
		tab.position = Vector3(sx * 0.228, 0.0, length * 0.5 - 0.05)
		tab.material_override = accent
		rails.add_child(tab)

func install_device(type: String, slot: int) -> Node3D:
	if type in DeviceFactory.COMPONENT_TYPES:
		return null
	if not fits(type, slot):
		return null
	if type not in Hardware.CASES and rail_slots.has(slot):
		# slot jest zajety przez szyny serwera - router/switch/patch tam nie wejdzie
		return null
	if type in Hardware.CASES and not rail_slots.has(slot):
		install_rails(slot)
	var dev: Node3D = DeviceFactory.make(type)
	add_child(dev)
	register_device(dev, type, slot)
	return dev

func mount(type: String) -> bool:
	var slot := -1
	if type in Hardware.CASES:
		slot = best_rail_slot(type)
		if slot < 0:
			for i in range(SLOT_COUNT - Hardware.units(type), -1, -1):
				if fits(type, i):
					slot = i
					break
	else:
		slot = first_free_no_rails()
	if slot < 0:
		return false
	return install_device(type, slot) != null

func remove_item(_actor: Node = null) -> bool:
	var g := get_tree().get_first_node_in_group("game")
	if g != null and g.has_method("request_remove"):
		return g.request_remove(self)
	return remove_item_direct() != ""

func detach_device() -> Node3D:
	if not is_instance_valid(last_device):
		return null
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	var dev := last_device
	for i in slots.size():
		if slots[i] == dev:
			slots[i] = null
	var rails := dev.get_node_or_null("SlideRails")
	if rails:
		dev.remove_child(rails)
		rails.queue_free()
	last_device = null
	last_slot = -1
	last_type = ""
	# Restore access to the previous device after removing the last one.
	for i in slots.size():
		if is_instance_valid(slots[i]):
			last_device = slots[i]
			last_type = last_device.get_meta("device_type")
			last_slot = i
			break
	sliding = false
	refresh_door_block()
	return dev

func remove_item_direct() -> String:
	var type := last_type
	var dev := detach_device()
	if dev == null:
		return ""
	dev.queue_free()
	var game := get_tree().get_first_node_in_group("game")
	if game:
		game._message("Zdjęto %s z %s" % [_type_label(type), rack_name])
	return type

func _last_server_lid_open() -> bool:
	if last_type not in Hardware.CASES or last_device == null or not is_instance_valid(last_device):
		return false
	return last_device.has_method("is_lid_open") and last_device.is_lid_open()

func refresh_door_block() -> void:
	if _door == null:
		return
	var lid_block := _last_server_lid_open()
	_door.close_blocked = sliding or lid_block
	_door.close_blocked_text = "Zamknij pokrywę i wsuń serwer do szafy, aby zamknąć drzwi" if lid_block else "Wsuń urządzenie do szafy, aby zamknąć drzwi"

func toggle_slide() -> String:
	if last_device == null or not is_instance_valid(last_device):
		return ""
	if sliding and _last_server_lid_open():
		var g := get_tree().get_first_node_in_group("game")
		if g != null:
			g._message("Zamknij pokrywę serwera, aby wsunąć go do szafy")
		return ""
	if _slide_tween and _slide_tween.is_valid():
		_slide_tween.kill()
	var target_z := DEVICE_Z
	var state := "in"
	if not sliding:
		target_z = DEVICE_Z + 0.62
		state = "out"
	sliding = state == "out"
	refresh_door_block()
	_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_slide_tween.tween_property(last_device, "position:z", target_z, 0.45)
	return state

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	var held: bool = g != null and g.held_device != ""
	if held and g.held_device == "side_panel":
		return "[E] Przykręć panel boczny do %s" % rack_name
	if held and g.held_device in DeviceFactory.COMPONENT_TYPES:
		return "Komponent montuje się w serwerze, nie bezpośrednio w szafie"
	if _door and not _door.is_open:
		if held:
			return "[E] Otworz drzwi %s, aby zamontowac" % rack_name
		return "[E] Otworz drzwi %s  |  [F] kółka" % rack_name
	if held:
		if g != null and g.held_device == "rails":
			if not g.has_screwdriver:
				return "[E] Potrzebny srubokret do przykrecenia szyn"
			if first_install_slot() < 0:
				return "%s - brak miejsca na szyny" % rack_name
			return "[E] Przykreć szyny montażowe w %s" % rack_name
		if g.held_device in Hardware.CASES:
			if best_rail_slot(g.held_device) < 0:
				return "Potrzebne szyny i %dU wolnego miejsca od poziomu szyn" % Hardware.units(g.held_device)
			return "[E] Zamontuj %s na szynach (%d wolne)" % [g.device_label(g.held_device), free_rail_count(g.held_device)]
		if not g.has_screwdriver:
			return "[E] Potrzebny srubokret do przykrecenia uszu"
		if first_free_no_rails() < 0:
			return "%s - brak wolnego miejsca (sloty z szynami są tylko dla serwera)" % rack_name
		return "[E] Zamontuj %s na uszach" % g.device_label(g.held_device)
	if last_device != null and is_instance_valid(last_device):
		if last_type not in Hardware.CASES:
			return "[R] Odkręć i zdejmij %s z %s" % [_type_label(last_type), rack_name]
		if sliding and _last_server_lid_open():
			return "[E] Zamknij pokrywę serwera (%s)" % rack_name
		if sliding:
			return "[E] Wsuń %s do %s  |  [R] Zdejmij" % [_type_label(last_type), rack_name]
		return "[E] Wysuń %s z %s po szynach" % [_type_label(last_type), rack_name]
	if has_any_rails():
		return "[R] Odkręć i zdejmij szyny montażowe z %s" % rack_name
	if _door:
		return "[E] Zamknij drzwi %s | wolne sloty: %d/%d  |  [F] kółka" % [rack_name, free_slots(), SLOT_COUNT]
	return "%s - wolne sloty: %d/%d  |  [F] kółka" % [rack_name, free_slots(), SLOT_COUNT]

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g != null and g.held_device == "side_panel":
		if g.has_method("install_held_side_panel"):
			g.install_held_side_panel(self)
		return
	if _door and not _door.is_open:
		_door.interact(null)
		return
	if g == null:
		return
	if g.held_device != "":
		interacted.emit(self)
		return
	if last_device != null and is_instance_valid(last_device):
		if last_type not in Hardware.CASES:
			g._message("Urzadzenie na uszach - nacisnij [R], aby je zdjac")
			return
		if sliding and _last_server_lid_open():
			if last_device.has_method("set_lid") and not last_device.set_lid(false):
				g._message(last_device.loose_part_hint())
				return
			g._message("Zamknięto pokrywę serwera")
			return
		var state := toggle_slide()
		if state == "out":
			g._message("Wysunieto %s po szynach" % _type_label(last_type))
		elif state == "in":
			g._message("Wsunieto %s do szafy" % _type_label(last_type))
		return
	if _door:
		_door.interact(null)
		return
	interacted.emit(self)
