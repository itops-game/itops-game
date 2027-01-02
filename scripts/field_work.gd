extends Node
## First person placement, lead ownership and the focused connector view.
const Power := preload("res://scripts/device_power.gd")
const Ports := preload("res://scripts/port_map.gd")
const Hardware := Ports.Hardware
const Factory := preload("res://scripts/device_factory.gd")
const View := preload("res://scripts/port_view.gd")
const Lead := preload("res://scripts/patch_lead.gd")
var game: Node
var player: Node3D
var pending := {}
var pack := preload("res://scripts/backpack.gd").new()
var cabling := preload("res://scripts/cabling.gd").new()
var battery_time := 0.0
var session := preload("res://scripts/screen_session.gd").new()
var console := preload("res://scripts/bios_console.gd").new()
var occupied := {}
var view: Control
var active: bool:
	get: return is_instance_valid(view) and not view.is_queued_for_deletion()

func _ready() -> void:
	game = get_parent()
	player = game.player
	add_child(cabling)
	pack.setup(self)
	add_child(console)
	add_child(session)
	set_process(false)

func _process(delta: float) -> void:
	battery_time += delta
	if battery_time<1.0:
		return
	Power.tick(occupied,battery_time)
	battery_time = 0.0
	if active:
		view.queue_redraw()

func context(body: Node, use: bool) -> String:
	var held: String = game.held_device
	var hint := cabling.context(body,use)
	if hint: return hint
	if Hardware.kind(held)=="usb":
		var computer := target(body)
		if computer and computer.has_method("set_loose_context"):
			if use:
				open(computer)
			return "[E] Wybierz port USB   |   [F] Zmień stronę w widoku złączy"
	if pending or held in Ports.ENDS:
		var device := target(body)
		if device:
			if use:
				open(device)
			return "[E] Zbliżenie złączy  •  " + ("drugi koniec  |  [Q] odłącz pierwszy" if pending else game.device_label(held))
		if pending:
			if body and body.get_script()==game.DoorScript and not body.is_open:
				if use:
					body.interact(player)
				return "[E] Otwórz drzwi   |   [Q] anuluj połączenie"
			return "Wyceluj w drugie urządzenie   |   [Q] anuluj połączenie"
	if body:
		var surface: String = body.get_meta("surface","")
		if surface=="wall" and held in ["lan_socket","power_socket"]:
			if use:
				place_socket(body)
			return "[E] Zamontuj na ścianie • "+game.device_label(held)
		if surface in ["floor","desk"] and held in Hardware.PC.CASES:
			if use:
				place_pc(body)
			return "[E / Q] Postaw komputer na " + ("biurku" if surface=="desk" else "podłodze")
	return ""

func _clear(pos: Vector3, size: Vector3, yaw: float) -> bool:
	var query := PhysicsShapeQueryParameters3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	query.shape = shape
	query.transform = Transform3D(Basis(Vector3.UP,yaw),pos)
	query.collision_mask = 1
	return player.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty()

func place_socket(wall: Node3D) -> void:
	var p: Vector3 = player.ray.get_collision_point()
	var n: Vector3 = player.ray.get_collision_normal()
	var size: Vector3 = wall.get_child(1).shape.size
	var local := wall.to_local(p).abs()
	var yaw := atan2(n.x,n.z)
	var edge := size.z/2-local.z if absf(n.x)>0.9 else size.x/2-local.x
	if absf(n.y)>0.01 or edge<0.11 or size.y/2-local.y<0.09 or not _clear(p+n*0.066,Vector3(0.218,0.166,0.12),yaw):
		game._message("Wybierz wolny fragment ściany z dala od krawędzi")
		return
	var socket := preload("res://scripts/socket.gd").new()
	socket.device_type = game.held_device
	game.add_child(socket)
	socket.global_position = p+n*0.008
	socket.rotation.y = yaw
	game.held_device = ""
	game._update_held()
	game._message("Zamontowano gniazdo   |   [T] złącza   [R] zabierz")

