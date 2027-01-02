extends "res://tests/cabling_test.gd"

func key(code,fast=false):
	var e = InputEventKey.new()
	e.pressed = true
	e.keycode = code
	e.shift_pressed = fast
	field._input(e)

func add_socket(duct,x):
	await physics_frame
	var point = duct.to_global(Vector3(x,0,0))
	var hit = aim(point+duct.global_basis.z*0.8,point)
	game.held_device = "lan_socket"
	check(hit==duct,"Target raceway")
	duct.interact(player)
	check(game.held_device=="","Place socket on mounted duct")
	var socket = duct.sockets.back()
	socket.interact(player)
	return socket

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	Engine.time_scale = 3.0
	game.has_screwdriver = true
	var tools = field.cabling
	var wall = aim(Vector3(7,1.96,1.1),Vector3(7,1.96,2.4))
	game.held_device = "duct40"
	field.context(wall,true)
	var origin = tools.preview.global_position
	key(KEY_RIGHT)
	key(KEY_W,true)
	check(is_equal_approx(tools.preview.global_position.y,origin.y+0.05) and is_equal_approx(tools.preview.global_position.x,origin.x-0.01),"Keyboard adjustment in wall coordinates")
	key(KEY_V)
	check(tools.vertical,"Rotate preview")
	key(KEY_ESCAPE)
	check(not tools.preview and game.held_device=="duct40","Cancel retains item")
	field.context(wall,true)
	key(KEY_V)
	key(KEY_E)
	check(not tools.preview and not game.held_device,"Confirm template")
	var duct = game.get_children().filter(func(node):return node.get_script()==tools.Fixture)[0]
	await fasten(duct)
	var left = await add_socket(duct,-0.27)
	var right = await add_socket(duct,0.27)
	var a = Ports.ports_for(left,true)
	var b = Ports.ports_for(right,true)
	check(left.trunk==duct and right.trunk==duct,"Parent socket association")
	duct.remove_item(player)
	check(not duct.is_queued_for_deletion(),"Remove sockets before duct")
	game.held_device = "reel6a"
	duct.cover.show()
	check(tools.choose(a[0],false)!="" and not tools.start,"Closed duct cannot start a cable")
	duct.cover.hide()
	for i in 2:
		check(tools.choose(a[i],false)=="","Start run")
		check(tools.choose(b[i],false)=="","Auto route on installed channel")
		var wire = tools.runs[-1]
		check(wire.sections==[duct] and wire.lanes[duct.get_instance_id()]==i,"Lowest free lane")
		for pt in wire.waypoints.slice(1,-1):
			var local = duct.to_local(pt)
			check(local.y<0 and absf(local.x)<0.36 and local.z<duct.depth,"Mid-span cable stays low and inside")
		while wire.laying: await process_frame
	var first = tools.runs[0]
	var second = tools.runs[1]
	tools.detach(first)
	check(tools.Path.lane(duct)==0 and second.lanes[duct.get_instance_id()]==1,"Reuse lane after removal")
	tools.detach(second)
	game.held_device = ""
	left.remove_item()
	check(duct.sockets==[right],"Removing one socket does not slide the other")
	var far = tools.Fixture.new()
	game.add_child(far)
	far.global_transform = duct.global_transform
	far.position.x -= 1.25
	far.setup(tools,"duct40")
	far.stage = 3
	far.finish()
	var remote = await add_socket(far,0.25)
	var c = Ports.ports_for(remote,true)
	game.held_device = "reel6a"
	var stock = game.reel_remaining("reel6a")
	tools.choose(b[0],false)
	check(tools.choose(c[0],false)!="" and game.reel_remaining("reel6a")==stock,"Reject air gap without spending cable")
	far.position.x += 0.23
	check(tools.choose(c[0],false)!="" and game.reel_remaining("reel6a")==stock,"Reject short missing section")
	far.position.x += 0.02
	check(tools.choose(c[0],false)=="" and tools.runs[0].sections==[duct,far],"Contiguous ducts route automatically")
	print("Duct placement failures = ",failures)
	await game.shutdown(1 if failures else 0)
