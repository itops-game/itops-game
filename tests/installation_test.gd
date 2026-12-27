extends SceneTree
## godot --headless --script res://tests/installation_test.gd
const Ports := preload("res://scripts/port_map.gd")
var failures := 0
var game
var player
var field

func _initialize():
	run.call_deferred()

func check(ok: bool, label: String):
	if not ok:
		push_error(label)
		failures += 1

func aim(eye: Vector3, point: Vector3):
	player.global_position = eye-Vector3.UP*player.cam.position.y
	player.cam.look_at(point)
	player.ray.force_raycast_update()
	return player.ray.get_collider()

func jack(unit: Node3D, kind: String, n := 0) -> Dictionary:
	for port in Ports.ports_for(unit):
		if port.kind==kind:
			if n==0:
				return port
			n -= 1
	check(false,"Missing "+kind+" on "+str(unit))
	return {}

func pair(id: String, first: Dictionary, second: Dictionary):
	game.held_device = id
	check(field.attach(first)=="","First end "+id)
	check(field.attach(first)!="","Cannot connect to same port")
	check(field.attach(second)=="","Second end "+id)
	check(game.held_device=="" and field.occupied.has(first.id),"Wire owns both ends")
	var wire = field.occupied[first.id]
	check(wire.mesh.get_surface_count()==1,"Cable mesh "+id)

func disconnect_player_desk():
	# Start manual cabling and power tests with a disconnected workstation.
	for wire in field.occupied.values():
		var end: Dictionary = wire.ends[0]
		if field.occupied.has(end.id):
			check(field.unplug(end)=="","Unplug initial desk lead")
			game.held_device = ""
	game._update_held()

func check_desk_wiring():
	for tower in get_nodes_in_group("kvm_hosts"):
		if not tower.get("station_keys"):
			continue
		var desk = tower.get_parent()
		var hole: Vector3 = desk.get_node("CablePassage").position
		for screen in desk.get_children():
			if not screen.is_in_group("desk_slots") or screen.device_type!="monitor":
				continue
			for cable in ["vga","hdmi"]:
				var input := jack(screen,cable.to_upper()+" IN")
				var output := jack(tower,cable.to_upper()+" OUT")
				if cable=="vga":
					pair(cable,input,output)
				else:
					pair(cable,output,input)
				var wire = field.occupied[input.id]
				var path: PackedVector3Array = wire.route(wire.previous)
				var crossings := 0
				for i in range(1,path.size()):
					var a: Vector3 = desk.to_local(path[i-1])-hole
					var b: Vector3 = desk.to_local(path[i])-hole
					for y in [0.0,-0.04,-0.07]:
						if minf(a.y,b.y)<=y and maxf(a.y,b.y)>y:
							var p := a.lerp(b,(y-a.y)/(b.y-a.y))
							check(absf(p.x)<0.046 and absf(p.z)<0.026,"Cable inside passage "+cable)
							crossings += 1
				check(crossings==3,"Cross tabletop once")
				field.unplug(input)
				game.held_device = ""
		var receiver := jack(tower,"USB-A",2)
		check(receiver.accessory=="receiver" and receiver.normal==Vector3.BACK,"Front receiver")
		game.held_device = "flash"
		field.open(tower,Vector3.BACK)
		var view = field.view
		check(view.ports.size()==3 and view.ports[view.selected].slot=="usb3","Front USB auto-select")
		check(field.attach(receiver)!="","Occupied receiver socket")
		view._apply(false)
		check(tower._slots.usb3.comp=="flash" and not field.pending,"Hotplug flash")
		check(field.unplug(jack(tower,"USB-A",3))=="" and game.held_device=="flash","Recover flash")
		game.held_device = ""
		field.unplug(receiver)
		check(not tower.station_receiver.paired_mouse.receiver_connected(),"Receiver removed")
		field.attach(jack(tower,"USB-A",3))
		check(tower.station_receiver.paired_mouse.receiver_connected(),"Receiver working in other port")
		field.unplug(jack(tower,"USB-A",3))
		field.attach(jack(tower,"USB-A",2))
	var fov: float = player.cam.fov
	for i in 12:
		player._zoom(MOUSE_BUTTON_WHEEL_UP)
	check(player.look_zoom==5.0 and player.cam.fov<fov,"Walk zoom")
	player._zoom(MOUSE_BUTTON_WHEEL_DOWN)
	check(player.look_zoom<5.0,"Zoom out")
	player._zoom(MOUSE_BUTTON_MIDDLE)
	check(is_equal_approx(player.cam.fov,fov),"Reset walk zoom")
	player.input_locked = true

