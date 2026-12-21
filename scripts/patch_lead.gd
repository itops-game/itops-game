extends MeshInstance3D
const Ports := preload("res://scripts/port_map.gd")
const Kit := Ports.Hardware.Kit
var ends: Array
var cable: String
var previous: Array

static func color(id: String) -> Color:
	return Kit.COLORS.get(id.trim_prefix("patch"),Color("314258") if id!="vga" else Color("235fc4"))

static func plug(p: Dictionary,id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Plug"
	p.unit.add_child(root)
	root.position = p.pos
	root.basis = Basis(Quaternion(Vector3.BACK,p.normal))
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

func build(id: String, first: Dictionary, second: Dictionary) -> void:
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
	var line := path.tessellate(5,6)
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
