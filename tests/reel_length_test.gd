extends "res://tests/crimp_repair_test.gd"

func click_at(x: float, y: float):
	var board = field.cabling.board
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = board.size/2+(Vector2(x,y)-Vector2(470,285))*board.scale_ui()
	board.handle(event)

func crimp(cm: int):
	var board = field.cabling.board
	check(board.input_cm()==cm,"Selected %d cm" % cm)
	press(KEY_ENTER)
	check(board.stage==0 and board.length_cm==cm,"Locked length")
	for side in 2:
		press(KEY_ENTER)
		for key in [1,2,3,6,5,4,7,8]: press(KEY_1+key-1)
		press(KEY_ENTER)
		press(KEY_ENTER)
	check(not field.cabling.board,"Both ends finished")

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	var shelf = game.get_children().filter(func(n): return n.get_script()==game.StorageScript and n.shelf_id=="A")[0]
	var reel: int = shelf.items.find("reel6a")
	var cord: int = shelf.items.find("patch6a")
	var plugs: int = shelf.plug_count()
	var point: Vector3 = shelf._item_nodes[reel].global_position
	aim(point+shelf.global_basis.z*1.35,point)
	game.held_device = "crimper"
	shelf.interact(player)
	click_at(90,310)
	crimp(50)
	check(shelf.remaining_cm(reel)==9950 and shelf.patch_cm(cord)==50,"50 cm from 100 m")
	shelf.interact(player)
	press(KEY_1)
	press(KEY_COMMA)
	press(KEY_5)
	crimp(150)
	check(shelf.remaining_cm(reel)==9800 and shelf.patch_cm(cord)==150,"Polish decimal input")
	shelf.interact(player)
	click_at(710,310)
	crimp(500)
	check(shelf.remaining_cm(reel)==9300 and shelf.patch_cm(cord)==500,"5 m from same reel")
	check(game.reel_remaining("reel5e")==10000,"Independent reels")
	shelf.interact(player)
	press(KEY_0)
	press(KEY_ENTER)
	check(field.cabling.board.stage<0,"Zero rejected")
	press(KEY_DELETE)
	for key in [KEY_9,KEY_3,KEY_PERIOD,KEY_0,KEY_1,KEY_ENTER]: press(key)
	check(field.cabling.board.stage<0,"One cm over remaining stock rejected")
	press(KEY_BACKSPACE)
	press(KEY_ENTER)
	check(field.cabling.board.length_cm==9300,"Exact remaining stock")
	press(KEY_ESCAPE)
	check(shelf.remaining_cm(reel)==9300 and shelf.plug_count()==plugs-6,"Cancel leaves materials")
	shelf.interact(player)
	click_at(510,180)
	press(KEY_3)
	press(KEY_7)
	crimp(37)
	check(shelf.remaining_cm(reel)==9263 and shelf.stock_label(reel).contains("92,63 m"),"Centimetre entry and shelf label")
	shelf.interact(player)
	click_at(135,515)
	crimp(9263)
	check(shelf.remaining_cm(reel)==0 and shelf.plug_count()==plugs-10,"Use entire remainder")
	shelf.interact(player)
	check(not field.cabling.board and not shelf.complete_patch(game,reel,Wire.FACTORY,1),"Empty reel blocked")
	check(shelf.plug_count()==plugs-10,"No plug lost on failed job")
	point = shelf._item_nodes[cord].global_position
	aim(point+shelf.global_basis.z*1.35,point)
	for cm in [9263,37,500,150,50]:
		game.held_device = ""
		shelf.interact(player)
		check(game.held_media.get("length_cm")==cm,"Length stays with stacked patchcord")
	print("Reel length failures = ",failures)
	await game.shutdown(1 if failures else 0)
