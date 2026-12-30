extends StaticBody3D
const Appliance := preload("res://scripts/appliance.gd")

signal interacted(rack)

const DeviceFactory := preload("res://scripts/device_factory.gd")
const DoorScript := preload("res://scripts/door.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")
const SidePanelScript := preload("res://scripts/side_panel.gd")

const Hardware := DeviceFactory.Hardware
const W := 0.6
const SLOT_H := RailsFactory.U_HEIGHT
const SHALLOW_HINT := "Za mała głębokość szafy. Użyj szafy 9U lub większej."

# Height, collision and U positions are derived from the same unscaled 19-inch grid.
var units := 42
var wall_mounted := false
var slot_base: float:
	get: return 0.055 if wall_mounted else 0.14
var height: float:
	get: return slot_base + units * SLOT_H + (0.09 if wall_mounted else 0.13)
var depth: float:
	get: return (0.44 if units <= 6 else 0.76) if wall_mounted else RailsFactory.FULL_DEPTH
var front_z: float:
	get: return depth * 0.5
var network_only: bool:
	get: return depth < 0.70
var accent: Color:
	get:
		if wall_mounted:
			return Color("ffae51") if network_only else Color("69c6ff")
		return Color("46dcc4") if units >= 36 else Color("a6abff")


func device_z(type: String) -> float:
	if type in Hardware.PC.RACK: return front_z-0.195
	return front_z - (0.294 if Hardware.on_rails(type) else Hardware.NETWORK[type].mm.z * 0.0005)


var slots: Array = []
var rack_name := "RACK"
var _door: Node = null
var rail_slots := {}
var last_rail_slot := -1
var last_device: Node3D = null
var last_slot := -1
var last_type := ""
var sliding := false
var extended_server: Node3D
var _slide_tween: Tween
var open_kvm: Node3D
var _kvm_tween: Tween
var _mats := {}
var wheels_unlocked := false
var _wheel_tween: Tween
var _home_z := 0.0
var home := Vector3.ZERO
var rear_panel: StaticBody3D
var service_extended := false
var travel: float:
	get: return 1.68 if wall_mounted else 1.86
var _wall_frame: Node3D
var _arms: Array[MeshInstance3D] = []
var _brake_meshes: Array[MeshInstance3D] = []
var _side_skin := {}
var _uprights := {}
var _unit_labels := {}

func _ready() -> void:
	slots.resize(units)
	for i in range(units):
		slots[i] = null
	_home_z = position.z
	home = position
	_build_cabinet()
	_build_label()

