extends Node
const Path := preload("res://scripts/duct_path.gd")
const Fixture := preload("res://scripts/wall_fixture.gd")
const Ports := preload("res://scripts/port_map.gd")
const Hardware := Ports.Hardware
const Kit := Hardware.Kit
const Lead := preload("res://scripts/patch_lead.gd")
const Power := preload("res://scripts/device_power.gd")
const Termination := preload("res://scripts/termination.gd")
var game: Node
var field: Node
var vertical := false
var preview: Node3D
var working := false
var was_locked := false

func lock_work() -> void:
	working = true
	if is_instance_valid(game._held_visual): game._held_visual.hide()
	was_locked = field.player.input_locked
	field.player.input_locked = true
	field.player.velocity = Vector3.ZERO

func unlock_work() -> void:
	working = false
	if is_instance_valid(game._held_visual): game._held_visual.show()
	field.player.input_locked = was_locked
	field.player._interact_held = true


var stored: Node3D
var template: Node3D
var start := {}
var spool := ""
var sections := []
var board: Control
var runs := []
var fittings := []

func refresh_fittings() -> void:
	for fitting in fittings: fitting.queue_free()
	fittings.clear()
	var ducts := get_tree().get_nodes_in_group("raceways").filter(func(d): return d.ready_for_wire())
	var cuts := {}
	for i in ducts.size():
		for j in range(i):
			var joint := Path.Joint.between(ducts[i],ducts[j])
			if not joint: continue
			if joint.kind==Path.Joint.TEE:
				if not cuts.has(joint.a): cuts[joint.a] = []
				cuts[joint.a].append(joint)
			var model := Node3D.new()
			add_child(model)
			Path.Joint.build(model,joint)
			fittings.append(model)
	for duct in ducts:
		if duct.has_method("side_walls"): duct.side_walls(cuts.get(duct,[]))

func _ready() -> void:
	field = get_parent()
	game = field.game

func rack_at(body: Node) -> Node:
	while body and body!=game:
		if body.has_method("aimed_slot"): return body if body.wall_mounted else null
		body = body.get_parent()
	return null

func handle_key(code: int,body: Node) -> bool:
	if code==KEY_V and game.held_device in Kit.DUCTS:
		vertical = not vertical
		game._message("Pionowo" if vertical else "Poziomo")
		return true
	if code==KEY_Q and start:
		reset()
		game._message("Anulowano prowadzenie przewodu")
		return true
	if code!=KEY_G or not body: return false
	var rack := rack_at(body)
	if rack:
		unmount(rack)
		return true
	if body.get_meta("surface","")=="wall" and stored and not template:
		plan(body,"rack")
		return true
	return false

func unmount(rack: Node3D) -> void:
	if stored or not game.has_screwdriver or game.held_device!="":
		game._message("Potrzebujesz śrubokrętu, pustych rąk i wolnego uchwytu transportowego")
		return
	if rack.free_slots()!=rack.units or rack.has_any_rails() or rack.service_extended or rack.is_door_open() or (rack._wheel_tween and rack._wheel_tween.is_running()):
		game._message("Opróżnij szafę, zdejmij szyny, dosuń ją i zamknij drzwi")
		return
	var n: int = rack.get_meta("loosened",0)+1
	rack.set_meta("loosened",n%4)
	if n<4:
		game._message("Odkręcono mocowania %d/4 • [G] kolejne" % n)
		return
	stored = rack
	rack.set_meta("parked",true)
	rack.hide()
	rack.position.y = -30
	game._message("Zdjęto "+rack.rack_name+" • [G] wyznacz nowe miejsce na ścianie")

