extends "res://tests/shares_test.gd"
const Config := preload("res://scripts/appliance.gd")

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	var pc = game.player_pc
	var desk = pc.desktop
	sign_in(desk)
	var sh = desk.shell
	sh.home.config.dhcp = false
	sh.home.config.ip = "192.168.10.20"
	sh.home.config.wifi = false
	sh.launch(sh.apps.find("Konsola"))
	var cli = desk.system
	var rack = game._racks[0]
	rack.global_position = pc.global_position+Vector3.RIGHT*0.8
	var sw = rack.install_device("switch",10)
	var fw = rack.install_device("firewall",13)
	var ups = rack.install_device("ups_office",8)
	pair("cord_rack",jack(ups,"C13"),jack(sw,"C14"))
	pair("cord_rack",jack(ups,"C13",1),jack(fw,"C14"))
	var usb = Ports.ports_for(pc).filter(func(p):return p.kind=="USB-A" and not p.accessory and not field.occupied.has(p.id))[0]
	var service = jack(sw,"CONSOLE USB-C")
	var lan = jack(sw,"RJ45")
	check(not Ports.accepts("console_usb",usb,lan) and not Ports.accepts("patch6a",{},service),"Separate console and Ethernet")
	send_password(desk,"serial")
	check(not cli.serial.state,"Cable required")
	pair("console_usb",service,usb)
	pc.bios_settings[usb.slot] = false
	send_password(desk,"serial")
	check(not cli.serial.state,"BIOS disables serial USB")
	pc.bios_settings[usb.slot] = true
	send_password(desk,"serial COM3 115200")
	check(not cli.serial.state,"Wrong baud rate")
	send_password(desk,"serial list")
	check("COM3" in cli.history.back(),"Enumerate COM ports")
	send_password(desk,"serial COM3 9600")
	send_password(desk,"admin")
	send_password(desk,"bad-pass")
	check(cli.serial.state=="user" and "bad-pass" not in "\n".join(cli.history),"Reject bad login without leaking password")
	for line in ["admin","admin","configure terminal","hostname Biuro","ip address 192.168.10.12/24","interface 1","speed 100","power inline never","shutdown","end","show running-config"]:
		send_password(desk,line)
	check(Config.ip(sw)=="192.168.10.12" and Config.hostname(sw)=="Biuro","Configure offline")
	check(not Config.value(sw,"eth0") and not Config.value(sw,"poe_eth0") and Config.port_limit(lan)==100,"CLI port settings")
	sh.launch(sh.apps.find("Przeglądarka"))
	var web = sh.windows[sh.current]
	var browser_id = sh.current
	var pc_lan = jack(pc,"RJ45")
	pair("patch7",pc_lan,lan)
	web._visit(Config.ip(sw))
	check(web.device_site.error!="","Disabled port blocks HTTPS")
	sh.launch(sh.apps.find("Konsola"))
	for line in ["conf t","interface 1","no shutdown","end"]:
		send_password(desk,line)
	sh.launch(browser_id)
	sh.home.config.ip = "192.168.20.20"
	web._visit(Config.ip(sw))
	check(web.device_site.error!="","Wrong subnet")
	sh.home.config.ip = "192.168.10.20"
	var focus_url = key_event(KEY_L)
	focus_url.ctrl_pressed = true
	desk.send(focus_url,true,true,false)
	send_password(desk,Config.ip(sw))
	send_password(desk,"admin")
	send_password(desk,"admin")
	var site = web.device_site
	check(site.dashboard and site.dashboard.cfg("hostname")=="Biuro","CLI state visible in browser without internet")
	# Follow the same scaled pointer coordinates used on the workstation.
	site.dashboard.action("tab1")
	await process_frame
	var panel = site.dashboard
	var point = panel.center()+(Vector2(350,200)-Vector2(520,315))*panel.scale_ui()
	tap(desk,Rect2(web.position+point,Vector2.ONE))
	sh.launch(sh.apps.find("Konsola"))
	send_password(desk,"show interfaces 1")
	check("1 Gb/s" in cli.history.back(),"Browser state visible in terminal")
	for line in ["conf t","password","secret42"]:
		send_password(desk,line)
	check(not cli.serial.state and "secret42" not in "\n".join(cli.history),"Close and redact password entry")
	check(not site.refresh() and not site.dashboard,"Password change expires HTTPS login")
	sh.launch(browser_id)
	web._visit(Config.ip(sw))
	send_password(desk,"admin")
	send_password(desk,"admin")
	check(not web.device_site.dashboard,"Factory login no longer works")
	send_password(desk,"secret42")
	check(web.device_site.dashboard!=null,"Shared credentials")
	field.unplug(lan)
	game.held_device = ""
	check(not web.device_site.refresh() and not web.device_site.dashboard,"Disconnect Ethernet ends HTTPS session")
	sh.launch(sh.apps.find("Konsola"))
	for line in ["serial","admin","secret42","conf t"]:
		send_password(desk,line)
	field.unplug(usb)
	game.held_device = ""
	send_password(desk,"hostname Rejected")
	check(not cli.serial.state and Config.hostname(sw)=="Biuro","Unplug ends console session")
	for entry in [[ups,"outlet 4 off"],[sw,"ip address 10.1.2.3/24"]]:
		pair("console_usb",usb,jack(entry[0],"CONSOLE USB-C"))
		for line in ["serial","admin","secret42" if entry[0]==sw else "admin","conf t",entry[1],"end","exit"]:
			send_password(desk,line)
		field.unplug(usb)
		game.held_device = ""
	check(not Config.output_on(ups,jack(ups,"C13",3).label),"Control UPS socket over serial")
	check(Config.ip(sw)=="10.1.2.3","Change management subnet via serial")
	var linux = machine("luna_srv","console")
	linux.global_position = pc.global_position
	var tty = linux.desktop
	pair("console_usb",jack(linux,"USB-A"),jack(fw,"CONSOLE RJ45"))
	for line in ["screen /dev/ttyUSB0 9600","admin","admin","conf t","wan off","end","exit"]:
		send_password(tty,line)
	check(not Config.value(fw,"wan") and not tty.system.serial.state,"Lunaris Server serial login via RJ45")
	linux.queue_free()
	print("Device management failures = ",failures)
	await game.shutdown(1 if failures else 0)