func place_pc(surface: Node3D) -> void:
	var yaw := player.global_rotation.y
	var rack_pc: bool = game.held_device in Hardware.PC.RACK
	var p := player.global_position - player.global_basis.z*0.85
	p.y = 0.0
	if surface:
		if player.ray.get_collision_normal().y<0.99:
			game._message("Wyceluj w górną powierzchnię blatu lub podłogę")
			return
		p = player.ray.get_collision_point()
		if surface.get_meta("surface")=="desk":
			var desk: Node3D = surface.get_parent()
			var half: Vector3 = desk.get_meta("top_size")/2
			var point := desk.to_local(p)
			var margin := 0.245 if rack_pc else 0.106
			point.x = clampf(point.x,-half.x+margin,half.x-margin)
			point.z = clampf(point.z,-half.z+0.216,half.z-0.216)
			point.y = desk.get_meta("top_y")
			p = desk.to_global(point)
			yaw = desk.global_rotation.y
			if desk.to_local(player.global_position).z<0:
				yaw += PI
	if p.x<-3.4 and p.z<-2.6:
		p.y = maxf(p.y,0.035)
	var bounds := Vector3(0.49,0.22,0.46) if rack_pc else Vector3(0.20,0.401,0.417)
	if not _clear(p+Vector3.UP*(bounds.y/2+0.01),bounds,yaw):
		game._message("Za mało miejsca na obudowę. Wybierz wolne miejsce")
		return
	var pc: Node3D = game._held_server_node
	if not is_instance_valid(pc):
		pc = Factory.make(game.held_device)
		game.add_child(pc)
	game._held_server_node = null
	game.held_device = ""
	game._update_held()
	pc.drop_loose_server(p if rack_pc else p-Basis(Vector3.UP,yaw).x*0.065,yaw)
	if not pc.has_meta("host_label"):
		pc.set_meta("host_label", Hardware.label_of(pc.case_id))
	game._message("Postawiono komputer   |   [T] złącza   [E] zabierz")

func target(body: Node) -> Node3D:
	if not body:
		return null
	if body.get("ports") is Node and body.get("rack") and body.ports.is_in_group("kvm_ports"):
		return body.ports.get_parent().get_parent()
	if body.is_in_group("office_printers"):
		return body
	if body.is_in_group("receiver_ports"):
		return body.tower
	if body.has_method("aimed_slot"):
		if not body._at_rear() and not body.is_door_open():
			return null
		var i: int = body.aimed_slot()
		if i<0:
			return null
		var load_unit: Node3D = body.load_at(i)
		if load_unit:
			return load_unit
		if body.slots[i]:
			return body.slots[i]
		if not body._at_rear():
			return null
		# Rear panels are recessed, so the first collision can be several U away.
		var nearest: Node3D
		var distance := INF
		for u in body.units:
			if body.slots[u] and absf(i-u)<distance:
				distance = absf(i-u)
				nearest = body.load_at(u) if body.load_at(u) else body.slots[u]
		return nearest
	if body.get("server") and body.server and not body.server._on_service_bench():
		return body.server
	if body.is_in_group("desk_slots") and body.device_type=="monitor" and body.device.visible:
		return body
	if body.get("device_type") in ["power_socket","lan_socket"] and body.has_method("_animate_face"):
		return body
	if body.is_in_group("ap_mounts") and body.device_type!="":
		return body
	if body.get_script() == game.PickupScript and body.device_type in Hardware.NETWORK:
		return body.get_child(0)
	return null

func rack_choices(rack: Node) -> Array:
	var choices := []
	for i in rack.units:
		var device: Node3D = rack.load_at(i) if rack.load_at(i) else rack.slots[i]
		if not device or device in choices:
			continue
		if not Ports.ports_for(device).is_empty():
			choices.append(device)
	return choices

func change_device(direction: int) -> void:
	var rack: Node = view.unit.get_parent()
	if not rack.has_method("aimed_slot"):
		return
	var choices := rack_choices(rack)
	if choices.size()<2:
		return
	var device: Node3D = choices[posmod(choices.find(view.unit)+direction,choices.size())]
	var side: Vector3 = view.ports[view.selected].normal
	view.close()
	# Browsing from a front-facing switch should still land on server jacks.
	open(device,Vector3.ZERO if device.get("case_id") in Hardware.CASES else side)

func open(unit: Node3D, side := Vector3.ZERO) -> void:
	if active or not unit:
		return
	var ports := Ports.ports_for(unit,cabling.specialty(game.held_device))
	var rack: Node = unit.get_parent()
	if ports.is_empty():
		game._message("Wybierz wpięty przewód na urządzeniu [T] i ułóż go [O]" if unit.get_meta("network_id","") in ["guide1","guide2"] else "Brak dostępnych złączy. Sprawdź osłonę i wyposażenie urządzenia")
		return
	if side == Vector3.ZERO:
		var rear: bool = unit.get("case_id") in Hardware.CASES or (rack.has_method("aimed_slot") and rack._at_rear())
		side = Vector3.FORWARD if rear else Vector3.BACK
	view = View.new()
	add_child(view)
	view.begin(self,unit,ports,side)

