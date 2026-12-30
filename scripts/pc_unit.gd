extends "res://scripts/server_unit.gd"
## Shares the bench, part handling, paste, lid and screw lifecycle with rack units.
const PC := Hardware.PC
const PC_BUTTON := Vector3(-0.151,0.130,0.209)
const NAMES := {"motherboard":"Płyta główna","cpu":"Procesor","cooler":"Chłodzenie CPU",
	"graphics":"PCIe ×16","psu0":"Zasilacz","sata":"SSD 2,5″",
	"nvme":"M.2 NVMe","nic":"PCIe ×1 · LAN / Wi-Fi", "usb0":"USB-A tył 1", "usb1":"USB-A tył 2",
	"usb2":"USB-A przód 1", "usb3":"USB-A przód 2"}
var spec: Dictionary
var station_receiver: Node3D
var station_keys: Node3D

func build(type := "pc_mesh") -> void:
	case_id = type
	set_meta("running",false)
	spec = PC.CASES[type]
	height = PcModel.rack_height(type)*0.001 if type in PC.RACK else 0.19
	PcModel.chassis(self, type)
	_build_chassis_pickup()
	_chassis_body.position = Vector3(0, height/2-0.03, 0)
	_chassis_body.get_child(0).shape.size = Vector3(0.43 if type in PC.RACK else 0.40, height, 0.40)
	_build_lid()
	_define_slots()
	for slot in spec.build:
		_slots[slot].comp = spec.build[slot]
	_slots.cpu.paste = _occupied("cooler")
	_rebuild_all()

# Only the player's initial workstation is already running when the scene opens.
func start_at_desktop() -> void:
	if not Power.live(self) or Post.check(self)!=Post.Result.OK:
		return
	set_meta("running",true)
	phase = Phase.READY
	last_code = Post.code(self,Post.Result.OK)
	_start_fans(true)
	finish_bios(false)

func _build_lid() -> void:
	_lid_pivot = Node3D.new()
	_lid_pivot.position.y = height-0.038 if case_id in PC.RACK else 0.16
	add_child(_lid_pivot)
	_lid_body = PartScript.new()
	_lid_body.slot_id = "lid"
	_lid_body.server = self
	_lid_pivot.add_child(_lid_body)
	_lid_body.position = _closed_lid_position()
	PcModel.panel(_lid_body, case_id)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.4, 0.01, 0.39)
	col.shape = shape
	_lid_body.add_child(col)
	_all_parts.append(_lid_body)

func _closed_lid_position() -> Vector3:
	return Vector3(0, 0.002, 0)

# A replacement tower may use the keyboard and mouse of a vacated desk.
func _bind_station() -> void:
	var nearest := 1.1
	var receiver: Node3D
	for dock in get_tree().get_nodes_in_group("receiver_ports"):
		var previous: Node = dock.tower
		if previous._loose_context and previous.visible and previous.station_keys.cable.get_meta("connected",true):
			continue
		var hole: Node3D = dock.get_parent().get_node("CablePassage")
		var distance := hole.global_position.distance_to(to_global(_slots.usb0.pos))
		if distance<nearest:
			nearest = distance
			receiver = dock
	if not receiver:
		return
	var old: Node = receiver.tower
	station_keys = old.station_keys
	station_receiver = receiver
	station_keys.keyboard_host = self
	receiver.tower = self
	old.station_keys = null
	old.station_receiver = null
	receiver.sync_receiver()

