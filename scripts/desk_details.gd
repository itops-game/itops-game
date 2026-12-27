extends "res://scripts/pc_model.gd"
## Desk geometry is in metres. The cut-out passes through every layer of the top.
const GROMMET := Vector2(0.115,0.073)

static func top(game: Node, desk: Node3D, size: Vector3, pos: Vector3, tint: Color, hole: Vector3) -> void:
	var left := hole.x - GROMMET.x/2
	var right := hole.x + GROMMET.x/2
	var back := hole.z - GROMMET.y/2
	var front := hole.z + GROMMET.y/2
	for span in [[-size.x/2,left,-size.z/2,size.z/2],[right,size.x/2,-size.z/2,size.z/2],
			[left,right,-size.z/2,back],[left,right,front,size.z/2]]:
		var part := Vector3(span[1]-span[0],size.y,span[3]-span[2])
		var center := Vector3((span[0]+span[1])/2,pos.y,(span[2]+span[3])/2)
		game._mesh(desk,part,center,tint,0.04,0.56)
		game._add_collider(desk,part,center).set_meta("surface","desk")
	desk.set_meta("top_size",size)
	desk.set_meta("top_y",hole.y)

static func rim(desk: Node3D, hole: Vector3) -> void:
	var p := Node3D.new()
	p.position = hole
	desk.add_child(p)
	p.name = "CablePassage"
	for side in [-1,1]:
		_box(p,side*55,-3,0,9,13,82,INK)
		_box(p,0,-3,side*36,101,13,10,INK)
		_box(p,0,3,side*36,97,2,2,METAL)
		for i in 12:
			_box(p,side*(15+3*i),-1,side*21,2.4,2,21,SLATE)

static func keyboard_lead(desk: Node3D, start: Vector3, hole: Vector3, rear: Vector3) -> Node3D:
	var wire := Node3D.new()
	desk.add_child(wire)
	wire.name = "KeyboardCable"
	var curve := Curve3D.new()
	var path := [start, start+Vector3(0,0,-0.032), Vector3(-0.15,hole.y+0.009,-0.043),
		Vector3(-0.32,hole.y+0.005,-0.067), Vector3(-0.45,hole.y+0.005,-0.083),
		Vector3(hole.x+0.073,hole.y+0.006,hole.z+0.026),
		hole+Vector3(0.018,0.007,0.003),hole+Vector3(0,-0.04,0),hole+Vector3(0,-0.18,0),
		rear+Vector3(0,0.088,-0.043),rear+Vector3(0,0,-0.031),rear]
	if rear.y>hole.y:
		path = [start,start+Vector3(0,0,-0.035),Vector3(rear.x,hole.y+0.006,-0.056),
			Vector3(rear.x,hole.y+0.02,rear.z-0.06),rear+Vector3(0,0,-0.04),rear]
	for i in path.size():
		var tangent: Vector3 = (path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var reach := 0.015 if i in [1,6,7,10] else 0.026
		if i in [0,path.size()-1]:
			reach = 0.0
		curve.add_point(path[i],-tangent*reach,tangent*reach)
	var points := curve.tessellate(4,8.0)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color("192535")
	var tube := CylinderMesh.new()
	tube.radial_segments = 8
	tube.rings = 1
	tube.top_radius = 0.003
	tube.bottom_radius = 0.003
	tube.height = 1.0
	var batch := MultiMesh.new()
	batch.mesh = tube
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.instance_count = points.size()-1
	for i in batch.instance_count:
		var step := points[i+1]-points[i]
		var basis := Basis(Quaternion(Vector3.UP,step.normalized())).scaled_local(Vector3(1,step.length()+0.001,1))
		batch.set_instance_transform(i,Transform3D(basis,(points[i+1]+points[i])*0.5))
	var sleeve := MultiMeshInstance3D.new()
	sleeve.multimesh = batch
	sleeve.material_override = mat
	wire.add_child(sleeve)
	var usb := Node3D.new()
	wire.add_child(usb)
	usb.position = rear
	_box(usb,0,0,-7,16,8,18,SLATE)
	_box(usb,0,0,-14,17,9,3,ACCENT)
	return wire

const ACCENT := Color("44cec4")

static func accessories(desk: Node3D, height: float, executive: bool) -> void:
	var p := Node3D.new()
	p.position.y = height
	desk.add_child(p)
	var mug := Node3D.new()
	p.add_child(mug)
	mug.position = Vector3(0.455,0,0.12) if executive else Vector3(0.62,0,0.12)
	_disc(mug,0,2,0,55,4,SLATE)
	_disc(mug,0,51,0,40,94,WHITE)
	_disc(mug,0,98,0,35,1,Color("3d2315"))
	_disc(mug,0,22,0,40.5,6,ACCENT)
	var handle := TorusMesh.new()
	handle.inner_radius = 0.021
	handle.outer_radius = 0.029
	_mesh(mug,handle,Vector3(45,53,0),WHITE).rotation.x = PI/2
	var notes := Node3D.new()
	p.add_child(notes)
	notes.position = Vector3(-0.68,0,0.20) if executive else Vector3(-0.44,0,0.16)
	notes.rotation.y = -0.10
	_box(notes,0,4,0,201,8,262,Color("d4d7cf"))
	_box(notes,0,9,0,200,2,260,WHITE)
	_box(notes,-51,10.2,-96,70,0.4,10,SLATE)
	for i in 12:
		_box(notes,-6,10.2,-61+i*14,154,0.4,1,METAL)
	for i in 9:
		_box(notes,-99,9,-108+i*27,14,7,5,INK)
	_disc(notes,68,16,15,5,153,Color("275684")).rotation.x = PI/2
	_disc(notes,68,16,84,5.3,9,METAL).rotation.x = PI/2
	if not executive:
		return
	_box(p,678,3,150,233,6,300,INK)
	_box(p,678,13,150,224,14,293,WHITE)
	_box(p,678,22,150,233,5,300,Color("1a3352"))
	_box(p,752,25,150,12,2,299,ACCENT)
	_tag(p,"IT  /  OPS",646,25,99,19,METAL)
	_disc(p,-980,44,30,44,88,SLATE)
	_disc(p,-980,88,30,39,2,BLACK)
	for i in 3:
		_disc(p,-995+i*15,120,30,6,92,[ACCENT,METAL,ORANGE][i]).rotation.z = (1-i)*0.13
	# Desk phone, cradle, display, keypad and handset.
	_box(p,948,19,-220,233,38,185,INK)
	_box(p,977,39,-275,123,3,43,Color("315556"))
	_tag(p,"LINE   01",977,41,-275,15,ACCENT)
	for i in 12:
		_box(p,947+i%3*31,41,-232+(i/3)*26,27,6,21,SLATE)
		_tag(p,"123456789*0#"[i],947+i%3*31,45,-232+(i/3)*26,13,WHITE)
	for z in [-279,-157]:
		_box(p,865,56,z,46,36,49,BLACK)
	_box(p,865,73,-217,34,19,126,SLATE)

const ORANGE := Color("f99138")
