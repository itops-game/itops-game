extends "res://tests/appliance_test.gd"
const VL := Net.VL
const Roles := preload("res://scripts/server_roles.gd")
const Serial := preload("res://scripts/serial_console.gd")

func power(device):
	var ac = Socket.new()
	ac.device_type = "power_socket"
	game.add_child(ac)
	ac.global_position = device.global_position+Vector3.UP
	pair("cord_pc",jack(ac,"230 V"),jack(device,"C14"))

func client(label,sw,n):
	var host = field.Factory.make("pc_dt4")
	game.add_child(host)
	host.global_position = pc.global_position+Vector3.RIGHT*0.3
	power(host)
	Net.Media.format_disk(host.medium("nvme"),"fen",label,"technik")
	host.startup = Net.Media.boot(host)
	host.phase = host.Phase.READY
	host.set_meta("running",true)
	host.startup.disk.config.wifi = false
	host.startup.disk.config.firewall = false
	pair("patch7",jack(host,"RJ45"),jack(sw,"RJ45",n))
	return host

func enter(panel,key,text):
	panel.action("v:"+key)
	panel.buffer = text
	web.key(key_event(KEY_ENTER))
	check(panel.edit=="",key+" • "+text+" "+panel.vlan.error)

func configure(sw):
	var panel = manage(sw)
	web.key(key_event(KEY_6))
	check(panel.tab==5,"Open VLAN settings")
	enter(panel,"add","10 Biuro")
	enter(panel,"add","20 Magazyn")
	panel.action("v:ports")
	enter(panel,"id0","10")
	enter(panel,"id1","20")
	panel.action("v:mode2")
	enter(panel,"list2","1,10,20")
	return panel