func drop_loose_server(world_pos: Vector3, rot_y: float) -> void:
	super.drop_loose_server(world_pos, rot_y)
	if case_id in PC.RACK:
		global_position.y = world_pos.y+0.03
		return
	rotate_object_local(Vector3.BACK, -PI / 2)
	global_position.y = world_pos.y + 0.208
	if not is_in_group("kvm_hosts"):
		add_to_group("kvm_hosts")
	if not station_receiver:
		_bind_station()
	if station_receiver:
		station_receiver.global_transform = Transform3D(Basis(Vector3.UP,rot_y),global_position).translated_local(Vector3(-0.068,0.151,0.207))
		station_receiver.show()
		station_receiver.collision_layer = 1
		station_receiver.paired_mouse.update_mouse()
		var desk := station_keys.get_parent() as Node3D
		var rear := desk.to_local(to_global(Vector3(-0.114,0.003,-0.199)))
		var hole: Vector3 = desk.get_node("CablePassage").position
		if rear.distance_to(hole)<1.1 and not _occupied("usb0"):
			station_keys.cable.queue_free()
			station_keys.cable = preload("res://scripts/desk_details.gd").keyboard_lead(desk,station_keys.position+Vector3(0,0.006,-0.066),hole,rear)
			station_keys.cable.visible = station_keys.device.visible
			station_keys.cable.set_meta("connected",true)
		else:
			station_keys.cable.hide()
			station_keys.cable.set_meta("connected",false)

func _define_slots() -> void:
	_add_slot("motherboard", Vector3(-0.058, -0.016, -0.062), Vector3.UP * 0.002, Vector3(0.244, 0.004, 0.244),"motherboard")
	_add_slot("cpu", Vector3(-0.108, -0.009, -0.074), Vector3.UP * 0.003, Vector3(0.052, 0.006, 0.052),"cpu")
	_add_slot("cooler", Vector3(-0.108, -0.003, -0.074), Vector3.UP * 0.03, Vector3(0.08, 0.06, 0.08),"cooler")
	for i in (4 if spec.line == "ATX" else 2):
		_add_slot("ram%d" % i, Vector3(-0.055 + i * 0.011, -0.008, -0.062), Vector3.UP * 0.017, Vector3(0.009, 0.034, 0.132),"ram")
	_add_slot("psu0", Vector3(0.146, -0.025, -0.121), Vector3.UP * 0.062, Vector3(0.09, 0.124, 0.145),"psu")
	_add_slot("nvme", Vector3(-0.007, -0.009, -0.085), Vector3.UP * 0.003, Vector3(0.022, 0.006, 0.08),"nvme")
	_add_slot("sata", Vector3(0.144, -0.003, 0.093), Vector3.UP * 0.005, Vector3(0.07, 0.01, 0.10),"sata")
	_add_slot("graphics", Vector3(0.023, -0.005, -0.191), Vector3.UP * 0.057, Vector3(0.043, 0.114, 0.185),"gpu")
	for i in (2 if spec.line == "ATX" else 1):
		_add_slot("fan%d" % i, Vector3(-0.063 + i * 0.128, 0.005, 0.169), Vector3.UP * 0.06, Vector3(0.12, 0.12, 0.026),"fan")
	_add_slot("nic", Vector3(0.056, 0.038, -0.113), Vector3.RIGHT * 0.012, Vector3(0.025, 0.09, 0.146),"nic")

	for i in 2:
		_add_slot("usb%d" % i, Vector3(-0.114 + i * 0.023, 0.003, -0.197), Vector3(0, 0, -0.012), Vector3(0.018, 0.009, 0.032), "usb")

		var front := "usb%d" % (i+2)
		var socket := Vector3(-0.151,-0.003+i*0.029,0.207)
		_add_slot(front,socket,Vector3(0,0,0.012),Vector3(0.010,0.021,0.032),"usb")
		_slots[front].visual.rotation = Vector3(0,PI,PI/2)

func has_usb(item: String) -> bool:
	for i in 4:
		if _slots["usb%d" % i].comp==item and bios_settings.get("usb%d" % i,true):
			return true
	return false

func component_rotation(id: String) -> float:
	return -PI / 2 if id == "nic" else 0.0

func component_offset(id: String, type: String) -> Vector3:
	if id == "graphics" and type in PC.PARTS:
		return Vector3(0, 0, PC.PARTS[type].length_mm * 0.0005)
	return Vector3.ZERO