func context(body: Node,use: bool) -> String:
	if not body: return ""
	var held: String = game.held_device
	if start and (held!=spool or not is_instance_valid(start.unit)): reset()
	if body.get_meta("surface","")=="wall":
		if stored and not template and held=="":
			if use: plan(body,"rack")
			return "[E / G] Wyznacz mocowania szafy • "+stored.rack_name
		if held in Kit.DUCTS:
			if use:
				preview = preload("res://scripts/duct_preview.gd").new()
				add_child(preview)
				preview.begin(self,body,held)
				return preview.HELP
			return "[E] Ustaw maskownicę na ścianie   [V] kierunek • "+("pion" if vertical else "poziom")
		if held=="" and game.has_drill:
			if use: plan(body,"bore")
			return "[E] Wywierć przepust przez ściankę działową"+("    [G] szablon szafy" if stored and not template else "")
	if specialty(held):
		var target: Node = field.target(body)
		if target and passive(target):
			if use: field.open(target)
			return "[E] Wybierz tor RJ45   •   "+Kit.ITEMS[held]
	return ""

func plan(wall: Node3D,id: String,position_override = null,normal_override = null,cut_cm := 0) -> void:
	var ray: RayCast3D = field.player.ray
	var normal := ray.get_collision_normal()
	var pos := ray.get_collision_point()
	if position_override!=null:
		pos = position_override
		normal = normal_override
	if id=="bore" and not game.has_drill: return
	var size: Vector3 = wall.get_child(1).shape.size
	var across := absf(normal.x)>0.9
	var thickness := size.x if across else size.z
	var angle := atan2(normal.x,normal.z)
	var local := wall.to_local(pos).abs()
	var free := Vector2(size.z/2-local.z if across else size.x/2-local.x,size.y/2-local.y)
	var extent := Vector3(0.08,0.08,0.025)
	var rotate := false
	if id=="rack": extent = Vector3(0.70,stored.height,stored.depth+0.12)
	elif id in Kit.DUCTS:
		var dim: Vector3 = Kit.DUCTS[id]/1000.0
		var stock := Kit.duct_cm(id,game.held_media)
		if not cut_cm: cut_cm = stock
		if cut_cm<10 or cut_cm>stock: return
		dim.z = cut_cm*0.01
		rotate = vertical
		extent = Vector3(dim.x,dim.z,dim.y) if rotate else Vector3(dim.z,dim.x,dim.y)
	elif thickness>0.25:
		game._message("Przepust wykonasz tylko w ścianie działowej")
		return
	if id in Kit.DUCTS:
		extent.y = maxf(extent.y,0.052) if not rotate else extent.y
		extent.x = maxf(extent.x,0.052) if rotate else extent.x
		extent -= Vector3(0.002,0.002,0)
	if absf(normal.y)>0.01 or free.x<extent.x/2 or free.y<extent.y/2 or not field._clear(pos+normal*(0.003+extent.z/2),extent,angle):
		game._message("Za mało wolnego miejsca na tym fragmencie ściany")
		return
	if id=="bore" and not field._clear(pos-normal*(thickness+0.02),extent,angle+PI):
		game._message("Druga strona ściany jest zajęta")
		return
	if id=="bore":
		game._message("Wiercenie przepustu…")
		lock_work()
		await preload("res://scripts/wall_action.gd").animate(self,pos,Basis(Vector3.UP,angle),false)
		unlock_work()
	if id in Kit.DUCTS:
		var rest := Kit.duct_cm(id,game.held_media)-cut_cm
		if rest>=10 and not field.pack.store(id,{"duct_cm":rest}):
			game._message("Brak miejsca w plecaku na resztę maskownicy")
			return
	var part := Fixture.new()
	game.add_child(part)
	part.global_transform = Transform3D(Basis(Vector3.UP,angle)*Basis(Vector3.BACK,PI/2 if rotate else 0.0),pos+normal*0.001)
	part.setup(self,id,stored if id=="rack" else null,cut_cm)
	if id=="rack": template = part
	elif id=="bore":
		var other := Fixture.new()
		game.add_child(other)
		other.global_transform = Transform3D(Basis(Vector3.UP,angle+PI),pos-normal*(thickness+0.001))
		other.setup(self,id)
		part.peer = other
		other.peer = part
	else:
		game.held_device = ""
		game._update_held()
	game._message("Gotowy przepust • wybierz go ze szpulą w ręce" if part.peer else "Szablon gotowy • weź wiertarkę i wywierć otwory [E]")

