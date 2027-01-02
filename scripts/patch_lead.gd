extends MeshInstance3D
const Ports := preload("res://scripts/port_map.gd")
const Kit := Ports.Hardware.Kit
var ends: Array
var cable: String
var length_cm: int
var previous: Array
var waypoints := []
var sections := []
var lanes := {}
signal laid
var laying := false

func lay() -> void:
	laying = true
	var path := _smooth(waypoints,0.008)
	var length := span(path)
	var tw := create_tween()
	var reveal := func(distance: float):
		var visible_path := PackedVector3Array([path[0]])
		for i in range(1,path.size()):
			var size := path[i].distance_to(path[i-1])
			if distance<size:
				if distance>0.00001: visible_path.append(path[i-1].move_toward(path[i],distance))
				break
			visible_path.append(path[i])
			distance -= size
		if visible_path.size()>1: draw_tube(visible_path)
	tw.tween_method(reveal,0.001,length,clampf(length*0.34,0.55,2.4))
	tw.tween_callback(func(): laying = false; draw_tube(path); laid.emit())

var terminations := [[],[]]

const Mapping := preload("res://scripts/wire_map.gd")

func pin_map(pin: int) -> int:
	return Mapping.trace(terminations)[pin]

func valid_link() -> bool:
	return Mapping.test(terminations).speed>0

func transmit(pins: Array,source: Dictionary) -> Array:
	return Mapping.through(pins,terminations,0 if source.id==ends[0].id else 1)

static func color(id: String) -> Color:
	if id=="console_usb": return Color("36bcef")
	return Kit.COLORS.get(id.trim_prefix("patch"),Color("314258") if id!="vga" else Color("235fc4"))

