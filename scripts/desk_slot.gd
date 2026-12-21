extends StaticBody3D
## A marked place on a desk stays selectable after taking the peripheral away.
const Kit := preload("res://scripts/installation_kit.gd")
const SIZES := {"receiver": Vector3(0.16,0.105,0.042), "monitor": Vector3(0.615,0.358,0.06), "keyboard": Vector3(0.32,0.03,0.125), "mouse": Vector3(0.10,0.045,0.13)}
var device_type: String
var screen_material: Material
var device: Node3D
var marker: Label3D
var hit := CollisionShape3D.new()

var receiver: Node
var paired_mouse: Node
var cable: Node3D
var cursor: Label3D
var _camera_pose: Transform3D

var _saved_hint: String

func _ready() -> void:
	set_process_input(false)
	add_to_group("receiver_ports" if device_type == "receiver" else "desk_slots")
	device = Kit.model(device_type)
	if screen_material:
		device.get_node("Screen").material_override = screen_material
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
		hit.position = Vector3(0.064,-0.022,0)
		return
	hit.position.y = 0.282 if device_type=="monitor" and value else size.y*0.5

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	var label: String = Kit.ITEMS[device_type]
	if device.visible and device_type == "mouse" and g.held_device == "":
		return "[E] Test myszy   |   [R] Zabierz mysz" if receiver.device.is_visible_in_tree() else "Brak odbiornika USB pod biurkiem   |   [R] Zabierz mysz"
	if device.visible:
		return "[R] Zabierz " + label if g.held_device == "" else "Miejsce zajęte · " + label
	return "[E / Q] Odłóż " + label if g.held_device == device_type else "Miejsce na sprzęt · " + label

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if device.visible and device_type == "mouse" and g.held_device == "":
		_test_mouse()
	elif not device.visible and g.held_device == device_type:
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
	if device.visible and g.held_device == "":
		g.held_device = device_type
		_set_occupied(false)
		g._update_held()
	else:
		g._message(get_prompt())

func update_mouse() -> void:
	var active: bool = is_instance_valid(receiver) and receiver.device.is_visible_in_tree()
	device.get_node("Link").visible = active
	if not active and cursor:
		_end_test()

func _test_mouse() -> void:
	var g := get_tree().get_first_node_in_group("game")
	if not receiver.device.is_visible_in_tree():
		g._message("Podłącz odbiornik do przedniego USB komputera pod biurkiem")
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