func _rebuild_slot(id: String) -> void:
	super._rebuild_slot(id)
	var slot: Dictionary = _slots[id]
	if id.begins_with("usb") and station_receiver:
		station_receiver.sync_receiver()
	if id == "graphics":
		var length_m: float = PC.PARTS[slot.comp].length_mm * 0.001 if _occupied(id) else 0.10
		slot.collision.position = Vector3(0, 0.057 if _occupied(id) else 0.002, length_m / 2)
		slot.collision.shape.size = Vector3(0.04, 0.114, length_m) if _occupied(id) else Vector3(0.012, 0.006, length_m)
	elif id == "nic" and not _occupied(id):
		slot.collision.position = Vector3(0, -0.04, 0)
		slot.collision.shape.size = Vector3(0.012, 0.006, 0.1)
	elif id == "nic":
		slot.collision.position = slot.hit_off
		slot.collision.shape.size = slot.hit_size

func _empty_visual(id: String, vr: Node3D) -> void:
	if id not in ["motherboard","psu0","sata","fan0","fan1"]:
		return
	var tag := Label3D.new()
	tag.text = target_label(id).to_upper()
	tag.font_size = 40
	tag.pixel_size = 0.00026
	tag.rotation.x = -PI / 2
	tag.modulate = Color("7cbed4")
	vr.add_child(tag)

func needs_screws(id: String) -> bool:
	return id.begins_with("fan") or id in ["motherboard","cooler","psu0","sata"]

func screw_points(id: String) -> Array:
	var pattern := {"motherboard": Vector3(0.113, 0.003, 0.113),"cooler": Vector3(0.036, 0.048, 0.036),
		"fan0": Vector3(0.054, 0.12, 0.005),"psu0": Vector3(0.036, 0.125, 0.066),"sata": Vector3(0.030, 0.009, 0.045)}
	if id.begins_with("fan"):
		id = "fan0"
	if id not in pattern:
		return []
	var p: Vector3 = pattern[id]
	return [Vector3(-p.x, p.y, -p.z), Vector3(p.x, p.y, -p.z), Vector3(-p.x, p.y, p.z), p]

func gpu_count() -> int:
	return int(_occupied("graphics"))

func network_ports() -> Dictionary:
	var counts := {}
	if _occupied("motherboard"):
		counts.RJ45 = 1
	if _occupied("nic") and _slots.nic.comp != "wifi_pcie":
		var card: Dictionary = Hardware.PARTS[_slots.nic.comp]
		counts[card.connector] = counts.get(card.connector, 0) + card.ports
	return counts

func _board_part(id: String) -> bool:
	return id=="graphics" or id.begins_with("usb") or super._board_part(id)

func _platform_matches(t: String) -> bool:
	if t == "paste" or t in Hardware.Kit.DEVICES or Hardware.kind(t) == "nic":
		return true
	if t not in PC.PARTS:
		return false
	var part: Dictionary = PC.PARTS[t]
	if part.kind not in ["motherboard", "psu"]:
		return true
	if spec.line == "ATX":
		return part.line == "ATX"
	return t == (spec.build.motherboard if part.kind == "motherboard" else spec.build.psu0)

func _accepts(slot_id: String, t: String) -> bool:
	if t == "wifi_pcie":
		return slot_id == "nic"
	if not _platform_matches(t) or _slots[slot_id].accept != Hardware.kind(t):
		return false
	var part := Hardware.part(t)
	match slot_id:
		"cpu":
			return part.socket == _board().get("socket")
		"cooler":
			return part.brand == _cooler_brand(slot_id)
	if slot_id.begins_with("ram"):
		return part.ddr == _board().get("ddr")
	return true