func _build_cabinet() -> void:
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(W, height, depth)
	col.shape = bs
	col.position.y = height * 0.5
	add_child(col)

	var dark := Color(0.07, 0.07, 0.08)
	var metal := Color(0.14, 0.15, 0.17)

	if wall_mounted:
		# Wall rails and anchor tabs stay attached to the wall, behind the enclosure.
		_wall_frame = Node3D.new()
		add_child(_wall_frame)
		for y in [0.038, height - 0.038]:
			_part(Vector3(W + 0.085, 0.054, 0.025), Vector3(0, y, -front_z - 0.012), metal).reparent(_wall_frame, false)
			for sx in [-1, 1]:
				_part(Vector3(0.018, 0.018, 0.010), Vector3(sx * 0.32, y, -front_z + 0.005), Color("97a4b1")).reparent(_wall_frame, false)
				if y < height/2:
					continue
				var arm := _part(Vector3(0.026,0.036,1), Vector3(sx*0.283,y,-front_z), Color("718699"))
				_arms.append(arm)
		_set_extension(0.0)
	else:
		_build_casters()
	var base_y := 0.0 if wall_mounted else 0.075
	var body_h := height - base_y
	var centre := base_y + body_h * 0.5
	var recess := 0.08 if wall_mounted else 0.115
	var body_d := depth + recess
	var mid_z := recess * 0.5
	_part(Vector3(W, 0.05, body_d), Vector3(0, base_y + 0.025, mid_z), dark)
	_part(Vector3(W, 0.062, body_d), Vector3(0, height - 0.031, mid_z), metal)
	for sx in [-1.0, 1.0]:
		var x: float = sx * (W * 0.5 - 0.016)
		_part(Vector3(0.032, body_h, recess), Vector3(x, centre, front_z + mid_z), metal)
		_part(Vector3(0.032, body_h, 0.025), Vector3(x, centre, -front_z + 0.013), metal)
		var skin := _part(Vector3(0.018, body_h, depth), Vector3(sx * 0.291, centre, 0), metal)
		_side_skin[sx] = [skin]
		var panel = SidePanelScript.new()
		panel.side = sx
		panel.panel_height = body_h - 0.085
		panel.panel_depth = depth - 0.08
		panel.position = Vector3(sx * 0.314, centre, 0.0)
		panel.rack_side_parts = _side_skin[sx]
		add_child(panel)

	rear_panel = SidePanelScript.new()
	rear_panel.name = "RearPanel"
	rear_panel.rear = true
	rear_panel.panel_height = body_h - 0.116
	rear_panel.panel_depth = W - 0.068
	rear_panel.position = Vector3(0, centre - 0.006, -front_z)
	rear_panel.rotation.y = PI / 2
	add_child(rear_panel)

	_build_uprights(front_z, "Front")
	if not network_only:
		_build_uprights(-front_z + 2.0 * RailsFactory.RAIL_OFFSET, "Rear")
	var door = DoorScript.new()
	door.width = W - 0.046
	door.height = body_h - 0.112
	door.thickness = 0.014
	door.is_rack = true
	door.open_deg = -94.0
	door.is_glass = true
	door.position = Vector3(-door.width * 0.5, base_y + 0.05, front_z + recess + 0.009)
	add_child(door)
	_door = door

	# Vented roof, status bar and recessed interior lighting.
	var vents: Array[Transform3D] = []
	for i in 14:
		vents.append(Transform3D(Basis(), Vector3(0, height + 0.0004, (i - 6.5) * depth * 0.045)))
	_mm(Vector3(0.37, 0.001, depth * 0.021), vents, dark)
	_part(Vector3(0.55, 0.046, 0.004), Vector3(0, height - 0.031, front_z + recess), Color("111923"))
	for i in 4:
		_part(Vector3(0.009, 0.010, 0.004), Vector3(0.19 + i * 0.017, height - 0.031, front_z + recess + 0.003), accent if i < 2 else Color("344459"))
	var inner := OmniLight3D.new()
	inner.position = Vector3(0, centre, front_z + 0.14)
	inner.light_color = Color("c4e3ff")
	inner.light_energy = 0.38
	inner.omni_range = minf(1.7, body_h + 0.35)
	add_child(inner)
	var strip := StandardMaterial3D.new()
	strip.albedo_color = accent
	strip.emission_enabled = true
	strip.emission = accent
	strip.emission_energy_multiplier = 0.48
	for sx in [-1, 1]:
		var lamp := _part(Vector3(0.005, units * SLOT_H, 0.007), Vector3(sx * 0.265, slot_base + units * SLOT_H * 0.5, front_z + 0.008), accent)
		lamp.material_override = strip


func _build_uprights(z: float, face: String) -> void:
	var cages: Array[Transform3D] = []
	var holes: Array[Transform3D] = []
	var ticks: Array[Transform3D] = []
	var span := units * SLOT_H
	for x in [-RailsFactory.EAR_X, RailsFactory.EAR_X]:
		_part(Vector3(0.039, span, 0.018), Vector3(x, slot_base + span * 0.5, z - 0.012), Color("414d5c"))
		for i in units:
			var cy := slot_y(i)
			for dy in [-RailsFactory.SCREW_DY, RailsFactory.SCREW_DY]:
				cages.append(Transform3D(Basis(), Vector3(x, cy + dy, z - 0.002)))
				holes.append(Transform3D(Basis(), Vector3(x, cy + dy, z - 0.0005)))
			ticks.append(Transform3D(Basis(), Vector3(x + signf(x) * 0.013, cy - SLOT_H * 0.5, z - 0.0026)))
			if face == "Front" and (units <= 12 or i == 0 or (i + 1) % 3 == 0):
				var tag := Label3D.new()
				tag.text = "%02d" % (i + 1)
				tag.font_size = 34
				tag.pixel_size = 0.00036
				tag.position = Vector3(x, cy, z - 0.0024)
				tag.modulate = Color("ccdeee")
				if not _unit_labels.has(i):
					_unit_labels[i] = []
				_unit_labels[i].append(tag)
				add_child(tag)
	var rims := _mm(Vector3(0.014, 0.010, 0.003), cages, Color("8995a2"))
	var bores := _mm(Vector3(0.008, 0.008, 0.001), holes, Color("090e15"))
	bores.name = face + "MountHoles"
	rims.name = face + "MountRims"
	_uprights[face] = {"bores": bores.multimesh, "rims": rims.multimesh, "holes": holes, "cages": cages}
	_mm(Vector3(0.009, 0.001, 0.001), ticks, accent)


