extends MeshInstance3D
const Ports := preload("res://scripts/port_map.gd")
const Kit := Ports.Hardware.Kit
var ends: Array
var cable: String
var length_cm: int
var previous: Array
var waypoints := []
var sections := []
var terminations := [[],[]]

const Mapping := preload("res://scripts/wire_map.gd")

func pin_map(pin: int) -> int:
	return Mapping.trace(terminations)[pin]

func valid_link() -> bool:
	return Mapping.test(terminations).speed>0

func transmit(pins: Array,source: Dictionary) -> Array:
	return Mapping.through(pins,terminations,0 if source.id==ends[0].id else 1)

static func color(id: String) -> Color:
	return Kit.COLORS.get(id.trim_prefix("patch"),Color("314258") if id!="vga" else Color("235fc4"))

static func plug(p: Dictionary,id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Plug"
	p.unit.add_child(root)
	root.position = p.pos
	root.basis = Basis(Quaternion(Vector3.BACK,p.normal))
	if p.has("slot"):
		root.rotate_object_local(Vector3.BACK,PI/2 if p.normal==Vector3.BACK else 0.0)
	var size: Vector2 = {"RJ45":Vector2(11.6,8.2),"USB-A":Vector2(14,7),"USB-B":Vector2(11,11),"DC":Vector2(8,8),"230 V":Vector2(33,33)}.get(p.kind,Vector2(26,17))
	if id=="vga":
		size = Vector2(30,14)
		for x in [-12,12]:
			Kit._disc(root,x,0,20,2.1,13,Kit.METAL).rotation.x = PI/2
	elif id=="hdmi":
		size = Vector2(17,9)
	Kit._box(root,0,0,3,size.x*0.87,size.y*0.85,6,Kit.METAL)
	Kit._box(root,0,0,12,size.x,size.y,16,color(id))
	for i in 4:
		Kit._disc(root,0,0,21+i*3,4.0-i*0.36,2.6,color(id).darkened(0.13 if i%2 else 0.0)).rotation.x = PI/2
	return root

func build(id: String, first: Dictionary, second: Dictionary,layout := Mapping.FACTORY) -> void:
	terminations = layout.duplicate(true)
	cable = id
	ends = [first,second.duplicate()]
	ends[1].plug = plug(second,id)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color(id)
	mat.roughness = 0.63
	material_override = mat
	_process(0)

func _process(_delta: float) -> void:
	var points := []
	for p in ends:
		var n := Ports.direction(p)
		points.append(Ports.world(p)+n*0.03)
		points.append(Ports.world(p)+n*0.064)
	if points == previous:
		return
	previous = points
	var line := route(points) if not waypoints else _smooth([points[0]-Ports.direction(ends[0])*0.07]+waypoints+[points[2]-Ports.direction(ends[1])*0.07])
	var tube := SurfaceTool.new()
	tube.begin(Mesh.PRIMITIVE_TRIANGLES)
	var axis := Vector3.RIGHT
	var radius := 0.004 if cable.begins_with("cord") else 0.0028
	for i in line.size():
		var dir := (line[mini(i+1,line.size()-1)]-line[maxi(0,i-1)]).normalized()
		if absf(dir.dot(axis))>0.999:
			axis = Vector3.UP if absf(dir.y)<0.9 else Vector3.BACK
		axis = axis.slide(dir).normalized()
		for j in 8:
			var n := axis.rotated(dir,TAU*j/8.0)
			tube.set_normal(n)
			tube.add_vertex(to_local(line[i]+n*radius))
			if i:
				var a := i*8+j
				var b := i*8+(j+1)%8
				for index in [a-8,a,b,b,b-8,a-8]:
					tube.add_index(index)
	mesh = tube.commit()


# Round each bend locally. Keep a straight section through every layer of the desk.
static func _smooth(route_points: Array) -> PackedVector3Array:
	var line := PackedVector3Array([route_points[0]])
	for i in range(1,route_points.size()-1):
		var center: Vector3 = route_points[i]
		var before: Vector3 = route_points[i-1]
		var after: Vector3 = route_points[i+1]
		var radius := minf(0.048,0.42*minf(center.distance_to(before),center.distance_to(after)))
		if radius<0.0001:
			continue
		var a := center.move_toward(before,radius)
		var b := center.move_toward(after,radius)
		for j in 9:
			var t := j/8.0
			line.append(a.lerp(center,t).lerp(center.lerp(b,t),t))
	line.append(route_points[-1])
	return line

func _desk_route(points: Array) -> PackedVector3Array:
	var index := 0 if (ends[0].unit.is_in_group("desk_slots") or ends[0].unit.is_in_group("office_printers")) else 1
	var screen: Node3D = ends[index].unit
	var pc: Node3D = ends[1-index].unit
	var power: bool = cable=="cord_pc" and pc.get("device_type")=="power_socket" and pc.get_parent()==screen.get_parent()
	var printer := screen.is_in_group("office_printers")
	if not (printer or screen.is_in_group("desk_slots")) or (not power and pc.get("case_id") not in Ports.Hardware.PC.CASES):
		return []
	var desk := screen.get_parent() as Node3D
	var rim := desk.get_node_or_null("CablePassage") as Node3D
	if not rim:
		return []
	var hole := rim.position
	# Separate the two monitor leads and the existing keyboard cable.
	hole.x += 0.003 if printer else -0.024 if screen.position.x<=0 else 0.024
	hole.z += 0.011 if power else -0.006
	var start := desk.to_local(points[index*2+1])
	var end := desk.to_local(points[(1-index)*2+1])
	var path := [points[index*2],desk.to_global(start)]
	var lane := minf(start.z-0.037,hole.z-0.018) - (0.025 if power else 0.0)
	var height := hole.y+0.013
	path.append(desk.to_global(Vector3(start.x,height,lane)))
	if end.y<hole.y:
		path.append(desk.to_global(Vector3(hole.x,height,lane)))
		path.append(desk.to_global(hole+Vector3.UP*0.011))
		path.append(desk.to_global(hole-Vector3.UP*0.171))
		if power:
			path.append(desk.to_global(Vector3(end.x,end.y+0.07,end.z+0.05)))
		else:
			# Approach from behind the tower, outside its side panel.
			var back := desk.to_local(pc.to_global(Vector3(0,0,-0.295)))
			path.append(desk.to_global(Vector3(back.x,hole.y-0.219,back.z)))
			path.append(desk.to_global(Vector3(back.x,end.y,back.z)))
	else:
		path.append(desk.to_global(Vector3(end.x,height,lane)))
		path.append(desk.to_global(Vector3(end.x,height,end.z)))
	path.append(desk.to_global(end))
	path.append(points[(1-index)*2])
	if index==1:
		path.reverse()
	return _smooth(path)

func route(points: Array) -> PackedVector3Array:
	if cable in ["vga","hdmi","cord_pc"] or cable.begins_with("patch"):
		var desk_line := _desk_route(points)
		if not desk_line.is_empty():
			return desk_line
	var start: Vector3 = points[1]
	var stop: Vector3 = points[3]
	var mid := (start+stop)/2
	mid.y = maxf(0.015,mid.y-minf(0.32,start.distance_to(stop)*0.20))
	var path := Curve3D.new()
	path.add_point(points[0])
	path.add_point(start,(points[0]-start)*0.5,(start-points[0])*1.5)
	var rack: Node3D = ends[0].unit.get_parent()
	if rack.has_method("aimed_slot") and ends[1].unit.get_parent()==rack and ends[0].normal != ends[1].normal:
		# Route front-to-rear leads along the side of the chassis.
		var a := rack.to_local(start)
		var b := rack.to_local(stop)
		a.x = 0.264 if a.x+b.x>=0 else -0.264
		b.x = a.x
		var bend := rack.global_basis.z * signf(a.z-b.z)*0.04
		path.add_point(rack.to_global(a),bend,-bend)
		path.add_point(rack.to_global(b),bend,-bend)
	else:
		var tangent := (stop-start)*0.19
		path.add_point(mid,-tangent,tangent)
	path.add_point(stop,(stop-points[2])*1.5,(points[2]-stop)*0.5)
	path.add_point(points[2])
	return path.tessellate(5,6)
