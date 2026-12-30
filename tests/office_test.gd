extends SceneTree
## godot --headless --script res://tests/office_test.gd
var failed := 0

func _initialize():
	run.call_deferred()

func check(ok:bool, msg:String):
	if not ok:
		failed += 1
		push_error(msg)

func check_player_office(game):
	var power = preload("res://scripts/device_power.gd")
	var ports = preload("res://scripts/port_map.gd")
	var pc = game.player_pc
	var field = game.field
	check(power.ready(pc) and not pc.bios and pc.desktop,"Player PC is already running")
	check(pc.desktop.system.disk.edition=="fen" and pc.startup.slot=="nvme","Fenora installed on the player's NVMe")
	check(pc.desktop.system.net!="" and not pc.has_usb("flash"),"Ready to download the first ISO without USB")
	var monitors = pc.get_parent().get_children().filter(func(n):return n.is_in_group("desk_slots") and n.device_type=="monitor")
	check(monitors.size()==2,"Two displays at the player's desk")
	for screen in monitors:
		check(power.live(screen) and screen.video_host==pc and screen._display.albedo_texture==pc.desktop.get_texture(),"Both displays show the running system")
		screen.use_screen()
		field.session.sync()
		check(field.session.host==pc and field.session.keyboard and field.session.mouse,"Ready for immediate input")
		field.session.close()
	pc.press_power()
	check(not power.online(pc) and not pc.desktop,"Power button turns off the initial desktop")
	pc.press_power()
	check(pc.phase==pc.Phase.TEST,"Normal POST on manual power-on")
	await create_timer(3.0).timeout
	check(pc.bios!=null and not pc.desktop,"Normal BIOS after restart")
	if pc.bios:
		pc.finish_bios(false)
	check(pc.desktop and pc.desktop.system.disk.edition=="fen","Restart from the installed system")
	for unit in [pc]+monitors:
		for port in ports.ports_for(unit):
			if field.occupied.has(port.id):
				check(field.unplug(port)=="","Initial cables can be unplugged")
				game.held_device = ""
	check(field.occupied.is_empty() and not pc.desktop and not power.live(pc),"No phantom power after unplugging")
	game._update_held()

func run():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var player = game.player
	player.input_locked = true
	await physics_frame
	await physics_frame
	await check_player_office(game)
	await physics_frame
	player.input_locked = true
	var counts := {}
	for slot in get_nodes_in_group("desk_slots"):
		var id = slot.device_type
		counts[id] = counts.get(id,0) + 1
		var desk = slot.get_parent()
		var z := 1.04
		player.global_position = desk.to_global(Vector3(-0.74,0.03,z))
		player.cam.look_at(slot.hit.global_position)
		player.ray.force_raycast_update()
		check(player.ray.get_collider() == slot,"Aim at "+id+" on "+str(desk.position))
		slot.remove_item(player)
		check(game.held_device == id and not slot.device.visible,"Remove "+id)
		await physics_frame
		player.cam.look_at(slot.hit.global_position)
		player.ray.force_raycast_update()
		check(player.ray.get_collider() == slot,"Aim at empty "+id+" on "+str(desk.position))
		if id == "mouse":
			game._drop_held()
		else:
			slot.interact(player)
		check(game.held_device == "" and slot.device.visible,"Restore "+id)
	check(counts == {"monitor":5, "keyboard":4, "mouse":4},"Seats "+str(counts))
	for door in game.get_children():
		if door.get_script() == game.DoorScript:
			door.interact(player)
	await create_timer(0.65).timeout
	# Sweep the actual player capsule through each open doorway.
	for route in [
		[Vector3(-4.00,0.05,-1.23),Vector3(0,0,-2.62)],
		[Vector3(-1.9,0.05,3.85),Vector3(-2.66,0,0)],
		[Vector3(2,0.05,3.85),Vector3(2.55,0,0)],
	]:
		var pose := Transform3D(Basis(),route[0])
		var contact := KinematicCollision3D.new()
		var blocked = player.test_move(pose,route[1],contact)
		check(not blocked,"Door clearance "+str(route[0])+(" hit "+str(contact.get_collider()) if blocked else ""))
	await _check_accessories(game)
	await _check_rear(game)

	print("Office test ",counts," failures = ",failed)
	await game.shutdown(1 if failed else 0)

