extends "res://tests/wireless_test.gd"
const Bands := Wifi.Bands

func run():
	var setup = await setup_air()
	var sw = setup[0]
	var office = setup[2]
	var ap = setup[4]
	var panel = web.device_site.dashboard
	var neighbor = get_nodes_in_group("ap_mounts")[1]
	game.held_device = "ap_straton"
	neighbor.interact(player)
	neighbor.global_position = ap.global_position+Vector3.RIGHT*0.5
	pair("patch6a",jack(sw,"RJ45",6),jack(neighbor,"RJ45"))
	var host = station("radio","luna_srv")
	host.global_position = ap.global_position+Vector3.RIGHT*0.8
	check(not Wifi.join(host,"Pracownicy","Praca123") and Roles.renew(host),"Wi-Fi DHCP")
	var slow = Net.internet_path(host).mbps
	var slow_lan = Net.path_to(host,office).mbps
	check(Bands.contention(ap,"5",36,host)==1.0,"One strong interferer")
	Wifi.save(neighbor,1,"Dodatkowa",1,"open")
	check(Net.internet_path(host).mbps==slow,"Count one AP, not two SSIDs")
	panel.action("tab5")
	panel.action("w:channel44")
	var fast = Net.internet_path(host).mbps
	var fast_lan = Net.path_to(host,office).mbps
	print("Wi-Fi link Mbps shared / clear = ",slow," / ",fast,"   LAN = ",slow_lan," / ",fast_lan)
	check(fast>slow and fast_lan>slow_lan and Net.path_to(office,host).mbps==fast_lan,"Channel separation restores both directions")
	check(Bands.configure(ap,"5",true,1,20)!="" and Bands.configure(ap,"5",true,44,21)!="","Invalid settings")
	check(Wifi.active(host).channel==44 and Net.internet_path(host).mbps==fast,"No mutation on error")
	var dbm = Wifi.active(host).dbm
	panel.action("w:power4")
	check(Wifi.active(host).dbm==dbm-16,"TX power changes RSSI")
	panel.action("w:power20")
	Bands.configure(neighbor,"5",true,44,20)
	neighbor.global_position = Vector3(80,1,0)
	check(Net.internet_path(host).mbps==fast,"Distant AP out of range")
	neighbor.global_position = ap.global_position+Vector3.RIGHT*0.5
	Config.set_option(neighbor,"radio",false)
	check(Net.internet_path(host).mbps==fast,"Silent neighbor")
	Config.set_option(neighbor,"radio",true)
	var cli = console(ap)
	check(cli.run("wifi radio 2.4 1 17").begins_with("OK"),"2.4 GHz via serial")
	check(cli.run("wifi radio 5 off").begins_with("OK"),"Disable one band")
	check(Wifi.active(host).band=="2.4" and Wifi.active(host).dbm==dbm+2,"Longer reach on 2.4")
	Bands.configure(neighbor,"2.4",true,1,20)
	var shared = Net.internet_path(host).mbps
	Bands.configure(neighbor,"2.4",true,3,20)
	var adjacent = Net.internet_path(host).mbps
	Bands.configure(neighbor,"2.4",true,6,20)
	check(shared<adjacent and adjacent<Net.internet_path(host).mbps,"Partial overlap on 2.4 GHz")
	check("17 dBm" in cli.run("show wifi") and not cli.run("wifi radio 6 36 20").begins_with("OK"),"CLI report and validation")
	panel.action("w:band6")
	panel.action("w:channel37")
	panel.action("w:toggle")
	check(Wifi.active(host).band=="6" and Wifi.active(host).channel==37,"Faster simultaneous band")
	var listing = LinuxNet.run(host,["nmcli","dev","wifi","list"])
	check(listing.count("* Pracownicy")==1 and "6 GHz" in listing,"Only one active band")
	cli.run("wifi radio 2.4 off")
	check("Goscie" not in Net.Media.networks(host) and Wifi.active(host).band=="6","6 GHz WPA3 only")
	check(pc.install_into("usb3","wifi_usb"),"USB adapter installed")
	pc.bios_settings.nic = false
	check(Net.Media.has_radio(pc) and not Bands.supports_6ghz(pc),"Only USB adapter active")
	check("Pracownicy" not in Net.Media.networks(pc),"USB Wi-Fi 6 cannot see 6 GHz")
	Bands.configure(neighbor,"2.4",true,1,20)
	Bands.configure(ap,"6",true,1,20)
	check(Bands.contention(ap,"6",1,host)==0,"Equal channel numbers in different bands")
	Wifi.save(neighbor,0,"Obcy",1,"wpa3","Inne1234")
	Bands.configure(neighbor,"6",true,1,20)
	check(Net.internet_path(host).mbps==slow,"6 GHz co-channel impact")
	cli.run("wifi radio 6 off")
	check(not Wifi.active(host) and not Net.internet_path(host),"All bands disabled")
	cli.run("wifi radio 5 44 20")
	check(Wifi.active(host).band=="5" and Net.address(host).begins_with("10.10."),"Reassociation")
	var mount = preload("res://scripts/access_point.gd").new()
	game.add_child(mount)
	for model in ["ap_nuvio","ap_klynt","ap_lunera","ap_straton"]:
		mount.device_type = model
		mount.set_meta("firmware",{})
		check(Bands.configure(mount,"6",true,1,18).is_empty()==(model in ["ap_lunera","ap_straton"]),"Model capability "+model)
		check(not Bands.configure(mount,"2.4",true,11,15),"2.4 GHz on "+model)
	mount.queue_free()
	print("Wi-Fi bands failures = ",failures)
	await game.shutdown(1 if failures else 0)
