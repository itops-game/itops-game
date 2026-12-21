extends "res://scripts/pc_model.gd"
## Desktop peripherals share one model between workstations, stock and pickups.
## The origin is the centre of the footprint at desk height, with +Z facing the user.
const TYPES := ["monitor", "keyboard", "mouse"]
const ACCENT := Color("40d9cb")

static func build(root: Node3D, id: String) -> void:
	match id:
		"monitor": _monitor(root)
		"keyboard": _keyboard(root)
		"mouse": _mouse(root)

static func _monitor(p: Node3D) -> void:
	_box(p,0,6,0,252,12,190,INK)
	_box(p,0,14,0,243,5,181,SLATE)
	_box(p,0,136,-44,50,242,35,METAL)
	_box(p,0,134,-26,38,235,3,SLATE)
	_box(p,0,257,-26,110,110,28,INK)
	_box(p,0,282,0,615,358,29,INK)
	_box(p,0,111,15,614,17,4,SLATE)
	_tag(p,"N U V I O",0,111,17.4,8,WHITE,true)
	preload("res://scripts/device_power.gd").indicator(_box(p,285,111,17,8,3,2,ACCENT),ACCENT)
	for i in 4:
		_box(p,233+i*11,103,7,7,3,7,METAL)
	_box(p,0,14,92,208,3,2,METAL)
	_box(p,0,74,-24,24,16,4,INK)
	var panel := QuadMesh.new()
	panel.size = Vector2(0.598,0.336)
	var surface := _mesh(p,panel,Vector3(0,287,16.5),BLACK)
	surface.name = "Screen"
	# Backplate, VESA bolts, cooling slots, dual video input and power inlet.
	_box(p,0,272,-24,443,218,20,SLATE)
	for side in [-1,1]:
		for i in 16:
			_box(p,side*(76+i*8),360,-34,4,24,2,INK)
		for y in [209,305]:
			_disc(p,side*46,y,-41,3,5,METAL).rotation.x = PI/2
	var io := Node3D.new()
	p.add_child(io)
	io.position = Vector3(-0.06,0.185,0.098)
	_video_outputs(io)
	_box(p,150,200,-36,34,24,6,INK)
	for i in [-1,0,1]:
		_box(p,150+i*9,205 if i==0 else 197,-39,2,5,2,METAL)
	_tag(p,"NUVIO    /    M27",0,414,-15,14,METAL,true).rotation.y = PI

static func _keyboard(p: Node3D) -> void:
	_box(p,0,6,0,310,12,116,INK)
	_box(p,0,6,58,306,2,1,SLATE)
	_box(p,146,12,0,5,2,2,ACCENT)
	for i in 5:
		_disc(p,0,6,-58-i*2,5-i*0.45,2,SLATE).rotation.x = PI/2
	# Batch the raised keys. Each top samples its own legend in the 660 × 240 atlas.
	var faces := SurfaceTool.new()
	faces.begin(Mesh.PRIMITIVE_TRIANGLES)
	var keys: Array[Transform3D] = []
	for row in 5:
		for col in [14,14,13,13,7][row]:
			var offset: int = col + (6 if row==4 and col>3 else 0)
			var span := 1
			if row==4 and col==3:
				span = 7
			elif row==4 and col==6:
				span = 2
			var x0 := 14.0 + offset * 45.7
			var x1 := x0 + 39.0 + (span-1)*45.7
			var z0 := 14.0 + row * 44.0
			var z1 := z0 + 37.0
			var center := Vector3((x0+x1)*0.5-330,0,(z0+z1)*0.5-120)*0.00046
			var size := Vector3((x1-x0)*0.00046,0.007,0.017)
			keys.append(Transform3D(Basis.from_scale(size),center + Vector3.UP*0.0155))
			for pt in [Vector2(x0,z0),Vector2(x1,z0),Vector2(x1,z1),Vector2(x0,z0),Vector2(x1,z1),Vector2(x0,z1)]:
				faces.set_uv(pt / Vector2(660,240))
				faces.set_normal(Vector3.UP)
				faces.add_vertex(Vector3(pt.x-330,0,pt.y-120)*0.00046 + Vector3.UP*0.0192)
	var blocks := MultiMeshInstance3D.new()
	var batch := MultiMesh.new()
	batch.mesh = BoxMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.instance_count = keys.size()
	for i in keys.size():
		batch.set_instance_transform(i,keys[i])
	blocks.multimesh = batch
	var base := StandardMaterial3D.new()
	base.albedo_color = SLATE
	blocks.material_override = base
	p.add_child(blocks)
	var caps := _mesh(p,faces.commit(),Vector3.ZERO,WHITE)
	var legends := caps.material_override as StandardMaterial3D
	legends.albedo_texture = preload("res://assets/textures/keyboard.png")
	legends.roughness = 0.85

static func _mouse(p: Node3D) -> void:
	# Two independent buttons above a curved palm rest, with a recessed scroll wheel.
	for spec in [[0,10,0,32,10,57,INK],[0,20,10,32,20,48,SLATE],
			[-14,21,-24,15,12,32,BLACK],[14,21,-24,15,12,32,BLACK]]:
		var skin := SphereMesh.new()
		skin.radius = 0.001
		skin.height = 0.002
		var m := _mesh(p,skin,Vector3(spec[0],spec[1],spec[2]),spec[6])
		m.scale = Vector3(spec[3],spec[4],spec[5])
	_disc(p,0,31,-31,9,7,INK).rotation.z = PI/2
	_disc(p,0,31,-31,9.3,2,ACCENT).rotation.z = PI/2
	_box(p,0,40,9,4,1,10,ACCENT).name = "Link"
	for i in 6:
		_box(p,0,39.6-i*0.3,-33+i,7,0.6,0.45,SLATE)
	for side in [-1,1]:
		for i in 5:
			_box(p,side*30,14,6+i*3,1,3,1,INK)
	for i in 2:
		_box(p,-31,19,i*14-9,3,5,11,BLACK)
