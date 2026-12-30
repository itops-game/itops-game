extends "res://tests/installation_test.gd"
## godot --headless --script res://tests/power_test.gd
const Power := preload("res://scripts/device_power.gd")

func disconnect_lead(p: Dictionary):
	check(field.unplug(p)=="","Unplug "+p.label)
	game.held_device = ""

func check_ups_models(rack, mains: Dictionary, peer: Node3D):
	var load_port := jack(peer,"C14")
	for id in ["ups_home","v10","ups_office","ups","ups_core"]:
		var unit = rack.DeviceFactory.make(id)
		rack.add_child(unit)
		unit.position = Vector3(0,1,0)
		var heavy: bool = id in ["ups","ups_core"]
		var inlet := jack(unit,"C20" if heavy else "C14")
		var display = unit.get_node("Chassis/UPSStatus")
		pair("cord_rack",jack(unit,"C13"),load_port)
		check(Power.live(peer) and display.text.begins_with("BAT"),id+" battery start")
		Power.tick(field.occupied,10)
		check(Power.percent(unit)<100,id+" battery drains")
		pair("cord_heavy" if heavy else "cord_pc",mains,inlet)
		Power.tick(field.occupied,12)
		check(Power.live(peer) and display.text=="AC 100%",id+" mains and charging")
		disconnect_lead(mains)
		check(Power.live(peer) and display.text=="BAT 100%",id+" seamless failover")
		Power.tick(field.occupied,unit.get_meta("capacity"))
		check(not Power.live(peer) and display.text=="",id+" battery empty")
		disconnect_lead(load_port)
		unit.queue_free()

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	disconnect_player_desk()
	player.input_locked = true
	await physics_frame
	await physics_frame
	var rack = game._racks[0]
	rack.toggle_door()
	var sw = rack.install_device("switch_core",24)
	var peer = rack.install_device("switch",20)
	var pdu = rack.install_device("pdu_iec",18)
	var ups = rack.install_device("ups_core",12)
	var panel = rack.install_device("patch",10)
	var wall = game.SocketScript.new()
	wall.device_type = "power_socket"
	game.add_child(wall)
	wall.global_position = rack.to_global(Vector3(0.65,1.3,-0.8))
	var mains := jack(wall,"230 V")
	var aux := jack(wall,"230 V",1)
	check_ups_models(rack,mains,peer)
	var a := jack(sw,"RJ45",12)
	var b := jack(peer,"RJ45",3)
	field.open(sw,Vector3.BACK)
	var view = field.view
	var key := InputEventKey.new()
	key.pressed = true
	key.keycode = KEY_F
	view._choose(12)
	view.handle(key)
	await process_frame
	check(view.ports.size()==2 and view.ports[0].kind=="C14","Rear panel from front")
	for i in view.ports.size():
		check(view._pick(view._screen(i))==i,"Select either PSU")
	view.handle(key)
	check(view.ports[view.selected].id==a.id,"Return to selected jack")
	view.close()
	game.held_device = "cord_pc"
	field.open(sw,Vector3.BACK)
	check(field.view.ports[0].kind=="C14","Auto-select rear for power cable")
	field.view.close()
	pair("cord_rack",jack(sw,"C14"),jack(pdu,"C13"))
	pair("cord_rack",jack(pdu,"C13",1),jack(peer,"C14"))
	pair("cord_rack",jack(ups,"C13"),jack(pdu,"C14"))
	check(not Power.live(sw),"Unpowered PDU")
	pair("cord_heavy",jack(ups,"C20"),mains)
	check(Power.live(ups) and not Power.live(sw) and not Power.live(pdu),"PDU starts off")
	field.open(pdu,Vector3.BACK)
	view = field.view
	check(view.ports[view.selected].kind=="I/O","Accessible red switch")
	view._apply(false)
	view.close()
	check(Power.live(sw) and Power.live(peer),"UPS to PDU to switches")
	game.held_device = "patch6a"
	check(field.attach(a)=="" and sw.get_meta("links").is_empty(),"No carrier on dangling lead")
	check(field.attach(b)=="","Second Ethernet end")
	check(sw.get_meta("links").keys()==[a.id] and peer.get_meta("links").keys()==[b.id],"Exact ports lit")
	Power.toggle(pdu,field.occupied)
	check(not Power.live(sw) and sw.get_meta("links").is_empty() and pdu.get_meta("feeds").size()==1,"Switch cuts outputs only")
	Power.toggle(pdu,field.occupied)
	check(sw.get_meta("links").has(a.id),"Restore link with rocker")
	check(sw.get_meta("lan_paths")[0].cable=="patch6a" and peer.get_meta("lan_paths")[0].cable=="patch6a","Keep patch category in both directions")
	check(a.led==24 and b.led==6,"Two lenses per RJ45")
	pair("cord_pc",aux,jack(sw,"C14",1))
	check(sw.get_meta("feeds").size()==2,"Independent power inlets")
	disconnect_lead(mains)
	check(Power.live(peer) and not ups.get_meta("grid") and sw.get_meta("links").has(a.id),"UPS maintains link on battery")
	Power.tick(field.occupied,ups.get_meta("capacity")+1)
	check(Power.live(sw) and not Power.live(peer) and sw.get_meta("feeds").size()==1,"Failover")
	check(sw.get_meta("links").is_empty(),"Lost far-end power")
	pair("cord_heavy",mains,jack(ups,"C20"))
	Power.tick(field.occupied,15)
	check(ups.get_meta("charge")>0 and sw.get_meta("links").has(a.id),"Restore carrier and recharge")
	disconnect_lead(b)
	check(sw.get_meta("links").is_empty() and peer.get_meta("links").is_empty(),"Both LEDs dark after unplug")
	pair("patch6a",a,jack(panel,"RJ45"))
	check(sw.get_meta("links").is_empty(),"No carrier from passive panel")
	var ap = get_nodes_in_group("ap_mounts")[0]
	game.held_device = "ap_straton"
	ap.interact(player)
	ap.global_position = rack.to_global(Vector3(0.6,1,0))
	pair("patch6a",jack(ap,"RJ45"),b)
	var led = ap.find_child("PowerLED",true,false)
	check(Power.live(ap) and peer.get_meta("poe_ports").has(b.id) and led.material_override.albedo_color!=Power.OFF,"PoE")
	disconnect_lead(b)
	check(not Power.live(ap) and led.material_override.albedo_color==Power.OFF,"PoE loss")
	var tower = get_nodes_in_group("kvm_hosts")[-1]
	tower.global_position = rack.to_global(Vector3(0.79,1,0))
	pair("cord_rack",jack(tower,"C14"),jack(pdu,"C13",2))
	pair("patch6a",b,jack(tower,"RJ45"))
	check(Power.live(tower) and not Power.online(tower) and not peer.get_meta("links").has(b.id),"PC in standby")
	tower.press_power()
	await create_timer(2.6).timeout
	check(peer.get_meta("links").has(b.id) and tower.find_child("PowerLED",true,false).material_override.albedo_color!=Power.OFF,"PC link and power")
	disconnect_lead(jack(tower,"C14"))
	check(peer.get_meta("links").is_empty(),"PC lost power")
	var kvm = rack.install_device("kvm",7)
	var server = rack.install_device("server",4)
	check(server.install_into("psu0","psu1600"),"Server PSU")
	var screen = get_nodes_in_group("desk_slots").filter(func(slot): return slot.device_type=="monitor" and slot.device.visible)[0]
	screen.global_position = rack.to_global(Vector3(0.9,1,0))
	for unit in [kvm,server,screen]:
		var bulb = unit.find_child("PowerLED",true,false)
		var power := jack(unit,"C14")
		pair("cord_rack",power,jack(pdu,"C13",2))
		check(bulb.material_override.albedo_color!=Power.OFF,"Status on "+unit.name)
		disconnect_lead(power)
		check(bulb.material_override.albedo_color==Power.OFF,"Status off "+unit.name)
	var strip = rack.install_device("pdu_eu",2)
	pair("cord_rack",jack(strip,"C14"),jack(pdu,"C13",2))
	check(not Power.live(strip),"Schuko PDU starts off")
	Power.toggle(strip,field.occupied)
	check(Power.live(strip),"Schuko PDU on")
	disconnect_lead(mains)
	pair("cord_heavy",jack(strip,"230 V"),jack(ups,"C20"))
	Power.tick(field.occupied,ups.get_meta("capacity")+1)
	check(not Power.live(ups) and not Power.live(strip) and not Power.live(peer),"Loop without wall supply stays dark")
	print("Power test failures = ",failures)
	await game.shutdown(failures)
