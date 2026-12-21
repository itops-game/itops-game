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
	print("Office test ",counts," failures = ",failed)
	quit(1 if failed else 0)
