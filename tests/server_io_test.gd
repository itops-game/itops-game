extends "res://tests/rack_interaction_test.gd"
## godot --headless --script res://tests/server_io_test.gd
const Sound := preload("res://scripts/machine_audio.gd")

func press(key: Key):
	var event := InputEventKey.new()
	event.keycode = key
	event.pressed = true
	field._input(event)

func click_port(kind: String):
	var view = field.view
	var idx: int = view.ports.find_custom(func(p): return p.kind==kind)
	check(idx>=0,"Available "+kind)
	if idx<0:
		return
	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	click.position = view._screen(idx)
	check(view._pick(click.position)==idx,"Pick "+kind)
	view.handle(click)

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	var rack = game._racks[0]
	rack.toggle_door()
	var ups = rack.install_device("ups_core",9)
	var sw = rack.install_device("switch",17)
	var server = rack.install_device("server",22)
	server.fit_stock_build()
	var bare = rack.install_device("server1",25)
	var gpu = rack.install_device("server_gpu",28)
	gpu.fit_stock_build()
	await create_timer(0.65).timeout

	look_at_u(rack,22)
	player.input_locked = false
	press(KEY_T)
	check(field.active and field.view.unit==server and field.view.ports[0].normal==Vector3.FORWARD,"T from bezel opens rear")
	press(KEY_F)
	check(field.view.ports[0].kind=="POWER","Front power still accessible")
	press(KEY_F)
	check(field.view.ports[0].kind=="RJ45","Return to rear")
	press(KEY_T)
	field.open(sw,Vector3.BACK)
	press(KEY_PAGEUP)
	check(field.view.unit==server and field.view.ports[0].kind=="RJ45","Browse from front of switch")
	field.view.close()
	field.open(bare)
	check(field.view.ports[0].kind=="EMPTY" and bare._slots.motherboard.visual.has_node("BlankIO"),"Empty chassis shows missing board")
	press(KEY_E)
	check(not field.pending and field.active,"No phantom socket")
	field.view.close()
	for unit in [server,gpu]:
		field.open(unit)
		for i in field.view.ports.size():
			var point: Vector2 = field.view._screen(i)
			check(point.y>81 and point.y<field.view.size.y-112 and field.view._pick(point)==i,"Reach every jack "+unit.case_id)
		var view = field.view
		var idx: int = view.ports.find_custom(func(p): return p.kind=="C14")
		view.zoom = 3.0
		view._choose(idx)
		check(view._pick(view._screen(idx)+Vector2(60,0))==idx,"Click off-centre on enlarged inlet")
		view.close()

	var bezel = look_at_u(rack,22)
	game.held_device = "cord_rack"
	check(field.attach(jack(ups,"C13"))=="","First power plug")
	field.context(bezel,true)
	check(field.view.ports[field.view.selected].kind=="C14","Select available inlet")
	click_port("C14")
	check(not field.active and Power.live(server) and not server._audio,"Standby is silent")
	field.open(server)
	press(KEY_F)
	click_port("POWER")
	field.view.close()
	var sound = server._audio
	check(sound.running and sound.idle.stream.loop and not sound.boot.stream.loop,"Start with separate boot and loop")
	var sequence = sound._sequence
	var kvm = rack.install_device("kvm",15)
	for connection in [["vga","VGA OUT","VGA IN"],["usb_ab","USB-A","USB-B"]]:
		game.held_device = connection[0]
		field.context(bezel,true)
		click_port(connection[1])
		check(field.pending and field.attach(jack(kvm,connection[2]))=="","Cable to KVM "+connection[0])
	game.held_device = "patch6a"
	field.context(bezel,true)
	click_port("RJ45")
	check(field.pending and field.attach(jack(sw,"RJ45"))=="","Server as first end of patch cable")
	pair("cord_rack",jack(ups,"C13",1),jack(server,"C14",1))
	field.unplug(jack(server,"C14"))
	game.held_device = ""
	check(sound._sequence==sequence and sound.running,"Hotplug and PSU failover do not restart audio")
	pair("cord_rack",jack(ups,"C13",2),jack(gpu,"C14"))
	gpu.press_power()
	check(gpu._audio.running and gpu._audio!=sound,"Each server has a separate spatial source")
	var pc = rack.DeviceFactory.make("pc_hv4")
	game.add_child(pc)
	pc.global_position = server.global_position+Vector3.RIGHT*0.68
	pair("cord_rack",jack(ups,"C13",3),jack(pc,"C14"))
	check(not pc._audio,"PC waits for power button")
	pc.press_power()
	player.input_locked = true
	await create_timer(3.1).timeout
	check(sound.post.stream!=null and pc._audio.post.stream!=null,"Both POST speakers sounded")
	check(pc._audio.idle.volume_db<sound.idle.volume_db-9 and pc._audio.boot.volume_db<sound.boot.volume_db-9,"Quieter PC")
	server.press_power()
	check(not sound.running and not sound.idle.playing and gpu._audio.running,"Shut down one server")
	Power.tick(field.occupied,800)
	check(not gpu._audio.running and not pc._audio.running,"Power loss silences all loads")

	check(bare.Post.diagnose(bare).is_empty() and server.Post.diagnose(server)==".","No POST without board, normal signal when ready")
	bare._slots.motherboard.comp = "motherboard"
	check(bare.Post.diagnose(bare)=="-.","CPU code")
	bare._slots.cpu.comp = "cpu"
	check(bare.Post.diagnose(bare)=="..","Cooler code")
	bare._slots.cooler.comp = "cooler"
	check(bare.Post.diagnose(bare)=="-..","Memory code")
	check(is_equal_approx(Sound._signal_clip("-..").get_length(),8*Sound.DOT_SECONDS),"Dash is three dots with gaps")
	print("Server I/O and audio failures = ",failures)
	await game.shutdown(failures)
