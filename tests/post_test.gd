extends "res://tests/server_io_test.gd"
## godot --headless --script res://tests/post_test.gd
const Post := preload("res://scripts/post_codes.gd")

func key_event(code: Key) -> InputEventKey:
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = code
	return key

func send_password(desk,password := "test-34"):
	for letter in password:
		var event := key_event(letter.to_upper().unicode_at(0))
		event.unicode = letter.unicode_at(0)
		desk.send(event,true,true,false)
	desk.send(key_event(KEY_ENTER),true,true,false)

func sign_in(desk,password := "test-34"):
	check(desk.auth.mode=="login","OS boots to sign-in")
	if desk.text_mode: send_password(desk,desk.system.config.admin)
	var first: bool = not desk.auth.selected().has("digest")
	send_password(desk,password)
	if first:
		send_password(desk,password)
	check((desk.tty!=null if desk.text_mode else desk.shell!=null) and not desk.auth.visible,"Local account login")

func approve(desk):
	check(desk.auth.mode in ["uac","sudo"],"Require privilege confirmation")
	send_password(desk,"test-34" if desk.auth.needs_password() else "")
	check(not desk.auth.visible,"Authorize one operation")

func graphical_server(desk):
	if not desk.text_mode: return
	desk.system._execute("sudo apt install lunaris-desktop")
	approve(desk)
	desk.system._execute("exit")
	sign_in(desk)
	check(desk.shell!=null and not desk.tty,"Optional graphical server session")

func check_guide(rack):
	var drawer = game._service_bench.get_node("PostDrawer")
	var book = drawer.book
	var front: Vector3 = drawer.global_position
	var eye := front+Vector3(0,0.87,1.05)
	check(aim(eye,front)==drawer,"Select the closed drawer from standing height")
	book.interact(player)
	check(not book.taken and not book.visible and not book.collision_layer,"Manual locked inside")
	drawer.interact(player)
	check(not book.collision_layer,"Cannot collect while opening")
	await create_timer(0.55).timeout
	var body = aim(eye,book.global_position)
	check(body==book and book.visible,"Pick up the manual from the open drawer")
	body.interact(player)
	check(book.taken and book.reader and player.input_locked,"Book opens")
	var boards := []
	for i in Post.PROFILES.size():
		var profile: Dictionary = Post.PROFILES[i]
		var codes := {}
		book.reader._turn(i)
		for j in Post.LABELS.size():
			var pattern: String = profile.codes[j]
			check(not codes.has(pattern),"Unique code per fault")
			codes[pattern] = true
			if profile.type=="PC OEM":
				for other in Post.PROFILES:
					if other!=profile:
						check(not pattern in other.codes,"Distinct OEM POST "+profile.brand+" "+pattern)
			book.reader._play(j)
			check(book.reader.speaker.stream==Sound._signal_clip(pattern),"Book and firmware use the same sound")
		var probe = rack.DeviceFactory.make("server" if profile.type=="Serwer" else "pc_mesh")
		for id in profile.boards:
			probe._slots.motherboard.comp = id
			probe._slots.nvme.comp = ""
			probe._slots.cpu.comp = ""
			probe._slots.cooler.comp = ""
			probe._slots.ram0.comp = ""
			check(Post.diagnose(probe)==profile.codes[Post.Result.CPU],"Missing CPU on "+id)
			probe._slots.cpu.comp = "cpu"
			check(Post.diagnose(probe)==profile.codes[Post.Result.COOLER],"Missing cooler on "+id)
			probe._slots.cooler.comp = "cooler"
			check(Post.diagnose(probe)==profile.codes[Post.Result.RAM],"Missing RAM on "+id)
			probe._slots.ram0.comp = "ram"
			check(Post.diagnose(probe)==profile.codes[Post.Result.DISK],"Missing disk on "+id)
			probe._slots.nvme.comp = "nvme1" if profile.type=="Serwer" else "pc_m2_512"
			for slot in ["cpu","cooler","ram0","nvme"]:
				probe._slots[slot].faulty = true
				var fault: String = Post.diagnose(probe)
				probe._slots[slot].erase("faulty")
				var part: String = probe._slots[slot].comp
				probe._slots[slot].comp = ""
				check(fault==Post.diagnose(probe),"Same signal for absent or faulty "+slot+" on "+id)
				probe._slots[slot].comp = part
			check(Post.diagnose(probe)==profile.codes[Post.Result.OK],"Working board "+id)
			check(Post.profile(id)==i and not id in boards,"One profile per board "+id)
			boards.append(id)
		probe.free()
	for parts in [rack.Hardware.PARTS,rack.Hardware.PC.PARTS]:
		for id in parts:
			if parts[id].kind=="motherboard":
				check(id in boards,"Missing from book "+id)
	for id in ["dt_board4","dt_board5","hv_board4","hv_board5"]:
		var oem: Dictionary = Post.PROFILES[Post.profile(id)]
		var deltor: bool = id.begins_with("dt")
		check(oem.brand==("Deltor" if deltor else "Havron"),"Correct OEM page "+id)
		for j in Post.LABELS.size():
			check(oem.codes[j].begins_with(".." if deltor else "-."),"Brand prefix "+id)
	check(boards.size()==12 and Post.PROFILES.size()==6,"All platforms")
	book.reader._input(key_event(KEY_ESCAPE))
	check(not book.reader and not player.input_locked,"Return from book")
	player.input_locked = true
	check(aim(eye,drawer.global_position)==drawer,"Aim at drawer to close")
	drawer.interact(player)
	await create_timer(0.55).timeout
	check(drawer.global_position.is_equal_approx(front),"Drawer returned to cabinet")
	drawer.interact(player)
	await create_timer(0.55).timeout
	check(drawer.opened and not book.visible and not book.collision_layer,"No duplicate manual")
	drawer.interact(player)
	await create_timer(0.55).timeout
	player.input_locked = false
	look_at_u(rack,22)
	book._input(key_event(KEY_B))
	check(book.reader.page==0,"Automatically open the aimed machine's page")
	book.reader._input(key_event(KEY_B))
	player.input_locked = true

