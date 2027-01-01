extends "res://tests/wireless_test.gd"
const Routes := Net.Routes

func open_browser(host):
	host.video_texture()
	host.desktop.focus(true)
	sign_in(host.desktop)
	host.desktop.shell.launch(2)
	return host.desktop.shell.windows[2].session

func segment(device,vid,ip):
	check(not VL.save(device,vid,"add") and not VL.save(device,vid,"gateway",ip),"Add SVI "+ip)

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
	var sw = rack.install_device("p24",8)
	var router = rack.install_device("router",10)
	var fw = rack.install_device("firewall",12)
	for device in [sw,router,fw]: power(device)
	pair("patch7",jack(pc,"RJ45"),jack(sw,"RJ45",5))
	pair("patch6a",jack(sw,"RJ45",2),jack(router,"RJ45"))
	var a = client("biuro",sw,0)
	var b = client("magazyn",sw,1)
	var c = client("serwer",router,2)
	var panel = configure(sw)
	panel.action("v:net")
	for n in [10,20]:
		panel.action("v:pick"+str(n))
		enter(panel,"gateway","10.%d.0.1/24" % n)
		enter(panel,"pool","100 110")
	enter(panel,"add","99 Tranzyt")
	enter(panel,"gateway","172.16.0.2/29")
	panel.action("v:ports")
	enter(panel,"list2","1,99")
	var cli = console(router)
	for line in ["interface vlan 99","ip address 172.16.0.1/29","interface 1","switchport mode trunk","exit","interface vlan 30","ip address 10.30.0.1/24","dhcp pool 60 70","interface 3","switchport access vlan 30","exit","ip routing"]:
		var response = cli.run(line)
		check(response.begins_with("OK") or line.begins_with("interface ") or line=="exit",line+" "+response)
	check(Net.address(a)=="10.10.0.100" and Net.address(b)=="10.20.0.100","Clients on two switch VLANs")
	check(not Net.internet_path(a),"No implicit WAN on the switch")
	panel.action("v:routes")
	enter(panel,"default","0.0.0.0/0 172.16.0.1")
	check(not Net.internet_path(a),"Routing disabled")
	panel.action("v:routing")
	check(not Net.internet_path(a) and not Net.path_to(a,c),"Missing return route")
	check(cli.run("ip route 10.10.0.0 255.255.255.0 172.16.0.2").begins_with("OK"),"Dotted mask")
	check(Net.internet_path(a).get("isp")==router.get_instance_id() and not Net.internet_path(b),"Only VLAN 10 has a return route")
	check(cli.run("ip route 10.20.0.0/24 172.16.0.2").begins_with("OK"),"Prefix")
	check("10.20.0.0/24" in cli.run("show ip route"),"Route table")
	check("Odpowiedź" in Net.ping(b,"8.8.8.8"),"Public ping")
	check("Odpowiedź" in Net.ping(b,"172.16.0.1"),"Transit IP responds")
	check(not Routes.save(sw,"10.20.0.100/32 172.16.0.4") and not Net.path_to(a,b),"More specific host route")
	check(not Routes.save(sw,"10.20.0.100/32","",true) and Net.path_to(a,b),"Connected route resumes")
	check("Odpowiedź" in Net.ping(c,Net.address(a)) and "Odpowiedź" in Net.ping(a,Net.address(c)),"Static routes between LANs")
	check(not Net.scan(a).any(func(item):return item.get("id")==c.get_instance_id()),"No broadcast")
	var x = open_browser(a)
	var y = open_browser(b)
	x.download("fen")
	y.download("luna")
	check(x.job and y.job and x.job.speed.isp==y.job.speed.isp and x.job.rate>0 and y.job.rate>0,"Two real browser downloads over one ISP")
	enter(panel,"new","8.8.8.8/32 172.16.0.4")
	check("Odpowiedź" not in Net.ping(a,"8.8.8.8") and Net.internet_path(a),"Specific unreachable host overrides default")
	enter(panel,"edit1","8.8.8.8/32 172.16.0.1")
	check("Odpowiedź" in Net.ping(a,"8.8.8.8"),"Change next hop")
	for i in 2: panel.action("v:remove1")
	check(Routes.entries(sw).size()==1,"Delete from panel")
	for invalid in ["10.1.0.1/24 172.16.0.1","0.0.0.0/0 172.16.0.2","0.0.0.0/0 10.99.0.2","10.0.0.0/33 172.16.0.1","10.0.0.0 255.0.255.0 172.16.0.1"]:
		check(Routes.save(sw,invalid)!="","Invalid route "+invalid)
	cli.run("ip route 0.0.0.0 0.0.0.0 172.16.0.2")
	check(not Net.internet_path(a),"Routing loop")
	cli.run("no ip route 0.0.0.0/0")
	cli.run("no ip route 10.10.0.0/24 172.16.0.2")
	check(not Net.internet_path(a) and Net.internet_path(b),"Remove return route")
	cli.run("ip route 10.10.0.0/24 172.16.0.2")
	cli.run("interface 1")
	cli.run("speed 100")
	check(Net.internet_path(a).get("mbps")==100,"Slow transit port")
	cli.run("shutdown")
	check(not Net.internet_path(a),"Broken uplink")
	cli.run("no shutdown")
	cli.run("exit")
	check(Net.internet_path(a).get("mbps")==100,"Uplink restored")
	# Insert a firewall with separate inside and outside transit VLANs.
	field.unplug(jack(router,"RJ45"))
	game.held_device = ""
	segment(fw,99,"172.16.0.3/29")
	segment(fw,100,"172.16.1.2/30")
	segment(router,100,"172.16.1.1/30")
	for device in [router,fw]:
		VL.save_port(device,"eth0","mode","trunk")
	VL.save_port(router,"eth0","allowed","1,100")
	VL.save_port(fw,"eth0","allowed","1,99")
	VL.save_port(fw,"eth1","mode","trunk")
	VL.save_port(fw,"eth1","allowed","1,100")
	pair("patch6a",jack(sw,"RJ45",2),jack(fw,"RJ45"))
	pair("patch6a",jack(fw,"RJ45",1),jack(router,"RJ45"))
	enter(panel,"default","0.0.0.0/0 172.16.0.3")
	cli.run("ip route 10.10.0.0/24 172.16.1.2")
	cli.run("ip route 10.20.0.0/24 172.16.1.2")
	panel = manage(fw)
	panel.action("tab5")
	panel.action("v:routes")
	panel.action("v:routing")
	enter(panel,"default","0.0.0.0/0 172.16.1.1")
	check(not Net.internet_path(a),"Missing firewall return route")
	enter(panel,"new","10.0.0.0/8 172.16.0.2")
	check(Net.internet_path(a).get("isp")==router.get_instance_id() and Net.internet_path(b),"Firewall via second transit VLAN")
	check(not Net.Rules.save(fw,"deny 99 100 * tcp 443"),"Firewall policy")
	check(not Net.internet_path(b) and "Odpowiedź" in Net.ping(b,"1.1.1.1"),"Transit ACL matches protocol")
	Net.Rules.change(fw,["delete","1"])
	Config.set_option(fw,"wan",false)
	check(not Net.internet_path(a),"Firewall WAN off")
	Config.set_option(fw,"wan",true)
	var ap = get_nodes_in_group("ap_mounts")[0]
	game.held_device = "ap_straton"
	ap.interact(player)
	ap.global_position = rack.to_global(Vector3(0.6,1,0))
	VL.save_port(sw,"eth4","access","10")
	pair("patch6a",jack(sw,"RJ45",4),jack(ap,"RJ45"))
	var laptop = station("laptop","fen")
	laptop.global_position = ap.global_position+Vector3.RIGHT*0.8
	laptop.startup.disk.config.ssid = Config.ssid(ap)
	check(Roles.renew(laptop).begins_with("10.10."),"Wireless lease")
	var path = Net.internet_path(laptop)
	check(path.get("wireless") and path.radios.size()==1 and path.mbps==100,"Wi-Fi routed through firewall")
	print("Static IPv4 failures = ",failures)
	await game.shutdown(1 if failures else 0)
