extends "res://scripts/pc_model.gd"
## Installation stock and tools. Geometry uses the same millimetre helpers as the PC models.
const Office := preload("res://scripts/office_models.gd")
# Width, depth and stock length in millimetres.
const DUCTS := {
	"duct20s": Vector3(20,12,500), "duct20": Vector3(20,12,1000),
	"duct40": Vector3(40,25,1000), "duct40l": Vector3(40,25,2000),
	"duct": Vector3(60,40,1000), "duct60l": Vector3(60,40,2000),
	"duct90": Vector3(90,60,1500), "duct90l": Vector3(90,60,2000),
}
const PAPER_PACK := 50
const YIELD_PAGES := {"toner410":100,"toner820_c":200,"toner820_m":200,"toner820_y":200,"toner820_k":200}
const ITEMS := {
	"paper_a4": "Papier A4 · 50 arkuszy",
	"toner410": "Toner Vela 410 · K",
	"toner820_c": "Toner Vela 820 · C · cyjan",
	"toner820_m": "Toner Vela 820 · M · magenta",
	"toner820_y": "Toner Vela 820 · Y · żółty",
	"toner820_k": "Toner Vela 820 · K · czarny",
	"receiver": "Odbiornik myszy · USB 2,4 GHz",
	"monitor": "Monitor Nuvio M27 · 27″",
	"keyboard": "Klawiatura kompaktowa",
	"mouse": "Mysz optyczna",
	"hdmi": "Kabel HDMI · 2 m",
	"console_usb": "Kabel konsolowy USB-A → RJ45 / USB-C · 3 m",
	"usb_ab": "USB-A → USB-B · KVM · 2 m",
	"vga": "Kabel VGA · 1,8 m",
	"anchors": "Kołki rozporowe 6×30 mm",
	"duct20s": "Maskownica 20×12 mm · 0,5 m",
	"duct20": "Maskownica 20×12 mm · 1 m",
	"duct40": "Maskownica 40×25 mm · 1 m",
	"duct40l": "Maskownica 40×25 mm · 2 m",
	"duct": "Maskownica 60×40 mm · 1 m",
	"duct60l": "Maskownica 60×40 mm · 2 m",
	"duct90": "Maskownica 90×60 mm · 1,5 m",
	"duct90l": "Maskownica 90×60 mm · 2 m",
	"rj45": "Wtyk RJ45 · 8P8C",
	"lan_socket": "Gniazdo LAN 2×RJ45",
	"power_socket": "Gniazdo 2×230 V",
	"drill": "Wiertarka akumulatorowa",
	"crimper": "Zaciskarka RJ45 · 3 w 1",
	"krone": "Nóż Krone · LSA",
	"tester": "Tester okablowania RJ45",
	"reel5e": "Skrętka kat. 5e · U/UTP",
	"reel6a": "Skrętka kat. 6A · F/UTP",
	"reel7": "Skrętka kat. 7 · S/FTP",
	"reel8": "Skrętka kat. 8 · S/FTP",
	"patch5e": "Patchcord kat. 5e · 1 m",
	"patch6a": "Patchcord kat. 6A · 2 m",
	"patch7": "Patchcord kat. 7 · 3 m",
	"patch8": "Patchcord kat. 8 · 1 m",
	"cord_dc": "Zasilacz 230 V → DC · router / switch",
	"cord_pc": "Zasilanie PC · E/F → C13",
	"cord_rack": "Serwer · C14 → C13",
	"cord_ups": "UPS · C20 → C19",
	"cord_heavy": "Zasilanie UPS · E/F → C19",
	"wifi_pcie": "Wi-Fi 6E · PCIe ×1",
	"wifi_usb": "Wi-Fi 6 · USB-A",
	"flash": "Pendrive USB 3.2 · 64 GB",
}
const TOOLS := ["drill", "crimper", "krone", "tester"]
const DEVICES := ["wifi_pcie", "wifi_usb", "flash", "receiver"]
const COLORS := {"5e": Color("2389f8"), "6a": Color("12d4a0"), "7": Color("f89932"), "8": Color("bc70fd")}
const ORANGE := Color("fb8a19")
const BLUE := Color("1388cc")
const MINT := Color("1edeb6")
const T568B := [WHITE, ORANGE, WHITE, BLUE, WHITE, Color("25883f"), WHITE, Color("703b1a")]

const FULL_REEL_CM := 10000

