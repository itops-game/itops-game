extends "res://tests/post_test.gd"
const Net := preload("res://scripts/network_discovery.gd")
const Config := preload("res://scripts/appliance.gd")
const Socket := preload("res://scripts/socket.gd")
var web
var pc

func manage(device):
	if field.active: field.view.close()
	field.open(device)
	press(KEY_M)
	check(Config.ip(device) in field.view.notice,"M only shows IP and help")
	field.view.close()
	web._visit("https://"+Config.ip(device)+"/")
	var site = web.device_site
	check(site!=null and site.unit==device and site.dashboard==null,"Login required on "+Config.model(device))
	send_password(pc.desktop,"admin")
	send_password(pc.desktop,"admin")
	check(site.dashboard!=null,"Authenticated "+Config.model(device))
	return site.dashboard

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	pc = game.player_pc
	sign_in(pc.desktop)
	var shell = pc.desktop.shell
	shell.home.config.dhcp = false
	shell.home.config.ip = "192.168.10.20"
	shell.home.config.wifi = false
	shell.launch(shell.apps.find("Przeglądarka"))
	web = shell.windows[shell.current]
	var rack = game._racks[0]
	rack.global_position = pc.global_position+Vector3.RIGHT*0.8
	var ups = rack.install_device("ups_office",8)
	var router = rack.install_device("router",12)
	var guard = rack.install_device("firewall",13)
	var rings = rack.install_device("guide1",14)
	var sw = rack.install_device("switch",15)
	var duct = rack.install_device("guide2",16)
	field.open(sw)
	press(KEY_M)
	check("Brak zasilania" in field.view.notice,"No power, no firmware")
	field.view.close()
	var ac = Socket.new()
	ac.device_type = "power_socket"
	game.add_child(ac)
	ac.global_position = ups.global_position+Vector3.UP
	pair("cord_pc",jack(ac,"230 V"),jack(ups,"C14"))
	for i in 3:
		pair("cord_rack",jack(ups,"C13",i),jack([sw,router,guard][i],"C14"))
	var endpoint = jack(sw,"RJ45")
	pair("patch5e",endpoint,jack(guard,"RJ45"))
	pair("patch5e",jack(guard,"RJ45",1),jack(router,"RJ45"))
	check(sw.get_meta("internet"),"Upstream ISP")
	var wire = field.occupied[endpoint.id]
	var loose = wire.route(wire.previous)
	var lowest := INF
	for point in loose: lowest = minf(lowest,point.y)
	check(lowest<endpoint.unit.global_position.y-0.25 and lowest>0,"Slack visible above floor")
	field.open(sw,Vector3.BACK)
	press(KEY_O)
	check(wire.guide==rings and rings.get_meta("wired")==1,"Selected organizer")
	check(not rack.detach_device(rings),"Occupied organizer protected")
	press(KEY_O)
	check(wire.guide==duct and rings.get_meta("wired")==0,"Change manager")
	for i in 3: press(KEY_O)
	check(wire.guide==null and not wire.side and duct.get_meta("wired")==0,"Return to free cable")
	press(KEY_O)
	field.view.close()
	var lan = jack(pc,"RJ45")
	var uplink = jack(sw,"RJ45",5)
	pair("patch7",lan,uplink)
	web._visit(Config.ip(sw))
	send_password(pc.desktop,"admin")
	send_password(pc.desktop,"wrong")
	check(not web.device_site.dashboard and web.device_site.warning and not web.device_site.password,"Reject wrong password")
	var panel = manage(sw)
	panel.action("tab1")
	panel.action("speed0")
	check(Net.wired_internet(sw,"",40000,false).mbps==100,"Configured switch speed")
	panel.action("enable0")
	check(not sw.get_meta("internet") and not sw.get_meta("links").has(endpoint.id),"Disabled port")
	panel.action("enable0")
	check(sw.get_meta("internet"),"Restored port")
	panel = manage(guard)
	panel.action("wan")
	check(not sw.get_meta("internet") and not Net.wired_internet(sw,"",40000,false),"Firewall blocks WAN")
	panel.action("wan")
	panel = manage(router)
	panel.action("wan_rate")
	check(Net.wired_internet(sw,"",40000,false).wan==10,"Traffic cap applied")
	panel.action("wan")
	check(not sw.get_meta("internet"),"WAN disabled")
	panel.action("wan")
	field.unplug(lan)
	game.held_device = ""
	pair("patch7",lan,jack(ups,"RJ45"))
	panel = manage(ups)
	panel.action("enable0")
	check(not Power.live(sw) and Power.live(guard),"Individual UPS socket")
	panel.action("enable0")
	check(Power.live(sw) and sw.get_meta("internet"),"UPS output restored")
	check(Net.wired_internet(sw,"",40000,false).mbps==100,"Switch settings survive power loss")
	panel.action("outputs")
	check(not Power.live(router) and not Power.live(sw),"Master output")
	panel.action("outputs")
	field.unplug(lan)
	game.held_device = ""
	pair("patch7",lan,uplink)
	field.unplug(endpoint)
	check(not rings.get_meta("wired") and game.held_media.length_cm==100,"Release guide on unplug")
	game.held_device = ""
	check(rack.detach_device(rings)==rings,"Empty organizer removable")
	rings.queue_free()
	var ap = get_nodes_in_group("ap_mounts")[0]
	game.held_device = "ap_straton"
	ap.interact(player)
	ap.global_position = rack.to_global(Vector3(0.6,1,0))
	pair("patch6a",jack(ap,"RJ45"),endpoint)
	panel = manage(ap)
	panel.action("ssid")
	panel.buffer = "Pracownia"
	web.key(key_event(KEY_ENTER))
	check(Config.ssid(ap)=="Pracownia" and Config.radio(ap),"Rename AP")
	panel.action("radio")
	check(not Config.radio(ap),"Turn off radio")
	panel = manage(sw)
	panel.action("poe0")
	check(not Power.live(ap),"Disable PoE")
	panel.action("poe0")
	check(Power.live(ap) and not Config.radio(ap),"Radio setting survives restart")
	panel = manage(ap)
	panel.action("reset")
	panel.action("reset")
	check(Config.ssid(ap)==Config.model(ap) and Config.radio(ap),"Firmware reset")
	web.device_site.refresh()
	check(not web.device_site.dashboard,"Reset invalidates session")
	print("Appliance and lead routing failures = ",failures)
	await game.shutdown(1 if failures else 0)
