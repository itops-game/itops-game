extends "res://tests/vlan_test.gd"
const Shares := preload("res://scripts/network_shares.gd")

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
	var a = rack.install_device("p24",8)
	var router = rack.install_device("router",12)
	var guard = rack.install_device("firewall",14)
	for device in [a,router,guard]: power(device)
	pair("patch7",jack(pc,"RJ45"),jack(a,"RJ45",5))
	pair("patch6a",jack(a,"RJ45",2),jack(router,"RJ45"))
	var office = client("biuro",a,0)
	var stock = client("magazyn",a,1)
	var server = client("serwer",a,3)
	var other = client("backup",a,4)
	var panel = configure(a)
	enter(panel,"add","30 Serwery")
	panel.action("v:ports")
	enter(panel,"list2","1,10,20,30")
	enter(panel,"id3","30")
	enter(panel,"id4","30")
	await process_frame
	panel = manage(router)
	panel.action("tab5")
	enter(panel,"add","10 Biuro")
	enter(panel,"gateway","10.10.0.1/25")
	enter(panel,"pool","100 110")
	# Split a single /24, while keeping VLAN 30 large enough to cross an octet.
	enter(panel,"add","20 Magazyn")
	for invalid in ["10.10.0.128/26","10.10.0.191/26","10.10.0.129/31","10.10.0.129 255.255.0.128","10.10.0.129/24"]:
		check(VL.save(router,20,"gateway",invalid)!="","Invalid or overlapping "+invalid)
	enter(panel,"gateway","10.10.0.129 255.255.255.192")
	check(VL.save(router,20,"pool","140 191")!="","Broadcast not in pool")
	enter(panel,"pool","140 150")
	enter(panel,"add","30 Serwery")
	enter(panel,"gateway","10.30.0.1/23")
	enter(panel,"pool","10.30.0.255 10.30.1.5")
	check(VL.save(router,30,"gateway","10.30.0.1/24")!="","Protect active DHCP pool")
	panel.action("v:ports")
	panel.action("v:mode0")
	panel.action("v:routing")
	await process_frame
	check(Net.address(office)=="10.10.0.100" and office.startup.disk.config.prefix=="25","Office /25")
	check(Net.address(stock)=="10.10.0.140" and stock.startup.disk.config.prefix=="26","Stock /26")
	check(Net.address(server)=="10.30.0.255" and Net.address(other)=="10.30.1.0","Pool crosses octet")
	check(Net.path_to(server,other).get("same",false),"Local /23")
	var shell = preload("res://scripts/os_session.gd").new(server)
	check(shell.address()=="10.30.0.255/23","Display CIDR from DHCP")
	for host in [server,other]:
		var cfg = host.startup.disk.config
		cfg.web = true
		cfg.files = true
		cfg.remote = true
	var ip = Net.address(server)
	check(Roles.site(stock,ip) and Roles.available(office,server,"remote"),"Open before policy")
	panel.action("v:rules")
	panel.action("v:new")
	enter(panel,"target",ip)
	enter(panel,"ports_edit","80,443,8000-8090")
	panel.action("v:save")
	panel.action("v:new")
	enter(panel,"src","20")
	panel.action("v:deny")
	panel.action("v:ANY")
	panel.action("v:save")
	panel.action("v:default")
	check(Net.Rules.entries(router).size()==2 and not Net.Rules.fallback(router),"Web rules saved")
	check(Roles.site(office,ip) and not Roles.site(stock,ip),"Only office reaches WWW")
	check(not Roles.site(office,Net.address(other)),"Single host exception")
	check(not Roles.available(office,server,"remote") and not Roles.available(stock,server,"remote"),"RDP denied")
	check("VLAN" in Shares.new(office).endpoint_error(server),"SMB denied")
	check(Net.allowed(office,server,"TCP",8090) and not Net.allowed(office,server,"UDP",8090),"Port range and protocol")
	check("Odpowiedź" not in Net.ping(office,ip) and "Odpowiedź" in Net.ping(other,ip),"ICMP policy is routed only")
	check(not Net.allowed(server,office,"TCP",80),"Reverse initiation denied")
	check(Roles.renew(office)=="10.10.0.100","Local DHCP unaffected")
	panel.action("v:edit0")
	enter(panel,"ports_edit","445")
	panel.action("v:save")
	check(not Roles.site(office,ip) and not Shares.new(office).endpoint_error(server),"Edit ACL")
	panel.action("v:down0")
	check(Net.Rules.entries(router)[0].src==20,"Move rule in web panel")
	panel.action("v:up1")
	panel.action("v:remove0")
	panel.action("v:remove0")
	check(not Net.allowed(office,server,"TCP",445),"Remove ACL")
	field.unplug(jack(router,"RJ45"))
	game.held_device = ""
	pair("patch6a",jack(a,"RJ45",2),jack(guard,"RJ45"))
	var cli = console(guard)
	for line in ["interface vlan 10","ip address 10.10.0.1/25","dhcp pool 100 110","interface vlan 20","ip address 10.10.0.129 255.255.255.192","dhcp pool 140 150","interface vlan 30","ip address 10.30.0.1/23","dhcp pool 10.30.0.255 10.30.1.5","interface 1","switchport mode trunk","exit","ip routing","rule add deny 10 30 * any *","rule add allow 10 30 10.30.0.255 tcp 80","rule add deny 20 30 * any *"]:
		var response = cli.run(line)
		check(response.begins_with("OK") or line in ["interface 1","exit"],line+" "+response)
	check("10.10.0.128/26" in cli.run("show ip route"),"CLI network address")
	check("10.30.0.255 tcp 80" in cli.run("show rules"),"CLI rules")
	check(not Roles.site(office,ip) and not Roles.site(stock,ip),"First match and explicit deny")
	cli.run("rule move 2 1")
	check(Roles.site(office,ip) and not Roles.site(stock,ip),"Move above deny")
	cli.run("rule delete 2")
	check("Odpowiedź" in Net.ping(office,ip),"Default allow")
	cli.run("rule default deny")
	check("Odpowiedź" not in Net.ping(office,ip),"Default deny")
	for bad in ["allow 10 20 * tcp 65536","allow 10 20 * tcp 2-1","deny 10 20 * icmp 1","deny 10 30 10.30.1.255 any *","deny 20 20 * any *","allow 10 50 * udp 53"]:
		check(not cli.run("rule add "+bad).begins_with("OK"),"Reject "+bad)
	cli.run("rule add allow 10 30 * icmp *")
	check("Odpowiedź" in Net.ping(office,ip) and "Odpowiedź" not in Net.ping(stock,ip),"ICMP separately allowed")
	server.startup.disk.config.dns_service = true
	check(not Roles.available(office,server,"dns_service"),"DNS blocked")
	cli.run("rule add allow 10 30 * udp 53")
	check(Roles.available(office,server,"dns_service") and not Net.allowed(office,server,"TCP",53),"UDP only exception")
	check(VL.save(guard,30,"delete")!="","Keep referenced VLAN")
	Net.Media.format_disk(stock.medium("nvme"),"luna_srv","magazyn","technik")
	stock.startup = Net.Media.boot(stock)
	stock.startup.disk.config.wifi = false
	var network = preload("res://scripts/linux_network.gd")
	var lease = Roles.renew(stock,"eth0")
	check(lease in ["10.10.0.140","10.10.0.141"] and lease+"/26 dynamic" in network.run(stock,["ip","addr"]),"Linux address via DHCP")
	check("10.10.0.128/26" in network.run(stock,["ip","route"]),"Linux route via DHCP")
	check(not Roles.site(stock,ip),"Linux also filtered")
	cli.run("ip address 192.168.10.12/25")
	check("192.168.10.12/25" in cli.run("show ip"),"Management mask")
	print("VLAN ACL failures = ",failures)
	await game.shutdown(1 if failures else 0)
