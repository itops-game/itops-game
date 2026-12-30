extends RefCounted
## Desktop parts use millimetres. The open case lies on its right side on the mat.
const PC := preload("res://scripts/pc_catalog.gd")
const INK := Color("111923")
const BLACK := Color("080d14")
const SLATE := Color("344251")
const METAL := Color("8fa2b2")
const WHITE := Color("e2e9ed")
const GOLD := Color("e2ac54")
const ACCENTS := {"Deltor": Color("29bcff"), "Havron": Color("49e3bc"), "ATX": Color("f6ae45")}

static func _mesh(parent: Node3D, mesh: Mesh, pos: Vector3, color: Color) -> MeshInstance3D:
	var node := MeshInstance3D.new()
	node.mesh = mesh
	node.position = pos * 0.001
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.55 if color in [METAL, GOLD] else 0.15
	mat.roughness = 0.45
	node.material_override = mat
	parent.add_child(node)
	return node

static func _box(p: Node3D, x: float, y: float, z: float, w: float, h: float, d: float, c: Color) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = Vector3(w, h, d) * 0.001
	return _mesh(p, mesh, Vector3(x, y, z), c)

static func _disc(p: Node3D, x: float, y: float, z: float, r: float, h: float, c: Color) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = r * 0.001
	mesh.bottom_radius = mesh.top_radius
	mesh.height = h * 0.001
	mesh.radial_segments = 36
	return _mesh(p, mesh, Vector3(x, y, z), c)

static func _tag(p: Node3D, text: String, x: float, y: float, z: float, size: float, c: Color, front := false) -> Label3D:
	var tag := Label3D.new()
	tag.text = text
	tag.font_size = 48
	tag.pixel_size = size * 0.001 / 48
	tag.modulate = c
	tag.outline_size = 0
	tag.position = Vector3(x, y, z) * 0.001
	if not front:
		tag.rotation.x = -PI / 2
	p.add_child(tag)
	return tag

static func _fan(p: Node3D, pos: Vector3, radius: float, accent: Color, front := false) -> void:
	var rotor := Node3D.new()
	rotor.position = pos * 0.001
	if front:
		rotor.rotation.x = PI / 2
	p.add_child(rotor)
	_disc(rotor, 0, 0, 0, radius, 6, accent)
	_disc(rotor, 0, 3, 0, radius - 2, 3, BLACK)
	for i in 9:
		var a := i * TAU / 9
		_box(rotor, cos(a) * radius * 0.56, 6, sin(a) * radius * 0.56, radius * 0.75, 3, radius * 0.28, SLATE).rotation.y = -a + 0.36
	_disc(rotor, 0, 8, 0, radius * 0.27, 5, INK)
	_disc(rotor, 0, 11, 0, radius * 0.16, 2, accent)

static func _paint(id: String) -> Color:
	if id == "pc_frost":
		return WHITE
	return Color("252f39") if PC.CASES[id].line == "Havron" else INK

static func rack_height(id: String) -> float:
	return PC.RACK[id]*44.45-4.0