# Draw only the holes that are still exposed. Keep the original transforms
# so removal restores exactly the same squares and rims on both posts.
func refresh_mounts(preview_slot := -1, preview_type := "") -> void:
	for face in _uprights:
		var front: bool = face == "Front"
		var marks: Dictionary = _uprights[face]
		var count := 0
		for i in units:
			var covered: bool = rail_slots.has(i) or (front and slots[i] != null and not slots[i].has_meta("on_shelf"))
			if preview_slot >= 0 and (front or preview_type == "rails"):
				covered = covered or (i >= preview_slot and i < preview_slot + Hardware.units(preview_type))
			if front:
				for label in _unit_labels.get(i, []):
					label.visible = not covered
			if covered:
				continue
			for side in 2:
				for dy in 2:
					var src := 2 * (side * units + i) + dy
					marks.bores.set_instance_transform(count, marks.holes[src])
					marks.rims.set_instance_transform(count, marks.cages[src])
					count += 1
		marks.bores.visible_instance_count = count
		marks.rims.visible_instance_count = count


func _build_casters() -> void:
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
func _build_label() -> void:
	var lb := Label3D.new()
	lb.text = "%s   /   %02dU   ·   %s" % [rack_name, units, "LAN" if network_only else "19″"]
	lb.font_size = 44
	lb.pixel_size = 0.00063
	lb.position = Vector3(-0.049, height - 0.031, front_z + (0.08 if wall_mounted else 0.115) + 0.004)
	lb.modulate = accent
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

func _mm(size: Vector3, xforms: Array[Transform3D], color: Color) -> MultiMeshInstance3D:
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
	return mmi

func _set_extension(distance: float) -> void:
	position = home + basis.z*distance
	_wall_frame.position.z = -distance
	for arm in _arms:
		arm.position.z = -front_z - distance * 0.5
		arm.scale.z = distance + 0.01

# The player ray hits the cabinet collision box before the recessed ports.
# Continue that ray to the actual connector plane, including oblique views.
func _at_rear() -> bool:
	var g := get_tree().get_first_node_in_group("game")
	return rear_panel.removed and g and g.player and g.player.ray.get_collider() == self and to_local(g.player.ray.global_position).z < -front_z

func _rear_ports() -> Node:
	var g := get_tree().get_first_node_in_group("game")
	if g.held_device != "":
		return null
	var ray: RayCast3D = g.player.ray
	var previous: Node3D
	for device in slots:
		if not is_instance_valid(device) or device == previous:
			continue
		previous = device
		if not Hardware.is_kvm(device.get_meta("device_type")):
			continue
		var ports: Node3D = device.get_node("Chassis/Ports")
		var start := ports.to_local(ray.global_position)
		var end := ports.to_local(ray.to_global(ray.target_position))
		var point = Plane(Vector3.BACK,0).intersects_segment(start,end)
		if point != null and ports.hit(point):
			return ports
	return null

func secondary_action() -> void:
	if _at_rear():
		var ports := _rear_ports()
		if ports:
			ports.patch(ports.VGA)
	else:
		toggle_wheels()

func toggle_wheels() -> void:
	if is_instance_valid(open_kvm) or is_instance_valid(extended_server):
		return
	if _wheel_tween and _wheel_tween.is_running():
		return
	var game := get_tree().get_first_node_in_group("game")
	if game and game.player:
		var pos := to_local(game.player.global_position)
		var extended := service_extended or wheels_unlocked
		if absf(pos.x) < 0.64 and ((pos.z < -front_z and extended) or (not extended and pos.z < front_z + travel + 0.48)):
			game._message("Stań z boku lub cofnij się poza tor szafy")
			return
		var motion := global_basis.z*travel*(-1.0 if extended else 1.0)
		if game.field and not game.field.can_move(self,motion):
			game._message("Przewód jest za krótki, żeby przesunąć szafę. Odepnij go [T]")
			return
		if not extended:
			for other in game._racks:
				if other.wall_mounted != wall_mounted and is_equal_approx(other.position.x,position.x) and (other.service_extended or other.wheels_unlocked):
					game._message("Najpierw dosuń szafę naprzeciwko")
					return
	if wall_mounted:
		service_extended = not service_extended
		_wheel_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		_wheel_tween.tween_method(_set_extension, position.distance_to(home), travel if service_extended else 0.0, 0.9)
		return
	wheels_unlocked = not wheels_unlocked
	if _wheel_tween and _wheel_tween.is_valid():
		_wheel_tween.kill()
	var target_z := _home_z + travel if wheels_unlocked else _home_z
	_wheel_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_wheel_tween.tween_property(self, "position:z", target_z, 0.9)
	var brake_col := Color(0.30, 0.72, 0.35) if wheels_unlocked else Color(0.58, 0.12, 0.10)
	for b in _brake_meshes:
		if is_instance_valid(b):
			b.material_override = _rmat(brake_col)
	if game and game.has_method("_message"):
		game._message("Kółka odblokowane - szafa odsunięta od ściany" if wheels_unlocked else "Kółka zablokowane - szafa wróciła pod ścianę")

