extends "res://tests/post_test.gd"
## godot --headless --script res://tests/bios_test.gd

func send(key: Key) -> void:
	root.push_input(key_event(key))

func check_boards(rack):
	var keys := {"Velqiron":KEY_DELETE,"Orvexa":KEY_F1,"Havron":KEY_F10,"Deltor":KEY_F2}
	for profile in Post.PROFILES:
		var server: bool = profile.type=="Serwer"
		var unit = rack.DeviceFactory.make("server" if server else "pc_dt4")
		game.add_child(unit)
		if server:
			unit.fit_stock_build()
		var slot := "pcie" if server else "graphics"
		for board in profile.boards:
			unit._slots.motherboard.comp = board
			check(Post.check(unit)==Post.Result.OK,"GPU optional on "+board)
			unit._slots[slot].comp = "gpu" if server else "pc_gfx8"
			check(Post.check(unit)==Post.Result.OK,"Working GPU on "+board)
			unit._slots[slot].faulty = true
			check(Post.diagnose(unit)==profile.codes[Post.Result.GPU],"GPU signal on "+board)
			unit._slots[slot].erase("faulty")
			unit._slots[slot].comp = ""
			var bios = preload("res://scripts/bios.gd").new()
			unit.add_child(bios)
			check(bios.model==Post.model(board) and bios.setup_key==keys[profile.brand],"Board splash "+board)
			bios.enter()
			for i in bios.tabs.size():
				check(bios.rows.size()>0,"Firmware page "+str(i))
				bios.handle(KEY_RIGHT)
			bios.free()
		unit.free()
	var gpu = rack.DeviceFactory.make("server_gpu")
	gpu.fit_stock_build()
	gpu._slots.gpu5.faulty = true
	check(Post.check(gpu)==Post.Result.GPU,"Test all six GPU slots")
	gpu._slots.gpu5.comp = ""
	check(Post.check(gpu)==Post.Result.OK,"Empty GPU slot ignored")
	gpu.free()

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
	check_boards(rack)
	rack.toggle_door()
	var ups = rack.install_device("ups_core",12)
	var kvm = rack.install_device("kvm",20)
	var server = rack.install_device("server",22)
	server.fit_stock_build()
	var ports = kvm.get_node("Chassis/Ports")
	var peer = rack.install_device("switch",27)
	var pc = rack.DeviceFactory.make("pc_hv5")
	game.add_child(pc)
	pc.drop_loose_server(rack.to_global(Vector3(0.82,0.65,1.25)),rack.global_rotation.y)
	var monitor = get_nodes_in_group("desk_slots").filter(func(slot): return slot.device_type=="monitor")[0]
	monitor.global_position = pc.global_position+Vector3.UP*0.42
	var lcd = monitor.device.get_node("Screen").material_override
	var video = kvm.get_node("Chassis/Drawer/LCD/Video").material_override
	pair("cord_rack",jack(ups,"C13"),jack(server,"C14"))
	pair("cord_rack",jack(ups,"C13",1),jack(pc,"C14"))
	pair("cord_rack",jack(ups,"C13",2),jack(monitor,"C14"))
	pair("cord_rack",jack(ups,"C13",3),jack(kvm,"C14"))
	pair("cord_rack",jack(ups,"C13",4),jack(peer,"C14"))
	pair("patch6a",jack(pc,"RJ45"),jack(peer,"RJ45"))
	pair("vga",jack(server,"VGA OUT"),jack(kvm,"VGA IN"))
	pair("hdmi",jack(pc,"HDMI OUT"),jack(monitor,"HDMI IN"))
	pc._slots.graphics.faulty = true
	pc.press_power()
	await wait_phase(pc,pc.Phase.RETRY)
	check(pc.last_code=="-..-." and not pc.bios and not lcd.albedo_texture,"Broken GPU prevents splash")
	pc._slots.graphics.comp = ""
	await wait_phase(pc,pc.Phase.READY)
	check(lcd.albedo_texture==pc.bios.get_texture(),"HDMI shows firmware after retry")
	check(not peer.get_meta("links").is_empty(),"LAN initially enabled")
	field.open(pc)
	send(KEY_F2)
	check(field.active and not pc.bios.setup,"Wrong OEM key ignored")
	send(KEY_F10)
	check(not field.active and pc.bios.setup and field.console.visible and player.input_locked,"Havron setup from power panel")
	for i in 5:
		send(KEY_RIGHT)
	send(KEY_ENTER)
	send(KEY_DOWN)
	send(KEY_DOWN)
	send(KEY_ENTER)
	check(pc.bios.draft.boot=="nvme" and pc.bios.draft.delay==12,"Drive priority and delay")
	send(KEY_F9)
	send(KEY_ENTER)
	check(pc.bios.draft.boot=="","Defaults")
	send(KEY_UP)
	send(KEY_UP)
	send(KEY_ENTER)
	send(KEY_LEFT)
	send(KEY_ENTER)
	send(KEY_DOWN)
	send(KEY_ENTER)
	send(KEY_DOWN)
	send(KEY_ENTER)
	send(KEY_F10)
	send(KEY_ENTER)
	check(pc.phase==pc.Phase.TEST and not field.console.visible and not lcd.albedo_texture,"Save and reboot")
	await wait_phase(pc,pc.Phase.READY)
	check(pc.bios.draft.boot=="nvme" and pc.bios.draft.fans==2 and pc.bios.draft.restore,"Settings survived reboot")
	check(peer.get_meta("links").is_empty() and pc._audio.idle.pitch_scale>1.05,"LAN disabled and performance fan profile")
	pc.bios.remaining = 0.01
	await process_frame
	await process_frame
	check(not pc.bios and lcd.albedo_texture and not player.input_locked,"Desktop after timeout")
	field.unplug(jack(pc,"C14"))
	game.held_device = ""
	pair("cord_rack",jack(ups,"C13",1),jack(pc,"C14"))
	check(pc.phase==pc.Phase.TEST,"Automatic start after mains restored")
	server.press_power()
	await wait_phase(server,server.Phase.READY)
	check(video.albedo_texture==server.bios.get_texture(),"KVM displays splash")
	look_at_u(rack,22)
	send(KEY_DELETE)
	check(not field.console.visible,"No BIOS input via VGA alone")
	pair("usb_ab",jack(server,"USB-A"),jack(kvm,"USB-B"))
	send(KEY_DELETE)
	check(field.console.visible and field.console.host==server and server.bios.setup,"Selected KVM channel")
	for i in 4:
		send(KEY_RIGHT)
	check(server.bios.tabs[4]=="Zarządzanie" and server.bios.rows[5][1].contains("AC OK") and server.bios.rows[6][1].contains("Brak zasilania"),"Server management and PSU inputs")
	send(KEY_RIGHT)
	send(KEY_RIGHT)
	check(server.bios.tabs[6]=="Dziennik" and server.bios.rows[0][1].contains(Post.LABELS[0]),"Server POST history")
	send(KEY_LEFT)
	send(KEY_LEFT)
	send(KEY_ENTER)
	send(KEY_ESCAPE)
	send(KEY_ENTER)
	check(not server.bios and not field.console.visible and server.bios_settings.is_empty() and not player.input_locked,"Discard changes")
	var center: Vector3 = monitor.device.get_node("Screen").global_position
	check(aim(center+monitor.global_basis.z*0.41,center)==monitor,"Aim at monitor")
	send(KEY_F10)
	check(field.console.visible,"Reenter PC from monitor")
	field.unplug(jack(monitor,"C14"))
	await process_frame
	await process_frame
	check(not lcd.albedo_texture and not field.console.visible and not player.input_locked,"Display loss releases player")
	pc.press_power()
	server.press_power()
	await create_timer(0.55).timeout
	print("BIOS and GPU failures = ",failures)
	await game.shutdown(failures)