func _check_accessories(game: Node) -> void:
	var player = game.player
	check(get_nodes_in_group("receiver_ports").size() == 4, "One USB receiver per workstation")
	for socket in get_nodes_in_group("receiver_ports"):
		var desk := socket.get_parent()
		var mouse = socket.paired_mouse
		player.global_position = desk.to_global(Vector3(socket.position.x,0.02,1.15))
		player.cam.position.y = 0.88
		player.cam.look_at(socket.global_position)
		player.ray.force_raycast_update()
		check(player.ray.get_collider() == socket, "Crouched access to front USB")
		socket.remove_item(player)
		check(game.held_device == "receiver" and not mouse.device.get_node("Link").visible, "USB disconnect")
		check(not mouse.receiver_connected(),"No mouse input without receiver")
		socket.interact(player)
		check(mouse.receiver_connected(),"USB reconnect")
		var point: Vector3 = desk.get_node("CablePassage").global_position
		var ray := PhysicsRayQueryParameters3D.create(point+Vector3.UP*0.075,point-Vector3.UP*0.18)
		check(desk.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(),"Open cable passage")
	player.cam.position.y = 1.6
	for plate in get_nodes_in_group("ap_mounts"):
		check(not plate.visible and plate.collision_layer == 0,"No permanent AP bracket")
	for node in game.get_children():
		if node.get_script() == game.TrunkingScript:
			check(node.sockets.is_empty(), "No preinstalled wall sockets")
		if node.get_script() == game.StorageScript and node.shelf_id == "A":
			_check_crimper(game,node)
	var rack = game._racks[4]
	rack.toggle_door()
	var kvm = rack.install_device("kvm",3)
	rack.interact(player)
	await create_timer(1.1).timeout
	var tray = kvm.get_node("Chassis/Drawer")
	check(tray.position.z > 460 and is_equal_approx(tray.get_node("LCD").rotation.x,-PI/2),"Extended KVM")
	check(rack._door.close_blocked and not game.request_remove(rack),"Prevent closing or removing open KVM")
	tray.get_node("ControlSurface").interact(player)
	await create_timer(1.1).timeout
	check(is_zero_approx(tray.position.z) and not rack._door.close_blocked, "Retracted KVM")
	check(rack.detach_device() == kvm,"Remove KVM")
	kvm.free()

func key_event(code: int) -> InputEventKey:
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	return event

func _check_crimper(game: Node, shelf: Node) -> void:
	var player = game.player
	game.held_device = "crimper"
	for id in shelf.REELS:
		var reel_idx: int = shelf.items.find(id)
		var cord_idx: int = shelf.items.find(id.replace("reel","patch"))
		var plug_idx: int = shelf.items.find("rj45")
		var point: Vector3 = shelf._item_nodes[reel_idx].global_position
		player.global_position = point + shelf.global_transform.basis.z*1.35
		player.global_position.y = 0.02
		player.cam.look_at(point)
		var plugs: int = shelf.counts[plug_idx]
		var cords: int = shelf.counts[cord_idx]
		shelf.interact(player)
		var board = game.field.cabling.board
		board.advance()
		for side in 2:
			board.advance()
			for key in [1,2,3,6,5,4,7,8]: board.handle(key_event(KEY_1+key-1))
			board.advance()
			board.advance()
		check(shelf.counts[plug_idx] == plugs-2 and shelf.counts[cord_idx] == cords+1, "Patchcord "+id)
		check(game.reel_remaining(id) == 10000-shelf.Ports.length_cm(id.replace("reel","patch"),{}),"Wire length "+id)
		check(board.Mapping.test(shelf.patch_layout(cord_idx)).speed>=1000,"Factory pinout saved")
		shelf.interact(player)
		board = game.field.cabling.board
		board.advance()
		for side in 2:
			board.advance()
			for key in [1,2,3,6,5,4,7,8]:
				board.handle(key_event(KEY_0 if side and key==7 else KEY_1+key-1))
			board.advance()
			board.advance()
		check(board.Mapping.test(shelf.patch_layout(cord_idx)).speed==100,"Accept a missed pin on the second plug")
		var patch_point: Vector3 = shelf._item_nodes[cord_idx].global_position
		player.global_position = patch_point+shelf.global_basis.z*1.35
		player.global_position.y = 0.02
		player.cam.look_at(patch_point)
		game.held_device = "tester"
		shelf.interact(player)
		var tester = game.field.cabling.board
		check(tester and tester.report.note.contains("Przerwa 7"),"Diagnose custom patchcord with tester")
		if tester: tester.close()
		game.held_device = "crimper"
	game.held_device = ""

