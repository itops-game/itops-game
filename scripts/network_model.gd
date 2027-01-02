extends RefCounted
## Model space in millimetres. Y=0 sits on the desk, Z=0 is the front panel.
## Batch contacts, vents and front-panel components into one MultiMesh per finish.
const Hardware := preload("res://scripts/hardware.gd")
const Power := preload("res://scripts/device_power.gd")
const Rails := preload("res://scripts/rails_factory.gd")
const INK := Color("0b1019")
const BLACK := Color("1d242e")
const STEEL := Color("8291a2")
const WHITE := Color("e1e7eb")
const GOLD := Color("eab750")
const ICE := Color("48dfff")
const GREEN := Color("40fcb2")
const ORANGE := Color("ff9c36")
const RED := Color("df3836")
const BLUE := Color("138ad0")

var body := Node3D.new()
var batches := {}
var spec: Dictionary
var w: float
var h: float
var d: float
var tier: int
var jacks: Array[Dictionary] = []

func build(id: String, mounted: bool) -> Node3D:
	spec = Hardware.NETWORK[id]
	w = spec.mm.x
	h = spec.mm.y
	d = spec.mm.z
	tier = spec.tier
	var root := Node3D.new()
	root.name = id
	root.set_meta("network_id",id)
	if id in ["router_home","mesh"]:
		root.add_to_group("wireless_routers")
	if spec.kind=="ups":
		# Simplified reserve time in game seconds, separate for each physical unit.
		var capacity := maxf(120.0,float(spec.va)/10.0)
		root.set_meta("capacity",capacity)
		root.set_meta("charge",capacity)
	root.set_meta("electrical",spec.kind not in ["shelf","patch","guide"])
	root.set_meta("poe",Hardware.has_poe(id))
	root.add_child(body)
	body.name = "Chassis"
	body.scale = Vector3.ONE * 0.001
	body.position = Vector3(0, -h * 0.0005, d * 0.0005)
	if mounted and not Hardware.needs_tray(id):
		# Anchor every model to the first U. The loose variant has no rack fittings.
		body.position.y = -Rails.U_HEIGHT * 0.5 + 0.001
		Rails.add_ears(root, d * 0.0005)
		if Hardware.needs_ears(id):
			for side in [-1,1]:
				var bracket := Node3D.new()
				bracket.name = "LeftEar" if side<0 else "RightEar"
				root.add_child(bracket)
				bracket.position = Vector3(side*(w*0.5+1)*0.001,0,d*0.0005)
				var pc := preload("res://scripts/pc_model.gd")
				pc._box(bracket,0,0,-24,2.4,40,49,STEEL)
				if w<438:
					# Bridge a compact patch chassis to the standard 19-inch flanges.
					var reach := (438-w)*0.5
					pc._box(bracket,side*reach/2,0,1.8,reach,43,3.6,STEEL).name = "Extension"
					for y in [-16,16]:
						pc._box(bracket,side*reach/2,y,-2,reach,3,5,BLACK)
					for i in 3:
						pc._box(bracket,side*reach*(0.38+i*0.12),0,3.8,4,19,0.6,INK)
				for depth in [-12,-36]:
					for y in [-12,12]:
						pc._disc(bracket,side*1.6,y,depth,3,1.8,INK).rotation.z = PI/2
		var upper := (Hardware.units(id) - 1) * Rails.U_HEIGHT
		if upper > 0.0:
			Rails.add_ears(root, d * 0.0005, upper)
			if upper > Rails.U_HEIGHT:
				for side in [-1, 1]:
					var centre_y := upper * 500 - body.position.y * 1000
					var z := d * 0.5 - body.position.z * 1000 + 2
					_box(side * 238, centre_y, z, 41, upper * 1000 - 43, 4, STEEL)
	match id:
		"kvm", "kvm16", "kvm32":
			_box(0,1,-d/2,w,2,d,BLACK)
			_box(0,h-1,-d/2,w,2,d,BLACK)
			_box(0,h/2,-d+3,w,h-2,6,INK)
			for side in [-1,1]:
				_box(side*214,h/2,-d/2,10,h-1,d,STEEL,0,"metal")
			if h > 44:
				_box(0,64,-d/2,418,42,d-1,BLACK)
				for i in 56:
					_box(-194+i*5,64,0,2.5,25,2,INK)
				_text("32  /  MATRIX",147,64,1,11,ICE)
			preload("res://scripts/kvm_drawer.gd").build(body,spec)
			preload("res://scripts/kvm_switch.gd").new().build(self,body.get_node("Drawer"))
		"guide1","guide2": _guide()
		"rack_shelf": _shelf()
		"pdu_eu", "pdu_iec": _pdu()
		"mesh": _mesh_router()
		"v10": _slim_ups()
		"router_home", "router_office", "router", "router_core": _router()
		"switch_home", "switch_office", "switch", "switch_core": _switch()
		"firewall_home", "firewall_office", "firewall", "firewall_core": _firewall()
		"patch_home", "patch_office", "patch", "patch_core", "k16": _patch()
		"ups_home", "ups_office", "ups", "ups_core": _ups()
		_: _appliance(id)
	if spec.kind=="ups": _management_lan()
	if Hardware.has_console(id):
		_console(id)
	if spec.kind == "kvm":
		_jack("C14",198,h/2,-d-4)
	if root.get_meta("electrical"):
		# Pilot light by each power inlet, including independent redundant feeds.
		for jack in jacks:
			if jack.kind in Power.INLETS:
				var pos: Vector3 = body.transform.affine_inverse()*jack.pos
				jack.pilot = batches.get("pilots",[]).size()
				_box(pos.x-19,pos.y,pos.z,4,3,1.2,GREEN,0,"pilots")
	_flush()
	root.set_meta("jacks",jacks)
	return root