func install_block_reason(t: String) -> String:
	var kind := Hardware.kind(t)
	if not _platform_matches(t):
		if t not in PC.PARTS:
			return "Wybierz część do komputera PC"
		if spec.line == "ATX":
			return "Wybierz płytę ATX" if kind == "motherboard" else "Wybierz zasilacz ATX"
		var required: String = spec.build.motherboard if kind == "motherboard" else spec.build.psu0
		return "%s wymaga części %s" % [spec.label, label_of(required)]
	if kind in ["cpu","ram","cooler","nvme","gpu","nic","wifi_pcie","usb","paste"] and not _secured("motherboard"):
		return "Najpierw zamontuj i przykręć płytę główną"
	if kind in ["nic", "wifi_pcie"] and _occupied("nic"):
		return "Gniazdo PCIe ×1 zajmuje " + label_of(_slots.nic.comp)
	if kind == "usb" and candidate_slots(t).is_empty():
		return "Wszystkie porty USB-A są zajęte"
	if kind == "cpu" and not _accepts("cpu", t):
		return "Płyta wymaga procesora z podstawką " + str(_board().socket)
	if kind == "ram" and not _accepts("ram0", t):
		return "Płyta wymaga pamięci DDR%d" % _board().ddr
	if kind in ["paste","cooler"]:
		if not _occupied("cpu"):
			return "Najpierw włóż procesor"
		if kind == "paste":
			return "Pasta jest już nałożona"
		if not _accepts("cooler", t):
			return "Potrzebne chłodzenie " + _cooler_brand("cooler")
		if not _slots.cpu.paste:
			return "Najpierw nałóż pastę na procesor"
	return "Brak wolnego miejsca na " + label_of(t)

func target_label(id: String) -> String:
	if _slots.has(id) and _slots[id].get("faulty",false): return super.target_label(id)
	if id.begins_with("fan"):
		return "Wentylator %d" % (id.to_int() + 1)
	return "RAM %d" % (id.to_int() + 1) if id.begins_with("ram") else NAMES.get(id, id)

func refresh_status() -> void:
	var led := get_node("Front/PowerLED") as MeshInstance3D
	var tint := Power.OFF
	if Power.live(self):
		tint = Power.GREEN if post_passed() else Power.AMBER
		if phase==Phase.TEST:
			tint = Color("42bfff")
		elif phase==Phase.RETRY:
			tint = Color("ff5948")
	led.material_override.albedo_color = tint

func _over_button() -> bool:
	var game := _game()
	if not game or not game.player or game.held_device!="":
		return false
	var ray: RayCast3D = game.player.ray
	var start := to_local(ray.global_position)
	if start.z<=PC_BUTTON.z:
		return false
	var hit = Plane(Vector3.BACK,PC_BUTTON.z).intersects_segment(start,to_local(ray.to_global(ray.target_position)))
	return hit!=null and hit.distance_to(PC_BUTTON)<0.016

func part_prompt(part: Node) -> String:
	if get_parent().has_method("server_prompt"): return super.part_prompt(part)
	if _loose_context:
		if _over_button():
			return "[E] Zasilanie PC  |  "+power_status()
		if _held_type()!="":
			return "Najpierw odłóż sprzęt [Q]"
		var action := "[E] Weź" if get_meta("wired",0)==0 else "Podłączone przewody"
		return "%s · %s  |  %s  |  [T] Złącza i zasilanie" % [spec.label,power_status(),action]
	if _held_type() != "" and _on_service_bench():
		return get_parent().get_prompt()
	return "[E] Serwisuj komputer    |    [R] Zabierz komputer"

func part_interact(part: Node, actor: Node) -> void:
	if _loose_context and _over_button():
		var error := press_power()
		_game()._message(error if error!="" else power_status())
		return
	if _loose_context and get_meta("wired",0)>0:
		_game()._message("Najpierw odepnij przewody [T]")
		return
	if _on_service_bench():
		get_parent().interact(actor)
	else:
		super.part_interact(part, actor)
		if station_receiver and not visible:
			station_keys.cable.set_meta("connected",false)
			station_receiver.hide()
			station_receiver.collision_layer = 0
			station_receiver.paired_mouse.update_mouse()
			station_keys.cable.hide()
