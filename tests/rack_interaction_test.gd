extends "res://tests/installation_test.gd"
## godot --headless --script res://tests/rack_interaction_test.gd
const Power := preload("res://scripts/device_power.gd")

func look_at_u(rack, u: int):
	var front: Vector3 = rack.to_global(Vector3(0,rack.slot_y(u),rack.front_z))
	return aim(front+rack.global_basis.z*1.35,front)

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	game.has_screwdriver = true
	await physics_frame
	await physics_frame
	var rack = game._racks[0]
	rack.toggle_door()
	var ups = rack.install_device("ups_core",12)
	var server = rack.install_device("server",22)
	server.fit_stock_build()
	var peer = rack.install_device("switch",28)
	var second = rack.install_device("server1",32)
	var kvm = rack.install_device("kvm",19)
	var panel = rack.install_device("patch",8)
	await create_timer(0.65).timeout

	# Hit the top U of a 3U device. Changing the view during service must
	# not redirect removal to a different device.
	var body = look_at_u(rack,14)
	check(body==rack and body.get_prompt().contains("U13"),"Multi-U prompt")
	body.remove_item(player)
	check(game.mount_active and game.mount_visual==ups and game.mount_slot==12,"Service targeted UPS")
	for side in 2:
		await create_timer(0.8).timeout
		game._tighten_screw(1.0)
	await create_timer(0.75).timeout
	check(game.held_device=="ups_core" and not rack.slots[14] and rack.slots[8]==panel,"Unscrew selected UPS only")
	game.held_device = ""
	game._update_held()
	player.input_locked = true
	ups = rack.install_device("ups_core",12)
	check(look_at_u(rack,17)==rack and not rack.remove_item(player),"Empty slot does not remove another device")

	body = look_at_u(rack,22)
	check(body.get_prompt().contains("Wysuń"),"Bezel offers rails")
	body.interact(player)
	await create_timer(0.6).timeout
	check(rack.extended_server==server and not server.is_lid_open(),"Extend selected server")
	check(not game.request_remove(rack,32),"Cannot detach a different server")
	var lid: Vector3 = server._lid_body.global_position
	body = aim(lid+rack.global_basis*Vector3(0,0.44,0.63),lid)
	check(body==server._lid_body and body.get_prompt().contains("Wsuń"),"Lid hit uses rack controls")
	body.interact(player)
	await create_timer(0.6).timeout
	check(not rack.extended_server and not rack.sliding,"Retract selected server")

	var button: Vector3 = server.to_global(server.POWER_BUTTON)
	body = aim(button+rack.global_basis.z*0.9,button)
	check(body.get_prompt().contains("Zasilanie"),"Front power button")
	body.interact(player)
	check(not server.get_meta("running") and not rack.sliding,"No power without input")
	pair("cord_rack",jack(ups,"C13"),jack(server,"C14"))
	pair("cord_rack",jack(ups,"C13",1),jack(peer,"C14"))
	pair("patch6a",jack(server,"RJ45"),jack(peer,"RJ45"))
	var leds = server.get_node("FrontControls")
	check(Power.live(server) and not Power.online(server) and leds.get_node("PowerLED").material_override.albedo_color==Power.AMBER,"UPS provides standby power")
	body.interact(player)
	check(Power.online(server) and leds.get_node("RunLED").material_override.albedo_color==Power.GREEN,"Start using power button")
	check(not Power.ready(server) and peer.get_meta("links").is_empty(),"No link during POST")
	await create_timer(2.6).timeout
	check(leds.get_node("LinkLED").material_override.albedo_color!=Power.OFF and peer.get_meta("links").size()==1,"Server link")

	var ports = kvm.get_node("Chassis/Ports")
	var status = ports.tray.get_node("LCD/Status")
	pair("vga",jack(server,"VGA OUT"),jack(kvm,"VGA IN"))
	pair("usb_ab",jack(server,"USB-A"),jack(kvm,"USB-B"))
	ports.select(1)
	ports.use_screen()
	check(not field.session.mouse and ports.selected==0 and status.text=="","No video or USB without KVM power")
	field.session.close()
	pair("cord_rack",jack(ups,"C13",2),jack(kvm,"C14"))
	ports.use_screen()
	check(field.session.mouse and field.session.keyboard and status.text.contains("USB OK"),"KVM powered by UPS")
	field.unplug(jack(kvm,"C14"))
	await process_frame
	await process_frame
	check(not field.session.active and not player.input_locked and status.text=="" and ports.links[0]==3,"KVM supply loss ends test without losing wiring")
	pair("cord_rack",jack(ups,"C13",2),jack(kvm,"C14"))
	field.open(server,Vector3.BACK)
	field.view._apply(false)
	field.view.close()
	check(not Power.online(server) and status.text.contains("BRAK SYGNAŁU") and peer.get_meta("links").is_empty(),"Panel power-off cuts video and carrier")
	server.press_power()
	Power.tick(field.occupied,800)
	check(not Power.live(server) and not server.get_meta("running") and not Power.live(kvm),"Battery exhaustion cuts power")
	for kind in ["C14","RJ45","VGA OUT","USB-A"]:
		field.unplug(jack(server,kind))
		game.held_device = ""
	game._update_held()
	player.input_locked = true
	look_at_u(rack,22).interact(player)
	await create_timer(0.6).timeout
	look_at_u(rack,22).remove_item(player)
	check(game._held_server_node==server and rack.slots[32]==second and rack.has_rails(22),"Keep selected build and leave rails in place")
	print("Rack interaction failures = ",failures)
	await game.shutdown(failures)
