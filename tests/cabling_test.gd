extends "res://tests/installation_test.gd"
const Socket := preload("res://scripts/socket.gd")
const Power := preload("res://scripts/device_power.gd")

func place(x,kind):
	var body = aim(Vector3(x,1.96,1.1),Vector3(x,1.96,2.4))
	check(body and body.get_meta("surface","")=="wall","Aim at partition")
	await field.cabling.plan(body,kind)
	for node in game.get_children():
		if node.get_script()==field.cabling.Fixture and node.item==kind: return node
	return null

func fasten(part):
	game.held_device = ""
	part.interact(player)
	check(part.count==0,"No drilling with bare hands")
	var before = player.cam.global_transform
	var zoom = player.cam.fov
	var dock = get_nodes_in_group("tool_docks").filter(func(t):return t.device_type=="drill")[0]
	dock.interact(player)
	check(game.has_drill and game.held_device=="" and not dock.tool.visible,"Drill on belt")
	for tool in ["","anchors",""]:
		game.held_device = tool
		for i in part.markers.size(): await part.interact(player)
	dock.interact(player)
	check(not game.has_drill and dock.tool.visible,"Drill returned")
	check(before.is_equal_approx(player.cam.global_transform) and zoom==player.cam.fov,"Restore camera after fastening")
	check(part.stage==3,"Drilled, anchored, fastened")

func punch(port,order):
	game.held_device = "krone"
	var tools = field.cabling
	field.open(port.unit)
	field.view._apply(false)
	check(not field.active and tools.board!=null,"Open IDC")
	var board = tools.board
	board.standard = order
	board.advance()
	while board.lsa.busy: await process_frame
	check(board.lsa.seated==1 and board.stage==0,"Seat cable before stripping")
	board.advance()
	while board.lsa.busy: await process_frame
	check(board.stage==1,"Strip before punching")
	var e = InputEventKey.new()
	e.pressed = true
	for color in board.ORDER[order]:
		e.keycode = KEY_1+board.DRAW_ORDER.find(color)
		field._input(e)
	check(board.pins==board.ORDER[order],"Physical conductor keys select the requested order")
	e.keycode = KEY_ENTER
	field._input(e)
	check(board.lsa.busy,"Punch animated before securing")
	while tools.board: await process_frame
	player.input_locked = true

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	var tools = field.cabling
	Engine.time_scale = 3.0
	game.has_screwdriver = true
	var rack = game._racks[7]
	for i in 4: tools.unmount(rack)
	check(tools.stored==rack and not rack.visible,"Take down cabinet")
	var plate = await place(4.2,"rack")
	await fasten(plate)
	check(not tools.stored and rack.visible and rack.position.x>4,"Reuse cabinet")
	var duct = await place(7.35,"duct40")
	await fasten(duct)
	game.has_drill = true
	var hole = await place(6.80,"bore")
	var socket = Socket.new()
	game.add_child(socket)
	socket.position = Vector3(7.86,1.96,2.315)
	socket.rotation.y = PI
	var panel = rack.DeviceFactory.make("patch")
	game.add_child(panel)
	panel.position = Vector3(6.6,1.96,2.77)
	var p = jack(socket,"RJ45")
	var q = jack(panel,"RJ45")
	socket.faceplate_off = true
	game.held_device = "reel5e"
	check(tools.choose(p,false)=="","Select wall socket")
	tools.via(duct)
	check(not tools.reachable(tools.endpoint(p),tools.endpoint(q)),"Solid wall blocks direct wire")
	duct.cover.show()
	check(tools.choose(q,false)!="","Closed duct blocks wire")
	duct.cover.hide()
	tools.via(hole)
	check(tools.choose(q,false)=="" and tools.runs.size()==1,"Cross partition via bore")
	var line = tools.runs[0]
	check(line.sections==[duct,hole],"Only a connected duct and sleeve can cross the wall")
	while line.laying: await process_frame
	check(line.mesh and not line.valid_link() and game.reel_remaining("reel5e")<10000,"Unterminated line uses stock")
	await punch(p,0)
	await punch(q,1)
	check(line.valid_link() and line.pin_map(0)==2,"Tester detects mixed A and B")
	await punch(p,1)
	check(line.valid_link(),"Matching ends")
	game.held_device = "tester"
	field.open(panel)
	field.view._apply(false)
	check(tools.board.mode=="test","Tester from panel view")
	tools.board.close()
	player.input_locked = true
	socket.faceplate_off = false
	var devices = []
	for port in [p,q]:
		var power = Socket.new()
		power.device_type = "power_socket"
		game.add_child(power)
		power.position = Ports.world(port)+Vector3.UP*0.4
		var device = rack.DeviceFactory.make("router" if port.id==p.id else "switch")
		game.add_child(device)
		device.position = power.position+Vector3.RIGHT*0.2+Vector3.BACK*(-0.55 if port.id==p.id else 0.55)
		pair("cord_pc",jack(power,"230 V"),jack(device,"C14"))
		pair("patch6a",jack(device,"RJ45"),port)
		devices.append(device)
	check(devices[1].get_meta("internet",false),"Internet through terminated passive link")
	check(devices[1].get_meta("lan_paths")[0].cable=="patch5e","Slowest permanent segment")
	line.terminations[1][7] = -1
	Power.refresh(field.occupied)
	var route = preload("res://scripts/network_discovery.gd").wired_internet(devices[1],"",40000,false)
	check(route.get("mbps")==100 and devices[1].get_meta("internet"),"Open pin 8 yields 100BASE-TX through panel")
	line.terminations[1][1] = -1
	Power.refresh(field.occupied)
	check(not devices[1].get_meta("internet"),"Open pin 2 kills link")
	line.terminations[1] = [0,1,2,3,4,5,6,7]
	Power.refresh(field.occupied)
	check(devices[1].get_meta("internet"),"Repaired IDC restores link")
	check(not socket.get_meta("links").has(jack(socket,"RJ45",1).id),"Other port isolated")
	field.unplug(p)
	game.held_media = {"pinout":[line.Mapping.STRAIGHT,[0,1,2,3,4,5,6,-1]]}
	pair("patch6a",jack(devices[0],"RJ45"),p)
	check(devices[1].get_meta("lan_paths")[0].limit==100,"Bad plug caps good circuit")
	field.unplug(p)
	check(game.held_media.get("pinout",[])[1][7]==-1,"Fault follows unplugged cord")
	check(not devices[1].get_meta("internet",false),"Unplug breaks circuit")
	game.held_device = ""
	field.unplug(q)
	tools.detach(line)
	check(not duct.runs and socket.get_meta("wired")==0,"Remove installation")
	print("Cabling failures = ",failures)
	await game.shutdown(1 if failures else 0)