func _jack(kind: String, x: float, y: float, z: float) -> void:
	jacks.append({"kind":kind,"pos":body.transform * Vector3(x,y,z),"normal":Vector3.FORWARD if z < -d/2 else Vector3.BACK})

func _box(x: float, y: float, z: float, sx: float, sy: float, sz: float, color: Color, tilt := 0.0, finish := "case") -> void:
	var basis := Basis(Vector3.BACK, deg_to_rad(tilt)).scaled_local(Vector3(sx, sy, sz))
	if not batches.has(finish):
		batches[finish] = []
	batches[finish].append([Transform3D(basis, Vector3(x, y, z)), color])

func _flush() -> void:
	for finish in batches:
		var inst := MultiMeshInstance3D.new()
		var mm := MultiMesh.new()
		var mat := StandardMaterial3D.new()
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = true
		mat.roughness = 0.74
		mat.metallic_specular = 0.15
		var indicator: bool = finish in ["lights","links","pilots"]
		if indicator:
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		elif finish == "metal":
			mat.metallic = 0.43
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		var shape := BoxMesh.new()
		shape.size = Vector3.ONE
		mm.mesh = shape
		mm.instance_count = batches[finish].size()
		for i in mm.instance_count:
			var item: Array = batches[finish][i]
			mm.set_instance_transform(i, item[0])
			mm.set_instance_color(i, Power.OFF if indicator else item[1])
		if finish=="lights":
			inst.set_meta("on_colors",batches[finish].map(func(item): return item[1]))
		inst.name = finish
		inst.multimesh = mm
		inst.material_override = mat
		body.add_child(inst)

func _text(text: String, x: float, y: float, z: float, size: float, color := WHITE) -> Label3D:
	var tag := Label3D.new()
	tag.text = text
	tag.font_size = 48
	tag.pixel_size = size / 48.0
	tag.outline_size = 0
	tag.position = Vector3(x, y, z)
	tag.modulate = color
	tag.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	body.add_child(tag)
	return tag

func _lamp(x: float, y: float, z: float, color: Color, width := 2.4, height := 1.6) -> void:
	_box(x, y, z, width, height, 0.8, color, 0, "lights")

func _shell(paint: Color, face: Color, height: float) -> void:
	_box(0, height / 2, -d / 2 - 2, w - 2, height - 2, d - 4, paint)
	_box(0, height / 2, -2, w, height, 4, face)
	_box(0, height - 1, -d / 2, w - 1, 2, d - 6, paint.lightened(0.06))
	for side in [-1, 1]:
		for i in 12:
			_box(side * (w * 0.5 - 1), height * 0.55, -d * 0.72 + i * d * 0.04, 1, height * 0.48, 2.0, INK)
		for i in 7:
			_box(side * (w * 0.5 - 10 - 4 * i), height, -d * 0.70, 1.7, 0.5, d * 0.26, BLACK)
		_box(side * (w * 0.5 - 5), height * 0.5, 0, 3, 3, 1, STEEL, 45, "metal")
	if w >= 438:
		for i in (2 if tier == 3 and spec.kind != "ups" else 1):
			var x: float = w / 2 - 39 - i * 74
			_box(x, height / 2, -d, 70, 31, 3, BLACK)
			_box(x + 13, height / 2, -d - 2, 26, 19, 3, INK)
			_jack("C20" if spec.kind=="ups" and tier>=2 else "C14",x+13,height/2,-d-5)
			for pin in [-1, 0, 1]:
				_box(x + 13 + pin * 7, height / 2 + (3 if pin == 0 else -2), -d - 4, 2, 5, 3, STEEL)
			for j in 6:
				_box(x - 29 + 4 * j, height / 2, -d - 2, 2, 18, 1, INK)
	elif spec.kind=="ups":
		_jack("C14",0,31,-d-4)
		_box(0,31,-d,30,22,4,INK)
		for pin in [-1,0,1]:
			_box(pin*7,31+(5 if pin==0 else -3),-d-3,2,6,2,STEEL)
	else:
		_jack("DC", w/2-18,10,-d-3)
		_box(w / 2 - 18, 10, -d, 11, 10, 3, INK)
		_box(w / 2 - 18, 10, -d - 2, 3, 3, 1, STEEL)

