extends "res://tests/wireless_test.gd"
const Radio := Wifi.Radio

func walls(host,ap):
	# Equal five-metre paths through an open area and a server-room partition.
	host.global_position = Vector3(0,1,0)
	ap.global_position = Vector3(5,1,0)
	var clear_dbm = Radio.measure(host,ap,-38)
	host.global_position = Vector3(-1,1,-5)
	ap.global_position = Vector3(-6,1,-5)
	var wall_dbm = Radio.measure(host,ap,-38)
	check(clear_dbm-wall_dbm==14,"Server-room wall loss")
	host.global_position = Vector3(-4.1,1,-1)
	ap.global_position = Vector3(-4.1,1,-6)
	check(Radio.measure(host,ap,-38)==clear_dbm-7,"Closed door")
	var door
	for shape in get_nodes_in_group("radio_obstacles"):
		if shape.get_parent().get_script()==game.DoorScript and not shape.get_parent().is_glass:
			door = shape.get_parent()
			break
	door.rotation.y = deg_to_rad(door.open_deg)
	await process_frame
	check(Radio.measure(host,ap,-38)==clear_dbm,"Open doorway")
	door.rotation.y = deg_to_rad(door.closed_deg)
	host.global_position = Vector3(-7,1,-6)
	ap.global_position = Vector3(-7,1,6)
	check(Radio.measure(host,ap,-38)<Radio.FLOOR_DBM,"Two partitions take signal below sensitivity")

func run():
	var setup = await setup_air()
	var sw = setup[0]
	var router = setup[1]
	var office = setup[2]
	var first = setup[4]
	var second = get_nodes_in_group("ap_mounts")[1]
	game.held_device = "ap_straton"
	second.interact(player)
	second.global_position = first.global_position+Vector3.RIGHT*0.15
	check(not VL.save_port(sw,"eth6","mode","trunk"),"Second trunk")
	check(not Wifi.save(second,0,"Pracownicy",10,"wpa3","Praca123"),"Clone employee SSID")
	pair("patch6a",jack(sw,"RJ45",6),jack(second,"RJ45"))
	var host = station("mobilny","luna_srv")
	await walls(host,first)
	host.global_position = Vector3(-1,1,-5)
	first.global_position = Vector3(-4,1,-5)
	second.global_position = Vector3(4,1,-5)
	check(not Wifi.join(host,"Pracownicy","Praca123") and Wifi.active(host).device==second,"Clear path beats nearer AP behind wall")
	first.global_position = Vector3(-3,1,0)
	second.global_position = Vector3(3,1,0)
	host.global_position = Vector3(2,1,0)
	check(not Wifi.join(host,"Pracownicy","Praca123"),"Join employee network")
	check(Wifi.active(host).device==second,"Select strongest, not first")
	var lease = Roles.renew(host)
	check(lease=="10.10.0.101","Initial DHCP")
	check(Net.Media.networks(host).keys().count("Pracownicy")==1,"One entry per SSID")
	var listing = LinuxNet.run(host,["nmcli","dev","wifi","list"])
	check(listing.count("Pracownicy")==2 and "* Pracownicy" in listing and "dBm" in listing,"Both radios in nmcli")
	# A collision in the office address pool must not break discovery.
	var busy_ip = "192.168.10.%d" % (30+host.get_instance_id()%210)
	office.set_meta("office_leases",{0:busy_ip})
	var allocated = Net.Media.office_ip(host)
	check(allocated!=busy_ip and allocated==Net.Media.office_ip(host),"Distinct stable office IP")
	var fast = Net.internet_path(host).mbps
	var lan = Net.path_to(host,office).mbps
	host.global_position = Vector3(-0.1,1,0)
	check(Wifi.active(host).device==second,"No flapping at boundary")
	host.global_position = Vector3(-2,1,0)
	game._process(0.5)
	check(Wifi.active(host).device==first and Net.address(host)==lease,"Handoff keeps address")
	check(Net.path_to(host,office).same and Net.internet_path(host).isp==router.get_instance_id(),"LAN and WAN after handoff")
	host.global_position = Vector3(-3,1,-7)
	check(Net.internet_path(host).mbps<fast and Net.path_to(host,office).mbps<lan,"Weak signal limits both links")
	host.global_position = Vector3(2,1,0)
	Wifi.save(second,0,"Pracownicy",10,"wpa3","InneHaslo")
	check(Wifi.active(host).device==first,"Ignore stronger incompatible key")
	Wifi.save(second,0,"Pracownicy",10,"wpa2","Praca123")
	check(Wifi.active(host).device==first,"Ignore incompatible security")
	Wifi.save(second,0,"Pracownicy",10,"wpa3","Praca123")
	game._process(0.5)
	check(Wifi.active(host).device==second,"Prefer strong compatible signal")
	Config.set_option(second,"radio",false)
	check(Wifi.active(host).device==first,"Fail over after radio loss")
	Config.set_option(second,"radio",true)
	host.global_position = Vector3(50,1,0)
	game._process(0.5)
	check(not Net.Media.networks(host) and not Net.association(host) and not Net.address(host) and not Net.internet_path(host),"Out of range")
	host.global_position = Vector3(-2,1,0)
	game._process(0.5)
	check(Wifi.active(host).device==first and Net.address(host)==lease,"Return to coverage")
	Wifi.save(second,0,"Pracownicy",20,"wpa3","Praca123")
	Power.refresh(field.occupied)
	host.global_position = Vector3(2,1,0)
	game._process(0.5)
	check(Net.address(host).begins_with("10.20.0.") and not Net.path_to(host,office),"Renew when AP bridges another VLAN")
	print("Roaming failures = ",failures)
	await game.shutdown(1 if failures else 0)