# Rack PCs use the same component coordinates as a horizontal ATX workstation.
static func rack_chassis(p: Node3D,id: String) -> void:
	var tall := id=="pc_r5"
	var h := rack_height(id)
	var y := h/2-30.0
	var shell := Color("a9b5bf") if tall else Color("273039")
	var accent := Color("23bec9") if tall else Color("f5a53e")
	_box(p,0,-28,0,430,4,392,SLATE)
	for side in [-1,1]:
		_box(p,side*213,y-3,0,4,h-6,392,shell)
		_box(p,side*205,h-40,0,14,4,386,SLATE)
		_box(p,side*216,0,0,4,19,378,METAL)
		for j in 9:
			_box(p,side*215,y,65+j*12,2,h*0.39,5,BLACK)
	# Rear ATX cutouts and slotted PCI brackets.
	for x in [-201,-14,91,201]: _box(p,x,y-4,-193,8,h-12,5,SLATE)
	_box(p,-108,92,-193,180,73,4,shell)
	for j in 19: _box(p,-186+j*8,92,-196,4,55,2,BLACK)
	_box(p,146,117,-193,102,25,4,SLATE)
	_box(p,0,h-45,-193,413,17,5,shell)
	if tall:
		_box(p,0,146,-193,408,37,5,INK)
		for j in 35: _box(p,-188+j*11,146,-196,4,28,2,SLATE)
	_box(p,94,-3,-23,4,44,332,SLATE)
	_box(p,144,-14,93,91,22,125,INK)
	for x in [-171,55]:
		for z in [-175,50]: _disc(p,x,-21,z,5,10,GOLD)
	var face := Node3D.new()
	face.name = "Front"
	p.add_child(face)
	for side in [-1,1]:
		var x: int = side*229
		_box(face,x,y,195,24,h-1,5,shell)
		for row in [0,PC.RACK[id]-1]:
			for dy in [-15.875,15.875]:
				var sy: float = -30+22.225+row*44.45+dy
				_disc(face,x,sy,198,5,2,BLACK).rotation.x = PI/2
				_disc(face,x,sy,200,3.8,3,METAL).rotation.x = PI/2
				_box(face,x,sy,202,4,0.9,1,BLACK)
		# Two metal pull handles with inset rubber grips.
		for sign in [-1,1]:
			_box(face,side*204,y+sign*48,214,13,14,40,SLATE)
		_box(face,side*204,y,234,13,110,12,METAL)
		_box(face,side*204,y,234,14,80,14,INK)
	_box(face,0,-20,195,434,20,7,shell)
	_box(face,0,132,195,434,20,7,shell)
	_box(face,-174,57,195,86,138,7,shell)
	_box(face,174,57,195,86,138,7,shell)
	if tall:
		_box(face,0,163,195,434,43,8,shell)
		_box(face,0,163,200,368,27,3,INK)
		for j in 40: _box(face,-173+j*9,163,202,4,19,2,SLATE)
		_box(face,0,163,204,120,23,3,SLATE)
		_tag(face,"A E R I S    /    S T U D I O",0,163,206,7,WHITE,true)
	for side in [-1,1]:
		var x: int = side*65
		if tall:
			var rim := TorusMesh.new()
			rim.inner_radius = 0.057
			rim.outer_radius = 0.06
			rim.rings = 48
			_mesh(face,rim,Vector3(x,65,194),accent).rotation.x = PI/2
		for i in 16:
			if tall: _box(face,x-60+i*8,56,200,3,134,5,SLATE)
			else: _box(face,x,-6+i*8.4,199,127,3,6,SLATE)
		for i in [-1,1]: _box(face,x+i*63,56,198,4,134,6,INK)
	_box(face,-157,58,200,47,165,5,INK)
	_box(face,-181,58,201,3,161,4,accent)
	_tag(face,"I / O",-157,93,204,8,METAL,true)
	for i in 2:
		var uy := -3+i*29
		_box(face,-151,uy,203,12,22,4,METAL)
		_box(face,-151,uy,206,8,18,3,BLACK)
		_box(face,-149,uy,208,2,14,1,accent)
	for i in 3:
		_box(face,-162,54+i*10,204,11,4,2,SLATE)
		_box(face,-162,54+i*10,206,8,2,1,accent if not i else BLACK)
	var ring := _disc(face,-151,130,204,11,4,METAL)
	ring.rotation.x = PI/2
	preload("res://scripts/device_power.gd").indicator(ring,accent)
	_disc(face,-151,130,207,8,3,INK).rotation.x = PI/2
	_box(face,-151,133,209,1,5,1,WHITE)
	for i in 16:
		var a := 0.72+i*(TAU-1.44)/15
		_box(face,-151+sin(a)*4,130+cos(a)*4,209,1,1,1,WHITE)
	_box(face,161,57,200,57,129,4,INK)
	_tag(face,"AERIS",161,103,204,10,WHITE,true)
	_tag(face,"R5" if tall else "R4",161,73,204,23,accent,true)
	_tag(face,"ATX  /  %dU" % PC.RACK[id],161,51,204,7,WHITE,true)
	for i in 6: _box(face,161,8+i*5,204,40,2,3,SLATE)
	_box(face,0,-20,200,370,3,3,accent)