static func specialty(held: String) -> bool:
	return held.begins_with("reel") or held in ["krone","tester","crimper"]

static func passive(unit: Node) -> bool:
	return unit.get("device_type")=="lan_socket" or Hardware.NETWORK.get(unit.get_meta("network_id",""),{}).get("kind")=="patch"

func reset() -> void:
	start = {}
	sections = []

func via(part: Node3D) -> void:
	if not start:
		game._message("Najpierw wybierz gniazdo LAN albo port patch panelu")
		return
	if not part.is_open():
		game._message("Najpierw otwórz maskownicę pustą ręką")
		return
	if part.runs.size()>=part.capacity or part in sections or part.peer in sections:
		game._message("Odcinek pełny lub już wybrany")
		return
	var join := Path.join_parts(self,sections.back(),part) if sections else Path.tail(self,start,part)
	if not join:
		game._message("Brak ciągłości • dosuń maskownice lub użyj przepustu")
		return
	sections.append(part)
	game._message("Odcinków w trasie • %d    [E] następny lub tor końcowy    [Q] anuluj" % sections.size())

func reachable(a: Vector3,b: Vector3,max_length := 2.0) -> bool:
	if a.distance_to(b)>max_length: return false
	for wall in get_tree().get_nodes_in_group("cable_walls"):
		var dim: Vector3 = wall.get_child(1).shape.size
		if AABB(-dim/2,dim).intersects_segment(wall.to_local(a),wall.to_local(b))!=null: return false
	return true

func endpoint(p: Dictionary) -> Vector3:
	if p.unit.get("device_type")=="lan_socket":
		# Meet the bottom of the clamp on the backplate, behind the RJ45 face.
		return p.unit.to_global(Vector3(p.pos.x,-0.036,0.013))
	return Ports.world(p)-Ports.direction(p)*0.042

func mount_lan(part: Node3D) -> void:
	if not part.ready_for_wire() or game.held_device!="lan_socket": return
	if part.span<0.23:
		game._message("Gniazdo wymaga co najmniej 23 cm maskownicy")
		return
	var aim: Vector3 = field.player.ray.get_collision_point()
	var x := clampf(snappedf(part.to_local(aim).x,0.01),-part.span/2+0.115,part.span/2-0.115)
	var point := part.to_global(Vector3(x,0,part.depth+0.013))
	var yaw := atan2(part.global_basis.z.x,part.global_basis.z.z)
	var query := PhysicsShapeQueryParameters3D.new()
	query.shape = BoxShape3D.new()
	query.shape.size = Vector3(0.216,0.166,0.11)
	query.transform = Transform3D(Basis(Vector3.UP,yaw),point+part.global_basis.z*0.05)
	query.collision_mask = 1
	query.exclude = [part.get_rid()]
	if part.sockets.any(func(s):return s.global_position.distance_to(point)<0.22) or not part.get_world_3d().direct_space_state.intersect_shape(query,1).is_empty():
		game._message("Wybierz wolne miejsce na maskownicy")
		return
	var socket := preload("res://scripts/socket.gd").new()
	socket.trunk = part
	part.add_child(socket)
	socket.global_transform = Transform3D(Basis(Vector3.UP,yaw),point)
	part.sockets.append(socket)
	game.held_device = ""
	game._update_held()
	game._message("Zamontowano gniazdo LAN • zdejmij osłonę przed ułożeniem skrętki")