static func plug(p: Dictionary,id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Plug"
	p.unit.add_child(root)
	root.position = p.pos
	root.basis = Basis(Quaternion(Vector3.BACK,p.normal))
	if p.has("slot"):
		root.rotate_object_local(Vector3.BACK,PI/2 if p.normal==Vector3.BACK else 0.0)
	var size: Vector2 = {"CONSOLE USB-C":Vector2(12,6),"CONSOLE RJ45":Vector2(12,9),"RJ45":Vector2(11.6,8.2),"USB-A":Vector2(14,7),"USB-B":Vector2(11,11),"DC":Vector2(8,8),"230 V":Vector2(33,33)}.get(p.kind,Vector2(26,17))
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
	if waypoints: return
	var points := []
	for p in ends:
		var n := Ports.direction(p)
		points.append(Ports.world(p)+n*0.03)
		points.append(Ports.world(p)+n*0.064)
	if points == previous:
		return
	previous = points
	draw_tube(route(points))

func draw_tube(line: PackedVector3Array) -> void:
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
static func _smooth(route_points: Array,bend := 0.048) -> PackedVector3Array:
	var line := PackedVector3Array([route_points[0]])
	for i in range(1,route_points.size()-1):
		var center: Vector3 = route_points[i]
		var before: Vector3 = route_points[i-1]
		var after: Vector3 = route_points[i+1]
		var radius := minf(bend,0.42*minf(center.distance_to(before),center.distance_to(after)))
		if radius<0.0001:
			continue
		if (center-before).normalized().dot((after-center).normalized())>0.875:
			line.append(center)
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
	# Keep the passage fixed, then put spare cable below the desktop.
	var result := _smooth(path)
	if end.y<hole.y and path.size()>=9:
		result = hanging(path,7)
	elif end.y>=hole.y and budget()>span(path)+0.06:
		var anchor: Vector3 = path[2]
		result = _smooth(path.slice(0,3)+coil(anchor,desk.global_basis.x,desk.global_basis.z,budget()-span(path),0.065)+path.slice(3))
	if index==1: result.reverse()
	return result

func route(points: Array) -> PackedVector3Array:
	if cable in ["vga","hdmi","cord_pc"] or cable.begins_with("patch"):
		var desk_line := _desk_route(points)
		if not desk_line.is_empty():
			return desk_line
	var rack := rack_node()
	if rack and (guide or side):
		var neat := routed_points(points,rack,guide,side,lane)
		if span(neat)<=budget()+0.001: return tidy(neat,rack)
		release_guide()
	var path := [points[0],points[1],points[3],points[2]]
	if rack and ends[0].unit.get_parent()==ends[1].unit.get_parent() and ends[0].normal!=ends[1].normal:
		path = routed_points(points,rack,null,1 if rack.to_local(points[1]).x>0 else -1,0)
	return hanging(path)

var guide: Node3D
var side := 0
var lane := 0

func rack_node() -> Node3D:
	for p in ends:
		var parent: Node = p.unit.get_parent()
		if parent.has_method("aimed_slot"): return parent
	return null

func budget() -> float:
	return maxf(0,length_cm/100.0-0.06)

static func span(path) -> float:
	var result := 0.0
	for i in range(1,path.size()): result += path[i-1].distance_to(path[i])
	return result

# A loop starts and finishes at the same tangent. Wind the reserve on the floor,
# down a side rail, or inside a manager, keeping mesh size bounded on long leads.
static func coil(anchor: Vector3,u: Vector3,v: Vector3,extra: float,radius: float) -> Array:
	var result := []
	if extra<0.06: return result
	var turns := mini(140,ceili(extra/(TAU*radius)))
	var r := minf(radius,extra/(TAU*turns))
	var samples := 28 if turns<16 else 14
	for i in range(1,turns*samples+1):
		var a := TAU*i/samples
		var size := r*(1.0-0.025*sin(a/turns))
		result.append(anchor+size*(u*sin(a)+v*(1.0-cos(a))))
	return result

static func sag(a: Vector3,b: Vector3,drop: float,axis: Vector3) -> Array:
	var result := []
	# Ease the horizontal travel near each plug. With nearly vertical leads,
	# separate the hanging strands in the direction along the front panel.
	var spread := clampf(0.055-Vector2(a.x-b.x,a.z-b.z).length()*0.32,0,drop*0.18)
	for i in 33:
		var t := i/32.0
		var point := a.lerp(b,smoothstep(0,1,t))
		point.y = lerpf(a.y,b.y,t)-4.0*drop*t*(1.0-t)
		result.append(point-axis*(spread*sin(TAU*t)))
	return result

func hanging(path: Array,k := -1) -> PackedVector3Array:
	if k<0: k = path.size()/2
	var a: Vector3 = path[k-1]
	var b: Vector3 = path[k]
	var remaining := budget()-span(path)+a.distance_to(b)
	if remaining<=a.distance_to(b)+0.002: return _smooth(path)
	var rack := rack_node()
	var floor_y := 0.016
	if rack and ends[0].unit.get_parent()==ends[1].unit.get_parent():
		floor_y = rack.global_position.y+rack.slot_base+0.012
	floor_y = minf(floor_y,minf(a.y,b.y))
	var across := Vector3(b.x-a.x,0,b.z-a.z)
	var offset: Vector3 = across.normalized() if across.length()>0.01 else (rack.global_basis.x if rack else Vector3.RIGHT)
	var low := 0.0
	var high := maxf(a.y,b.y)-floor_y
	var curve := sag(a,b,0,offset)
	for i in 13:
		var drop := (low+high)*0.5
		var trial := sag(a,b,drop,offset)
		if span(trial)>remaining or trial.any(func(p):return p.y<floor_y):
			high = drop
		else:
			low = drop
			curve = trial
	var extra := remaining-span(curve)
	if extra>0.06:
		var bottom := 0
		for i in curve.size():
			if curve[i].y<curve[bottom].y: bottom = i
		var mid: Vector3 = curve[bottom]
		var out := Vector3.UP.cross(offset)
		if rack and out.dot(mid-rack.global_position)<0: out = -out
		curve = curve.slice(0,bottom+1)+coil(mid,offset,out,extra,0.12)+curve.slice(bottom+1)
	return _smooth(path.slice(0,k-1)+curve+path.slice(k+1))

func routed_points(points: Array,rack: Node3D,manager: Node3D,edge: int,channel: int) -> Array:
	var legs := []
	for i in 2:
		var pos: Vector3 = rack.to_local(points[i*2+1])
		var leg := [points[i*2],points[i*2+1]]
		var front: float = rack.front_z+0.052
		if manager:
			var body: Node3D = manager.get_node("Chassis")
			var spec: Dictionary = Ports.Hardware.NETWORK[manager.get_meta("network_id")]
			var opening: float = -0.198+(channel+0.5)*0.396/spec.lanes
			var y: float = body.position.y+manager.position.y+spec.mm.y*0.0005
			var x: float = opening+(-0.005 if i==0 else 0.005)
			if ends[i].unit.get_parent()!=rack or ends[i].normal==Vector3.FORWARD:
				var edge_x := 0.265 if pos.x>0 else -0.265
				leg.append(rack.to_global(Vector3(edge_x,pos.y,pos.z)))
				leg.append(rack.to_global(Vector3(edge_x,pos.y,front)))
				pos.x = edge_x
			leg.append(rack.to_global(Vector3(pos.x,y,front)))
			leg.append(rack.to_global(Vector3(x,y,front)))
			leg.append(rack.to_global(Vector3(x,y,rack.front_z-0.021)))
		else:
			leg.append(rack.to_global(Vector3(edge*0.265,pos.y,pos.z)))
		legs.append(leg)
	legs[1].reverse()
	return legs[0]+legs[1]

func tidy(path: Array,rack: Node3D) -> PackedVector3Array:
	var k := path.size()/2
	var anchor: Vector3 = (path[k-1]+path[k])*0.5
	var basis := rack.global_basis
	var u := basis.x if guide else basis.z
	var v := -basis.z if guide else (basis.y if rack.to_local(anchor).y<rack.height/2 else -basis.y)
	var radius := minf(0.061,0.207-absf(rack.to_local(anchor).x)) if guide else 0.044
	if not guide:
		# Keep the coil in the side channel.
		anchor -= u*radius*signf(rack.to_local(anchor).z)
	var base := path.slice(0,k)+[anchor]+path.slice(k)
	var loops := coil(anchor,u,v,budget()-span(base),radius)
	return _smooth(path.slice(0,k)+[anchor]+loops+path.slice(k))

func routing_label() -> String:
	if guide:
		var rack := guide.get_parent()
		return "%s · U%d · tor %d" % [Ports.Hardware.NETWORK[guide.get_meta("network_id")].model,rack.slots.find(guide)+1,lane+1]
	if side: return "lewy bok" if side<0 else "prawy bok"
	return "swobodny zwis"

func release_guide() -> void:
	if is_instance_valid(guide):
		var used: Dictionary = guide.get_meta("lanes")
		used.erase(lane)
		guide.set_meta("wired",used.size())
	guide = null
	side = 0

func next_route() -> String:
	var rack := rack_node()
	if not rack: return "Brak szafy na trasie"
	var options := []
	for device in rack.slots:
		if device and device.get_meta("network_id","") in ["guide1","guide2"] and device not in options:
			options.append(device)
	options.append_array([-1,1,0])
	var start := options.find(guide) if guide else options.find(side)
	var note := ""
	for step in range(1,options.size()+1):
		var choice = options[(start+step)%options.size()]
		var manager: Node3D = choice if choice is Node else null
		var edge: int = 0 if manager else choice
		var channel := 0
		if manager:
			var used: Dictionary = manager.get_meta("lanes",{})
			var count: int = Ports.Hardware.NETWORK[manager.get_meta("network_id")].lanes
			var near: Vector3 = previous[1] if ends[0].unit.get_parent()==rack else previous[3]
			var preferred := clampi(int((rack.to_local(near).x+0.198)*count/0.396),0,count-1)
			channel = -1
			for i in count:
				var n := (preferred+i)%count
				if not used.has(n) or manager==guide and n==lane:
					channel = n
					break
			if channel<0:
				note = "Organizer jest pełny. "
				continue
		if (manager or edge) and span(routed_points(previous,rack,manager,edge,channel))>budget():
			note = "Za krótki na pominiętą trasę. "
			continue
		release_guide()
		guide = manager
		side = edge
		lane = channel
		if guide:
			var used: Dictionary = guide.get_meta("lanes",{})
			used[lane] = true
			guide.set_meta("lanes",used)
			guide.set_meta("wired",used.size())
		previous = []
		_process(0)
		break
	return note+routing_label()
