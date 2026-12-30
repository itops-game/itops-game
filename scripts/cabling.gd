extends Node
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
var stored: Node3D
var template: Node3D
var start := {}
var spool := ""
var sections := []
var board: Control
var runs := []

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
			if use: plan(body,held)
			return "[E] Przyłóż szablon    [V] kierunek • "+("pion" if vertical else "poziom")
		if held=="drill":
			if use: plan(body,"bore")
			return "[E] Wywierć przepust przez ściankę działową"+("    [G] szablon szafy" if stored and not template else "")
	if specialty(held):
		var target: Node = field.target(body)
		if target and passive(target):
			if use: field.open(target)
			return "[E] Wybierz tor RJ45   •   "+Kit.ITEMS[held]
	return ""

func plan(wall: Node3D,id: String) -> void:
	var ray: RayCast3D = field.player.ray
	var normal := ray.get_collision_normal()
	var pos := ray.get_collision_point()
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
		rotate = vertical
		extent = Vector3(dim.x,dim.z,dim.y) if rotate else Vector3(dim.z,dim.x,dim.y)
	elif thickness>0.25:
		game._message("Przepust wykonasz tylko w ścianie działowej")
		return
	if absf(normal.y)>0.01 or free.x<extent.x/2 or free.y<extent.y/2 or not field._clear(pos+normal*(0.003+extent.z/2),extent,angle):
		game._message("Za mało wolnego miejsca na tym fragmencie ściany")
		return
	if id=="bore" and not field._clear(pos-normal*(thickness+0.02),extent,angle+PI):
		game._message("Druga strona ściany jest zajęta")
		return
	var part := Fixture.new()
	game.add_child(part)
	part.global_transform = Transform3D(Basis(Vector3.UP,angle)*Basis(Vector3.BACK,PI/2 if rotate else 0.0),pos+normal*0.001)
	part.setup(self,id,stored if id=="rack" else null)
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
	if part.cover and part.cover.visible:
		game._message("Najpierw otwórz maskownicę pustą ręką")
		return
	if part.runs.size()>=part.capacity or part in sections or part.peer in sections:
		game._message("Odcinek pełny lub już wybrany")
		return
	var points := route_points()
	var point: Vector3 = part.path_from(points.back())[0]
	if not reachable(points.back(),point):
		game._message("Uzupełnij trasę lub wywierć przepust")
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
	return Ports.world(p)-Ports.direction(p)*(0.037 if p.unit.get("device_type")=="lan_socket" else 0.042)

func route_points() -> Array:
	var result := [endpoint(start)]
	for part in sections: result.append_array(part.path_from(result.back()))
	return result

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
		var side := 0 if wire.ends[0].id==p.id else 1
		if remove:
			if wire.ends.any(func(end): return field.occupied.has(end.id)): return "Wypnij oba patchcordy"
			if wire.sections.any(func(part): return part.cover and part.cover.visible): return "Otwórz pokrywy maskownic"
			detach(wire)
			return ""
		show_board("lsa",wire,side)
		return ""
	if not held.begins_with("reel"): return "Do zacisków LSA użyj noża Krone"
	if wire: return "Ten tor ma już kabel"
	if not start:
		start = p
		spool = held
		game._message("Początek • "+p.label+"    [E] wybieraj otwarte maskownice i przepusty w kolejności")
		return ""
	if not is_instance_valid(start.unit) or held!=spool or start.unit.get_meta("permanent",{}).has(start.id) or field.occupied.has(start.id):
		reset()
		return "Początek trasy niedostępny • wybierz ponownie"
	if start.unit==p.unit: return "Wybierz inne gniazdo lub panel"
	if sections.any(func(part): return part.cover and part.cover.visible): return "Otwórz pokrywy na całej trasie"
	if not sections: return "Wskaż przynajmniej jedną maskownicę lub przepust"
	var points := route_points()
	if not reachable(points.back(),endpoint(p)): return "Brak dojścia do celu • dodaj odcinek lub przepust"
	points.append(endpoint(p))
	var length := 0.6
	for i in range(1,points.size()): length += points[i-1].distance_to(points[i])
	var metres := ceili(length)
	if metres>90 or metres>game.reel_metres.get(held,100): return "Za długi tor lub za mało kabla na szpuli"
	game.reel_metres[held] = game.reel_metres.get(held,100)-metres
	wire = Lead.new()
	add_child(wire)
	wire.cable = held.replace("reel","patch")
	wire.ends = [start,p]
	wire.sections = sections.duplicate()
	wire.waypoints = points.slice(1,points.size()-1)
	wire.material_override = StandardMaterial3D.new()
	wire.material_override.albedo_color = Lead.color(wire.cable)
	wire._process(0)
	runs.append(wire)
	for end in wire.ends:
		var links: Dictionary = end.unit.get_meta("permanent",{})
		links[end.id] = wire
		end.unit.set_meta("permanent",links)
		end.unit.set_meta("wired",end.unit.get_meta("wired",0)+1)
	for part in sections:
		part.runs.append(wire)
		if part.peer: part.peer.runs.append(wire)
	reset()
	game._message("Odcięto %d m z zapasem • zarób oba końce nożem Krone" % metres)
	return ""

func detach(wire: Node) -> void:
	for end in wire.ends:
		end.unit.get_meta("permanent").erase(end.id)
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
