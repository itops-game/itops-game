extends Node3D
## Rear geometry and hit testing share one grid in chassis millimetres.
const Power := preload("res://scripts/device_power.gd")
const Hardware := preload("res://scripts/hardware.gd")
const COLS := 8
const PITCH := 48.0
const ROW := 20.5
const LEFT := 168.0
const VGA := 1
const USB := 2
const CYAN := Color("40f6df")
const OFF := Color("344251")
const DARK := Color("060b12")
const STEEL := Color("b0c1ce")
var count: int
var top: float
var hover := -1
var selected := 0
var cursor: Label3D
var _camera_pose: Transform3D
var _saved_hint: String
var physical := {}
var hosts: Array[Node]
var links: Array[int]
var tray: Node3D
var lights: Array[MeshInstance3D] = []
var keys: Array[MeshInstance3D] = []

func build(model: RefCounted, drawer: Node3D) -> void:
	name = "Ports"
	add_to_group("kvm_ports")
	set_process_input(false)
	tray = drawer
	count = model.spec.channels
	top = model.h/2 + (count/COLS-1)*ROW/2
	hosts.resize(count)
	links.resize(count)
	position.z = -model.d
	model.body.add_child(self)
	var mid: float = model.h/2
	# IEC C14, switch and strain relief area to the left of the signal bank.
	model._box(198,mid,-model.d-1,33,24,3,OFF)
	model._box(198,mid,-model.d-3,28,19,3,DARK)
	for i in [-1,0,1]:
		model._box(198+i*8,mid+(4 if i==0 else -3),-model.d-4,2,6,3,STEEL)
	_rear_text(model,"AC  IN",198,mid-15,4)
	if count == 32:
		model._box(198,mid+23,-model.d-1,15,14,4,OFF)
		model._box(198,mid+23,-model.d-4,11,10,3,Color("d95536"))
		_rear_text(model,"I",198,mid+23,5,6)
		_rear_text(model,"VGA / USB",198,mid-29,5)
	for i in count:
		var x := LEFT - (i%COLS)*PITCH
		var y := top - (i/COLS)*ROW
		var channel := Node3D.new()
		channel.name = "CH%02d" % (i+1)
		channel.position = Vector3(x,y,0)
		add_child(channel)
		_pair(model,x,y,i)
		_socket(channel,"VGA",6.5,27,Color("2662af"))
		_socket(channel,"USB_B",-15.5,10,OFF)
		lights.append(tray.get_node("Light%d" % i))
		keys.append(tray.get_node("Key%d" % i))
	refresh()

func _rear_text(model: RefCounted, text: String, x: float, y: float, size: float, offset := 1.0) -> void:
	var tag: Label3D = model._text(text,x,y,-model.d-offset,size)
	tag.rotation.y = PI

func _pair(m: RefCounted, x: float, y: float, i: int) -> void:
	var z: float = -m.d
	var band := Color("324457") if (i/4)%2 == 0 else Color("223042")
	m._box(x,y,z,47,19.5,1,band)
	_rear_text(m,"%02d" % (i+1),x,y+7,5.4)
	y -= 2
	var v := x+6.5
	m._box(v,y,z-1,30.5,12.5,1.8,STEEL,0,"metal")
	m._box(v,y,z-2,18.5,10.5,2,DARK)
	m._box(v,y,z-3,16.5,8.7,2,Color("1367bc"))
	for side in [-1,1]:
		m._box(v+side*8.6,y,z-3,1.5,10,2.4,STEEL,side*10,"metal")
		m._box(v+side*12.5,y,z-3,3.8,3.8,4,Color("edf1f4"),45,"metal")
		m._box(v+side*12.5,y,z-5,2,2,1,DARK,45)
	for row in 3:
		for pin in 5:
			m._box(v+(pin-2)*2.65+(0.8 if row==1 else -0.4),y+(row-1)*2.45,z-4,1.25,1.25,0.8,DARK,45)
	var u := x-15.5
	m._box(u,y,z-1,12,11,2.5,STEEL,0,"metal")
	m._box(u,y,z-2,10,9,2,DARK)
	for side in [-1,1]:
		m._box(u+side*4.25,y+3.75,z-3,2,3,1,STEEL,45)
	m._box(u,y,z-3,5.2,3.4,1.6,Color("eee6d4"))
	for pin in [-1,1]:
		m._box(u+pin*1.35,y,z-4,0.75,3,0.75,Color("ddb253"))