func is_door_open() -> bool:
	return _door != null and _door.is_open

func toggle_door() -> void:
	if _door:
		_door.interact(null)

func slot_count() -> int:
	return units

func free_slots() -> int:
	var n := 0
	for s in slots:
		if s == null:
			n += 1
	return n

func slot_y(i: int) -> float:
	return slot_base + SLOT_H * (i + 0.5)

func is_slot_free(i: int) -> bool:
	return i >= 0 and i < units and slots[i] == null

func first_free_from_top() -> int:
	for i in range(units - 1, -1, -1):
		if slots[i] == null:
			return i
	return -1

func first_free_no_rails(type := "switch") -> int:
	for i in range(units - Hardware.units(type), -1, -1):
		if fits(type, i):
			return i
	return -1

func too_deep(type: String) -> bool:
	if type in Hardware.NETWORK:
		return Hardware.NETWORK[type].mm.z + 40 > depth * 1000
	return network_only and (Hardware.on_rails(type) or type == "rails")

func _type_label(t: String) -> String:
	return Hardware.label_of(t)

func has_rails(slot: int) -> bool:
	return rail_slots.has(slot)

# The extended LCD pivots 35 mm above the base and spans 258 mm.
# Other equipment behind the extended lid can still occupy the space above it.
func last_kvm_u() -> int:
	return units - ceili((0.035 + 0.258 + 0.002) / SLOT_H) + 1

func fits(type: String, slot: int) -> bool:
	if Hardware.is_kvm(type) and slot + 1 > last_kvm_u():
		return false
	if (not Hardware.on_rails(type) and type not in Hardware.NETWORK) or too_deep(type):
		return false
	var span := Hardware.units(type)
	for i in range(slot, slot + span):
		if not is_slot_free(i) or (rail_slots.has(i) and (i != slot or not Hardware.on_rails(type))):
			return false
	return true

func device_y(type: String, slot: int) -> float:
	# The server origin sits 30 mm above its base. Rails mark the bottom U.
	return slot_base + SLOT_H * slot + 0.030 if Hardware.on_rails(type) else slot_y(slot)

func first_install_slot() -> int:
	if network_only:
		return -1
	# Suggest a position with headroom for the largest available chassis.
	for span in [5, 4, 3, 2, 1]:
		for i in range(units - span, -1, -1):
			var clear := true
			for j in range(i, i + span):
				if not is_slot_free(j) or rail_slots.has(j):
					clear = false
					break
			if clear:
				return i
	return -1

func best_rail_slot(type := "server") -> int:
	for i in range(units - 1, -1, -1):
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
	if network_only or slot < 0 or slot >= units or slots[slot] != null or rail_slots.has(slot):
		return false
	var rails: Node3D = RailsFactory.make(depth)
	rails.position = Vector3(0.0, slot_y(slot), RailsFactory.RAIL_OFFSET)
	add_child(rails)
	rail_slots[slot] = rails
	last_rail_slot = slot
	RailsFactory.add_screws(rails)
	refresh_mounts()
	print("[ITOps] rack ", rack_name, ": szyny na U", slot + 1)
	return true

func has_any_rails() -> bool:
	return not rail_slots.is_empty()