func _input(event: InputEvent) -> void:
	if pack.visible or (not active and not player.input_locked and not game.mount_active and not game.service_active):
		if pack.handle(event):
			get_viewport().set_input_as_handled()
			return
	if cabling.preview:
		cabling.preview.handle(event)
		get_viewport().set_input_as_handled()
		return
	if cabling.working:
		get_viewport().set_input_as_handled()
		return
	if cabling.board:
		cabling.board.handle(event)
		get_viewport().set_input_as_handled()
		return
	if not active and not player.input_locked and event is InputEventKey and event.pressed and not event.echo and cabling.handle_key(event.keycode,player.ray.get_collider()):
		get_viewport().set_input_as_handled()
		return
	if session.handle(event) or console.handle(event):
		get_viewport().set_input_as_handled()
		return
	if active:
		view.handle(event)
		get_viewport().set_input_as_handled()
	elif not player.input_locked and event is InputEventKey and event.pressed and not event.echo and event.keycode==KEY_T:
		var device := target(player.ray.get_collider())
		if device and (game.held_device=="" or game.held_device in Ports.ENDS or Hardware.kind(game.held_device)=="usb"):
			open(device)
		else:
			game._message("Wyceluj w urządzenie z przewodem lub pustą ręką")
		get_viewport().set_input_as_handled()

func cancel() -> void:
	if active:
		view.close()
	elif pending:
		pending.plug.queue_free()
		pending.clear()
		game._message("Wypięto pierwszy koniec. Przewód jest w ręce")

func _kvm(port: Dictionary) -> Node:
	return port.unit.get_node("Chassis/Ports") if port.channel>=0 else null

func _channel_error(port: Dictionary, host: Node) -> String:
	var sw := _kvm(port)
	if not sw:
		return ""
	var i: int = port.channel
	if not host.has_method("set_loose_context"):
		return "KVM wymaga komputera lub serwera"
	if sw.hosts[i] and sw.hosts[i]!=host:
		return "Oba przewody kanału muszą prowadzić do tego samego komputera"
	if host in sw.hosts and sw.hosts.find(host)!=i:
		return "Ten komputer jest już na innym kanale"
	if sw.links[i] and not sw.physical.has(i):
		return "Odłącz symulowane połączenie tego kanału"
	return ""

func usb_in_use(pc: Node, slot: String) -> bool:
	for wire in occupied.values():
		for p in wire.ends:
			if p.unit==pc and p.get("slot","")==slot:
				return true
	return pending.get("unit")==pc and pending.get("slot","")==slot

func attach(port: Dictionary) -> String:
	var id: String = game.held_device
	if port.unit.get("device_type")=="lan_socket" and port.unit.faceplate_off: return "Zamknij osłonę przed wpięciem patchcordu"
	if occupied.has(port.id):
		return "Port zajęty. Odłóż przewód i użyj [R]"
	if port.has("slot") and (port.unit._occupied(port.slot) or port.get("accessory","")!=""):
		return "Zajęty port USB. Najpierw odłącz urządzenie"
	if id=="":
		return "Weź odpowiedni przewód lub urządzenie USB z magazynu"
	if port.unit.is_in_group("desk_slots") and port.kind.ends_with(" IN"):
		for wire in occupied.values():
			for end in wire.ends:
				if end.unit==port.unit and end.kind.ends_with(" IN"):
					return "Odłącz poprzednie źródło obrazu monitora"
	if id in Hardware.CABLE_MBPS and game.held_media.has("cut_end"):
		return "Brak wtyku RJ45. Odłóż przewód na regał A i użyj zaciskarki"
	if not Ports.accepts(id,pending,port):
		return "Niezgodne złącze. Wybierz odpowiednie wejście lub wyjście"
	if Hardware.kind(id)=="usb":
		if not port.unit.install_into(port.slot,id,game.held_media):
			return port.unit.install_block_reason(id)
		game.held_device = ""
		game._update_held()
		game._message("Podłączono • "+Hardware.label_of(id))
		return ""
	if not pending:
		pending = port.duplicate()
		pending.plug = Lead.plug(port,id)
		game._message("Pierwszy koniec wpięty   |   [E] drugie urządzenie   [Q] anuluj")
	else:
		var length: float = Ports.length_cm(id,game.held_media)/100.0
		if Ports.world(port).distance_to(Ports.world(pending))>length:
			return "Za krótki przewód (%.2f m)" % length
		if id.begins_with("patch") and not cabling.reachable(Ports.world(port),Ports.world(pending),length):
			return "Nie można prowadzić patchcordu przez ścianę. Użyj gniazda i przepustu"
		var error := _channel_error(port,pending.unit)+_channel_error(pending,port.unit)
		if error!="":
			return error
		var label: String = game.device_label(id)
		_connect_lead(id,pending,port,game.held_media)
		pending = {}
		game.held_device = ""
		game._update_held()
		game._message("Połączono • "+label)
	return ""