func _rj(x: float, y: float, trim: Color, passive := false) -> void:
	_jack("RJ45",x,y,3)
	_box(x, y, 1, 15.0, 13.0, 3, trim, 0, "metal")
	_box(x, y + 0.6, 2.6, 12.6, 8.6, 0.6, INK)
	_box(x, y - 4.0, 2.6, 6, 3.2, 0.6, INK)
	for i in 8:
		_box(x - 3.5 + i, y + 3.6, 3.0, 0.48, 1.8, 0.3, GOLD, 0, "metal")
	if not passive:
		jacks[-1].led = batches.get("links",[]).size()
		for offset in [-5.45,5.45]:
			_box(x+offset,y+5.45,3.2,3.45,2.1,1.25,Power.OFF,0,"links")

func _management_lan() -> void:
	var x := 0.0 if tier==0 else 96.0
	var y := 115.0 if tier==0 else h/2.0
	_jack("RJ45",x,y,-d-4)
	jacks[-1].led = batches.get("links",[]).size()
	_box(x,y,-d-1,17,15,3,STEEL)
	_box(x,y,-d-3,13,10,1,INK)
	for i in 8: _box(x-3.5+i,y+3,-d-4,0.5,2,0.5,GOLD)
	for dx in [-5,5]: _box(x+dx,y+6,-d-4,3,2,1,Power.OFF,0,"links")
	_text("MGMT",x,y-11,-d-3,4,ICE).rotation.y = PI

# Serial management jacks are independent of the Ethernet port banks.
# The shallowest faceplates use a USB-C console.
func _console(id: String) -> void:
	var centres := {
		"router_core": Vector2(-150, 21), "firewall": Vector2(-69, 20),
		"firewall_core": Vector2(-131, 20), "x16f": Vector2(-20, 21),
		"ups_core": Vector2(0, 108), "p48": Vector2(-67, 63),
		"g8": Vector2(39, 20), "g12": Vector2(-61, 20), "f24": Vector2(-44, 20),
		"firewall_office": Vector2(-26, 16), "safe": Vector2(7, 14),
		"firewall_home": Vector2(-50, 26), "switch_core": Vector2(-202, 4),
	}
	if not centres.has(id):
		var x := -w*0.25 if spec.kind!="ups" else (0.0 if tier==0 else 48.0)
		var y := 141.0 if id=="ups_home" else h*0.55
		_jack("CONSOLE USB-C",x,y,-d-4)
		_box(x,y,-d-1,16,7,3,BLUE)
		_box(x,y,-d-3,11,4,1,INK)
		_box(x,y,-d-4,8,1,1,STEEL)
		var tag := _text("CONSOLE",x,y-7,-d-3,3.8,ICE)
		tag.rotation.y = PI
		tag.name = "Console"
		return
	var pos: Vector2 = centres[id]
	var x := pos.x
	var y := pos.y
	var slim := id in ["firewall_home", "switch_core"]
	var usb := slim or id in ["safe", "firewall_office"]
	var depth := 3.0 if id == "p48" else 1.0
	_jack("CONSOLE USB-C" if usb else "CONSOLE RJ45",x,y,depth+2)
	if usb:
		_box(x, y, depth, 13, 6, 2, BLUE)
		_box(x, y, depth + 1, 10, 4, 1, INK)
		_box(x, y, depth + 1.5, 7, 0.9, 0.5, STEEL)
	else:
		_box(x, y, depth, 17, 15, 2.5, BLUE)
		_box(x, y + 1, depth + 1.5, 13, 9, 1, INK)
		_box(x, y - 4.5, depth + 1.5, 6, 3, 1, INK)
		for pin in 8:
			_box(x - 3.5 + pin, y + 4, depth + 2, 0.55, 2.2, 0.4, GOLD)
	var label_y := y if slim else y - (6 if usb else 11)
	var label_x := x + 17 if slim else x
	_box(label_x, label_y, depth, 19, 5.3, 1.2, INK)
	_text("CONSOLE", label_x, label_y, depth + 1, 3.65, ICE)
	body.get_child(-1).name = "Console"