func _socket(channel: Node3D, label: String, x: float, width: float, color: Color) -> void:
	var socket := Node3D.new()
	socket.name = label
	socket.position = Vector3(x,-2,0)
	channel.add_child(socket)
	for i in 2:
		var mesh := BoxMesh.new()
		mesh.size = Vector3(width,11,23) if i == 0 else Vector3(6,6,16)
		var plug := MeshInstance3D.new()
		plug.mesh = mesh
		plug.position.z = -15 if i == 0 else -33
		var mat := StandardMaterial3D.new()
		mat.albedo_color = color if i == 0 else DARK
		plug.material_override = mat
		socket.add_child(plug)
	socket.hide()

func hit(point: Vector3) -> bool:
	var col := roundi((LEFT-point.x)/PITCH)
	var row := roundi((top-point.y)/ROW)
	if col < 0 or col >= COLS or row < 0 or row >= count/COLS:
		return false
	hover = row*COLS+col
	return true

func _sources() -> Array[Node]:
	var rack := tray.get_parent().get_parent().get_parent()
	var sources: Array[Node] = []
	for device in rack.slots:
		if is_instance_valid(device) and device.get_meta("device_type") in Hardware.CASES and device not in sources:
			sources.append(device)
	for computer in get_tree().get_nodes_in_group("kvm_hosts"):
		if computer._loose_context and computer.is_visible_in_tree() and computer._occupied("motherboard"):
			sources.append(computer)
	return sources

func _host(i: int) -> String:
	var host := hosts[i]
	if not is_instance_valid(host):
		return "wolny"
	if host.has_meta("host_label"):
		return host.get_meta("host_label")
	if not host.get_parent().has_method("aimed_slot"):
		return Hardware.label_of(host.case_id)
	return "U%d · %s" % [host.get_parent().slots.find(host)+1, Hardware.label_of(host.get_meta("device_type"))]

func status(i: int) -> String:
	return "CH %02d   %s   VGA %s   USB %s" % [i+1,_host(i),"✓" if links[i]&VGA else "–","✓" if links[i]&USB else "–"]

func rear_prompt() -> String:
	return status(hover) + "\n[E] komputer   [F] VGA   [R] USB"

func set_patch(i: int, host: Node, kind: String, plugged: bool) -> void:
	var flag := USB if kind=="USB-B" else VGA
	if plugged:
		hosts[i] = host
		physical[i] = true
		links[i] |= flag
	else:
		links[i] &= ~flag
		if not links[i]:
			physical.erase(i)
			hosts[i] = null
	if has_power():
		selected = i
	refresh()

func patch(port: int) -> void:
	if physical.has(hover):
		get_tree().get_first_node_in_group("game")._message("Ten kanał korzysta z przewodów. Użyj [T]")
		return
	if hover < 0:
		return
	if has_power():
		selected = hover
	if port == 0:
		var sources := _sources()
		var next := sources.find(hosts[hover])+1
		while next < sources.size() and sources[next] in hosts:
			next += 1
		hosts[hover] = sources[next] if next < sources.size() else null
		links[hover] = 0
	elif is_instance_valid(hosts[hover]):
		links[hover] ^= port
	else:
		get_tree().get_first_node_in_group("game")._message("Najpierw wybierz komputer klawiszem E")
	refresh()

func disconnect_host(host: Node) -> void:
	var i := hosts.find(host)
	if i >= 0:
		hosts[i] = null
		links[i] = 0
		refresh()

func has_power() -> bool:
	return Power.live(get_parent().get_parent())

func select(i: int) -> void:
	if not has_power():
		return
	selected = posmod(i,count)
	refresh()

