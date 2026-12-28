extends "res://scripts/pc_model.gd"
## Millimetres, front towards +Z. The two mechanisms share the same A4 path.
const Power := preload("res://scripts/device_power.gd")
const PEARL := Color("dee3e1")
const SILVER := Color("b5bfc4")
const BLUE := Color("138aa3")

static func _shell(p: Node3D,y: float,z: float,w: float,h: float,d: float,r: float,c: Color) -> void:
	_box(p,0,y,z,w-r*2,h,d,c)
	for side in [-1,1]:
		_box(p,side*(w-r)/2,y,z,r,h,d-2*r,c)
		for edge in [-1,1]:
			_disc(p,side*(w/2-r),y,z+edge*(d/2-r),r,h,c)

static func _hit(p: Node3D,center: Vector3,size: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size*0.001
	var hit := CollisionShape3D.new()
	hit.shape = shape
	hit.position = center*0.001
	p.add_child(hit)

static func _rear(p,depth: float,y: float) -> void:
	var plate := Node3D.new()
	p.add_child(plate)
	plate.rotation.y = PI
	plate.position = Vector3(0,y,-depth)*0.001
	_box(plate,0,0,1.5,174,59,3,SLATE)
	for x in [-80,80]:
		for v in [-23,23]:
			_disc(plate,x,v,3,2.1,1.4,METAL).rotation.x = PI/2
	_box(plate,-47,0,4,36,23,3,INK)
	_box(plate,-47,0,5.6,29,18,1,BLACK)
	for i in 3:
		_box(plate,-54+i*7,3 if i==1 else -3,6,2.0,4.0,1.5,METAL)
	_tag(plate,"AC  230 V",-47,19,3.3,6,WHITE,true)
	_box(plate,45,0,4,19,16,3,METAL)
	_box(plate,45,0,5.6,14,11,1,BLACK)
	_box(plate,45,6,5.6,6,2,1,BLACK)
	for i in 8:
		_box(plate,40.45+i*1.3,-4,6.2,0.65,2.6,0.4,GOLD)
	p.link = _box(plate,59,4,4,5,3,2,INK)
	p.link.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tag(plate,"LAN   1G",45,19,3.3,6,WHITE,true)
	_tag(plate,p.ip,45,-17,3.3,5,SILVER,true)
	for j in 9:
		_box(plate,0,j*4-16,3,32,1.7,1,BLACK)
	p.set_meta("jacks",[{"kind":"C14","pos":plate.position+Vector3(0.047,0,-0.006),"normal":Vector3.FORWARD},
		{"kind":"RJ45","pos":plate.position+Vector3(-0.045,0,-0.006),"normal":Vector3.FORWARD}])

static func _panel(p,at: Vector3,k: float) -> void:
	var panel := Node3D.new()
	p.add_child(panel)
	panel.position = at*0.001
	panel.scale = Vector3.ONE*k
	panel.rotation.x = -0.46
	_box(panel,0,0,0,142,52,16,INK)
	_box(panel,-18,0,8.5,91,40,2,BLACK)
	p.display = _tag(panel,"",-18,0,10,9,Color("79f6dc"),true)
	Power.indicator(_disc(panel,48,9,9,5,2,SLATE))
	panel.get_node("PowerLED").rotation.x = PI/2
	for i in 3:
		_box(panel,35+i*10,-10,9,6,5,2,BLUE if i==2 else METAL)

static func _mechanism(p,x: float,y: float,z: float) -> void:
	p.exit_slot = Vector3(x,y,z)*0.001
	_box(p,x,y,z-4,252,31,9,BLACK)
	for offset in [-94,-37,37,94]:
		_disc(p,x+offset,y+9,z,7,26,SLATE).rotation.z = PI/2
	_box(p,x,y-19,z+90,249,12,190,INK)
	_box(p,x,y-19,z+232,206,8,105,SLATE)
	for side in [-1,1]:
		_box(p,x+side*119,y-12,z+90,5,12,190,SLATE)
		_box(p,x+side*96,y-15,z+230,4,6,103,METAL)
	_box(p,x,y-19,z+293,99,6,20,SLATE)
	_box(p,x,y-12,z+304,99,11,5,INK)
	_hit(p,Vector3(x,y-8,z+134),Vector3(245,42,283))
	var stack := _box(p,0,0,0,210,1,297,WHITE)
	stack.name = "Stack"
	stack.hide()

static func _compact(p) -> void:
	_hit(p,Vector3(0,116,0),Vector3(399,232,344))
	for x in [-158,158]:
		for z in [-133,133]:
			_disc(p,x,6,z,21,12,BLACK)
	_shell(p,32,0,392,44,340,15,INK)
	_box(p,0,33,172,327,38,9,SLATE)
	_box(p,0,38,177,106,11,3,BLACK)
	_box(p,135,32,177,6,22,3,BLUE)
	_shell(p,90,0,400,72,344,16,PEARL)
	_shell(p,145,0,398,38,342,16,INK)
	_shell(p,189,0,400,50,344,16,PEARL)
	_shell(p,216,0,394,4,338,15,SLATE)
	_shell(p,225,0,400,14,344,16,SILVER)
	_shell(p,234,-12,374,6,291,14,PEARL)
	for i in 13:
		for side in [-1,1]:
			_box(p,200*side,93,-125+i*8,1,48,3,SLATE)
	_tag(p,"VELA",-134,190,172.6,21,INK,true)
	_tag(p,"Mono  410",-49,189,172.6,11,SLATE,true)
	_box(p,-134,207,172.6,55,3,1,BLUE)
	_panel(p,Vector3(99,191,181),0.89)
	_rear(p,172,89)
	_mechanism(p,0,145,176)

static func _copier(p) -> void:
	_hit(p,Vector3(0,570,0),Vector3(610,1140,612))
	for x in [-240,240]:
		for z in [-230,230]:
			_disc(p,x,37,z,32,46,INK).rotation.z = PI/2
			_disc(p,x,66,z,29,45,SLATE)
	_shell(p,97,0,601,55,578,22,INK)
	_shell(p,405,0,610,560,606,20,SILVER)
	for i in 3:
		var y := 210+i*174
		_box(p,0,y,307,564,168,16,PEARL)
		_box(p,0,y+43,316,262,40,4,SLATE)
		_box(p,0,y+52,323,250,16,13,METAL)
		_tag(p,str(i+1)+"    A4",-217,y+8,316.5,15,SLATE,true)
		_box(p,233,y,316,9,77,3,INK)
		_box(p,233,y-12,318,6,51,2,BLUE)
	_shell(p,703,0,610,94,608,19,PEARL)
	_box(p,0,664,305,565,4,2,SLATE)
	_box(p,0,747,305,560,5,3,BLUE)
	_shell(p,791,-85,608,82,436,17,SLATE)
	_box(p,0,928,-129,573,206,348,INK)
	_box(p,-49,841,91,337,55,95,BLACK)
	_box(p,231,888,0,142,274,594,PEARL)
	for side in [-1,1]:
		for i in 15:
			_box(p,305*side,604-i*9,-128,1,4,185,SLATE)
	_tag(p,"VELA",-218,706,305,29,INK,true)
	_tag(p,"Color  820",-85,705,305,17,SLATE,true)
	_tag(p,"CMYK",230,797,298,17,INK,true)
	for i in 4:
		_box(p,194+i*24,824,298,18,7,3,[BLUE,Color("db4871"),GOLD,INK][i])
	_shell(p,1050,0,642,70,630,23,PEARL)
	_shell(p,1090,0,628,10,617,23,INK)
	_shell(p,1115,0,636,40,620,20,SILVER)
	# Automatic document feeder, side guides, pickup rollers and original stack.
	_box(p,-166,1182,-20,212,94,473,PEARL)
	_box(p,-58,1178,-20,15,50,387,INK)
	_box(p,112,1151,-20,317,21,411,SLATE)
	_box(p,98,1163,-20,296,3,210,INK)
	var bar := _box(p,98,1169,-20,3,2,210,Color("46ffe3"))
	bar.name = "ScanBar"
	bar.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bar.hide()
	for side in [-1,1]:
		_box(p,60,1176,-20+side*115,189,28,12,BLUE)
		_disc(p,-47,1183,-20+side*75,12,37,SLATE).rotation.x = PI/2
	_panel(p,Vector3(180,1030,343),1.68)
	_rear(p,303,354)
	_mechanism(p,-49,843,141)

static func build(p) -> void:
	if p.large:
		_copier(p)
	else:
		_compact(p)