func _fiber(right: float, y: float) -> void:
	var columns := ceili(spec.sfp / 2.0)
	for i in spec.sfp:
		var x: float = right - (i % columns) * 17
		var cy := y if spec.sfp == 1 else y + (6 if i < columns else -6)
		_jack("SFP+" if tier>=2 else "SFP",x,cy,4)
		_box(x, cy, 1, 15.5, 10.5, 4, STEEL, 0, "metal")
		_box(x, cy, 3.1, 13.8, 8.0, 1, INK)
		_box(x, cy - 2.5, 3.7, 11, 1, 0.5, ICE if tier >= 2 else GOLD)
	_text("SFP+" if tier >= 2 else "SFP", right - (columns - 1) * 8.5, y + (15 if spec.sfp > 1 else 10), 2.3, 4.4, BLACK if spec.model == "Klynt R6" else WHITE)

func _display(x: float, y: float, width: float, title: String, accent: Color) -> void:
	_box(x, y, 1, width, 26, 3, BLACK)
	_box(x, y, 2.6, width - 4, 22, 1, INK)
	var display := _text(title, x, y + 4, 3.4, 7, accent)
	if spec.kind=="ups":
		display.name = "UPSStatus"
		display.text = ""
	for i in 9:
		_lamp(x + (i - 4) * (width - 10) / 9, y - 5, 3.3, accent if i < 7 else STEEL, (width - 13) / 9, 3.0)

func _mesh_router() -> void:
	# Stacked inset panels leave an air gap beneath the wireless access point.
	_box(0, 7, -55, 102, 14, 100, BLACK)
	_box(0, 67, -55, 106, 109, 105, WHITE)
	for side in [-1, 1]:
		_box(side * 54, 68, -55, 6, 105, 97, Color("c2d6d7"))
	for i in 12:
		_box(-44 + i * 8, 122, -55, 4, 2, 78, STEEL)
	_box(0, 31, -1.5, 76, 24, 4, INK)
	_lamp(0, 94, -1.35, GREEN, 47, 2.5)
	_text("NUVIO", 0, 79, -1.5, 13, BLACK)
	_box(0,12,-d,11,10,3,INK)
	_jack("DC",0,12,-d-2)
	_text("MESH     /     Wi-Fi 6", 0, 65, -1.5, 7, BLACK)
	for i in 3:
		_rj((i - 1) * 20, 32, BLUE if i == 0 else STEEL)
	_text("WAN", -20, 22, 1, 4, ICE)

func _slim_ups() -> void:
	_shell(BLACK, INK, h)
	for side in [-1, 1]:
		for i in 22:
			_box(side * (77 + i * 6), 21, 2, 3.2, 32, 4, STEEL, side * 12)
		_box(side * 65, 21, 1.5, 3, 32, 3, ORANGE)
	_display(-31, 21, 49, "230 V", GREEN)
	_text("Voltera V10", 27, 26, 1, 8)
	_text("1000 VA", 27, 15, 1, 7, GOLD)
	for i in 4:
		var x := -184 + 40 * i
		_jack("C13",x,21,-d-4)
		_box(x, 21, -d, 32, 24, 4, INK)
		for pin in [-1, 0, 1]:
			_box(x + pin * 7, 21 + (5 if pin == 0 else -3), -d - 2, 3, 6, 1, STEEL)