static func chassis(p: Node3D, id: String) -> void:
	if id in PC.RACK:
		rack_chassis(p,id)
		return
	var spec: Dictionary = PC.CASES[id]
	var paint := _paint(id)
	var accent: Color = ACCENTS[spec.line]
	_box(p, 0, -28, 0, 400, 4, 390, SLATE)
	for side in [-1, 1]:
		_box(p, side * 198, 66, 0, 4, 188, 390, paint)
		_box(p, side * 189, 157, 0, 16, 5, 385, paint)
		for z in [-147, 147]:
			_box(p, 204, 65 + side * 64, z, 8, 35, 48, BLACK)
	# Rear frame leaves openings for the mainboard, expansion cards and PSU.
	_box(p, 0, 151, -193, 392, 18, 4, paint)
	_box(p, -106, 105, -193, 182, 76, 4, paint)
	for i in 16:
		_box(p, -180 + i * 10, 105, -196, 5, 56, 2, BLACK)
	_box(p, 145, 129, -193, 104, 39, 4, paint)
	for x in [-188, -15, 91, 190]:
		_box(p, x, 48, -193, 7, 150, 4, paint)
	_box(p, 94, -3, -23, 4, 44, 332, SLATE)
	_box(p, 144, -14, 93, 91, 22, 125, INK)
	for x in [-171, 55]:
		for z in [-175, 50]:
			_disc(p, x, -21, z, 5, 10, GOLD)
	# Draw the front upright, then turn it with the tower for service.
	var face := Node3D.new()
	face.name = "Front"
	face.position = Vector3(0, 0.065, 0.195)
	face.rotation.z = PI / 2
	p.add_child(face)
	if spec.line == "ATX":
		# Open grille. Both rotors belong to the removable fans behind it.
		for side in [-1, 1]:
			_box(face, side * 79, 0, 0, 32, 400, 8, paint)
			_box(face, 0, side * 164, 0, 126, 72, 8, paint)
		_box(face, 0, -1, 0, 126, 6, 6, paint)
	else:
		_box(face, 0, 0, 0, 190, 400, 8, paint)
		_box(face, 0, -30, 5, 176, 319, 4, BLACK)
	match spec.line:
		"Deltor":
			for i in 18:
				_box(face, 0, -180 + i * 16, 9, 167, 8, 5, SLATE).rotation.z = 0.07
			_box(face, -73, -30, 13, 6, 313, 5, accent)
			if spec.ddr == 5:
				_box(face, 73, -30, 13, 6, 313, 5, accent)
			_box(face, 0, -54, 14, 114, 42, 6, INK)
			_tag(face,"DELTOR", 0, -54, 18, 22, WHITE, true)
		"Havron":
			for i in 21:
				_box(face, -80 + i * 8, -30, 9, 4, 307, 6, METAL if (i<4 or spec.ddr == 5 and i >= 17) else SLATE)
			_box(face, 0, 14, 14, 170, 45, 5, WHITE)
			_tag(face,"H A V R O N", 0, 15, 18, 19, INK, true)
			_box(face, 0, -10, 17, 170, 4, 3, accent)
		_:
			for y in [63, -65]:
				var ring := TorusMesh.new()
				ring.inner_radius = 0.057
				ring.outer_radius = 0.060
				ring.rings = 40
				ring.ring_segments = 8
				_mesh(face, ring, Vector3(0, y, 6), accent if id == "pc_mesh" else Color("4fddec")).rotation.x = PI / 2
			for i in 9:
				_box(face, -60 + i * 15, -1, 10, 3, 263, 4, paint)
			_box(face, 0, -164, 5, 177, 58, 4, INK)
			_tag(face,"A E R I S", 0, -164, 8, 16, WHITE, true)
	_box(face, 0, 163, 6, 181, 64, 5, INK)
	_tag(face, spec.label.to_upper(), -5, 181, 10, 12, WHITE, true)
	for i in 2:
		_box(face, -68 + i * 29, 151, 9, 22, 11, 3, METAL)
		_box(face, -68 + i * 29, 151, 11, 18, 7, 2, BLACK)
		_box(face, -68 + i * 29, 149, 12, 15, 2, 1, accent)
	_box(face, -8, 151, 10, 16, 6, 4, SLATE)
	for x in [15, 34, 65]:
		var rim := _disc(face, x, 151, 10, 12 if x == 65 else 5, 4, accent if x == 65 else METAL)
		rim.rotation.x = PI/2
		if x==65:
			preload("res://scripts/device_power.gd").indicator(rim,accent)
		_disc(face, x, 151, 12, 9 if x == 65 else 3.5, 2, INK).rotation.x = PI / 2
	for i in 23:
		var angle := 0.62+i*(TAU-1.24)/22
		_box(face,65+sin(angle)*5,151+cos(angle)*5,13.4,1.35,1.25,0.5,WHITE).rotation.z = -angle
	_box(face,65,154,13.4,1.5,6.6,0.5,WHITE)