func remove_rails(slot: int) -> bool:
	if not rail_slots.has(slot) or not is_slot_free(slot):
		return false
	var r = rail_slots[slot]
	rail_slots.erase(slot)
	refresh_mounts()
	if is_instance_valid(r):
		r.queue_free()
	if last_rail_slot == slot:
		last_rail_slot = -1 if rail_slots.is_empty() else rail_slots.keys().back()
	var g := get_tree().get_first_node_in_group("game")
	if g != null:
		g._message("Zdjęto szyny montażowe z U%d" % (slot + 1))
	print("[ITOps] rack ", rack_name, ": zdjeto szyny z U", slot + 1)
	return true

# A load sits on a real shelf. Its extra height reserves only the U above it.
var shelf_loads := {}

func aimed_slot() -> int:
	var g := get_tree().get_first_node_in_group("game")
	if not g or not g.player:
		return -1
	var hit: Node = g.player.ray.get_collider()
	if hit!=self:
		if hit and hit.get("server") and hit.server.get_parent()==self:
			return slots.find(hit.server)
		return -1
	var p := to_local(g.player.ray.get_collision_point())
	var i := floori((p.y-slot_base)/SLOT_H)
	return i if i >= 0 and i < units else -1

func action_slot() -> int:
	var i := aimed_slot()
	if i>=0:
		return i
	# Non-player calls (scene setup and diagnostics) do not always have a ray.
	var g := get_tree().get_first_node_in_group("game")
	if g and g.player and g.player.ray.get_collider()==self:
		return -1
	return last_slot if is_instance_valid(last_device) else last_rail_slot

func shelf_at(i: int) -> int:
	if i < 0 or i >= units or not is_instance_valid(slots[i]):
		return -1
	if slots[i].get_meta("device_type") == "rack_shelf":
		return i
	return slots[i].get_meta("on_shelf",-1)

func load_at(i: int) -> Node3D:
	return shelf_loads.get(shelf_at(i))

func shelf_error(type: String, i: int) -> String:
	if shelf_at(i) != i or i < 0:
		return "Najpierw zamontuj półkę S300 i wyceluj w nią"
	if shelf_loads.has(i):
		return "Półka jest zajęta"
	if not Hardware.shelf_candidate(type):
		return "Tego urządzenia nie można postawić na półce"
	var size: Vector3 = Hardware.NETWORK[type].mm
	if size.z > Hardware.NETWORK.rack_shelf.mm.z:
		return "Obudowa jest głębsza niż 300 mm. Użyj uszu montażowych"
	var span := Hardware.units(type) + (0 if Hardware.needs_tray(type) else 1)
	for u in range(i+1,i+span):
		if not is_slot_free(u) or has_rails(u):
			return "Potrzebne wolne miejsce nad półką (%dU)" % (span-1)
	return ""

func place_on_shelf(type: String, i: int) -> Node3D:
	if shelf_error(type,i) != "":
		return null
	var size: Vector3 = Hardware.NETWORK[type].mm * 0.001
	var raised := not Hardware.needs_tray(type)
	var base := SLOT_H if raised else 0.005
	var load_unit := DeviceFactory.make(type)
	add_child(load_unit)
	load_unit.set_meta("device_type",type)
	load_unit.set_meta("on_shelf",i)
	load_unit.position = Vector3(0,slot_base+i*SLOT_H+base+size.y/2,front_z-size.z/2-0.007)
	shelf_loads[i] = load_unit
	for u in range(i+1,i+Hardware.units(type)+(1 if raised else 0)):
		slots[u] = load_unit
	return load_unit

func take_load(i: int) -> String:
	var device: Node3D = shelf_loads.get(i)
	if not device or device.get_meta("wired",0)>0:
		return ""
	for u in units:
		if slots[u] == device:
			slots[u] = null
	shelf_loads.erase(i)
	device.queue_free()
	return device.get_meta("device_type")

func register_device(dev: Node3D, type: String, slot: int) -> void:
	if dev == null or Hardware.needs_tray(type) or not fits(type, slot):
		return
	if dev.get_parent() != self:
		dev.reparent(self)
	dev.position = Vector3(0, device_y(type, slot), device_z(type))
	if not Hardware.on_rails(type):
		RailsFactory.add_screws(dev)
	dev.set_meta("device_type", type)
	if dev.has_method("set_interactive"):
		dev.set_interactive(true)
	if dev.has_method("set_loose_context"):
		dev.set_loose_context(false)
	for i in range(slot, slot + Hardware.units(type)):
		slots[i] = dev
	refresh_mounts()
	last_device = dev
	last_slot = slot
	last_type = type
	if Hardware.on_rails(type):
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
	var length := 0.39 if dev.case_id in Hardware.PC.RACK else 0.58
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
	if Hardware.needs_tray(type):
		return place_on_shelf(type,slot)
	if Hardware.is_part(type):
		return null
	if not fits(type, slot):
		return null
	if not Hardware.on_rails(type) and rail_slots.has(slot):
		# slot jest zajety przez szyny serwera - router/switch/patch tam nie wejdzie
		return null
	if Hardware.on_rails(type) and not rail_slots.has(slot):
		install_rails(slot)
	var dev: Node3D = DeviceFactory.make(type, true)
	add_child(dev)
	register_device(dev, type, slot)
	return dev

