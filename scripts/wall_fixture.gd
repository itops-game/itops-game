extends StaticBody3D
## Template, anchor holes, removable raceway cover or sleeved through-hole.
const Kit := preload("res://scripts/installation_kit.gd")
var item := ""
var cabinet: Node3D
var tools: Node
var markers := []
var sockets := []
var stage := 0
var count := 0
var cover: MeshInstance3D
var runs := []
var span := 0.0
var depth := 0.0
var capacity := 1
var peer: Node3D

func block(dim: Vector3,pos: Vector3,color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	part.mesh.size = dim
	part.position = pos
	part.material_override = material(color)
	add_child(part)
	return part

func material(color: Color) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.55
	return mat

func collision(dim: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	shape.shape.size = dim
	shape.position.z = dim.z/2
	add_child(shape)

func ring(pos: Vector3,diameter: float,color: Color) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = CylinderMesh.new()
	part.mesh.top_radius = diameter*0.5
	part.mesh.bottom_radius = diameter*0.5
	part.mesh.height = 0.004
	part.rotation.x = PI/2
	part.position = pos
	part.material_override = material(color)
	add_child(part)
	return part

func setup(controller: Node,kind: String,rack: Node3D = null,cm := 0) -> void:
	tools = controller
	item = kind
	cabinet = rack
	collision_mask = 0
	if kind=="bore":
		stage = 3
		add_to_group("raceways")
		capacity = 6
		ring(Vector3(0,0,0.004),0.065,Color("92a6b1"))
		ring(Vector3(0,0,0.007),0.045,Color("172736"))
		collision(Vector3(0.074,0.074,0.016))
		return
	var points := []
	if cabinet:
		for x in [-0.32,0.32]:
			for y in [-1,1]:
				points.append(Vector3(x,y*(cabinet.height/2-0.038),0.006))
		collision(Vector3(0.69,cabinet.height,0.018))
		for y in [-1,1]:
			block(Vector3(0.68,0.022,0.003),Vector3(0,y*(cabinet.height/2-0.038),0.002),Color("eac966"))
	else:
		var dim: Vector3 = Kit.DUCTS[item]/1000.0
		span = cm*0.01 if cm else dim.z
		depth = dim.y
		capacity = maxi(1,int(dim.x*100))
		collision(Vector3(span,maxf(dim.x,0.052),depth))
		var holes := maxi(2,ceili(span/0.6)+1)
		var margin := minf(0.045,span*0.2)
		for i in holes: points.append(Vector3(lerpf(-span/2+margin,span/2-margin,float(i)/(holes-1)),0,0.005))
		block(Vector3(span,0.012,0.003),Vector3(0,0,0.002),Color("eac966"))
	for point in points: markers.append(ring(point,0.018,Color("e77b21")))

func finish() -> void:
	if cabinet:
		cabinet.global_transform = Transform3D(global_basis,to_global(Vector3(0,-cabinet.height*0.5,cabinet.front_z+0.026)))
		cabinet.home = cabinet.position
		cabinet._home_z = cabinet.position.z
		cabinet.show()
		cabinet.remove_meta("parked")
		tools.stored = null
		tools.template = null
		queue_free()
		return
	add_to_group("raceways")
	var width: float = Kit.DUCTS[item].x/1000.0
	var shell := Color("e1e6e9")
	block(Vector3(span,width,0.004),Vector3(0,0,0.002),shell)
	cover = block(Vector3(span,width+0.002,0.003),Vector3(0,0,depth+0.001),Color("f7f8fb"))
	cover.hide()
	tools.refresh_fittings()
	for mark in markers:
		mark.scale = Vector3(0.54,0.8,0.54)
		mark.position.z = 0.005

func get_prompt() -> String:
	if stage<3:
		return "%s   •   [E] %s   %d/%d    [R] anuluj" % [cabinet.rack_name if cabinet else Kit.duct_label(item,{"duct_cm":roundi(span*100)}),["Wiertarka • wywierć otwór","Osadź kołek","Śrubokręt • dokręć mocowanie"][stage],count+1,markers.size()]
	if not peer and tools.game.held_device=="lan_socket": return "[E] Zamontuj gniazdo LAN na maskownicy"
	if tools.game.held_device.begins_with("reel"): return "[E] Prowadź skrętkę tędy    [Q] anuluj trasę"
	if peer: return "Przepust między pokojami   •   użyj szpuli skrętki"
	return "[E] %s maskownicę   •   %d/%d kabli   [R] demontaż" % ["Otwórz" if cover.visible else "Zamknij",runs.size(),capacity]

func interact(_actor: Node) -> void:
	var game: Node = tools.game
	if stage==3:
		if not peer and game.held_device=="lan_socket":
			tools.mount_lan(self)
		elif game.held_device.begins_with("reel"):
			tools.via(self)
		elif cover:
			cover.visible = not cover.visible
			tools.refresh_fittings()
		return
	if tools.working: return
	if (stage==0 and (not game.has_drill or game.held_device!="")) or (stage==1 and game.held_device!="anchors") or (stage==2 and (not game.has_screwdriver or game.held_device!="")):
		game._message(["Zwolnij rękę i weź wiertarkę ze stołu","Weź kołki z regału A","Zwolnij rękę i weź śrubokręt"][stage])
		return
	if stage<2:
		game._message("%s   •   %d/%d" % ["Osadzanie kołka" if stage==1 else "Wiercenie",count+1,markers.size()])
		tools.lock_work()
		var axes := Basis(Vector3.UP,atan2(global_basis.z.x,global_basis.z.z))
		await preload("res://scripts/wall_action.gd").animate(self,markers[count].global_position,axes,stage==1)
		tools.unlock_work()
	markers[count].material_override = material([Color("22252a"),Color("b34338"),Color("768690")][stage])
	count += 1
	if count==markers.size():
		if stage==1:
			game.held_device = ""
			game._update_held()
		stage += 1
		count = 0
		if stage==3:
			game._message("Zamontowano szafę" if cabinet else "Maskownica gotowa • ułóż kabel i zamknij pokrywę")
			finish()

func remove_item(_actor: Node) -> void:
	var game: Node = tools.game
	if tools.working or peer or game.held_device!="": return
	if runs or sockets or self in tools.sections:
		game._message("Najpierw usuń przewody i gniazda z maskownicy")
		return
	if (stage==3 or (stage==2 and count)) and not game.has_screwdriver:
		game._message("Potrzebny śrubokręt")
		return
	if cabinet: tools.template = null
	else:
		game.held_device = item
		game.held_media = {"duct_cm":roundi(span*100)}
		game._update_held()
	queue_free()
	if stage==3: tools.refresh_fittings()

var walls := []

func side_walls(cuts: Array) -> void:
	for mesh in walls: mesh.queue_free()
	walls.clear()
	cuts.sort_custom(func(a,b):return a.x<b.x)
	for side in [-1,1]:
		var start := -span/2
		for cut in cuts:
			if cut.side!=side: continue
			rail(side,start,cut.x-cut.b.duct_width()/2)
			start = cut.x+cut.b.duct_width()/2
		rail(side,start,span/2)

func rail(side: int,left: float,right: float) -> void:
	if right-left<=0.001: return
	var pos := Vector3((left+right)/2,side*(duct_width()/2-0.001),depth/2)
	walls.append(block(Vector3(right-left,0.002,depth),pos,Color("e1e6e9")))

func ready_for_wire() -> bool:
	return stage==3 and not peer and not is_queued_for_deletion()

func duct_width() -> float:
	return Kit.DUCTS[item].x/1000.0 if not peer else 0.045

func detach_socket(socket: Node) -> void:
	sockets.erase(socket)

func is_open() -> bool:
	return peer!=null or (cover!=null and not cover.visible)