func check_drives(rack):
	var server = rack.DeviceFactory.make("server_gpu")
	server.fit_stock_build()
	var expected := {"cpu2":"-.","cooler2":"..","ram9":"-..","bay1":".--"}
	for slot in expected:
		server._slots[slot].faulty = true
		check(Post.diagnose(server)==expected[slot],"Fault in secondary part "+slot)
		server._slots[slot].erase("faulty")
	server._slots.nvme.comp = ""
	server._slots.bay0.comp = "hdd_sled"
	server._slots.bay1.comp = "ssd_adapter"
	server._slots.pcie.comp = "nvme_card"
	check(Post.check(server)==Post.Result.DISK,"Empty carriers and expansion cards are not disks")
	for drive in ["hdd4","ssd1","hdd","ssd"]:
		server._slots.bay0.comp = drive
		check(Post.check(server)==Post.Result.OK,"Bay drive "+drive)
	server._slots.bay0.comp = ""
	for slot in server.M2_SLOTS:
		server._slots[slot].comp = "nvme4"
		check(Post.check(server)==Post.Result.OK,"Expansion drive "+slot)
		server._slots[slot].comp = ""
	server.free()

func wait_phase(unit: Node, expected: int) -> void:
	var deadline := create_timer(5.5)
	while unit.phase!=expected and deadline.time_left>0:
		await process_frame
	check(unit.phase==expected,"Timed out waiting for %s phase %d" % [unit.case_id,expected])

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
	var ups = rack.install_device("ups_core",12)
	var kvm = rack.install_device("kvm",20)
	var server = rack.install_device("server",22)
	server.fit_stock_build()
	server._slots.ram0.comp = ""
	server._slots.ram1.comp = ""
	var pc = rack.DeviceFactory.make("pc_hv4")
	game.add_child(pc)
	pc.drop_loose_server(rack.to_global(Vector3(0.82,0.65,1.25)),rack.global_rotation.y)
	pc._slots.ram0.comp = ""
	pc._slots.ram1.comp = ""
	var monitor = get_nodes_in_group("desk_slots").filter(func(slot): return slot.device_type=="monitor")[0]
	monitor.global_position = pc.global_position+Vector3.UP*0.42
	var lcd = monitor.device.get_node("Screen").material_override
	var video = kvm.get_node("Chassis/Drawer/LCD/Video").material_override
	check(not lcd.albedo_texture,"Unwired monitor starts dark")
	pair("cord_rack",jack(ups,"C13"),jack(server,"C14"))
	pair("cord_rack",jack(ups,"C13",1),jack(pc,"C14"))
	pair("cord_rack",jack(ups,"C13",2),jack(monitor,"C14"))
	pair("cord_rack",jack(ups,"C13",3),jack(kvm,"C14"))
	pair("vga",jack(server,"VGA OUT"),jack(kvm,"VGA IN"))
	pair("hdmi",jack(pc,"HDMI OUT"),jack(monitor,"HDMI IN"))
	await create_timer(0.7).timeout
	check_drives(rack)
	await check_guide(rack)
	pc._slots.motherboard.comp = ""
	pc.press_power()
	check(not Power.online(pc) and not pc._audio and pc.phase==pc.Phase.OFF and pc.last_code.is_empty(),"No boot or retry without board")
	pc._slots.motherboard.comp = "hv_board4"
	check(not Power.online(pc) and not lcd.albedo_texture,"No automatic boot")
	var btn: Vector3 = pc.to_global(pc.PC_BUTTON)
	var hit = aim(btn+pc.global_basis.z*0.63,btn)
	check(hit.get("server")==pc and hit.get_prompt().contains("Zasilanie PC"),"Wired physical button")
	hit.interact(player)
	server.press_power()
	check(Power.online(pc) and not Power.ready(pc) and not lcd.albedo_texture,"PC performing POST")
	await wait_phase(pc,pc.Phase.RETRY)
	check(pc.phase==pc.Phase.RETRY and pc.last_code=="-..-" and not pc._audio.running,"OEM RAM failure and restart delay")
	await wait_phase(server,server.Phase.RETRY)
	check(server.phase==server.Phase.RETRY and server.last_code=="-.." and not server._audio.running,"Server RAM failure with different code")
	check(not lcd.albedo_texture and not video.albedo_texture,"No video on failed POST")
	await wait_phase(pc,pc.Phase.TEST)
	await wait_phase(server,server.Phase.TEST)
	check(pc.phase==pc.Phase.TEST and pc._audio.running and server.phase==server.Phase.TEST and server._audio.running,"Both restarted")
	await wait_phase(pc,pc.Phase.RETRY)
	pc.press_power()
	await wait_phase(server,server.Phase.RETRY)
	field.unplug(jack(server,"C14"))
	game.held_device = ""
	await create_timer(3.2).timeout
	check(not Power.online(pc) and not Power.online(server) and not pc._audio.running and not server._audio.running,"Button and loss of power cancel retries")
	pc._slots.ram0.comp = "pc_ram4_8"
	pc._slots.nvme.comp = ""
	pc.press_power()
	await wait_phase(pc,pc.Phase.RETRY)
	check(pc.last_code=="-.-.." and not lcd.albedo_texture,"No disk prevents video and triggers retry")
	pc._slots.sata.comp = "pc_ssd1"
	pc._slots.sata.faulty = true
	await wait_phase(pc,pc.Phase.TEST)
	await wait_phase(pc,pc.Phase.RETRY)
	check(pc.last_code=="-.-.." and pc._audio.post.stream==Sound._signal_clip("-.-.."),"Faulty disk uses same beep")
	pc.press_power()
	pc._slots.sata.erase("faulty")
	server._slots.ram0.comp = "ram5_64"
	pair("cord_rack",jack(ups,"C13"),jack(server,"C14"))
	field.open(pc)
	check(field.view.ports[field.view.selected].kind=="POWER","PC panel preselects power")
	click_port("POWER")
	field.view.close()
	player.input_locked = true
	server.press_power()
	check(not lcd.albedo_texture and not video.albedo_texture,"No video before POST")
	await wait_phase(server,server.Phase.READY)
	check(Power.ready(pc) and Power.ready(server) and lcd.albedo_texture and video.albedo_texture,"Monitor and KVM after POST")
	field.unplug(jack(monitor,"C14"))
	check(not lcd.albedo_texture and Power.ready(pc),"No monitor power")
	game.held_device = ""
	pair("cord_rack",jack(ups,"C13",2),jack(monitor,"C14"))
	check(lcd.albedo_texture!=null,"Powered display restores picture")
	field.unplug(jack(pc,"HDMI OUT"))
	server.press_power()
	check(not lcd.albedo_texture and not video.albedo_texture,"Video loss on unplug and shutdown")
	print("POST and guide failures = ",failures)
	await game.shutdown(failures)