static func panel(p: Node3D, id: String) -> void:
	if id in PC.RACK:
		var base := Color("a9b5bf") if id=="pc_r5" else SLATE
		_box(p,0,0,0,430,5,390,base)
		for x in [-120,120]:
			for i in 15: _box(p,x,3,-143+i*8,110,2,3,INK)
		for x in [-206,206]:
			for z in [-179,0,179]: _disc(p,x,3,z,3.2,2,METAL)
		_box(p,0,3,110,236,2,38,INK)
		_tag(p,PC.CASES[id].label.to_upper(),0,5,110,14,WHITE)
		return
	var paint := _paint(id)
	_box(p, 0, 0, 0, 398, 4, 388, paint)
	_box(p, 0, 2, 0, 373, 2, 359, SLATE if id != "pc_frost" else Color("c5d3da"))
	_box(p, 0, 3, 0, 367, 2, 353, paint)
	for i in 12:
		_box(p, -96, 4, -125 + i * 10, 118, 2, 5, BLACK)
	_box(p, 100, 5, -158, 96, 2, 11, INK)
	_box(p, 100, 6, -158, 70, 2, 3, METAL)
	_tag(p, PC.CASES[id].label.to_upper(), 40, 5, 117, 18, INK if paint == WHITE else WHITE)
	_box(p, 40, 5, 138, 209, 2, 4, ACCENTS[PC.CASES[id].line])

static func shell(id: String) -> Node3D:
	var root := Node3D.new()
	chassis(root, id)
	var lid := Node3D.new()
	lid.position.y = (rack_height(id)-36)*0.001 if id in PC.RACK else 0.162
	root.add_child(lid)
	panel(lid, id)
	return root