func run():
	game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	current_scene = game
	player = game.player
	field = game.field
	player.input_locked = true
	await physics_frame
	await physics_frame
	disconnect_player_desk()
	check_desk_wiring()
	for i in range(4,8):
		var rack = game._racks[i]
		rack.toggle_wheels()
		await create_timer(1.0).timeout
		var sides := 0
		for panel in rack.get_children():
			if panel.get_script()!=rack.SidePanelScript or panel.rear:
				continue
			sides += 1
			panel.interact(player)
			await create_timer(0.45).timeout
			check(panel.removed and not panel.rack_side_parts[0].visible,"Side off "+rack.rack_name)
			panel.interact(player)
			check(not panel.removed and panel.rack_side_parts[0].visible,"Side on")
		check(sides==2,"Both sides")
		rack.toggle_wheels()
		await create_timer(1.0).timeout
	var wall = aim(Vector3(4,1.4,-6),Vector3(4,1.1,-8))
	check(wall.get_meta("surface","")=="wall","Wall target")
	for id in ["lan_socket","power_socket"]:
		game.held_device = id
		field.context(wall,true)
		await physics_frame
		var socket = aim(Vector3(4,1.4,-6),Vector3(4,1.1,-8))
		check(socket.get("device_type")==id and Ports.ports_for(socket).size()==2,"Mount on bare wall "+id)
		socket.remove_item()
		check(game.held_device==id,"Recover socket")
		game.held_device = ""
		await physics_frame
	var tower = get_nodes_in_group("kvm_hosts")[-1]
	var desk = tower.get_parent()
	tower.part_interact(tower._chassis_body,player)
	check(game._held_server_node==tower,"Pick up original tower")
	var target = desk.to_global(Vector3(-0.88,0.816,0.21))
	var surface = aim(target+Vector3(0,0.75,0.65),target)
	check(surface.get_meta("surface","")=="desk","Desktop ray")
	field.context(surface,true)
	check(game.held_device=="" and is_equal_approx(tower.global_position.y,target.y+0.208),"Desktop placement")
	var monitor = desk.get_children().filter(func(node): return node.is_in_group("desk_slots") and node.device_type=="monitor")[0]
	var monitor_in := jack(monitor,"VGA IN")
	pair("vga",jack(tower,"VGA OUT"),monitor_in)
	var desktop_wire = field.occupied[monitor_in.id]
	for p in desktop_wire.route(desktop_wire.previous):
		check(desk.to_local(p).y>desk.get_meta("top_y"),"Both devices above desktop")
	field.unplug(monitor_in)
	game.held_device = ""
	await physics_frame
	check(aim(tower.global_position+Vector3(0.06,0.1,0.8),tower.global_position+Vector3.RIGHT*0.06).get("server")==tower,"Reach placed computer")
	tower.part_interact(tower._chassis_body,player)
	surface = aim(Vector3(3.9,1.6,-4),Vector3(3.9,0,-5.2))
	field.context(surface,true)
	check(is_equal_approx(tower.global_position.y,0.208) and tower._occupied("cpu"),"Floor PC and preserved build")
	var rack = game._racks[0]
	rack.toggle_door()
	var tray = rack.install_device("rack_shelf",19)
	var load_unit = rack.place_on_shelf("router",19)
	check(load_unit!=null and not rack.is_slot_free(20),"Full width router on shelf")
	check(rack.place_on_shelf("switch_home",19)==null and rack.detach_device()==null,"Reject occupied shelf and removal")
	check(rack.take_load(19)=="router" and rack.is_slot_free(20),"Recover router")
	check(rack.place_on_shelf("switch_core",19)==null,"Reject excessive depth")
	var small = rack.place_on_shelf("switch_home",19)
	var panel = rack.install_device("patch",22)
	var kvm = rack.install_device("kvm32",25)
	var pdu = rack.install_device("pdu_iec",28)
	var ups = rack.install_device("ups_core",30)
	await create_timer(0.8).timeout
	var port = jack(small,"RJ45")
	var peer = jack(panel,"RJ45",4)
	pair("patch5e",port,peer)
	check(rack.take_load(19)=="","Disconnect first")
	check(field.unplug(peer)=="" and game.held_device=="patch5e","Disconnect at either end")
	game.held_device = "patch6a"
	check(field.attach(peer)=="","First endpoint")
	check(field.attach(jack(tower,"RJ45"))!="","Length limit")
	field.cancel()
	check(not field.pending and game.held_device=="patch6a","Keep item on cancel")
	pair("cord_rack",jack(pdu,"C13"),jack(kvm,"C14"))
	field.unplug(jack(kvm,"C14"))
	pair("cord_ups",jack(ups,"C19"),jack(rack.install_device("ups",35),"C20"))
	field.unplug(jack(ups,"C19"))
	tower.global_position = rack.to_global(Vector3(0.79,1,0))
	pair("vga",jack(tower,"VGA OUT"),jack(kvm,"VGA IN",8))
	pair("usb_ab",jack(kvm,"USB-B",8),jack(tower,"USB-A",1))
	var sw = kvm.get_node("Chassis/Ports")
	check(sw.selected==0 and sw.links[8]==3 and sw.hosts[8]==tower,"Unpowered KVM retains wiring without selecting the channel")
	field.unplug(jack(tower,"USB-A",1))
	check(sw.links[8]==1,"Keep VGA when USB removed")
	game.held_device = ""
	field.unplug(jack(tower,"VGA OUT"))
	check(sw.hosts[8]==null and not sw.physical,"Release physical KVM channel")
	var screen
	for slot in desk.get_children():
		if slot.is_in_group("desk_slots") and slot.device_type=="monitor":
			screen = slot
	tower.global_position = screen.global_position+Vector3.RIGHT*0.6
	pair("hdmi",jack(screen,"HDMI IN"),jack(tower,"HDMI OUT"))
	check(field.unplug(jack(screen,"HDMI IN"))=="","Monitor HDMI")
	var power = rack.install_device("pdu_eu",38)
	pair("cord_dc",jack(power,"230 V"),jack(small,"DC"))
	field.unplug(jack(power,"230 V"))
	tower.global_position = rack.to_global(Vector3(0.7,1,0))
	pair("cord_pc",jack(power,"230 V"),jack(tower,"C14"))
	check(not field.can_move(rack,Vector3(0,0,4)),"Prevent stretching external power cable")
	field.unplug(jack(power,"230 V"))
	var large = rack.install_device("switch_core",15)
	game.held_device = "patch5e"
	var aimed = aim(rack.to_global(Vector3(0,rack.slot_y(22),1.25)),rack.to_global(Vector3(0,rack.slot_y(22),rack.front_z)))
	check(field.target(aimed)==panel,"Actual rack ray")
	field.context(aimed,true)
	await process_frame
	var view = field.view
	check(field.active and view.ports.size()==24,"Inspection camera")
	for i in view.ports.size():
		var xy = view._screen(i)
		check(view.get_rect().has_point(xy) and view._pick(xy)==i,"Pick jack "+str(i))
	field.change_device(-1)
	check(field.view.unit==small,"Browse shelf")
	field.change_device(-1)
	await process_frame
	view = field.view
	check(view.unit==large and view.ports.filter(func(p): return p.kind=="RJ45").size()==48,"Browse full-width switch")
	for i in view.ports.size():
		var xy = view._screen(i)
		check(view.get_rect().has_point(xy) and view._pick(xy)==i,"Pick switch jack "+str(i))
	view._apply(false)
	check(not field.active and field.pending and not player.input_locked,"First end and exit view")
	field.cancel()
	check(field.occupied.is_empty(),"No stale cables")
	game.has_screwdriver = true
	game.held_device = "router"
	game._start_mount_mode(rack)
	check(game.mount_step==-3 and not game.mount_visual.get_node("LeftEar").visible,"Bare chassis")
	game._mount_advance()
	check(game.mount_visual.get_node("LeftEar").visible and not game.mount_visual.get_node("RightEar").visible,"Fit left ear first")
	game._mount_advance()
	check(game.mount_visual.get_node("RightEar").visible and game.mount_step<0,"Fit both ears before slot selection")
	game._mount_advance()
	check(game.mount_step==0,"Allow height selection")
	game._cancel_mount()
	await create_timer(0.6).timeout
	check(game.held_device=="router" and not game.mount_active,"Cancel fitting")
	print("Installation failures = ",failures)
	await game.shutdown(1 if failures else 0)
