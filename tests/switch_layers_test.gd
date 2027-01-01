extends "res://tests/vlan_test.gd"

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
	var l3_models = ["s16","switch","p24","p48","x24","switch_core","x16f"]
	var l2_models = ["switch_home","s8","switch_office","p16","s10","s12"]
	for id in l3_models+l2_models:
		var probe = Node.new()
		probe.set_meta("network_id",id)
		check(VL.l3(probe)==(id in l3_models),"Layer support "+id)
		check(("L2/L3" in Config.Hardware.label_of(id))==(id in l3_models),"Equipment label "+id)
		probe.free()
	var core = rack.install_device("x24",8)
	var access = rack.install_device("p16",10)
	for device in [core,access]: power(device)
	pair("patch7",jack(pc,"RJ45"),jack(core,"RJ45",5))
	pair("patch6a",jack(core,"RJ45",2),jack(access,"RJ45",2))
	var office = client("biuro1",core,0)
	var colleague = client("biuro2",access,0)
	var stock = client("magazyn",access,1)
	var panel = configure(access)
	panel.action("v:net")
	panel.action("v:routing")
	check(not Config.value(access,"ip_routing",false) and panel.note==VL.L2_ONLY,"No L3 through panel")
	check(VL.save(access,10,"gateway","10.10.0.1/24")==VL.L2_ONLY,"No SVI on L2")
	var cli = console(access)
	for line in ["interface vlan 10","ip routing","show ip route","rule default deny"]:
		check(cli.run(line)==VL.L2_ONLY,"Reject "+line)
	cli.run("vlan 10")
	check(cli.run("ip address 10.10.0.1/24")==VL.L2_ONLY and not VL.networks(access)[10].gateway,"No CLI SVI on L2")
	field.unplug(cli.wire.ends[0])
	game.held_device = ""
	panel = configure(core)
	panel.action("v:net")
	panel.action("v:pick10")
	enter(panel,"gateway","10.10.0.1/24")
	enter(panel,"pool","100 149")
	cli = console(core)
	for line in ["interface vlan 20","ip address 10.20.0.1 255.255.255.192","dhcp pool 20 40","exit"]:
		var response = cli.run(line)
		check(response.begins_with("OK") or line=="exit",line+" "+response)
	check("10.20.0.1/26" in cli.run("show ip interface brief"),"SVI and prefix")
	check("10.10.0.0/24" in cli.run("show ip route"),"Connected routes")
	check(Net.address(stock)=="10.20.0.20","DHCP over L2 trunk")
	check(Net.path_to(office,colleague) and not Net.path_to(office,stock),"L2 only by default")
	panel.action("v:routing")
	check(Net.path_to(office,stock).get("via")=="10.10.0.1","Route through switch")
	check("Odpowiedź" in Net.ping(stock,Net.address(office)),"Return route")
	check(not Net.internet_path(stock),"No implicit ISP")
	check(not Net.scan(office).any(func(item):return item.get("id")==stock.get_instance_id()),"No broadcast routing")
	cli.run("rule add deny 10 20 * icmp *")
	check("Odpowiedź" not in Net.ping(office,Net.address(stock)),"Filter routed ICMP")
	cli.run("rule delete 1")
	cli.run("no ip routing")
	check(not Net.path_to(stock,office) and Net.path_to(office,colleague),"Disable L3, keep L2")
	cli.run("ip routing")
	check("Odpowiedź" in Net.ping(office,Net.address(stock)),"CLI routing restored")
	panel.action("v:ports")
	enter(panel,"list2","1,10")
	check(not Net.path_to(office,stock) and not Net.address(stock),"Cannot bypass trunk allow list")
	print("L2/L3 switch failures = ",failures)
	await game.shutdown(1 if failures else 0)