func _appliance(id: String) -> void:
	var brand := Hardware.network_brand(id)
	var accent: Color = Hardware.BRAND_COLORS[brand]
	var pale := brand in ["Lunera", "Klynt", "Nuvio"]
	var paint: Color = {
		"Nuvio": Color("dcece6"), "Klynt": WHITE, "Tevora": Color("135569"),
		"Lunera": Color("d0dbe8"), "Straton": Color("153955"), "Cindral": BLACK,
	}[brand]
	_shell(paint, paint, h)
	var cy := h * 0.5
	var ink := INK if pale else WHITE
	var ports: int = spec.ports
	var rows := 2 if ports >= 16 else 1
	var cols := ports / rows
	var fiber_cols := ceili(spec.sfp / 2.0)
	var end := w * 0.5 - 19.0
	if spec.sfp:
		end -= 17 * fiber_cols + 9
	var start := end - (cols - 1) * 16.0 - 4.0 * ((cols - 1) / 8)
	var left := -w / 2
	var label_width := start - left - 23
	var title_x := left + 10 + label_width / 2
	var tall := h > 44
	if tall:
		title_x = -113
		label_width = 115
		start = -199
		end = 177
		cy = 23
		_box(0, 63, 0.6, 421, 37, 2, BLACK)
		_display(-186, 63, 41, "PoE+", accent)
		for i in 29:
			_box(-37 + i * 7, 63, 2, 3, 24, 3, STEEL, -15.0)
	if brand == "Cindral":
		_box(0, h - 2, 0.6, w, 4, 1.3, RED)
		_box(left + 8, cy, 1, 9, h, 2, RED)
	elif brand == "Klynt":
		for i in 3:
			_box(left + 12 + i * 5, cy, 0.6, 2.8, h - 12, 1.5, RED, -12.0)
	elif brand == "Nuvio":
		_lamp(0, h - 3, 0.5, GREEN, w - 24, 1.5)
	elif brand == "Lunera":
		_box(left + 7, cy, 1, 5, h - 5, 2, STEEL)
	elif brand == "Tevora" and spec.kind == "switch":
		_lamp((start + end) / 2, cy + (17 if rows == 2 else 11), 0.8, ORANGE, end - start + 13, 1.7)
	else:
		_box(left + 9, cy, 0.6, 4, h - 8, 1.5, accent)
	if brand == "Klynt" and w < 438:
		title_x += 9
		label_width -= 12
	var title_y := 63.0 if tall else cy
	if label_width > 147:
		_display(left + 54, cy, 62, "PoE+" if "PoE" in Hardware.network_specs(id) else "LINK", accent)
		title_x += 46
		label_width -= 92
	if id in ["g12", "f24", "x16f", "safe"]:
		# Reserve space between the model name and the first data port.
		title_x -= 17
		label_width = 70
	var size := minf(12.0, (label_width - 12) / (spec.model.length() * 0.58))
	_text(spec.model, title_x + 3, title_y + 4, 2.2, size, ink)
	for i in 4:
		_lamp(title_x + (i - 1.5) * 6, title_y - 6, 2, GREEN if i < 2 else STEEL, 3)
	for i in ports:
		var col := i % cols
		var x := start + col * 16.0 + (col / 8) * 4.0
		var y := cy
		if rows == 2:
			y += 7.4 if i < cols else -7.4
		var trim := STEEL
		if spec.kind == "router" and i == 0:
			trim = BLUE
		if spec.kind == "firewall" and i < 2:
			trim = RED if i == 0 else BLUE
		_rj(x, y, trim)
		if rows == 1 and i == 0 and spec.kind != "switch":
			_text("WAN", x, y - 10, 1, 4.2, ink)
		if col % 8 == 0 and spec.kind == "switch" and (i >= ports - cols or brand != "Tevora"):
			var group := mini(8, cols - col)
			_text("%02d – %02d" % [i + 1, i + group], x + (group - 1) * 8, y + (10.5 if i < ports - cols else -10.5), 1, 4.3, ink)
	if spec.sfp:
		# The 2U PoE chassis carries its uplinks in the upper control strip.
		var fx := w * 0.5 - 19.0
		var fy := 62.0 if tall else cy
		var width := 17 * fiber_cols + 4
		if not tall:
			_box(fx - (fiber_cols - 1) * 8.5, fy, 0.5, width, 34, 1.3, BLACK)
		_fiber(fx, fy)

func _router() -> void:
	if tier == 0:
		_shell(BLACK, INK, 34)
		_box(0, 35, -d / 2, w - 16, 5, d - 18, Color("283848"))
		for i in 4:
			var side := -1 if i < 2 else 1
			var x: float = (i - 1.5) * 61.0
			_box(x, 35, -d + 12, 14, 15, 14, BLACK)
			_box(x, 39, -d + 12, 15, 3, 15, Color("47525f"))
			_box(x + side * 8, 97, -d + 12, 9, 122, 8, INK, -side * 7.5)
			_box(x + side * 15, 148, -d + 12, 9.5, 3, 8.5, BLUE, -side * 7.5)
		for side in [-1, 1]:
			for j in 8:
				_box(side * (38 + j * 8), 38, -75, 3, 1.5, 80 - j * 6, INK)
		_lamp(0, 27, 0.5, ICE, 180, 1.2)
	elif tier == 1:
		_shell(WHITE, WHITE, h)
		_box(-w / 2 + 11, 17, 0.7, 9, 34, 2, RED)
		_box(14, 16, 0.4, 111, 21, 1, BLACK)
		_lamp(-67,9,1,GREEN,10,2.4)
	else:
		_shell(WHITE if tier == 2 else STEEL, Color("cdd5de") if tier == 2 else Color("174968"), h)
		_display(-184, 21, 44, "10G" if tier == 2 else "100G", ICE)
		if tier == 2:
			_box(-150, 21, 1, 6, 17, 3, BLACK)
			_box(-150, 21, 2.7, 3, 12, 1, BLUE)
	var start: float = [-10, -32, -40, -74][tier]
	var cy: float = [14, 16, 19, 19][tier]
	for i in spec.ports:
		var x: float = start + i * 17.0 + (5 if i else 0)
		_rj(x, cy, BLUE if i == 0 else (GOLD if tier == 0 else STEEL))
	_text("WAN", start, cy - 10, 1, 4.4, BLACK if tier in [1, 2] else ICE)
	_text(spec.model, [-65, -65, -98, -110][tier], cy + 2, 1.3, [9, 8, 12, 9][tier], INK if tier in [1, 2] else WHITE)
	if spec.sfp:
		if tier == 2:
			_box(199, 21, 0.4, 33, 39, 1, BLACK)
		_fiber(w / 2 - 20, h / 2)
	if tier >= 2:
		_text("LAN    1 — %d" % (spec.ports - 1), start + 54, 32, 1, 5, BLACK if tier == 2 else WHITE)
		for i in 5:
			_lamp(145 - 5 * i if tier == 2 else -135 + 6 * i, 19 if tier == 2 else 8, 1, GREEN if i < 3 else BLACK)

