extends "res://tests/wireless_test.gd"
const Clients := preload("res://scripts/wifi_clients.gd")

func join_station(label,ap,ssid,password):
	var host = station(label,"fen")
	host.global_position = ap.global_position+Vector3.RIGHT*0.8
	host.phase = host.Phase.READY
	host.set_meta("running",true)
	check(not Wifi.join(host,ssid,password) and Roles.renew(host),"Wi-Fi "+label)
	host.video_texture()
	host.desktop.focus(true)
	sign_in(host.desktop)
	host.desktop.shell.launch(2)
	return host

func browser(host):
	return host.desktop.shell.windows[2].session

func home_router(sw):
	var rack = game._racks[0]
	rack.install_device("rack_shelf",16)
	var router = rack.place_on_shelf("router_home",16)
	check(router!=null,"Home router on shelf")
	var ac = Socket.new()
	ac.device_type = "power_socket"
	game.add_child(ac)
	ac.global_position = router.global_position+Vector3.UP
	pair("cord_dc",jack(ac,"230 V"),jack(router,"DC"))
	pair("patch6a",jack(sw,"RJ45",7),jack(router,"RJ45",1))
	var panel = manage(router)
	panel.action("tab7")
	panel.action("w:edit0")
	type_field(panel,"name","Dom")
	panel.action("w:modewpa2")
	type_field(panel,"password","DomTest123")
	panel.action("w:save")
	panel.action("tab8")
	panel.action("w:width80")
	panel.action("w:auto")
	check(Wifi.profiles(router)[0].ssid=="Dom" and Wifi.Bands.settings(router,"5").auto,"Router firmware")
	check(Wifi.Bands.supported(router)==["2.4","5"] and Wifi.limit(router)==1,"Home capabilities")
	return router

func smb_copy(a,server):
	var files = Net.Media.Files
	var shares = preload("res://scripts/network_shares.gd")
	var remote = server.startup.disk
	Net.Media.Accounts.set_password(remote.users.technik,"test-34")
	var iso = files.download(remote,"fen")
	var folder = files.named(remote.root,"Pobrane")
	check(not shares.publish(server,folder,"Archiwum",{remote.users.technik.identity:2},true),"SMB share")
	var sh = a.desktop.shell
	check(not sh.shares.authenticate(server,"technik","test-34") and sh.shares.enter(remote.shares[0]),"SMB login")
	sh.launch(sh.apps.find("Pliki"))
	var view = sh.windows[sh.current]
	view.browse(folder,iso)
	view.tool(2)
	view.browse(files.named(a.startup.disk.root,"Dokumenty"))
	view.tool(4)
	return sh

func run():
	var setup = await setup_air()
	var ap = setup[4]
	var a = join_station("Biuro-01",ap,"Pracownicy","Praca123")
	var b = join_station("Biuro-02",ap,"Goscie","Goscie456")
	var rows = Clients.list(ap)
	check(rows.size()==2 and rows[0].mac!=rows[1].mac and rows[0].ip==Net.address(a),"Only actual stations, IPv4 and unique MAC")
	var saved_mac = rows[0].mac
	check(rows[0].speed==286 and rows[0].dbm<0 and rows[1].traffic==0.0,"Idle link")
	var x = browser(a)
	var y = browser(b)
	x.download("fen")
	var full = x.job.rate
	y.download("luna")
	check(x.job.rate==full/2 and y.job.rate==full/2,"One shared radio across SSIDs")
	print("Single / shared = ",full," / ",x.job.rate," B/s")
	check(Clients.list(ap)[0].traffic==x.job.rate/125000.0,"Live per-client traffic")
	x.download("luna_srv")
	check(x.job.rate==full/4 and y.job.rate==full/2,"Two downloads still one station")
	y.download_action(0)
	check(x.job.rate==full/2 and Clients.list(ap)[1].traffic==0.0,"Paused client releases share")
	x.download_action(1,true)
	check(x.job.rate==full,"Single active client")
	y.download_action(0)
	x.download_action(0,true)
	var shell = smb_copy(a,setup[2])
	check(shell.copying.get("rate")==full/2 and y.job.rate==full/2,"Copy and download share radio")
	y.download_action(0)
	check(shell.copying.get("rate")==full,"Paused download releases airtime to SMB")
	shell.tick(0.7)
	check(shell.copying.get("rate")==full,"SMB remains active")
	shell.key(key_event(KEY_ESCAPE))
	x.download("fen")
	y.download_action(0)
	var cli = console(ap)
	check(saved_mac in cli.run("show wifi clients") and Net.address(b) in cli.run("show wifi clients"),"Console client list")
	var router = home_router(setup[0])
	b.global_position = router.global_position+Vector3.RIGHT
	check(Wifi.join(b,"Dom","ZleHaslo")!="" and not Wifi.join(b,"Dom","DomTest123"),"Router WPA2")
	Roles.renew(b)
	y.tick(0.7)
	check(Clients.list(router).size()==1 and Clients.list(ap).size()==1,"Reassociation updates lists")
	check(x.job.rate==full and Net.internet_path(b).isp==router.get_instance_id(),"Independent radio")
	check(Clients.list(router)[0].mac==rows[1].mac,"MAC survives roaming")
	Config.set_option(router,"radio",false)
	check(not Clients.list(router) and not Wifi.active(b),"Radio disabled")
	print("Wi-Fi client failures = ",failures)
	await game.shutdown(1 if failures else 0)