func console(device):
	var usb = Ports.ports_for(pc).filter(func(p):return p.kind=="USB-A" and not p.accessory and not field.occupied.has(p.id))[0]
	var other = Ports.ports_for(device).filter(func(p):return p.kind.begins_with("CONSOLE"))[0]
	pair("console_usb",usb,other)
	var cli = Serial.new()
	cli.open(pc,PackedStringArray(["serial"]),false)
	for line in ["admin","admin","configure terminal"]: cli.run(line)
	return cli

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
	var sh = pc.desktop.shell
	sh.home.config.dhcp = false
	sh.home.config.ip = "192.168.10.20"
	sh.home.config.wifi = false
	sh.launch(sh.apps.find("Przeglądarka"))
	web = sh.windows[sh.current]
	var rack = game._racks[0]
	rack.global_position = pc.global_position+Vector3.RIGHT*0.8
	var a = rack.install_device("switch",8)
	var b = rack.install_device("p24",10)
	var router = rack.install_device("router",12)
	var guard = rack.install_device("firewall",14)
	for device in [a,b,router,guard]: power(device)
	pair("patch7",jack(pc,"RJ45"),jack(a,"RJ45",5))
	pair("patch6a",jack(a,"RJ45",2),jack(b,"RJ45",2))
	pair("patch6a",jack(a,"RJ45",3),jack(router,"RJ45"))
	var left = client("biuro1",a,0)
	var right = client("biuro2",b,0)
	var stock = client("magazyn",b,1)
	var panel = configure(a)
	panel.action("v:mode3")
	configure(b)
	await process_frame
	check(Net.path_to(left,right).size()>0,"Trunk carries access VLAN 10")
	check(not Net.path_to(left,stock),"Separate even before addressing")
	check(not Net.management_target(left,Config.ip(a)).has("unit"),"Management on VLAN 1")
	panel = manage(router)
	panel.action("tab5")
	enter(panel,"add","10 Biuro")
	enter(panel,"gateway","10.10.0.1/24")
	enter(panel,"pool","100 101 10.10.0.53")
	enter(panel,"add","20 Magazyn")
	check(VL.save(router,20,"gateway","10.10.0.2")!="","Reject overlap")
	enter(panel,"gateway","10.20.0.1")
	check(VL.save(router,20,"pool","1 30")!="","Exclude gateway")
	enter(panel,"pool","10.20.0.60 10.20.0.69")
	panel.action("v:ports")
	panel.action("v:mode0")
	panel.action("v:leases")
	await process_frame
	var l = left.startup.disk.config
	var r = right.startup.disk.config
	var s = stock.startup.disk.config
	check(Net.address(left)=="10.10.0.100" and Net.address(right)=="10.10.0.101","Unique DHCP leases")
	check(Net.address(stock)=="10.20.0.60" and s.gateway=="10.20.0.1","Second scope")
	check(l.dns=="10.10.0.53" and l.gateway=="10.10.0.1","DHCP options")
	var shell = preload("res://scripts/os_session.gd").new(left)
	shell._execute("ipconfig")
	check("10.10.0.53" in "\n".join(shell.history) and "10.10.0.1" in "\n".join(shell.history),"Actual leased options in ipconfig")
	check(Roles.renew(right)=="10.10.0.101","Stable renewal")
	check("Odpowiedź" in Net.ping(left,l.gateway),"Ping gateway")
	check(Net.internet_path(right).get("isp")==router.get_instance_id(),"WAN via VLAN")
	check(not Net.path_to(left,stock),"Inter-VLAN off")
	panel.action("v:routing")
	check(Net.path_to(left,stock).get("via")=="10.10.0.1","Forward through router")
	check("Odpowiedź" in Net.ping(stock,Net.address(left)),"Return route")
	check(not Net.scan(left).any(func(item):return item.get("id")==stock.get_instance_id()),"No broadcast forwarding")
	s.gateway = "10.20.0.254"
	check(not Net.path_to(left,stock),"Wrong return gateway")
	s.gateway = "10.20.0.1"
	panel = manage(a)
	panel.action("tab5")
	panel.action("v:ports")
	enter(panel,"list2","1,10")
	check(not Net.address(stock) and not Net.path_to(left,stock) and not Net.internet_path(stock),"Pruned VLAN loses DHCP and traffic")
	enter(panel,"list2","1,10,20")
	check(Net.address(stock)=="10.20.0.60","Restore trunk")
	panel = manage(b)
	panel.action("tab5")
	panel.action("v:ports")
	enter(panel,"id1","10")
	check(not Net.address(stock),"Exhausted pool does not fall back to office DHCP")
	enter(panel,"id0","20")
	check(Net.address(right)=="10.20.0.60" and r.dns=="10.20.0.1" and Net.address(stock)=="10.10.0.101","Move ports between pools")
	field.unplug(jack(router,"RJ45"))
	game.held_device = ""
	pair("patch6a",jack(a,"RJ45",3),jack(guard,"RJ45"))
	pair("patch6a",jack(guard,"RJ45",1),jack(router,"RJ45",1))
	var cli = console(guard)
	for line in ["vlan 10 name Biuro","interface vlan 10","ip address 10.10.0.1 255.255.255.0","dhcp pool 150 160","interface vlan 20","ip address 10.20.0.1/24","dhcp pool 80 90","interface 1","switchport mode trunk","switchport trunk allowed vlan 1,10,20","exit","ip routing"]:
		var response = cli.run(line)
		check(response.begins_with("OK") or line in ["interface 1","exit"],line+" "+response)
	check(Net.address(left)=="10.10.0.150" and Net.address(right)=="10.20.0.80","Firewall scopes")
	check("10.20.0.80" in cli.run("show ip dhcp binding"),"List bindings")
	check(Net.path_to(right,left).get("via")=="10.20.0.1","Firewall routing")
	cli.run("lan off")
	check(not Net.path_to(right,left),"Respect LAN denial")
	cli.run("lan on")
	cli.run("no ip routing")
	check(not Net.path_to(right,left) and Net.address(right)=="10.20.0.80","Stop routing without stopping DHCP")
	# An AP bridges the untagged traffic of its access port.
	var ap = get_nodes_in_group("ap_mounts")[0]
	game.held_device = "ap_straton"
	ap.interact(player)
	ap.global_position = rack.to_global(Vector3(0.6,1,0))
	check(not VL.save_port(b,"eth4","access","20"),"AP access VLAN")
	pair("patch6a",jack(b,"RJ45",4),jack(ap,"RJ45"))
	var laptop = field.Factory.make("pc_dt4")
	game.add_child(laptop)
	check(laptop.install_into("nic","wifi_pcie"),"Install Wi-Fi adapter")
	Net.Media.format_disk(laptop.medium("nvme"),"fen","radio","technik")
	laptop.startup = Net.Media.boot(laptop)
	laptop.startup.disk.config.ssid = Config.ssid(ap)
	check(Roles.renew(laptop)=="10.20.0.81","AP DHCP over trunk")
	cli.run("ip routing")
	check(Net.path_to(laptop,left).get("via")=="10.20.0.1","Wi-Fi to routed Ethernet")
	check(Net.path_to(left,laptop).get("via")=="10.10.0.1","Routed Ethernet to Wi-Fi")
	check(Net.internet_path(laptop).get("isp")==router.get_instance_id(),"AP VLAN internet via firewall")
	print("VLAN failures = ",failures)
	await game.shutdown(1 if failures else 0)