func _switch() -> void:
	var paint: Color = [WHITE, Color("135569"), WHITE, Color("254963")][tier]
	_shell(paint, paint, h)
	if tier == 0:
		_box(0, 12, 0.4, 101, 19, 1, Color("37495a"))
		_text(spec.model, 0, 25, 1, 6, BLACK)
		_lamp(-58,12,1,GREEN,5,3)
	elif tier == 1:
		_text(spec.model, -91, 20, 1, 9)
		_text("PoE+", -90, 9, 1, 6, GOLD)
		_lamp(4, 29, 0.6, ORANGE, 135)
	elif tier == 2:
		_display(-183, 21, 46, "PoE+", ICE)
		_text(spec.model, -101, 23, 1, 12, BLACK)
		_box(189, 21, 0.5, 53, 40, 1, BLACK)
	else:
		_box(-26, 21, 0.4, 380, 40, 1, BLACK)
		_text(spec.model, 181, 5, 1, 6.5)
		_lamp(-214,22,1.6,GREEN,4,8)
	var cols: int = spec.ports / 2 if tier >= 2 else spec.ports
	for i in spec.ports:
		var col: int = i % cols
		var x: float = [-36, -56, -34, -204][tier]
		x += col * float([18.0, 17.2, 16.4, 15.1][tier]) + (col / 6) * 2.5
		var y: float = [12, 17, 21, 21][tier]
		if tier >= 2:
			y += 7 if i < cols else -7
		_rj(x, y, STEEL if tier != 1 else GOLD)
		if tier >= 2 and col % 6 == 0:
			_text("%02d   —   %02d" % [i + 1, i + 6], x + (55 if tier == 3 and i == cols else 37), 38 if i < cols else 4, 1.5, 4.5, BLACK if tier == 2 else WHITE)
	if spec.sfp:
		_fiber(w / 2 - 20, 22 if tier == 3 else h / 2)

func _firewall() -> void:
	_shell(WHITE if tier < 3 else BLACK, WHITE if tier < 3 else Color("313844"), h)
	_box(0, h - 2, 0.5, w - 2, 4, 1, RED)
	_box(-w / 2 + 8, h / 2, 0.6, 9, h - 1, 1.5, RED)
	var x0: float = [-6, -7, -37, -108][tier]
	var cy := h * 0.47
	var brand_x := (x0 - w / 2) / 2 - (10 if tier == 3 else 0)
	_text(spec.model, brand_x, cy + (2 if tier == 0 else 5), 1.2, [7, 9, 12, 11][tier], BLACK if tier < 3 else WHITE)
	for i in 4:
		_lamp(brand_x + i * 7 - 11, cy - 6, 1, GREEN if i < 2 else RED, 4, 2.5)
	for i in spec.ports:
		var x: float = x0 + i * 16.0 + (5 if i >= 2 else 0)
		_rj(x, cy, RED if i < 2 else (BLUE if i == 2 else STEEL))
		if i < 3:
			_text(["WAN1", "WAN2", "DMZ"][i], x, cy - 10, 1, 4.5, BLACK if tier < 3 else WHITE)
	if spec.sfp:
		_box(w / 2 - 35, 18, 0.6, 53, 36, 1.3, BLACK)
		_fiber(w / 2 - 24, 18)
	if tier == 2:
		_display(147, 19, 40, "HA", GREEN)
	if tier == 0:
		for i in 12:
			_box(-44 + i * 8, 34, -42, 4, 2, 73, STEEL)