static func component(id: String) -> Node3D:
	var root := Node3D.new()
	root.name = id
	var s: Dictionary = PC.PARTS[id]
	var accent: Color = ACCENTS[s.line]
	if s.line == "ATX":
		if s.get("brand") == "Orvexa" or s.get("ddr") == 5:
			accent = Color("ac86ff") if s.get("brand") != "Orvexa" else Color("ff7543")
		elif s.get("brand") == "Velqiron":
			accent = Color("54b8ff")
	match s.kind:
		"motherboard":
			_board(root, s, accent)
		"cpu":
			_box(root, 0, 1, 0, 44, 2, 44, Color("155042"))
			_box(root, 0, 3, 0, 38, 3, 38, METAL)
			_box(root, 0, 5, -12, 32, 1, 3, accent)
			_tag(root, s.socket, 0, 5, 0, 7, INK)
			_tag(root,"%d CORE" % s.cores, 0, 5, 9, 4, INK)
		"ram":
			_box(root, 0, 16, 0, 4, 31, 132, BLACK)
			_box(root, 0, 2, 0, 4.2, 4, 126, GOLD)
			for side in [-1, 1]:
				for i in 8:
					_box(root, side * 2, 16, -53 + i * 15, 2, 18, 12, SLATE)
			_box(root, 0, 32, 0, 7, 4, 131, accent)
			var strip := Node3D.new()
			root.add_child(strip)
			strip.rotation.y = PI / 2
			_tag(strip,"DDR%d   /   %d GB" % [s.ddr, s.gb], 0, 34.3, 0, 6, BLACK)
		"psu":
			var w: int = {"Deltor": 80,"Havron": 86,"ATX": 90}[s.line]
			_box(root, 0, 62, 0, w, 124, 145, INK)
			_fan(root, Vector3(0, 125, -20), 36, accent)
			_box(root, 0, 125, 44, w - 4, 2, 39, SLATE)
			var sockets: int = {"ATX": 6,"Havron": 4,"Deltor": 3}[s.line]
			for i in sockets:
				_box(root, (i - (sockets - 1) * 0.5) * 12, 78, 73, 10, 14, 4, accent)
				_box(root, (i - (sockets - 1) * 0.5) * 12, 78, 75, 7, 10, 2, BLACK)
			_tag(root, s.line, 0, 127, 37, 8, WHITE)
			_tag(root,"%d W" % s.watts, 0, 127, 52, 13, accent)
			for i in 10:
				_box(root, 0, 58 + i * 6, -73, w - 11, 3, 2, SLATE)
			_box(root, 0, 27, -74, 33, 23, 5, BLACK)
			for x in [-9, 0, 9]:
				_box(root, x, 25 if x else 32, -77, 3, 7, 3, METAL)
		"cooler":
			_box(root, 0, 3, 0, 73, 6, 73, METAL)
			for i in 17:
				_box(root, -32 + i * 4, 24, 0, 2, 38, 69, METAL)
			_box(root, 0, 45, 0, 80, 5, 80, INK)
			_fan(root, Vector3(0, 48, 0), 37, accent)
		"fan":
			_box(root, 0, 60, 0, 120, 120, 16, WHITE if id=="pc_fan_w" else INK)
			_fan(root, Vector3(0, 60, 8), 55, accent, true)
		"gpu":
			var length_mm: int = s.length_mm
			_box(root, 0, 57, 0, 35, 110, length_mm, INK)
			_box(root, 0, 58, -length_mm * 0.5, 40, 124, 4, METAL)
			for i in 4:
				_box(root, 0, 18 + i * 24, -length_mm * 0.5 - 2, 16, 9, 3, BLACK)
			_box(root, 0, 113, 0, 34, 3, length_mm - 8, SLATE)
			_box(root, 12, 115, 0, 3, 2, length_mm - 10, accent)
			var shroud := Node3D.new()
			shroud.rotation.y = PI / 2
			root.add_child(shroud)
			_tag(shroud, s.label, 0, 116, 0, 13, WHITE)
			var count := 3 if length_mm >= 260 else 2
			for i in count:
				var z := (i - (count - 1) * 0.5) * length_mm / count
				_fan(root, Vector3(18, 57, z), 39, accent)
				root.get_child(-1).rotation.z = -PI / 2
		"nvme", "sata":
			var sata: bool = s.kind == "sata"
			var width := 70 if sata else 22
			var h := 9 if sata else 4
			_box(root, 0, h * 0.5, 0, width, h, 100 if sata else 80, INK)
			_box(root, 0, h, 0, width - 4, 1, 70, SLATE)
			_box(root, 0, h + 1, -28, width - 4, 1, 5, accent)
			_box(root, 0, h * 0.5, 40 if not sata else 50, 16, 2, 5, GOLD)
			var strip := Node3D.new()
			strip.rotation.y = PI / 2
			root.add_child(strip)
			_tag(strip, s.label, 0, h + 1, 0, 5, WHITE)
	return root

