extends StaticBody3D
## A marked place on a desk stays selectable after taking the peripheral away.
const Kit := preload("res://scripts/installation_kit.gd")
const SIZES := {"receiver": Vector3(0.16,0.105,0.042), "monitor": Vector3(0.615,0.358,0.06), "keyboard": Vector3(0.32,0.03,0.125), "mouse": Vector3(0.10,0.045,0.13)}
var device_type: String
const Power := preload("res://scripts/device_power.gd")
var screen_material: Material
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
var cursor: Label3D
var _camera_pose: Transform3D

var _saved_hint: String

func _ready() -> void:
	set_process_input(false)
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
	if signal_ok and video_host.bios:
		_display.albedo_texture = video_host.bios.get_texture()
	else:
		_display.albedo_texture = video_host.get_meta("video_source",preload("res://assets/textures/screen_term.png")) if signal_ok else null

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
	if device.visible and device_type=="monitor" and Power.live(self) and Power.ready(video_host) and video_host.bios:
		return "%s   |   [%s] BIOS" % [video_host.bios.model,video_host.bios.key_label]
	if device.visible and device_type == "mouse" and g.held_device == "":
		return "[E] Test myszy   |   [R] Zabierz mysz" if receiver_connected() else "Brak odbiornika USB pod biurkiem   |   [R] Zabierz mysz"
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
	elif device.visible and device_type == "mouse" and g.held_device == "":
		_test_mouse()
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
	if not active and cursor:
		_end_test()

func _test_mouse() -> void:
	var g := get_tree().get_first_node_in_group("game")
	if not receiver_connected():
		g._message("Podłącz odbiornik do USB komputera pod biurkiem")
		return
	for slot in get_parent().get_children():
		if slot is StaticBody3D and slot.is_in_group("desk_slots") and slot.device_type == "monitor" and slot.device.visible:
			var screen: Node3D = slot.device.get_node("Screen")
			cursor = Kit._tag(screen,"➤",0,0,2,16,Color.WHITE,true)
			cursor.rotation.z = 2.2
			cursor.outline_size = 8
			cursor.no_depth_test = false
			_camera_pose = g.player.cam.transform
			g.player.input_locked = true
			g.player.cam.global_transform = screen.global_transform.translated_local(Vector3(0,0,0.40))
			set_process_input(true)
			_saved_hint = g.hud_hint.text
			g.hud_hint.text = "Test myszy   |   Porusz myszą i kliknij   |   [Esc] Zakończ"
			g.hud_prompt.hide()
			g._crosshair.hide()
			return
	g._message("Najpierw postaw monitor na biurku")

func _end_test() -> void:
	var g := get_tree().get_first_node_in_group("game")
	cursor.queue_free()
	cursor = null
	g.player.cam.transform = _camera_pose
	g.hud_hint.text = _saved_hint
	g.hud_prompt.show()
	g._crosshair.show()
	g.player.input_locked = false
	set_process_input(false)

func _input(event: InputEvent) -> void:
	if not cursor:
		return
	if event is InputEventMouseMotion:
		cursor.position.x = clampf(cursor.position.x + event.relative.x*0.00055,-0.287,0.287)
		cursor.position.y = clampf(cursor.position.y - event.relative.y*0.00055,-0.156,0.156)
	elif event is InputEventMouseButton:
		cursor.modulate = Kit.MINT if event.pressed else Color.WHITE
	elif event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		_end_test()
	get_viewport().set_input_as_handled()