func mount(type: String) -> bool:
	var slot := -1
	if Hardware.on_rails(type):
		slot = best_rail_slot(type)
		if slot < 0:
			for i in range(units - Hardware.units(type), -1, -1):
				if fits(type, i):
					slot = i
					break
	else:
		slot = first_free_no_rails(type)
	if slot < 0:
		return false
	return install_device(type, slot) != null

func remove_item(_actor: Node = null, target_slot := -2) -> bool:
	var game := get_tree().get_first_node_in_group("game")
	if target_slot==-2:
		target_slot = aimed_slot()
	var i := shelf_at(target_slot)
	if game and game.held_device == "" and is_door_open() and not _at_rear() and shelf_loads.has(i):
		var state := Appliance.snapshot(shelf_loads[i])
		game.held_device = take_load(i)
		if game.held_device == "":
			game._message("Najpierw odepnij przewody [T]")
			return false
		game.held_media = state
		game._update_held()
		return true
	if _at_rear():
		var ports := _rear_ports()
		if ports:
			ports.patch(ports.USB)
		return ports != null
	var g := get_tree().get_first_node_in_group("game")
	if g != null and g.has_method("request_remove"):
		return g.request_remove(self,target_slot)
	return remove_item_direct() != ""

func detach_device(dev: Node3D = last_device) -> Node3D:
	if is_instance_valid(open_kvm) or not is_instance_valid(dev):
		return null
	var slot := slots.find(dev)
	if slot<0 or dev.has_meta("on_shelf") or shelf_loads.has(slot) or dev.get_meta("wired",0)>0:
		return null
	if dev==extended_server:
		if _slide_tween and _slide_tween.is_valid():
			_slide_tween.kill()
		extended_server = null
		sliding = false
	if Hardware.on_rails(dev.get_meta("device_type")):
		for unit in slots:
			if is_instance_valid(unit) and Hardware.is_kvm(unit.get_meta("device_type")):
				unit.get_node("Chassis/Ports").disconnect_host(dev)
	for i in slots.size():
		if slots[i] == dev:
			slots[i] = null
	refresh_mounts()
	var rails := dev.get_node_or_null("SlideRails")
	if rails:
		dev.remove_child(rails)
		rails.queue_free()
	if last_device==dev:
		last_device = null
		last_slot = -1
		last_type = ""
		for i in slots.size():
			if is_instance_valid(slots[i]) and not slots[i].has_meta("on_shelf"):
				last_device = slots[i]
				last_type = last_device.get_meta("device_type")
				last_slot = i
				break
	refresh_door_block()
	return dev

func remove_item_direct(target: Node3D = last_device) -> String:
	var dev := detach_device(target)
	if dev == null:
		return ""
	var type: String = dev.get_meta("device_type")
	dev.queue_free()
	var game := get_tree().get_first_node_in_group("game")
	if game:
		game._message("Zdjęto %s z %s" % [_type_label(type), rack_name])
	return type

func refresh_door_block() -> void:
	if _door:
		_door.close_blocked = is_instance_valid(extended_server) or is_instance_valid(open_kvm)
		_door.close_blocked_text = "Wsuń urządzenie do szafy, aby zamknąć drzwi"

func _kvm_target() -> Node3D:
	if is_instance_valid(open_kvm):
		return open_kvm
	if not is_door_open() or is_instance_valid(extended_server):
		return null
	if _at_rear():
		var ports := _rear_ports()
		return ports.get_parent().get_parent() if ports else null
	var i := action_slot()
	if i>=0 and slots[i] and Hardware.is_kvm(slots[i].get_meta("device_type")):
		return slots[i]
	return null