static func _board(p: Node3D, s: Dictionary, accent: Color) -> void:
	var pcb := Color("10554c") if s.line=="Deltor" else Color("193c58") if s.line=="Havron" else Color("252638")
	_box(p, 0, 1, 0, 244, 2, 244, pcb)
	# Rear I/O, CPU socket, DIMM banks, PCIe, power headers and chipset.
	_box(p, -45, 15, -117, 144, 26, 30, METAL)
	_video_outputs(p)
	for i in range(2, 6):
		var x := -102 + i * 23
		_box(p, x, 15, -133, 19, 17, 4, BLACK)
		if i<4:
			_box(p, x, 19, -135, 16, 7, 1, METAL)
			_box(p, x, 19, -136, 14, 5, 1, BLACK)
			_box(p, x, 20, -137, 12, 1.5, 1, Color("398be6"))
			_tag(p, "USB %d" % (i-1), x, 10, -135.5, 3.8, WHITE, true).rotation.y = PI
		elif i == 4:
			_box(p, x, 17, -135, 13, 8, 1, SLATE)
			for pin in 8:
				_box(p, x - 5.25 + pin * 1.5, 19, -136, 0.6, 3, 1, GOLD)
		else:
			for j in 3:
				_disc(p, x - 6 + j * 6, 15, -135, 2.7, 2, [Color("66d4aa"), Color("e88098"), Color("69aade")][j]).rotation.x = PI / 2
	_box(p, -50, 4, -12, 58, 4, 58, METAL)
	_box(p, -50, 6, -12, 47, 2, 47, BLACK)
	for i in 7:
		_box(p, -99, 9, -43 + i * 10, 17, 13, 7, INK)
		_disc(p, -81, 7, -42 + i * 10, 3.8, 9, METAL)
	for i in 12:
		_box(p, -101 + i * 6, 12, -78, 3, 19, 29, SLATE)
	_box(p, -68, 22, -78, 68, 2, 5, accent)
	for i in (4 if s.line=="ATX" else 2):
		var x := 3 + i * 11
		_box(p, x, 6, 0, 9, 8, 137, BLACK)
		_box(p, x, 10, 0, 3, 1, 128, METAL)
		for z in [-68, 68]:
			_box(p, x, 10, z, 9, 10, 6, accent)
	for x in [81, 114]:
		_box(p, x, 6, -49, 9, 9, 98, INK)
		_box(p, x, 11, -49, 3, 1, 94, METAL)
	_box(p, 51, 5, -63, 22, 6, 6, accent)
	_disc(p, 51, 4, 17, 3, 4, METAL)
	_box(p, 91, 7, 62, 43, 9, 46, SLATE)
	for i in 6:
		_box(p, 76 + i * 6, 13, 62, 3, 4, 44, INK)
	var pins: int = {"ATX": 12,"Havron": 5,"Deltor": 4}[s.line]
	_box(p, -16, 8, 107, pins * 4.5 + 4, 12, 12, BLACK)
	for i in pins:
		_box(p, -16 + (i - (pins - 1) * 0.5) * 4.5, 14, 107, 2, 1, 7, METAL)
	if s.line != "ATX":
		var side := 1 if s.line=="Havron" else -1
		_box(p, side * 72, 1, 133, 68, 2, 24, pcb)
		_box(p, side * 72, 5, 136, 54, 7, 10, accent)
		for j in 3:
			_box(p, side * 72 - 17 + j * 17, 9, 136, 12, 3, 6, BLACK)
	_tag(p, s.label, -54, 3, 86, 10, WHITE)
	_disc(p, 13, 6, 85, 11, 6, METAL)
	for i in 4:
		_box(p, -107 + i * 7, 3, 68, 3, 2, 44, accent)

static func _video_outputs(p: Node3D) -> void:
	# Facing the back of the motherboard, both VGA fasteners and the HDMI tongue are visible.
	for vga in [true, false]:
		var port := Node3D.new()
		port.name = "VGA" if vga else "HDMI"
		port.position = Vector3(-0.100 if vga else -0.074, 0.016, -0.133)
		port.rotation.y = PI
		p.add_child(port)
		_box(port, 0, 0, 0, 29 if vga else 18, 19, 3, SLATE)
		_tag(port, port.name, 0, -7, 1.7, 3.8, WHITE, true)
		if vga:
			_box(port, 0, 2, 2, 18, 11, 4, METAL)
			_box(port, 0, 2, 4, 16, 9, 2, Color("1951ac"))
			for side in [-1, 1]:
				_disc(port, side*12, 2, 4, 2.4, 6, METAL).rotation.x = PI/2
				_disc(port, side*12, 2, 7, 1.1, 1, BLACK).rotation.x = PI/2
			for row in 3:
				for col in 5:
					_disc(port, -5.6+col*2.6+(row%2)*0.9, row*2.4-0.4, 5, 0.78, 0.5, BLACK).rotation.x = PI/2
		else:
			hdmi_socket(port)

static func hdmi_socket(port: Node3D) -> void:
	_box(port, 0, 2, 2, 16, 7, 3, METAL)
	_box(port, 0, 2, 3.5, 14, 5, 1, BLACK)
	for side in [-1, 1]:
		_box(port, side*6.6, 0, 4, 2, 2, 1, METAL).rotation.z = PI/4
	_box(port, 0, 2, 4, 11, 1.2, 0.5, GOLD)