static func metres_text(cm: int) -> String:
	return ("%.2f" % (cm/100.0)).trim_suffix("0").trim_suffix("0").trim_suffix(".").replace(".",",")

static func distance_text(cm: int) -> String:
	return "%d cm" % cm if cm<100 else metres_text(cm)+" m"

static func duct_cm(id: String,media: Dictionary) -> int:
	return media.get("duct_cm",roundi(DUCTS[id].z/10))

static func duct_label(id: String,media: Dictionary) -> String:
	return ITEMS[id].get_slice(" · ",0)+" · "+distance_text(duct_cm(id,media))

static func model(id: String, folded := false, cut_end := -1, reel_cm := FULL_REEL_CM, piece_cm := 0) -> Node3D:
	var root := Node3D.new()
	root.name = id
	if id=="paper_a4" or id in YIELD_PAGES:
		_print_supply(root,id)
	elif id in Office.TYPES:
		Office.build(root, id)
		if id == "keyboard" and folded:
			for i in 4:
				_loop(root,44,6,-108,38+i*3,1.5,INK)
				root.get_child(-1).rotation.x = 0
			_disc(root,0,6,-86,2,40,INK).rotation.x = PI/2
			_disc(root,102,6,-108,2,32,INK).rotation.z = PI/2
			_box(root,126,6,-108,18,8,15,BLACK)
			_box(root,140,6,-108,12,4,12,METAL)
			_box(root,44,6,-151,12,8,17,MINT)
	elif id in ["hdmi", "vga"]:
		_video_cable(root, id == "vga")
	elif id.begins_with("reel"):
		_reel(root, id.trim_prefix("reel"),reel_cm)
	elif id.begins_with("patch") or id.begins_with("cord_") or id in ["usb_ab","console_usb"]:
		_cable(root, id, cut_end)
	elif id in DUCTS:
		var dim: Vector3 = DUCTS[id]
		if piece_cm: dim.z = piece_cm*10
		_duct(root,dim)
	elif id in TOOLS:
		_tool(root, id)
	elif id in DEVICES:
		_peripheral(root, id, folded)
	else:
		_fittings(root, id)
	return root

# Centre the model for preview, carrying or dropping. Installed parts keep their real pivots.
static func display(id: String, extent: float, cut_end := -1, reel_cm := FULL_REEL_CM, piece_cm := 0) -> Node3D:
	var holder := Node3D.new()
	var item := model(id, true, cut_end,reel_cm,piece_cm)
	holder.add_child(item)
	if id in ["wifi_usb", "flash", "receiver"]:
		item.rotation.x = -PI/2
	elif id in ["keyboard", "mouse", "wifi_pcie"]:
		item.rotation.x = PI/2
	elif id.begins_with("reel"):
		item.rotation_degrees = Vector3(12, -30, 0)
	elif id in DUCTS:
		item.rotation_degrees = Vector3(-24, -16, 0)
	var bounds := AABB()
	for mesh in item.find_children("*", "MeshInstance3D", true, false):
		var transform: Transform3D = mesh.transform
		var parent: Node3D = mesh.get_parent()
		while parent != holder:
			transform = parent.transform * transform
			parent = parent.get_parent()
		var box: AABB = transform * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_surface() else box
	var factor := extent / maxf(0.001, bounds.size[bounds.size.max_axis_index()])
	item.position = -bounds.get_center() * factor
	item.scale = Vector3.ONE * factor
	holder.set_meta("size", bounds.size * factor)
	return holder

static func _round(p: Node3D, x: float, y: float, z: float, r: float, depth: float, c: Color) -> void:
	_disc(p, x, y, z, r, depth, c).rotation.x = PI/2

static func _loop(p: Node3D, x: float, y: float, z: float, r: float, gauge: float, c: Color) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = (r - gauge) * 0.001
	ring.outer_radius = (r + gauge) * 0.001
	ring.rings = 48
	ring.ring_segments = 8
	_mesh(p, ring, Vector3(x,y,z), c).rotation.x = PI/2