func toggle_kvm() -> void:
	var unit := _kvm_target()
	if unit == null or (_kvm_tween and _kvm_tween.is_running()):
		return
	var tray := unit.get_node("Chassis/Drawer")
	var lcd := tray.get_node("LCD")
	var runners := unit.get_node("Chassis/Runners")
	_kvm_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if not is_instance_valid(open_kvm):
		open_kvm = unit
		preload("res://scripts/kvm_drawer.gd").add_controls(self,tray)
		refresh_door_block()
		_kvm_tween.tween_property(tray,"position:z",486.0,0.55)
		_kvm_tween.parallel().tween_property(runners,"position:z",243.0,0.55)
		_kvm_tween.tween_property(lcd,"rotation:x",-PI/2,0.42)
	else:
		_kvm_tween.tween_property(lcd,"rotation:x",0.0,0.42)
		_kvm_tween.tween_property(tray,"position:z",0.0,0.55)
		_kvm_tween.parallel().tween_property(runners,"position:z",0.0,0.55)
		_kvm_tween.tween_callback(func():
			tray.get_node("ControlSurface").queue_free()
			lcd.get_node("ControlSurface").queue_free()
			open_kvm = null
			refresh_door_block())

func toggle_slide(dev: Node3D = last_device) -> String:
	if not dev or not Hardware.on_rails(dev.get_meta("device_type","")) or not has_rails(slots.find(dev)):
		return ""
	if is_instance_valid(open_kvm) or (extended_server and extended_server!=dev):
		return ""
	if _slide_tween and _slide_tween.is_running():
		return ""
	var target_z := device_z(dev.case_id) + (0.0 if sliding else 0.62)
	var g := get_tree().get_first_node_in_group("game")
	if g and not g.field.can_move(dev,global_basis.z*(target_z-dev.position.z)):
		g._message("Przewód jest za krótki. Odepnij go [T]")
		return ""
	sliding = not sliding
	extended_server = dev
	refresh_door_block()
	_slide_tween = create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_slide_tween.tween_property(dev,"position:z",target_z,0.45)
	if not sliding:
		_slide_tween.tween_callback(func():
			extended_server = null
			refresh_door_block())
	return "out" if sliding else "in"

func _over_power(dev: Node3D) -> bool:
	var game := get_tree().get_first_node_in_group("game")
	if not game or not game.player:
		return false
	var ray: RayCast3D = game.player.ray
	var center: Vector3 = dev.PC_BUTTON if dev.case_id in Hardware.PC.RACK else dev.POWER_BUTTON
	var hit = Plane(Vector3.BACK,center.z).intersects_segment(dev.to_local(ray.global_position),dev.to_local(ray.to_global(ray.target_position)))
	return hit!=null and hit.distance_to(center)<0.009

func server_prompt(dev: Node3D) -> String:
	var game := get_tree().get_first_node_in_group("game")
	if game and game.held_device!="":
		return get_prompt()
	if _over_power(dev):
		return "[E] Zasilanie  |  "+dev.power_status()
	if open_kvm:
		return "Najpierw wsuń konsolę KVM [E]"
	if extended_server and dev!=extended_server:
		return "Najpierw wsuń wysunięty serwer"
	var action := "[E] Wsuń  |  [R] Zdejmij" if dev==extended_server else "[E] Wysuń po szynach"
	return "U%d · %s · %s  |  %s  |  [T] Złącza" % [slots.find(dev)+1,_type_label(dev.case_id),dev.power_status(),action]