func _check_rear(game: Node) -> void:
	var player = game.player
	for rack in game._racks:
		var panel = rack.rear_panel
		var home: Transform3D = panel.transform
		var start: float = rack.position.z
		rack.toggle_wheels()
		await create_timer(1.0).timeout
		check(absf(start-rack.position.z)>1.0, "Service clearance "+rack.rack_name)
		var path_z: float = rack.to_global(Vector3(0,0,-rack.front_z-0.42)).z
		var path := Transform3D(Basis(), Vector3(-5.0,0.06,path_z))
		var hit := KinematicCollision3D.new()
		check(not player.test_move(path,Vector3(rack.position.x+5.0,0,0),hit),"Walk behind "+rack.rack_name+" "+str(hit.get_collider() if hit.get_collision_count() else ""))
		var eye: Vector3 = rack.to_global(Vector3(0,1.6-rack.position.y,-rack.front_z-0.58))
		player.global_position = eye - Vector3.UP*player.cam.position.y
		player.cam.look_at(panel.global_position)
		player.ray.force_raycast_update()
		check(player.ray.get_collider()==panel, "Reach rear of "+rack.rack_name)
		panel.interact(player)
		await create_timer(0.45).timeout
		check(game._held_side_panel==panel and panel.removed and not panel._parts.visible, "Detach rear")
		game._drop_held()
		check(game.held_device=="" and panel._loose and panel._parts.visible,"Drop rear")
		await physics_frame
		player.cam.look_at(panel.global_position+Vector3(0.08,0,0))
		player.ray.force_raycast_update()
		check(player.ray.get_collider()==panel, "Reach loose rear "+rack.rack_name)
		if rack.units in [42,12]:
			await _check_ports(game,rack,25 if rack.units==42 else 4)
		panel.interact(player)
		check(not game.install_held_side_panel(game._racks[1] if rack==game._racks[0] else game._racks[0]),"Reject wrong cabinet")
		rack.interact(player)
		check(not panel.removed and panel.transform.is_equal_approx(home) and game.held_device=="", "Restore rear")
		player.global_position = Vector3.ZERO
		rack.toggle_wheels()
		await create_timer(1.0).timeout
		check(is_equal_approx(start,rack.position.z),"Return rack to home")

func _plug_power(game,unit):
	var ports = preload("res://scripts/port_map.gd")
	var socket = game.SocketScript.new()
	socket.device_type = "power_socket"
	game.add_child(socket)
	socket.global_position = unit.global_position+Vector3(0.75,0,0)
	var feed = ports.ports_for(socket)[0]
	game.held_device = "cord_pc"
	check(game.field.attach(feed)=="","Connect mains")
	check(game.field.attach(ports.ports_for(unit).filter(func(p): return p.kind=="C14")[0])=="","Connect C14")
	return feed