static func _reel(p: Node3D, cat: String, cm: int) -> void:
	var color: Color = COLORS[cat]
	var radius := sqrt(lerpf(44.0*44.0,119.0*119.0,float(cm)/FULL_REEL_CM))
	_round(p,0,0,0,radius,164,color.darkened(0.4) if cm>0 else INK)
	for i in mini(21,ceili(cm/(TAU*radius*0.1))):
		_loop(p,0,0,-80+i*8,radius,4,color)
	for side in [-1,1]:
		var z: int = side*90
		_round(p,0,0,z,147,12,INK)
		_loop(p,0,0,z,145,5,SLATE)
		_round(p,0,0,z+side*7,123,3,color)
		_round(p,0,0,z+side*10,108,4,SLATE)
		_round(p,0,0,z+side*14,40,9,METAL)
		_round(p,0,0,z+side*19,28,2,BLACK)
	for i in 8:
		var angle := TAU*i/8
		_round(p,cos(angle)*134,sin(angle)*134,97,5,3,METAL)
	_tag(p,"CAT " + ("5e" if cat=="5e" else cat.to_upper()),0,68,104,31,WHITE,true)
	_tag(p,ITEMS["reel"+cat].get_slice(" · ",1),0,-60,104,20,color,true)
	_tag(p,distance_text(cm),0,-83,104,14,WHITE,true)

static func _plug(parent: Node3D, x: float, y: float, color: Color, bare := false) -> void:
	var p := Node3D.new()
	p.position = Vector3(x,y,0)*0.001
	parent.add_child(p)
	_box(p,0,0,0,12,21,8,Color("abc6d5"))
	_box(p,0,6,4,11,8,1,INK)
	for i in 8:
		_box(p,-4.2+i*1.2,6,5,0.84,8,1,GOLD)
		_box(p,-4.2+i*1.2,-4,4.2,0.84,10,1,SLATE if bare else T568B[i])
		if not bare and i%2 == 0:
			_box(p,-4.2+i*1.2,-4,4.8,0.30,10,0.3,T568B[[1,5,3,7][i/2]])
	_box(p,0,-2,-6,5,16,1,METAL).rotation.x = 0.32
	if not bare:
		_box(p,0,-14,0,12,9,10,color)
		for j in 4:
			_box(p,0,-20-j*2,0,10-j,1.6,9-j,color)

static func _cable(p: Node3D, id: String, cut_end: int) -> void:
	var data := id.begins_with("patch")
	var color: Color = COLORS[id.trim_prefix("patch")] if data else (Color("ce493b") if id=="cord_ups" else SLATE)
	if id=="console_usb": color = Color("36bcef")
	var gauge := 3.0 if data else 4.5
	for i in 4:
		_loop(p,0,0,i*1.5,50+i*gauge*2,gauge,color)
	for side in [-1,1]:
		_box(p,0,side*(50+gauge*3),2,17,gauge*8+4,18,INK)
		_box(p,0,side*(50+gauge*3),12,11,6,2,WHITE if data else ORANGE)
		var x: float = side*(50+gauge*2)
		_disc(p,x,24,3,gauge,48,color)
		if id == "cord_dc":
			if side < 0:
				_box(p,x,64,3,37,42,26,INK)
				_tag(p,"DC",x,63,17,10,WHITE,true)
				for k in [-1,1]:
					_disc(p,x+k*9,93,3,2,18,METAL)
			else:
				_disc(p,x,59,3,6,25,INK)
				_disc(p,x,76,3,3,11,METAL)
		elif id == "console_usb":
			if side<0:
				_box(p,x,60,3,16,24,10,color)
				_box(p,x,78,3,13,13,5,METAL)
				_tag(p,"USB",x,60,9,7,INK,true)
			else:
				_plug(p,x,71,color)
				_box(p,x-20,61,3,13,22,9,color)
				_box(p,x-20,76,3,9,8,3,METAL)
				_tag(p,"C",x-20,61,9,8,INK,true)
		elif id == "usb_ab":
			_box(p,x,60,3,16,24,12,INK)
			_box(p,x,78,3,13 if side<0 else 10,13,5 if side<0 else 10,METAL)
			_tag(p,"A" if side<0 else "B",x,60,10,9,WHITE,true)
		elif data:
			if cut_end == (0 if side<0 else 1):
				for k in 4:
					_disc(p,x-1.8+1.2*k,49,3,0.55,2,[ORANGE,MINT,WHITE,INK][k])
			else:
				_plug(p,x,71,color)
		else:
			var end := id.get_slice("_",1)
			var label: String = {"pc":"E/F","heavy":"E/F","rack":"C14","ups":"C20"}[end] if side<0 else ("C19" if end in ["ups","heavy"] else "C13")
			_box(p,x,57,3,26,34,19,INK)
			_box(p,x,74,3,30,7,23,BLACK)
			_tag(p,label,x,58,14,8,WHITE,true)
			if label=="E/F":
				_disc(p,x,73,3,18,12,BLACK)
				for k in [-1,1]:
					_disc(p,x+k*9,88,3,2.4,19,METAL)
			else:
				var heavy := end in ["ups","heavy"]
				_box(p,x,82,3,30 if heavy else 26,12,18,SLATE)
				_box(p,x,88,3,27 if heavy else 23,1,15,BLACK if side<0 else METAL)
				for k in [-1,0,1]:
					_box(p,x+8*k,89,6 if k else -1,6 if heavy else 2,3,2 if heavy else 5,METAL if side<0 else BLACK)

