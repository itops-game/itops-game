extends "res://tests/vlan_test.gd"
const Wifi := VL.Wifi
const LinuxNet := preload("res://scripts/linux_network.gd")

func station(label,edition):
	var host = field.Factory.make("pc_dt4")
	game.add_child(host)
	check(host.install_into("nic","wifi_pcie"),"Install Wi-Fi")
	Net.Media.format_disk(host.medium("nvme"),edition,label,"technik")
	host.startup = Net.Media.boot(host)
	host.startup.disk.config.ssid = ""
	host.startup.disk.config.firewall = false
	return host

func type_field(panel,key,value):
	panel.action("w:"+key)
	panel.buffer = value
	web.key(key_event(KEY_ENTER))
	check(panel.edit=="","Submit "+key)

func limits():
	var mount = preload("res://scripts/access_point.gd").new()
	game.add_child(mount)
	for model in ["ap_nuvio","ap_klynt","ap_lunera","ap_straton"]:
		mount.device_type = model
		mount.set_meta("firmware",{})
		var n = {"ap_nuvio":1,"ap_klynt":2,"ap_lunera":4,"ap_straton":8}[model]
		check(Wifi.limit(mount)==n,"Model limit "+model)
		check(Wifi.save(mount,0,"Test",10,"wpa2","abcdefgh").is_empty()==(n>1),"VLAN capability")
		check(Wifi.save(mount,0,"Test",1,"wpa3","abcdefgh").is_empty()==(n>=4),"WPA3 capability")
		for i in n: check(not Wifi.save(mount,i,"Sieć "+str(i),1,"open"),"Fill SSIDs")
		check(Wifi.save(mount,n,"Extra",1,"open")!="","Reject over limit")
		check(Wifi.save(mount,0,"Office",1,"open")!="","Reserved SSID")
		check(Wifi.save(mount,0,"Test",1,"wpa2","short")!="","Short passphrase")
	mount.queue_free()

func setup_air():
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
	var sh = pc.desktop.shell
	sh.home.config.dhcp = false
	sh.home.config.ip = "192.168.10.20"
	sh.home.config.wifi = false
	sh.launch(sh.apps.find("Przeglądarka"))
	web = sh.windows[sh.current]
	var rack = game._racks[0]
	rack.global_position = pc.global_position+Vector3.RIGHT*0.8
	var a = rack.install_device("p24",8)
	var router = rack.install_device("router",12)
	limits()
	await process_frame
	for device in [a,router]: power(device)
	pair("patch7",jack(pc,"RJ45"),jack(a,"RJ45",5))
	pair("patch6a",jack(a,"RJ45",2),jack(router,"RJ45"))
	var office = client("biuro",a,0)
	var guest = client("gosc",a,1)
	var ap = get_nodes_in_group("ap_mounts")[0]
	game.held_device = "ap_straton"
	ap.interact(player)
	ap.global_position = rack.to_global(Vector3(0.6,1,0))
	pair("patch6a",jack(a,"RJ45",4),jack(ap,"RJ45"))
	var panel = configure(a)
	panel.action("v:mode4")
	enter(panel,"list4","1,10,20")
	panel = manage(router)
	panel.action("tab5")
	enter(panel,"add","10 Biuro")
	enter(panel,"gateway","10.10.0.1/25")
	enter(panel,"pool","100 110")
	enter(panel,"add","20 Goście")
	enter(panel,"gateway","10.20.0.1/26")
	enter(panel,"pool","20 30")
	panel.action("v:ports")
	panel.action("v:mode0")
	panel = manage(ap)
	panel.action("tab2")
	panel.action("w:edit0")
	type_field(panel,"name","Pracownicy")
	type_field(panel,"vid","10")
	panel.action("w:modewpa3")
	type_field(panel,"password","Praca123")
	panel.action("w:save")
	panel.action("w:add")
	type_field(panel,"name","Goscie")
	type_field(panel,"vid","20")
	type_field(panel,"password","Goscie456")
	panel.action("w:save")
	check(Wifi.profiles(ap).size()==2 and Config.ssid(ap)=="Pracownicy","AP editor")
	check(Wifi.save(ap,1,"Pracownicy",20,"open")!="","Duplicate blocked")
	check("Praca123" not in str(Config.snapshot(ap)),"No raw key in firmware")
	return [a,router,office,guest,ap]