func choose(p: Dictionary,remove: bool) -> String:
	var held: String = game.held_device
	var wire: Node = p.unit.get_meta("permanent",{}).get(p.id)
	if p.kind!="RJ45": return "Wybierz gniazdo RJ45"
	if held=="tester":
		if wire and wire.ends.any(func(end): return field.occupied.has(end.id)): return "Wypnij patchcordy przed podłączeniem testera"
		if not wire: return "Brak kabla pod zaciskami"
		show_board("test",wire,0 if wire.ends[0].id==p.id else 1)
		return ""
	if field.occupied.has(p.id): return "Najpierw wypnij patchcord"
	if p.unit.get("device_type")=="lan_socket" and not p.unit.faceplate_off: return "Zdejmij osłonę gniazda pustą ręką [E]"
	if held=="krone":
		if not wire: return "Najpierw poprowadź skrętkę ze szpuli"
		if wire.laying: return "Poczekaj na ułożenie przewodu"
		var side := 0 if wire.ends[0].id==p.id else 1
		if remove:
			if wire.ends.any(func(end): return field.occupied.has(end.id)): return "Wypnij oba patchcordy"
			if wire.sections.any(func(part): return not part.is_open()): return "Otwórz pokrywy maskownic"
			detach(wire)
			return ""
		show_board("lsa",wire,side)
		return ""
	if not held.begins_with("reel"): return "Do zacisków LSA użyj noża Krone"
	if wire: return "Ten tor ma już kabel"
	if not start:
		var nearby := false
		for part in get_tree().get_nodes_in_group("raceways"):
			if Path.available(part) and Path.tail(self,p,part):
				nearby = true
				break
		if not nearby: return "Zamontuj i otwórz maskownicę przy tym porcie"
		start = p
		spool = held
		game._message("Początek • "+p.label+"    [E] wybierz cel lub kolejne odcinki trasy")
		return ""
	if not is_instance_valid(start.unit) or held!=spool or start.unit.get_meta("permanent",{}).has(start.id) or field.occupied.has(start.id):
		reset()
		return "Początek trasy niedostępny • wybierz ponownie"
	if start.unit==p.unit: return "Wybierz inne gniazdo lub panel"
	if sections.any(func(part): return not part.is_open()): return "Otwórz pokrywy na całej trasie"
	if start.unit.get("device_type")=="lan_socket" and not start.unit.faceplate_off: return "Zdejmij osłonę pierwszego gniazda"
	var path := Path.solve(self,p)
	if not path: return "Brak ciągłej trasy • zamontuj i otwórz maskownice od początku do celu"
	var metres := ceili(path.length+0.6)
	if metres>90 or not game.use_cable(held,metres*100): return "Za długi tor lub za mało kabla na szpuli"
	wire = Lead.new()
	add_child(wire)
	wire.cable = held.replace("reel","patch")
	wire.ends = [start,p]
	wire.sections = path.parts
	wire.waypoints = path.points
	wire.material_override = StandardMaterial3D.new()
	wire.material_override.albedo_color = Lead.color(wire.cable)
	wire.lay()
	wire.laid.connect(func():
		if p.unit.has_method("refresh_contacts"): p.unit.refresh_contacts()
	,CONNECT_ONE_SHOT)
	runs.append(wire)
	for end in wire.ends:
		var links: Dictionary = end.unit.get_meta("permanent",{})
		links[end.id] = wire
		end.unit.set_meta("permanent",links)
		if end.unit.has_method("refresh_contacts"): end.unit.refresh_contacts()
		end.unit.set_meta("wired",end.unit.get_meta("wired",0)+1)
	for part in wire.sections:
		wire.lanes[part.get_instance_id()] = Path.lane(part)
		part.runs.append(wire)
		if part.peer:
			wire.lanes[part.peer.get_instance_id()] = wire.lanes[part.get_instance_id()]
			part.peer.runs.append(wire)
	reset()
	game._message("Odcięto %d m z zapasem • zarób oba końce nożem Krone" % metres)
	return ""

func detach(wire: Node) -> void:
	for end in wire.ends:
		end.unit.get_meta("permanent").erase(end.id)
		if end.unit.has_method("refresh_contacts"): end.unit.refresh_contacts()
		end.unit.set_meta("wired",end.unit.get_meta("wired")-1)
	for part in wire.sections:
		part.runs.erase(wire)
		if part.peer: part.peer.runs.erase(wire)
	runs.erase(wire)
	wire.queue_free()
	Power.refresh(field.occupied)
	game._message("Usunięto odcięty odcinek skrętki")

func show_board(mode: String,target: Node,index: int) -> void:
	board = Termination.new()
	var layer := CanvasLayer.new()
	layer.layer = 19
	add_child(layer)
	layer.add_child(board)
	board.begin(self,mode,target,index)