func use_server(dev: Node3D) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if not g or not is_door_open():
		return
	if g.held_device!="":
		interacted.emit(self)
		return
	if _over_power(dev):
		var error: String = dev.press_power()
		g._message(error if error!="" else dev.power_status())
		return
	if open_kvm or (extended_server and dev!=extended_server):
		g._message(server_prompt(dev))
		return
	var state := toggle_slide(dev)
	if state!="":
		g._message(("Wysunięto " if state=="out" else "Wsunięto ")+_type_label(dev.case_id))

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	var held: bool = g != null and g.held_device != ""
	if held and g.held_device == "side_panel":
		return "[E] Zamontuj %s w %s" % [g.device_label("side_panel").to_lower(), rack_name]
	if _at_rear():
		var ports := _rear_ports()
		return ports.rear_prompt() if ports else "[T] Zbliżenie tylnych złączy urządzeń"
	if is_instance_valid(open_kvm):
		return "[E] Złóż ekran i wsuń konsolę KVM"
	var i := shelf_at(aimed_slot())
	if is_door_open() and not held and shelf_loads.has(i):
		return "[R] Zabierz z półki • " + _type_label(shelf_loads[i].get_meta("device_type"))
	if is_door_open() and held and Hardware.shelf_candidate(g.held_device) and (i >= 0 or Hardware.needs_tray(g.held_device)):
		var error := shelf_error(g.held_device,i)
		return error if error != "" else "[E] Postaw na półce bez uszu"
	if not held:
		var console := _kvm_target()
		if console:
			return "U%d · [E] Wysuń konsolę KVM  |  [R] Odkręć  |  [T] Złącza" % (slots.find(console)+1)
	var wheel_hint := "  |  [F] uchwyt serwisowy  |  [G] zdejmij szafę" if wall_mounted else "  |  [F] kółka"
	if held and g.held_device in Hardware.ACCESS_POINTS:
		return "Zamocuj AP w uchwycie na ścianie lub suficie"
	if held and too_deep(g.held_device):
		return SHALLOW_HINT
	if held and g.held_device in Hardware.PC.CASES and g.held_device not in Hardware.PC.RACK:
		return "Postaw komputer na podłodze lub biurku. Serwisuj go na stole roboczym"
	if held and Hardware.is_part(g.held_device):
		return "Części montuje się na stole roboczym"
	if _door and not _door.is_open:
		if held:
			return "[E] Otworz drzwi %s, aby zamontowac" % rack_name
		return "[E] Otwórz drzwi %s" % rack_name + wheel_hint
	if held:
		if g != null and g.held_device == "rails":
			if not g.has_screwdriver:
				return "Weź śrubokręt ze stołu roboczego w magazynie"
			if first_install_slot() < 0:
				return "%s - brak miejsca na szyny" % rack_name
			return "[E] Przykreć szyny montażowe w %s" % rack_name
		if Hardware.on_rails(g.held_device):
			if best_rail_slot(g.held_device) < 0:
				return "Potrzebne szyny i %dU wolnego miejsca od poziomu szyn" % Hardware.units(g.held_device)
			return "[E] Zamontuj %s na szynach (%d wolne)" % [g.device_label(g.held_device), free_rail_count(g.held_device)]
		if not g.has_screwdriver:
			return "Weź śrubokręt ze stołu roboczego w magazynie"
		if first_free_no_rails(g.held_device) < 0:
			return "Potrzebne %dU obok siebie bez szyn" % Hardware.units(g.held_device)
		if Hardware.needs_ears(g.held_device):
			return "[E] Załóż uszy montażowe • " + Hardware.NETWORK[g.held_device].model
		return "[E] Zamontuj %s · %dU" % [g.device_label(g.held_device), Hardware.units(g.held_device)]
	var u := aimed_slot()
	if u>=0:
		var device: Node3D = slots[u]
		if device:
			var kind: String = device.get_meta("device_type")
			if Hardware.on_rails(kind):
				return server_prompt(device)
			if kind in ["guide1","guide2"]:
				return "Organizer · %d/%d torów   |   [T] na urządzeniu → [O] ułóż kabel   [R] odkręć" % [device.get_meta("wired",0),Hardware.NETWORK[kind].lanes]
			return "[R] Odkręć %s · U%d  |  [T] Złącza" % [_type_label(kind),slots.find(device)+1]
		if has_rails(u):
			return "[R] Odkręć szyny · U%d" % (u+1)
	if _door:
		return "[E] Zamknij drzwi %s | wolne sloty: %d/%d" % [rack_name, free_slots(), units] + wheel_hint
	return "%s - wolne sloty: %d/%d" % [rack_name, free_slots(), units] + wheel_hint

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if g != null and g.held_device == "side_panel":
		g.install_held_side_panel(self)
		return
	if _at_rear():
		var ports := _rear_ports()
		if ports:
			ports.patch(0)
		return
	if is_instance_valid(open_kvm) or (g and g.held_device == "" and _kvm_target()):
		toggle_kvm()
		return
	if _door and not _door.is_open:
		_door.interact(null)
		return
	if g == null:
		return
	if g.held_device != "":
		interacted.emit(self)
		return
	var u := aimed_slot()
	if u>=0 and slots[u]:
		if Hardware.on_rails(slots[u].get_meta("device_type")):
			use_server(slots[u])
		else:
			g._message(get_prompt())
		return
	if u>=0 and has_rails(u):
		g._message(get_prompt())
		return
	if _door:
		_door.interact(null)
		return
	interacted.emit(self)
