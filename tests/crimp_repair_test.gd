extends "res://tests/installation_test.gd"
const Wire := preload("res://scripts/wire_map.gd")
const Socket := preload("res://scripts/socket.gd")

func press(code: int):
	var event := InputEventKey.new()
	event.keycode = code
	event.pressed = true
	field.cabling.board.handle(event)

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	var shelf = game.get_children().filter(func(n): return n.get_script()==game.StorageScript and n.shelf_id=="A")[0]
	var i: int = shelf.items.find("patch5e")
	var plugs: int = shelf.items.find("rj45")
	var initial: int = shelf.plug_count()
	var point: Vector3 = shelf._item_nodes[i].global_position
	aim(point+shelf.global_basis.z*1.35,point)
	var bad := [0,1,2,3,4,5,6,-1]
	check(shelf.complete_patch(game,shelf.items.find("reel5e"),[Wire.STRAIGHT,bad],100),"Make damaged patch")
	var a = Socket.new()
	var b = Socket.new()
	game.add_child(a)
	game.add_child(b)
	a.position = Vector3(1,1,0)
	b.position = Vector3(1.99,1,0)
	var first = jack(a,"RJ45")
	var second = jack(b,"RJ45")
	game.held_device = "crimper"
	shelf.interact(player)
	check(field.cabling.board.mode=="repair","Select top cord")
	press(KEY_1)
	press(KEY_ESCAPE)
	check(shelf.patch_cm(i)==100 and shelf.patch_layout(i)[1]==bad,"No cut on selection alone")
	shelf.interact(player)
	press(KEY_2)
	press(KEY_ENTER)
	check(shelf.patch_cm(i)==97 and shelf.patch_layout(i)==[Wire.STRAIGHT,[]],"Cut only second end")
	press(KEY_ESCAPE)
	check(shelf.plug_count()==initial-2,"No consumption before crimp")
	game.held_device = ""
	shelf.interact(player)
	check(game.held_media.cut_end==1 and field.attach(first)!="" and not field.pending,"Unfinished lead cannot connect")
	shelf.interact(player)
	game.held_device = "crimper"
	shelf.interact(player)
	check(field.cabling.board.stage==0 and field.cabling.board.end==1,"Resume unfinished end")
	press(KEY_ENTER)
	for key in [1,2,3,6,5,4,7,8]: press(KEY_1+key-1)
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(not field.cabling.board and shelf.plug_count()==initial-3,"One fresh plug")
	check(shelf.patch_cm(i)==97 and game.reel_remaining("reel5e")==9900,"No second cut or reel consumption")
	game.held_device = "tester"
	shelf.interact(player)
	check(field.cabling.board.report.speed>=1000,"Repaired cable passes tester")
	press(KEY_ESCAPE)
	game.held_device = ""
	shelf.interact(player)
	check(shelf.patch_cm(i)==100 and shelf.patch_layout(i)==Wire.FACTORY,"Underlying cord unaffected")
	check(field.attach(first)=="" and field.attach(second).contains("0.97"),"No reach at 99 cm")
	b.position.x = 1.96
	check(field.attach(second)=="" and field.occupied[first.id].length_cm==97,"Connect at 96 cm")
	check(not field.can_move(b,Vector3.RIGHT*0.03),"Movement respects shorter lead")
	field.unplug(second)
	check(game.held_media.length_cm==97 and game.held_media.pinout==Wire.FACTORY,"Repair survives disconnection")
	shelf.interact(player)
	game.held_device = "crimper"
	shelf.counts[plugs] = 1
	shelf.interact(player)
	press(KEY_1)
	press(KEY_ENTER)
	press(KEY_ENTER)
	press(KEY_1)
	press(KEY_ENTER)
	press(KEY_ENTER)
	check(shelf.patch_cm(i)==94 and shelf.plug_count()==0 and shelf.patch_layout(i)[1]==Wire.STRAIGHT,"Last plug and cumulative shortening")
	check(Wire.test(shelf.patch_layout(i)).speed==0,"Can miswire replacement")
	shelf.interact(player)
	check(not field.cabling.board and shelf.patch_cm(i)==94,"No spare, no further repair")
	print("Plug replacement failures = ",failures)
	await game.shutdown(1 if failures else 0)