# Initial desk connections have the same plugs, routing and ownership as hand-wired leads.
func install_lead(id: String, source: Node3D, destination: Node3D) -> void:
	var ends := []
	for unit in [source,destination]:
		var kind: String = Ports.ENDS[id][ends.size()]
		for port in Ports.ports_for(unit):
			if port.kind==kind and not occupied.has(port.id):
				ends.append(port)
				break
	if ends.size()!=2 or not Ports.accepts(id,ends[0],ends[1]):
		push_error("Missing desk connection: "+id)
		return
	ends[0].plug = Lead.plug(ends[0],id)
	_connect_lead(id,ends[0],ends[1])

func _connect_lead(id: String, first: Dictionary, port: Dictionary,media := {}) -> void:
	var wire := Lead.new()
	add_child(wire)
	wire.length_cm = Ports.length_cm(id,media)
	wire.build(id,first,port,media.get("pinout",Lead.Mapping.FACTORY))
	for p in [first,port]:
		occupied[p.id] = wire
		p.unit.set_meta("wired",p.unit.get_meta("wired",0)+1)
		var sw := _kvm(p)
		var other: Node = port.unit if p.id==first.id else first.unit
		if sw:
			sw.set_patch(p.channel,other,p.kind,true)
			if p.kind=="USB-B":
				sw.usb_slots[p.channel] = (port if p.id==first.id else first).get("slot","usb0")
		if p.unit.is_in_group("desk_slots") and p.kind.ends_with(" IN"):
			p.unit.video_host = other
	Power.refresh(occupied)
	set_process(true)

func unplug(p: Dictionary) -> String:
	if game.held_device!="":
		return "Najpierw zwolnij rękę"
	if p.get("accessory","")=="keyboard":
		return "Zabierz klawiaturę z biurka, aby zwolnić port"
	if p.has("slot") and p.unit._occupied(p.slot):
		game.held_device = p.unit.take_out(p.slot)
		game.held_media = p.unit.ejected_media
		game._update_held()
		return "" if game.held_device!="" else "Nie można wyjąć urządzenia"
	if not occupied.has(p.id):
		return "To gniazdo jest wolne"
	var wire: Node = occupied[p.id]
	wire.release_guide()
	for port in wire.ends:
		occupied.erase(port.id)
		port.unit.set_meta("wired",port.unit.get_meta("wired")-1)
		var sw := _kvm(port)
		if sw:
			sw.set_patch(port.channel,null,port.kind,false)
		if port.unit.is_in_group("desk_slots") and port.kind.ends_with(" IN"):
			port.unit.video_host = null
		port.plug.queue_free()
	Power.refresh(occupied,wire.ends)
	set_process(not occupied.is_empty())
	game.held_device = wire.cable
	if wire.cable.begins_with("patch"): game.held_media = {"pinout":wire.terminations.duplicate(true),"length_cm":wire.length_cm}
	wire.queue_free()
	game._update_held()
	game._message("Przewód wrócił do ręki")
	return ""

func can_move(rack: Node, motion: Vector3) -> bool:
	for line in cabling.runs:
		for p in line.ends:
			if rack.is_ancestor_of(p.unit): return false
	for wire in occupied.values():
		var a: Dictionary = wire.ends[0]
		var b: Dictionary = wire.ends[1]
		var moves_a: bool = rack==a.unit or rack.is_ancestor_of(a.unit)
		var moves_b: bool = rack==b.unit or rack.is_ancestor_of(b.unit)
		if moves_a==moves_b:
			continue
		var delta := Ports.world(a)-Ports.world(b)+(motion if moves_a else -motion)
		if delta.length()>wire.length_cm/100.0: return false
		if wire.guide or wire.side:
			var predicted: Array = wire.previous.duplicate()
			var frame: Node3D = wire.rack_node()
			for i in 4:
				if (moves_a if i<2 else moves_b): predicted[i] += motion
				if frame==rack: predicted[i] -= motion
			if wire.span(wire.routed_points(predicted,frame,wire.guide,wire.side,wire.lane))>wire.budget():
				return false
	return true