func test_input() -> void:
	var game := get_tree().get_first_node_in_group("game")
	if not has_power():
		game._message("Brak zasilania KVM. Podłącz wejście C14 [T]")
		return
	if not Power.ready(hosts[selected]):
		game._message("Włącz urządzenie na tym kanale i poczekaj na POST")
		return
	if (links[selected] & USB) == 0:
		game._message("Brak USB na kanale %02d" % (selected+1))
		return
	if (links[selected] & VGA) == 0:
		game._message("USB podłączone. Podłącz VGA, aby zobaczyć test")
		return
	var screen: MeshInstance3D = tray.get_node("LCD/Video")
	cursor = Label3D.new()
	cursor.text = "➤"
	cursor.rotation.z = 2.2
	cursor.pixel_size = 0.00034
	cursor.position = hosts[selected].get_meta("kvm_cursor", Vector3(0,0,0.003))
	screen.add_child(cursor)
	_camera_pose = game.player.cam.transform
	game.player.input_locked = true
	game.player.cam.global_transform = screen.global_transform.orthonormalized().translated_local(Vector3(0,0,0.21))
	_saved_hint = game.hud_hint.text
	game.hud_hint.text = "KVM • Porusz myszą, kliknij lub naciśnij klawisz   |   [Esc] Zakończ test"
	game.hud_prompt.hide()
	game._crosshair.hide()
	set_process_input(true)

func _input(event: InputEvent) -> void:
	if not cursor:
		return
	var host := hosts[selected]
	if event is InputEventMouseMotion:
		cursor.position.x = clampf(cursor.position.x+event.relative.x*0.00035,-0.175,0.175)
		cursor.position.y = clampf(cursor.position.y-event.relative.y*0.00035,-0.069,0.098)
		host.set_meta("kvm_cursor",cursor.position)
	elif event is InputEventMouseButton:
		cursor.modulate = CYAN if event.pressed else Color.WHITE
	elif event is InputEventKey and event.pressed:
		if host.bios and event.keycode==host.bios.setup_key:
			_end_test()
			get_tree().get_first_node_in_group("game").field.console.enter(host,self)
		elif event.keycode == KEY_ESCAPE:
			_end_test()
			refresh()
		else:
			tray.get_node("LCD/Status").text = "CH %02d    /    USB    •    %s" % [selected+1,OS.get_keycode_string(event.keycode)]
	get_viewport().set_input_as_handled()

func _end_test() -> void:
	var game := get_tree().get_first_node_in_group("game")
	cursor.queue_free()
	cursor = null
	game.player.cam.transform = _camera_pose
	game.hud_hint.text = _saved_hint
	game.hud_prompt.show()
	game._crosshair.show()
	game.player.input_locked = false
	set_process_input(false)

func _video_texture(host: Node) -> Texture2D:
	if host.bios:
		return host.bios.get_texture()
	if host.has_meta("video_source"):
		return host.get_meta("video_source")
	for slot in host.get_parent().get_children():
		if slot.is_in_group("desk_slots") and slot.device_type == "monitor":
			return slot.screen_material.albedo_texture
	return preload("res://assets/textures/screen_term.png")

func refresh() -> void:
	var power := has_power()
	var source := Power.ready(hosts[selected])
	if cursor and (not power or not source or links[selected]!=(VGA|USB)):
		_end_test()
	for i in count:
		var channel := get_child(i)
		channel.get_node("VGA").visible = bool(links[i]&VGA) and not physical.has(i)
		channel.get_node("USB_B").visible = bool(links[i]&USB) and not physical.has(i)
		var color := CYAN if i==selected else (Color("ffa54c") if links[i] else OFF)
		lights[i].material_override.albedo_color = color if power else OFF
		keys[i].material_override.albedo_color = Color("147578") if power and i==selected else OFF
	var video := power and source and bool(links[selected]&VGA)
	var mat: StandardMaterial3D = tray.get_node("LCD/Video").material_override
	mat.albedo_color = Color.WHITE if video else (DARK if power else Color.BLACK)
	mat.albedo_texture = _video_texture(hosts[selected]) if video else null
	var label := "CH %02d   /   " % (selected+1)
	if video:
		label += _host(selected)
		if links[selected]&USB:
			label += "   •   USB OK"
			if hosts[selected].bios:
				label = "CH %02d   /   %s   •   USB OK   [%s] BIOS" % [selected+1,hosts[selected].bios.model,hosts[selected].bios.key_label]
		else:
			label += "   •   BRAK USB"
	else:
		label += "BRAK SYGNAŁU VGA"
	tray.get_node("LCD/Status").text = label if power else ""
	tray.get_node("LCD/Bar").visible = power
