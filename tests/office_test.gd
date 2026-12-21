extends SceneTree
## godot --headless --script res://tests/office_test.gd
var failed := 0

func _initialize():
	run.call_deferred()

func check(ok:bool, msg:String):
	if not ok:
		failed += 1
		push_error(msg)

func run():
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	var player = game.player
	player.input_locked = true
	await physics_frame
	await physics_frame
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

	print("Office test ",counts," failures = ",failed)
	quit(1 if failed else 0)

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
		mouse._test_mouse()
		check(mouse.cursor == null,"No mouse input without receiver")
		socket.interact(player)
		mouse.interact(player)
		check(mouse.cursor != null and player.input_locked, "USB reconnect")
		if mouse.cursor:
			var motion := InputEventMouseMotion.new()
			motion.relative = Vector2(40,20)
			mouse._input(motion)
			check(mouse.cursor.position.x > 0 and mouse.cursor.position.y < 0, "Mouse movement")
			mouse._end_test()
			player.input_locked = true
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

func _check_crimper(game: Node, shelf: Node) -> void:
	var player = game.player
	game.held_device = "crimper"
	for id in shelf.PATCH_LENGTH:
		var reel_idx: int = shelf.items.find(id)
		var cord_idx: int = shelf.items.find(id.replace("reel","patch"))
		var plug_idx: int = shelf.items.find("rj45")
		var point: Vector3 = shelf._item_nodes[reel_idx].global_position
		player.global_position = point + shelf.global_transform.basis.z*1.35
		player.global_position.y = 0.02
		player.cam.look_at(point)
		var plugs: int = shelf.counts[plug_idx]
		var cords: int = shelf.counts[cord_idx]
		for step in 4:
			check(shelf.get_prompt().contains("%d/4" % (step+1)), "Crimper step "+str(step+1))
			shelf.interact(player)
		check(shelf.counts[plug_idx] == plugs-2 and shelf.counts[cord_idx] == cords+1, "Patchcord "+id)
		check(game.reel_metres.get(id) == 100-shelf.PATCH_LENGTH[id],"Wire length "+id)
	game.held_device = ""
