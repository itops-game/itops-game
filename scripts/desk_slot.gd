extends StaticBody3D
## A marked place on a desk stays selectable after taking the peripheral away.
const Kit := preload("res://scripts/installation_kit.gd")
const SIZES := {"receiver": Vector3(0.16,0.105,0.042), "monitor": Vector3(0.615,0.358,0.06), "keyboard": Vector3(0.32,0.03,0.125), "mouse": Vector3(0.10,0.045,0.13)}
var device_type: String
const Power := preload("res://scripts/device_power.gd")
var video_host: Node
var _display: StandardMaterial3D
var device: Node3D
var marker: Label3D
var hit := CollisionShape3D.new()

var receiver: Node
var paired_mouse: Node
var tower: Node3D
var keyboard_host: Node3D
var cable: Node3D

func _ready() -> void:
	add_to_group("receiver_ports" if device_type == "receiver" else "desk_slots")
	device = Kit.model(device_type)
	if device_type=="monitor":
		_display = StandardMaterial3D.new()
		_display.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		device.get_node("Screen").material_override = _display
		refresh_video()
	add_child(device)
	marker = Kit._tag(self,Kit.ITEMS[device_type],0,1,0,9,Kit.WHITE)
	if device_type == "receiver":
		device.rotation.y = PI
		marker.text = "USB"
		marker.rotation.x = 0
		marker.position = Vector3(0,-0.013,0.003)
	add_child(hit)
	hit.shape = BoxShape3D.new()
	_set_occupied(true)

func refresh_video() -> void:
	var signal_ok := Power.live(self) and Power.ready(video_host)
	_display.albedo_color = Color.WHITE if signal_ok else Color("060b10")
	_display.albedo_texture = video_host.video_texture() if signal_ok else null

func use_screen() -> bool:
	if not device.visible or device_type!="monitor":
		return false
	get_tree().get_first_node_in_group("game").field.session.open(self)
	return true

func _set_occupied(value: bool) -> void:
	device.visible = value
	if cable:
		cable.visible = value and cable.get_meta("connected",true)
	if paired_mouse:
		paired_mouse.update_mouse()
	marker.visible = not value
	var size: Vector3 = SIZES[device_type]
	if device_type == "monitor" and not value:
		size = Vector3(0.32,0.03,0.21)
	hit.shape.size = size
	if device_type == "receiver":
		hit.position = Vector3(0.045,-0.022,0)
		return
	hit.position.y = 0.282 if device_type=="monitor" and value else size.y*0.5

func sync_receiver() -> void:
	# The physical accessory now lives in a PC slot. Keep this shortcut for the mouse.
	device.hide()
	marker.visible = not tower._occupied("usb2")
	paired_mouse.update_mouse()

func receiver_connected() -> bool:
	return is_instance_valid(receiver) and receiver.is_visible_in_tree() and is_instance_valid(receiver.tower) and receiver.tower.has_usb("receiver")

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	var label: String = Kit.ITEMS[device_type]
	if tower:
		if tower._occupied("usb2"):
			return "[T] Złącza   |   [R] Zabierz "+Kit.ITEMS[tower._slots.usb2.comp]
		return "[T] Złącza   |   [E] Włóż odbiornik USB"
	if device.visible and g.held_device=="":
		if device_type=="monitor":
			var hint := "[LPM / E] Użyj monitora   |   [T] Złącza   |   [R] Zabierz"
			if Power.live(self) and Power.ready(video_host) and video_host.bios:
				hint += "\n%s   |   [%s] BIOS" % [video_host.bios.model,video_host.bios.key_label]
			return hint
		if device_type in ["mouse","keyboard"]:
			return "[E] Użyj stanowiska   |   [R] Zabierz "+label
	if device.visible:
		return "[R] Zabierz " + label if g.held_device == "" else "Miejsce zajęte · " + label
	return "[E / Q] Odłóż " + label if g.held_device == device_type else "Miejsce na sprzęt · " + label

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if tower:
		if g.field.usb_in_use(tower,"usb2"):
			g._message("Odłącz przewód z przedniego USB [T]")
		elif g.held_device=="receiver" and tower.install_into("usb2","receiver"):
			g.held_device = ""
			g._update_held()
		else:
			g._message(get_prompt())
	elif device.visible and g.held_device=="" and device_type=="monitor":
		use_screen()
	elif device.visible and g.held_device=="" and device_type in ["mouse","keyboard"]:
		var source: Node = keyboard_host if device_type=="keyboard" else receiver.tower
		for slot in get_parent().get_children():
			if slot.is_in_group("desk_slots") and slot.device_type=="monitor" and slot.device.visible and slot.video_host==source:
				slot.use_screen()
				return
		g._message("Podłącz monitor do komputera przy tym biurku")
	elif not device.visible and g.held_device == device_type:
		if keyboard_host and cable.get_meta("connected",true) and (keyboard_host._occupied("usb0") or g.field.usb_in_use(keyboard_host,"usb0")):
			g._message("Zwolnij pierwszy tylny port USB dla klawiatury")
			return
		g.held_device = ""
		_set_occupied(true)
		g._update_held()
	else:
		g._message(get_prompt())

func remove_item(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if get_meta("wired",0)>0:
		g._message("Najpierw odepnij przewody [T]")
		return
	if tower and g.held_device=="":
		g.held_device = tower.take_out("usb2")
		g.held_media = tower.ejected_media
		g._update_held()
	elif device.visible and g.held_device == "":
		g.held_device = device_type
		_set_occupied(false)
		g._update_held()
	else:
		g._message(get_prompt())

func update_mouse() -> void:
	var active := receiver_connected()
	device.get_node("Link").visible = active