static func _peripheral(p: Node3D, id: String, folded: bool) -> void:
	if id=="wifi_pcie":
		_box(p,0,4,-33,64,2,91,Color("174457"))
		_box(p,0,11,-79,93,22,3,METAL)
		_box(p,31,4,-45,6,1,37,GOLD)
		_box(p,0,7,-34,44,5,52,INK)
		for i in 8:
			_box(p,-18+i*5,12,-32,2,6,40,SLATE)
		_box(p,0,16,-32,44,2,15,BLUE)
		_tag(p,"WI-FI 6E",0,17.2,-32,7,WHITE)
		for side in [-1,1]:
			_round(p,side*24,12,-87,5,15,GOLD)
			_round(p,side*24,12,-97,6,11,INK)
			# Raise both aerials clear of the bench once the card is seated.
			var hinge := Node3D.new()
			p.add_child(hinge)
			hinge.position = Vector3(side*24,12,-100) * 0.001
			if folded:
				hinge.rotation.y = side*0.50
			else:
				hinge.rotation.z = PI - side*0.53
			_box(hinge,37*side if folded else 37,0,0,75,8,9,INK)
			_box(hinge,70*side if folded else 70,0,0,9,9,10,BLUE)
		return
	if id == "receiver":
		_box(p,0,0,6,12,4,12,METAL)
		for x in [-3,3]:
			_box(p,x,2,6,2,0.5,2,INK)
		_box(p,0,0,-4,15,7,9,INK)
		_box(p,0,0,-8,15,7,1.5,MINT)
		_tag(p,"2.4G",0,3.6,-4,3.5,WHITE)
		return
	var wifi := id=="wifi_usb"
	var length_mm := 27 if wifi else 47
	var c := MINT if wifi else ORANGE
	_box(p,0,0,6,12,4,12,METAL)
	_box(p,0,0,12,11,2,1,BLUE)
	for x in [-3,3]:
		_box(p,x,2,6,2,0.5,2,INK)
	_box(p,0,0,-length_mm*0.5,16,7,length_mm,INK)
	_box(p,0,0,-3,16.3,7.3,3,c)
	_box(p,0,0,-length_mm,14,6,2,c)
	_tag(p,"AX" if wifi else "64",0,3.7,-14,7,WHITE)
	if wifi:
		for i in 3:
			_box(p,-4+i*4,4,-22,2,1,2+i*1.6,MINT)
	else:
		_box(p,0,4,-34,11,1,6,SLATE)
		_box(p,0,5,-34,8,1,3,BLACK)

static func _fittings(p: Node3D, id: String) -> void:
	match id:
		"anchors":
			for i in 3:
				var x := i*12-18
				_disc(p,x,0,0,3,30,Color("adbccc"))
				_disc(p,x,15,0,4,2,ORANGE)
				_box(p,x,-6,3,0.8,17,0.5,BLACK)
				for j in 6:
					_disc(p,x,8-j*3,0,3.6,1,SLATE)
			_disc(p,18,-2,0,1.5,36,METAL)
			_disc(p,18,16,0,4,3,METAL)
			for i in 12:
				_disc(p,18,6-2*i,0,2.2,0.75,GOLD)
		"rj45":
			_plug(p,0,0,BLUE,true)
		"lan_socket","power_socket":
			_box(p,0,0,0,200,150,44,Color("c4d2dd"))
			_box(p,0,0,24,195,145,7,WHITE)
			for side in [-1,1]:
				var x: int = side*44
				if id=="lan_socket":
					_box(p,x,7,29,59,48,7,METAL)
					_box(p,x,7,33,45,34,5,INK)
					_box(p,x,-11,35,22,9,4,BLACK)
					for i in 8:
						_box(p,x-16+i*4.5,19,36,2,9,2,GOLD)
				else:
					_round(p,x,6,30,40,5,METAL)
					_round(p,x,6,33,35,6,Color("bcc8d2"))
					for k in [-1,1]:
						_round(p,x+14*k,6,36,5,4,BLACK)
					_round(p,x,23,41,4,12,GOLD)
			_tag(p,"LAN   01        LAN   02" if id=="lan_socket" else "230 V     /     16 A",0,-47,30,13,INK,true)