func _patch() -> void:
	_box(0, h / 2, -4, w, h, 8, BLACK)
	# Open cable-management bar and rear IDC blocks.
	for side in [-1, 1]:
		_box(side * (w / 2 - 5), 10, -d / 2, 5, 18, d, BLACK)
	_box(0, 4, -d + 6, w - 8, 4, 12, STEEL)
	if spec.ports == 16:
		_box(0, 2, 1, w - 10, 3, 2, BLUE)
	var cols: int = mini(24, spec.ports)
	var pitch := 17.4 if tier >= 2 else 19.0
	for i in spec.ports:
		var x: float = ((i % cols) - (cols - 1) * 0.5) * pitch
		var y := (61.0 if i < 24 else 19.0) if tier == 3 else h / 2 - 2
		var stripe: Color = [ICE, GOLD, GREEN, Color("bd99ff")][(i / 6) % 4]
		_rj(x, y, Color("536373"), true)
		_box(x, y + 11, 0.7, pitch - 1, 7.7, 1.5, WHITE)
		_text("%02d" % (i + 1), x, y + 11, 1.7, 6.4, INK)
		_box(x, y - 10, 0.7, pitch - 1, 2.7, 1.5, stripe)
		_box(x, y, -20, 15, 16, 25, STEEL)
		for j in 4:
			_box(x - 6 + j * 4, y, -34, 3, 10, 5, [BLUE, ORANGE, GREEN, WHITE][j])
	for side in [-1, 1]:
		_box(side * (w / 2 - 4), h / 2, 0.8, 3, 5, 1.6, STEEL)
	if tier >= 2:
		_text("CAT 6A    /    " + spec.model, 0, 40 if tier == 3 else 3.5, 1, 4.2, WHITE)

func _ups() -> void:
	_shell(Color("282d36"), BLACK, h)
	var cy := h * 0.5
	var screen_y := 114.0 if tier == 0 else cy + 4
	for side in [-1, 1]:
		var cx: float = side * (28 if tier == 0 else 126)
		var count := 7 if tier == 0 else (16 if tier == 2 else 12)
		var height := 55.0 if tier == 0 else h - 20.0
		var width := 47.0 if tier == 0 else 134.0
		var centre := 39.0 if tier == 0 else cy
		_box(cx, centre, 0.6, width + 3, height + 3, 2, INK)
		for i in count:
			if tier == 2:
				_box(cx - width / 2 + (i + 0.5) * width / count, centre, 3, 4, height, 5, Color("414a56"))
			else:
				_box(cx, centre - height / 2 + (i + 0.5) * height / count, 3, width, height / count * 0.52, 5, Color("414a56"))
		if tier >= 2:
			_box(side * 207, cy, 10, 8, h - 24, 8, STEEL, 0, "metal")
			for end in [-1, 1]:
				_box(side * 207, cy + end * (cy - 14), 6, 10, 8, 13, BLACK)
	_box(0, screen_y, 0.6, 91, 45, 2, INK)
	_display(-9, screen_y, 60, "230 V", GREEN if tier == 1 else ICE)
	for i in 3:
		_box(32, screen_y + (1 - i) * 10, 2, 12, 7, 3, STEEL)
	_text(spec.model + "  /  %d VA" % spec.va, 0, screen_y - 30, 1, 8.5)
	_lamp(0, screen_y + 17, 1.8, GREEN, 72, 1.7)
	if tier == 3:
		_box(0, 12, 1, 397, 12, 2, INK)
		_text("BATTERY   01                  /                  BATTERY   02", 0, 12, 2.2, 6, STEEL)
	for i in [3, 4, 6, 8][tier]:
		var x: float = -w / 2 + 24 + i * 36
		_jack("C19" if tier==3 and i==0 else "C13",x,cy,-d-4)
		_box(x, cy, -d, 30, 24, 4, INK)
		for pin in [-1, 0, 1]:
			_box(x + pin * 7, cy + (5 if pin == 0 else -3), -d - 2, 3, 6, 1, STEEL)