func run():
	var setup = await setup_air()
	var a = setup[0]
	var router = setup[1]
	var office = setup[2]
	var guest = setup[3]
	var ap = setup[4]
	var sh = pc.desktop.shell
	var panel
	var laptop = station("technik","fen")
	var visitor = station("visitor","luna_srv")
	var cfg = laptop.startup.disk.config
	cfg.ssid = "Pracownicy"
	check(not Net.association(laptop) and not Roles.renew(laptop) and not Net.internet_path(laptop),"SSID alone is insufficient")
	check(Wifi.join(laptop,"Pracownicy","Goscie456")!="","Separate passwords")
	check(not Wifi.join(laptop,"Pracownicy","Praca123"),"Authenticate")
	check(Roles.renew(laptop)=="10.10.0.101" and cfg.prefix=="25","Employee scope")
	var cmd = ["nmcli","dev","wifi","connect","Goscie","password","Goscie456"]
	check("UP" in LinuxNet.run(visitor,cmd) and Net.address(visitor)=="10.20.0.21","Guest Linux scope")
	check(Net.path_to(laptop,office).get("same",false) and Net.path_to(guest,visitor).get("same",false),"Wi-Fi and wired peers")
	check(not Net.path_to(laptop,visitor) and not Net.path_to(visitor,office),"Isolated SSIDs")
	check(Net.internet_path(laptop).get("isp")==router.get_instance_id() and Net.internet_path(visitor).get("isp")==router.get_instance_id(),"Independent uplinks")
	check(not Net.management_target(visitor,Config.ip(ap)).has("unit"),"Management stays on native VLAN")
	Config.set_option(router,"ip_routing",true)
	check("Odpowiedź" in Net.ping(visitor,Net.address(laptop)),"Router can connect two SSIDs")
	check(not Net.Rules.save(router,"deny 20 10 * any *"),"Block guests")
	check("Odpowiedź" not in Net.ping(visitor,Net.address(laptop)) and "Odpowiedź" in Net.ping(laptop,Net.address(visitor)),"Directional ACL")
	panel = manage(a)
	panel.action("tab5")
	panel.action("v:ports")
	enter(panel,"list4","1,10")
	check(not Net.address(visitor) and not Net.internet_path(visitor) and Net.internet_path(laptop),"Prune guest VLAN")
	enter(panel,"list4","1,10,20")
	check(Net.address(visitor)=="10.20.0.21","Restore trunk")
	var cli = console(ap)
	check("WPA3" in cli.run("show wifi"),"Console list")
	cli.run("radio off")
	check(not Net.association(laptop) and not Net.address(visitor),"Radio off disconnects both SSIDs")
	cli.run("radio on")
	check(Net.address(laptop)=="10.10.0.101" and Net.address(visitor)=="10.20.0.21","Saved keys reconnect after radio restart")
	cli.run("wifi set 2 20 mixed Goscie")
	check(cli.secret() and cli.run("Nowe1234").begins_with("OK"),"Hidden key prompt")
	check(not Net.association(visitor) and not Net.address(visitor) and Net.address(laptop)=="10.10.0.101","Rotation disconnects only affected clients")
	check("Nowe1234" not in cli.run("show run") and "Nowe1234" not in str(ap.get_meta("events")),"No secrets in log or config")
	cmd[6] = "Nowe1234"
	check("UP" in LinuxNet.run(visitor,cmd) and Net.address(visitor)=="10.20.0.21","Reconnect after rotation")
	check(visitor.startup.disk.config.wifi_modes.Goscie=="wpa3","Mixed prefers WPA3")
	cli.run("wifi set 2 20 wpa2 Goscie")
	cli.run("Nowe1234")
	check(not Net.association(visitor),"No silent downgrade from WPA3")
	var session = preload("res://scripts/os_session.gd").new(visitor)
	var terminal = preload("res://scripts/linux_terminal.gd").new(visitor)
	terminal.utility(session,["nmcli","--ask","dev","wifi","connect","Goscie"],true)
	check(terminal.request.has("wifi"),"Linux password prompt")
	terminal.run(session,"Nowe1234")
	check(Net.association(visitor)=="Goscie" and Net.address(visitor)=="10.20.0.21","Linux asked for key")
	var data = visitor.startup.disk.lunaris
	var plan = Net.Media.Plan.DEFAULT
	data.files[plan] = "network:\n  version: 2\n  wifis:\n    wlan0:\n      dhcp4: true\n      access-points:\n        Pracownicy:\n          password: 'Praca123'\n"
	LinuxNet.netplan(visitor,["netplan","apply"])
	check(Net.association(visitor)=="Pracownicy" and Net.address(visitor).begins_with("10.10.0."),"Netplan protected Wi-Fi")
	check(cli.run("wifi set 3 native open Lobby").begins_with("OK"),"Open network")
	check(cli.run("wifi delete 3").begins_with("OK") and "Lobby" not in Net.Media.networks(laptop),"Remove network")
	pc.install_into("usb3","wifi_usb")
	sh.home.config.wifi = true
	var fly = sh.network
	fly.toggle()
	fly.press(fly.network_rect(fly.networks.keys().find("Pracownicy")).get_center())
	check(fly.pending=="Pracownicy","Desktop password dialog")
	send_password(pc.desktop,"bad-key!")
	check(fly.error!="" and not fly.password,"Failed authentication clears input")
	send_password(pc.desktop,"Praca123")
	check(not fly.pending and Net.association(pc)=="Pracownicy","Desktop login")
	print("Wi-Fi failures = ",failures)
	await game.shutdown(1 if failures else 0)