static func _tool(p: Node3D, id: String) -> void:
	match id:
		"drill":
			_box(p,6,-18,0,45,128,45,INK).rotation.z = -0.17
			_box(p,19,-28,0,19,83,48,ORANGE).rotation.z = -0.17
			_box(p,-21,18,0,25,24,32,BLACK)
			_box(p,4,-94,0,104,41,66,INK)
			_box(p,4,-77,0,106,9,67,ORANGE)
			_tag(p,"18 V   /   4 Ah",4,-98,34,11,WHITE,true)
			_box(p,7,66,0,138,69,67,ORANGE)
			_box(p,76,66,0,17,60,62,INK)
			_box(p,20,66,34,86,24,2,INK)
			_tag(p,"TORQ   18",20,66,36,13,WHITE,true)
			for i in 6:
				_box(p,17+i*8,89,34,4,13,2,SLATE)
			for spec in [[-66,36,20,INK],[-84,31,16,METAL],[-108,23,34,SLATE],[-129,17,13,BLACK],[-166,3,68,METAL]]:
				_disc(p,spec[0],66,0,spec[1],spec[2],spec[3]).rotation.z = PI/2
			for i in 10:
				_box(p,-191+i*5,66,3,2,7,2,INK).rotation.z = -0.45
		"crimper":
			for side in [-1,1]:
				_box(p,side*16,-37,0,12,125,14,METAL).rotation.z = side*0.29
				_box(p,side*26,-73,0,22,82,20,BLUE).rotation.z = side*0.29
				for i in 6:
					_box(p,side*(21+i*2.7),-58-i*9,10,19,4,3,INK).rotation.z = side*0.29
			_box(p,0,45,0,64,78,18,SLATE)
			_box(p,0,72,0,68,34,21,BLACK)
			_box(p,0,73,11,30,22,3,INK)
			for i in 8:
				_box(p,-10.5+i*3,78,13,1.6,10,2,GOLD)
			_tag(p,"8P8C",0,59,12,7,WHITE,true)
			_round(p,0,7,0,14,24,BLACK)
			_round(p,0,7,0,7,27,METAL)
			# Stripper with a round guide and a separate straight flush cutter.
			_box(p,-18,36,10,24,25,3,INK)
			_round(p,-18,36,13,9,3,METAL)
			_round(p,-18,36,15,5,3,BLACK)
			_box(p,16,36,10,28,21,3,INK)
			for i in [-1,1]:
				_box(p,16,36+i*5,13,26,6,3,METAL).rotation.z = i*0.09
			_tag(p,"STRIP",-18,19,12,6,ORANGE,true)
			_tag(p,"CUT",18,19,12,6,ORANGE,true)
		"krone":
			_box(p,0,-12,0,26,119,19,WHITE)
			_box(p,0,43,0,29,21,21,ORANGE)
			_box(p,0,64,0,10,28,10,SLATE)
			for side in [-1,1]:
				_box(p,side*3,84,0,3,16,6,METAL)
				_box(p,side*12,-20,10,2,78,2,METAL)
			_box(p,8,66,0,3,37,8,METAL).rotation.z = -0.15
			_box(p,0,-72,0,28,12,22,BLUE)
			_tag(p,"LSA",0,9,10,10,INK,true)
			for i in 6:
				_box(p,0,-13-i*7,10,16,3,2,SLATE)
		"tester":
			for side in [-1,1]:
				var x: int = -22 if side<0 else 37
				var w := 64 if side<0 else 39
				_box(p,x,0,0,w,114,27,MINT)
				_box(p,x,0,14,w-6,106,5,INK)
				_box(p,x,57,0,21,9,16,BLACK)
				_tag(p,"MASTER" if side<0 else "REMOTE",x,43,18,7,WHITE,true)
				for i in 9:
					_round(p,x+6,30-i*8,17,2.4,3,MINT if i<8 else ORANGE)
					_tag(p,str(i+1) if i<8 else "G",x-3,30-i*8,18,6,WHITE,true)
			_box(p,-43,0,17,9,29,2,SLATE)
			_box(p,-43,6,20,8,12,6,ORANGE)