func _pdu() -> void:
	_shell(INK, BLACK, h)
	_box(-185, 21, 1, 50, 37, 2, INK)
	_text(spec.model, -185, 35, 2.3, 6, WHITE)
	_box(-185,19,3,24,24,5,STEEL)
	_box(-185,19,6,21,22,3,BLACK)
	var rocker := Node3D.new()
	rocker.name = "Rocker"
	rocker.position = Vector3(-185,19,8)
	rocker.rotation.x = deg_to_rad(13)
	body.add_child(rocker)
	var button := MeshInstance3D.new()
	button.name = "Key"
	button.mesh = BoxMesh.new()
	button.mesh.size = Vector3(17,19,5)
	var red := StandardMaterial3D.new()
	red.albedo_color = Color("961525")
	button.material_override = red
	rocker.add_child(button)
	for mark in ["I","O"]:
		var label := _text(mark,0,4.7 if mark=="I" else -4.7,2.7,7,WHITE)
		label.reparent(rocker,false)
	_jack("I/O",-185,19,11)
	body.get_parent().set_meta("switch_on",false)
	var step: float = 370.0 / spec.outlets
	for i in spec.outlets:
		var x: float = -155.0 + step * (i + 0.5)
		var port := Node3D.new()
		port.name = "Outlet%d" % (i+1)
		port.position = Vector3(x, 21, 1)
		body.add_child(port)
		_jack("230 V" if spec.socket=="Schuko" else "C13",x,21,5)
		if spec.socket == "Schuko":
			for layer in 2:
				var disk := MeshInstance3D.new()
				var shape := CylinderMesh.new()
				shape.top_radius = 18 - layer*3
				shape.bottom_radius = shape.top_radius
				shape.height = 2
				disk.mesh = shape
				disk.rotation.x = PI/2
				disk.position.z = 2*layer
				var mat := StandardMaterial3D.new()
				mat.albedo_color = STEEL if layer == 0 else INK
				disk.material_override = mat
				port.add_child(disk)
			for side in [-1, 1]:
				_box(x+side*7, 21, 4.5, 5, 5, 1, BLACK, 45)
				_box(x, 21+side*13, 5, 4, 5, 1, GOLD)
		else:
			_box(x, 23, 2, 29, 22, 3, STEEL)
			_box(x, 23, 4, 26, 19, 2, INK)
			for pin in [-1, 0, 1]:
				_box(x+pin*7, 27 if pin == 0 else 21, 5, 3, 6, 1, BLACK)
			_text("%02d" % (i+1), x, 6, 1, 5, WHITE)
	_lamp(-157, 21, 2, GREEN, 3, 4)

func _shelf() -> void:
	# Continuous load-bearing ribs around open ventilation slots.
	for side in [-1,1]:
		_box(side*217,h/2,-d/2,4,h,d,BLACK)
		_box(side*217,h-1,-d/2,4,2,d,STEEL,0,"metal")
		_box(side*208,2,-d/2,14,4,d,BLACK)
	_box(0,7,-2,430,14,4,BLACK)
	_box(0,8,-d+2,430,16,4,BLACK)
	for row in 4:
		_box(0,2,-15-row*90,402,4,30,BLACK)
	for i in 26:
		_box(-195+i*15.6,2,-d/2,12,4,240,BLACK)
	_box(0,7,0,100,12,1,INK)
	_text("KEYSTONE   /   S300",0,7,1,7)
	for side in [-1,1]:
		_box(side*195,7,0,26,3,1,ICE)

# Cable reserve sits in the tray behind the front fingers.
func _guide() -> void:
	var open: bool = spec.lanes==5
	var accent := ICE if open else ORANGE
	_box(0,1,-d/2,w,2,d,BLACK)
	_box(0,h/2,-d+1,w,h,2,STEEL,0,"metal")
	for side in [-1,1]:
		_box(side*217,h/2,-d/2,4,h,d,BLACK)
		_box(side*210,h/2,0,14,h,4,STEEL,0,"metal")
	for i in 23:
		_box((i-11)*17,2,-d/2,9,0.6,d-35,INK)
	var pitch: float = 396.0/spec.lanes
	for i in spec.lanes+1:
		var x: float = i*pitch-198
		_box(x,h/2,-4,5,h,10,BLACK)
		_box(x,4,17,5,6,40,STEEL,0,"metal")
		_box(x,h/2,36,5,h-7,6,BLACK)
		_box(x,h-5,28,5,5,18,STEEL,0,"metal")
		if i<spec.lanes:
			_box(x+pitch/2,5,1,pitch-4,9,4,INK)
			_text("%02d"%(i+1),x+pitch/2,5,3.2,6,accent)
	if not open:
		_box(0,h/2,40,410,40,4,BLACK)
		_box(0,h/2-17,42,408,2,1,accent)
		_text("KEYSTONE    /    DUCT  12",0,h/2,43,10,WHITE)
		for side in [-1,1]:
			for i in 8: _box(side*(111+i*11),h/2,42,5,18,2,INK)
	else:
		_box(0,21,-45,430,10,2,BLACK)
		_text("RING  5",0,21,-43,7,accent)
