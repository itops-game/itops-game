extends "res://tests/post_test.gd"
## godot --headless --script res://tests/screen_test.gd

func type_text(value: String):
	for letter in value:
		var event := key_event(letter.to_upper().unicode_at(0))
		event.unicode = letter.unicode_at(0)
		root.push_input(event)

func click():
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.pressed = true
	root.push_input(button,true)
	button.pressed = false
	root.push_input(button,true)

func point(desktop, pos: Vector2):
	var motion := InputEventMouseMotion.new()
	motion.relative = pos-desktop.pointer.position
	root.push_input(motion,true)

func placed(rect: Rect2,window: Control) -> Rect2:
	return Rect2(rect.position+window.position,rect.size)

func hit(desk,rect: Rect2):
	point(desk,rect.get_center())
	click()

func button_down(pressed: bool):
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	root.push_input(event,true)

func check_windows(desk):
	var shell = desk.shell
	check(shell.current==-1 and not desk.editor.is_visible_in_tree(),"Start at the desktop")
	type_text("ignored")
	check(desk.editor.text.is_empty(),"Desktop does not type into hidden windows")
	hit(desk,shell.start_button())
	check(shell.menu,"Open launcher")
	hit(desk,shell.menu_item(4))
	check(shell.current==4 and not shell.menu,"Open settings")
	var settings = shell.windows[4]
	var old: Vector2 = settings.position
	point(desk,old+Vector2(170,21))
	button_down(true)
	point(desk,old+Vector2(210,44))
	button_down(false)
	check(settings.position==old+Vector2(40,23),"Move window by its title")
	var before: Rect2 = settings.get_rect()
	point(desk,before.end-Vector2(7,7))
	button_down(true)
	point(desk,before.end+Vector2(33,14))
	button_down(false)
	check(settings.size==before.size+Vector2(40,21),"Resize from bottom right")
	before = settings.get_rect()
	hit(desk,placed(settings.button(1),settings))
	check(settings.get_rect()==shell.work,"Maximize inside work area")
	hit(desk,placed(settings.button(1),settings))
	check(settings.get_rect()==before,"Restore bounds")
	hit(desk,placed(settings.settings_tab(1),settings))
	hit(desk,placed(settings.swatch(0),settings))
	check(settings.session.config.wallpaper==0,"Apply wallpaper to this OS")
	hit(desk,placed(settings.settings_tab(0),settings))
	hit(desk,placed(settings.row_rect(0),settings))
	type_text("pc-lab")
	hit(desk,shell.task(3))
	check(shell.current==3 and settings.visible and settings.session.buffer=="pc-lab","Background edit retained")
	var network = shell.windows[3]
	hit(desk,placed(network.button(0),network))
	check(shell.current==4 and not network.visible,"Minimize to next window")
	root.push_input(key_event(KEY_ENTER))
	approve(desk)
	check(settings.session.config.host=="pc-lab","Commit hostname")
	hit(desk,shell.task(3))
	hit(desk,placed(network.row_rect(4),network))
	approve(desk)
	check(settings.session.config.host=="pc-lab","Applying network keeps newer admin settings")
	hit(desk,placed(network.button(2),network))
	check(shell.current==4 and 3 not in shell.order,"Close window")
	hit(desk,placed(settings.button(2),settings))
	point(desk,Vector2(1124,394))
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	root.push_input(right,true)
	check(shell.context.has_area(),"Desktop context menu")
	hit(desk,shell.context_item(0))
	check(shell.current==4 and shell.windows[4].personal,"Personalization from the desktop")
	settings = shell.windows[4]
	var old_dark: bool = shell.dark
	point(desk,settings.position+Vector2(130,settings.size.y-105))
	click()
	check(shell.dark!=old_dark and settings.session.config.dark==shell.dark,"Dark mode applies to this host")
	root.push_input(key_event(KEY_F4))
	hit(desk,shell.task(2))
	var web = shell.windows[2]
	hit(desk,placed(web.site_rect(0),web))
	hit(desk,placed(web.download_rect(),web))
	check(web.session.job.kind=="download","Start ISO in its own window")
	hit(desk,shell.task(2))
	hit(desk,shell.shortcut(0))
	check(not web.visible and shell.current==0 and desk.editor.is_visible_in_tree(),"Switch to notepad")
	shell.tick(web.session.job.duration+1.0)
	check(web.session.recent_download.get("image")=="fen" and not web.session.job,"Background download finishes")
	hit(desk,shell.task(2))
	hit(desk,placed(web.button(2),web))
	check(shell.current==0,"Notes regain focus")

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	var pc = get_nodes_in_group("kvm_hosts")[0]
	var monitor = pc.get_parent().get_children().filter(func(n):return n.is_in_group("desk_slots") and n.device_type=="monitor")[0]
	var wall = game.SocketScript.new()
	wall.device_type = "power_socket"
	game.add_child(wall)
	wall.global_position = pc.global_position+Vector3(0,0.2,-1)
	pair("cord_pc",jack(wall,"230 V"),jack(pc,"C14"))
	pair("cord_pc",jack(wall,"230 V",1),jack(monitor,"C14"))
	pair("hdmi",jack(pc,"HDMI OUT"),jack(monitor,"HDMI IN"))
	var rack = game._racks[0]
	rack.toggle_door()
	var ups = rack.install_device("ups_core",12)
	var kvm = rack.install_device("kvm",20)
	var server = rack.install_device("server",22)
	server.fit_stock_build()
	preload("res://scripts/os_media.gd").format_disk(server.medium("nvme"),"luna_srv","rack-01","admin")
	var ports = kvm.get_node("Chassis/Ports")
	var tray = ports.tray
	pair("cord_rack",jack(ups,"C13"),jack(server,"C14"))
	pair("cord_rack",jack(ups,"C13",1),jack(kvm,"C14"))
	pair("vga",jack(server,"VGA OUT"),jack(kvm,"VGA IN",1))
	pair("usb_ab",jack(server,"USB-A"),jack(kvm,"USB-B",1))
	ports.hover = 0
	ports.patch(0)
	for i in ports._sources().size():
		if ports.hosts[0]==pc:
			break
		ports.patch(0)
	check(ports.hosts[0]==pc,"PC routed to first channel")
	ports.patch(ports.VGA)
	ports.patch(ports.USB)
	ports.select(0)
	pc.press_power()
	server.press_power()
	await wait_phase(server,server.Phase.READY)
	var screen = monitor.device.get_node("Screen")
	var center: Vector3 = screen.global_position
	check(aim(center+monitor.global_basis.z*0.68,center)==monitor,"Monitor ray")
	var pose: Transform3D = player.cam.transform
	var fov: float = player.cam.fov
	var session = field.session
	player.input_locked = false
	monitor.interact(player)
	check(session.active and player.input_locked,"Focus on E")
	type_text("boot")
	check(pc.bios and not pc.desktop,"Typing blocked before desktop")
	await create_timer(0.45).timeout
	check(player.cam.global_position.distance_to(center)<0.6,"Move camera to LCD")
	await create_timer(8.1).timeout
	var desk = pc.desktop
	check(session.keyboard and session.mouse and desk and not pc.bios,"Both USB devices ready")
	check(desk.get_texture()==screen.material_override.albedo_texture and desk.get_texture()==tray.get_node("LCD/Video").material_override.albedo_texture,"KVM and HDMI mirror one image")
	sign_in(desk)
	check_windows(desk)
	type_text("Zażółć gęślą")
	root.push_input(key_event(KEY_ENTER))
	type_text("WASD qbert")
	root.push_input(key_event(KEY_BACKSPACE))
	check(desk.editor.text=="Zażółć gęślą\nWASD qber","Keyboard, Polish, newline and delete")
	check(not field.active and session.active and game.held_device=="","No game shortcuts during typing")
	point(desk,desk.shell.task(1).get_center())
	click()
	check(desk.shell.current==1,"Open hardware window")
	point(desk,desk.shell.task(0).get_center())
	click()
	check(desk.shell.current==0,"Return to notes via taskbar")
	point(desk,desk.editor.global_position+Vector2(1,10))
	click()
	type_text("X")
	check(desk.editor.text.begins_with("XZażółć"),"Click to move text insertion point")
	root.push_input(key_event(KEY_BACKSPACE))
	root.push_input(key_event(KEY_DOWN))
	root.push_input(key_event(KEY_END))
	var text: String = desk.editor.text
	pc.station_keys._set_occupied(false)
	type_text("abc")
	check(not session.keyboard and session.mouse and desk.editor.text==text,"No typing without keyboard")
	pc.station_keys._set_occupied(true)
	pc.take_out("usb2")
	var saved: Vector2 = desk.pointer.position
	point(desk,desk.shell.task(1).get_center())
	click()
	check(not session.mouse and not desk.pointer.visible and saved==desk.pointer.position and desk.shell.current==0,"Receiver required")
	type_text("t")
	check(desk.editor.text==text+"t","Keyboard independent of mouse")
	pc.install_into("usb2","receiver")
	root.push_input(key_event(KEY_ESCAPE))
	check(not session.active and not player.input_locked and player.cam.transform.is_equal_approx(pose) and player.cam.fov==fov,"Restore view")
	player.input_locked = true
	look_at_u(rack,20)
	rack.toggle_kvm()
	var panel = tray.get_node("LCD/ControlSurface")
	var lcd = tray.get_node("LCD/Video")
	await create_timer(0.6).timeout
	panel.interact(player)
	await create_timer(0.55).timeout
	check(player.cam.global_basis.z.dot(lcd.global_basis.z.normalized())>0.999,"Follow opening LCD")
	root.push_input(key_event(KEY_ESCAPE))
	player.input_locked = true
	check(aim(lcd.global_position+rack.global_basis.z*0.55,lcd.global_position)==panel,"KVM LCD ray")
	player.input_locked = false
	panel.interact(player)
	check(session.host==pc and session.active and rack.open_kvm==kvm,"Open view rather than folding")
	type_text("!")
	check(desk.editor.text.ends_with("t!"),"KVM edits the same note")
	root.push_input(key_event(KEY_PAGEDOWN))
	sign_in(server.desktop)
	check(server.desktop.tty and not server.desktop.shell and not server.desktop.pointer.visible,"TTY on KVM")
	type_text("hostname")
	root.push_input(key_event(KEY_ENTER))
	check(server.desktop.system.history.back()=="rack-01","Console on second KVM channel")
	type_text("serwer")
	check(session.host==server and server.desktop.system.command=="serwer" and desk.editor.text.ends_with("!"),"Channel isolation")
	server.bios_settings.usb0 = false
	type_text("abc")
	check(not session.keyboard and not session.mouse and server.desktop.system.command=="serwer","Disabled KVM USB port blocks input but preserves video")
	server.bios_settings.usb0 = true
	field.unplug(jack(server,"USB-A"))
	game.held_device = ""
	type_text("abc")
	check(not session.keyboard and not session.mouse and server.desktop.system.command=="serwer","VGA alone is view-only")
	root.push_input(key_event(KEY_PAGEUP))
	check(session.host==pc and desk.editor.text.ends_with("t!"),"Restore first machine")
	field.unplug(jack(kvm,"C14"))
	await process_frame
	await process_frame
	check(not session.active and not player.input_locked,"Release view on power loss")
	desk.shell.toggle_menu()
	desk.shell.press(desk.shell.power_button(true).get_center())
	await wait_phase(pc,pc.Phase.READY)
	pc.finish_bios(false)
	desk = pc.desktop
	sign_in(desk)
	check(desk.shell.current==-1 and desk.system.config.wallpaper==0 and not desk.shell.dark,"Reboot restores wallpaper and light mode independently of open windows")
	desk.shell.toggle_menu()
	desk.shell.press(desk.shell.power_button(false).get_center())
	check(not pc.desktop and not pc.get_meta("running"),"Shutdown via application menu")
	server.press_power()
	game.player_pc.press_power()
	await create_timer(0.5).timeout
	print("Interactive screens failures = ",failures)
	await game.shutdown(failures)