static func _video_cable(p: Node3D, vga: bool) -> void:
	var color := BLUE if vga else ORANGE
	var gauge := 3.8 if vga else 3.1
	for i in 4:
		_loop(p,0,0,i*1.5,58+i*gauge*2,gauge,BLACK)
	for side in [-1,1]:
		var x: float = side*(58+gauge*2)
		_box(p,0,side*(58+3*gauge),2,18,8*gauge+4,18,color)
		_tag(p,"VGA" if vga else "HDMI",0,side*(58+3*gauge),11.5,5,WHITE,true)
		_disc(p,x,23,2,gauge,46,BLACK)
		for j in 4:
			_disc(p,x,45+3*j,2,gauge+1+j*0.6,2.4,INK)
		if vga:
			_disc(p,x,24,2,8,21,INK)
			_box(p,x,66,2,33,24,15,BLUE)
			_box(p,x,78,2,32,3,14,METAL)
			_box(p,x,83,2,19,8,10,SLATE)
			_box(p,x,87,2,17,1,8,INK)
			for k in [-1,1]:
				_disc(p,x+13*k,57,2,4,22,SLATE)
				_disc(p,x+13*k,82,2,1.8,8,METAL)
			for i in 15:
				_disc(p,x+(i%5-2)*2.8+(i/5%2)*0.8,89,2+(i/5-1)*2.4,0.65,4,GOLD)
		else:
			_box(p,x,65,2,20,22,10,SLATE)
			_box(p,x,72,2,21,4,11,ORANGE)
			_box(p,x,81,2,15,10,5,GOLD)
			_box(p,x,86,2,12,1,3,INK)
			for i in 10:
				_box(p,x-5.4+1.2*i,86.6,2,0.5,0.5,1.5,GOLD)

static func _duct(p: Node3D, size: Vector3) -> void:
	var w := size.x
	var d := size.y
	var length_mm := size.z
	_box(p,0,0,-d/2+1,length_mm,w,2,WHITE)
	for side in [-1,1]:
		_box(p,0,side*(w/2-1),0,length_mm,2,d-2,WHITE)
		_box(p,0,side*(w/2-2),d/2-2,length_mm,4,2,METAL)
	for i in 4:
		_round(p,length_mm*(-0.45+i*0.06),0,-d/2+2,minf(5,w/5),1,SLATE)
	_box(p,length_mm*0.135,0,d/2,length_mm*0.73,w,2,WHITE)
	_box(p,length_mm*0.135,-w*0.4,d/2+1,length_mm*0.73,1,1,METAL)

static func _print_supply(p: Node3D,id: String) -> void:
	if id=="paper_a4":
		_box(p,0,0,0,297,18,210,WHITE)
		_box(p,0,0,0,114,19,211,BLUE)
		_box(p,-66,0,0,6,19,211,MINT)
		_tag(p,"A4",0,10,0,47,WHITE)
		_tag(p,"50   /   80 g",0,10,52,14,WHITE)
		_tag(p,"A4    50",0,0,106,12,WHITE,true)
		return
	var channel := "K" if id=="toner410" else id.right(1).to_upper()
	var label := ("410" if id=="toner410" else "820")+"   /   "+channel
	var color: Color = {"K":INK,"C":Color("11b5d4"),"M":Color("e23482"),"Y":Color("efbb22")}[channel]
	var ink_color := BLACK if channel in ["C","Y"] else WHITE
	_box(p,0,0,0,258,58,56,SLATE)
	_disc(p,0,-13,16,16,243,BLACK).rotation.z = PI/2
	_box(p,0,31,0,130,6,40,color)
	_box(p,0,0,29,156,22,3,color)
	_tag(p,label,0,35,0,17,ink_color)
	_tag(p,label,0,1,31,14,ink_color,true)
	for edge in [-1,1]:
		_disc(p,edge*132,0,0,21,9,INK).rotation.z = PI/2
		_box(p,edge*100,30,0,28,3,33,INK)
		for j in 4:
			_box(p,edge*100,32,-11+j*7,19,2,4,GOLD)