func _check_ports(game: Node, rack: Node, slot: int) -> void:
	var player = game.player
	var unit = rack.install_device("kvm32",slot)
	var ports = unit.get_node("Chassis/Ports")
	var tray = unit.get_node("Chassis/Drawer")
	check(tray.get_node("LCD/Status").text.is_empty(),"No unpowered LCD")
	ports.select(5)
	check(ports.selected==0,"No channel selection without power")
	var kvm_feed = _plug_power(game,unit)
	var host = ports._sources()[0]
	var host_feed = _plug_power(game,host)
	host.press_power()
	await create_timer(2.6).timeout
	for i in 32:
		var pair = ports.get_child(i)
		for jack in ["VGA","USB_B"]:
			player.cam.look_at(pair.get_node(jack).global_position)
			player.ray.force_raycast_update()
			check(rack._at_rear() and rack._rear_ports()==ports and ports.hover==i,"Ray to %s %d %s" % [rack.rack_name,i+1,jack])
	rack.interact(player)
	rack.secondary_action()
	check(ports.links[31]==ports.VGA and ports.selected==31, "Video only")
	check(tray.get_node("LCD/Status").text.contains("BRAK USB"),"USB state")
	ports.use_screen()
	check(game.field.session.active and not game.field.session.keyboard,"VGA is view-only without USB")
	game.field.session.close()
	player.input_locked = true
	rack.remove_item(player)
	check(ports.links[31]==3 and ports.get_node("CH32/USB_B").visible,"USB patch")
	if not rack.is_door_open():
		rack.toggle_door()
	rack.toggle_kvm()
	await create_timer(1.1).timeout
	var surface = tray.get_node("ControlSurface")
	player.global_position = rack.to_global(Vector3(0,1.60-rack.position.y,rack.front_z+0.79))-Vector3.UP*player.cam.position.y
	for i in [0,15,31]:
		player.cam.look_at(tray.get_node("Key%d" % i).global_position+Vector3.UP*0.003)
		player.ray.force_raycast_update()
		check(player.ray.get_collider()==surface and surface._key()==i, "Pick button %d" % (i+1))
		surface.interact(player)
		check(ports.selected==i,"Select channel")
	surface.secondary_action()
	check(ports.selected==0 and tray.get_node("LCD/Status").text.contains("BRAK SYGNAŁU"),"Wrap to disconnected channel")
	surface.remove_item(player)
	check(ports.selected==31 and ports.links[31]==3,"Restore channel 32")
	var panel = tray.get_node("LCD/ControlSurface")
	panel.interact(player)
	check(game.field.session.active and game.field.session.mouse and game.field.session.keyboard,"Use connected KVM screen")
	if host.bios:
		host.finish_bios(false)
	game.field.session.sync()
	var open_key := InputEventKey.new()
	open_key.pressed = true
	for step in (1 if host.desktop.auth.selected().has("digest") else 2):
		for c in "test":
			open_key.keycode = c.to_upper().unicode_at(0)
			open_key.unicode = c.unicode_at(0)
			game.field.session.handle(open_key)
		open_key.keycode = KEY_ENTER
		open_key.unicode = 0
		game.field.session.handle(open_key)
	check(host.desktop.shell!=null,"Local login through KVM")
	open_key.keycode = KEY_F3
	game.field.session.handle(open_key)
	open_key.keycode = KEY_ENTER
	game.field.session.handle(open_key)
	check(host.desktop.shell.current==0,"Keyboard access to notes from the launcher")
	var previous := "" if rack.units==42 else "a"
	check(host.desktop.editor.text==previous,"Note persists on the host disk across restarts")
	var start: Vector2 = host.desktop.pointer.position
	var motion := InputEventMouseMotion.new()
	motion.relative = Vector2(30,20)
	game.field.session.handle(motion)
	check(host.desktop.pointer.position==start+motion.relative,"KVM mouse")
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_A
	key.unicode = 97
	game.field.session.handle(key)
	check(host.desktop.editor.text==previous+"a","KVM types on selected host")
	key.keycode = KEY_ESCAPE
	game.field.session.handle(key)
	player.input_locked = true
	rack.toggle_kvm()
	await create_timer(1.1).timeout
	if rack.units == 42:
		var server = rack.install_device("server",5)
		ports.hover = 9
		ports.patch(0)
		ports.patch(ports.VGA)
		check(ports.hosts[9]==server and ports.links[9]==ports.VGA, "Rack server as source")
		rack.detach_device().free()
		check(ports.hosts[9]==null and ports.links[9]==0 and ports.links[31]==3,"Disconnect only removed host")
	for feed in [host_feed,kvm_feed]:
		game.field.unplug(feed)
		game.held_device = ""
		game._update_held()
		feed.unit.queue_free()
	rack.detach_device().free()
	rack.toggle_door()
