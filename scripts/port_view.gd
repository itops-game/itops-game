extends Control
## A straight-on inspection camera keeps the working face clear of walls and doors.
const Ports := preload("res://scripts/port_map.gd")
const Power := preload("res://scripts/device_power.gd")
# Half-size of the clickable connector faces in metres. Zoom should enlarge
# their hit areas together with the model.
const JACK_HALF_SIZE := {
	"C14": Vector3(0.013,0.009,0), "RJ45": Vector3(0.007,0.006,0),
	"VGA OUT": Vector3(0.014,0.006,0), "HDMI OUT": Vector3(0.008,0.004,0),
	"USB-A": Vector3(0.007,0.0035,0), "I/O": Vector3(0.010,0.011,0)
}
const MINT := Color("58f3cf")
const AMBER := Color("ffc269")
const TEXT := Color("e2eeff")
const Appliance := preload("res://scripts/appliance.gd")
const FirmwarePanel := preload("res://scripts/appliance_panel.gd")
var panel: FirmwarePanel
var field: Node
var game: Node
var unit: Node3D
var is_pc := false
var is_server := false
var faces := {}
var ports: Array
var face_button: Rect2
var last_slot := {}
var selected := 0
var pointer_moved := false
var zoom := 1.0
var mode: int
var cam: Camera3D
var model: Node3D
var preview: SubViewport
var notice := ""
var title := ""
var overlay: CanvasLayer
var saved_hud: CanvasLayer

func begin(controller: Node, device: Node3D, available: Array, preferred: Vector3) -> void:
	field = controller
	game = field.game
	unit = device
	is_pc = unit.get("case_id") in Ports.Hardware.PC.CASES
	is_server = unit.get("case_id") in Ports.Hardware.CASES
	if is_pc or is_server:
		unit.boot_changed.connect(queue_redraw)
	for p in available:
		if not faces.has(p.normal):
			faces[p.normal] = []
		faces[p.normal].append(p)
	# A bare chassis has a power button but no real sockets. Keep an
	# inspection view of the back without adding a fake jack to PortMap.
	if is_server and not faces.has(Vector3.FORWARD):
		faces[Vector3.FORWARD] = [{"kind":"EMPTY","unit":unit,"normal":Vector3.FORWARD,"pos":Vector3(0,unit.height*0.5-0.03,-0.32)}]
	title = unit.get_meta("network_id",unit.get_meta("device_type",""))
	if unit.has_method("set_loose_context"):
		title = unit.case_id
	elif unit.get("device_type"):
		title = unit.device_type
	title = Ports.Hardware.label_of(title)
	var rack := unit.get_parent()
	if rack.has_method("aimed_slot"):
		var u: int = unit.get_meta("on_shelf",rack.slots.find(unit))+1
		title = "%s   /   U%d   •   " % [rack.rack_name,u] + title
	mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	game.player.input_locked = true
	game.player.velocity = Vector3.ZERO
	saved_hud = game.hud_hint.get_parent().get_parent()
	saved_hud.hide()
	overlay = CanvasLayer.new()
	overlay.layer = 15
	field.add_child(overlay)
	reparent(overlay)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview = SubViewport.new()
	preview.own_world_3d = true
	preview.size = Vector2i(get_viewport_rect().size)
	add_child(preview)
	cam = Camera3D.new()
	cam.environment = Environment.new()
	cam.environment.background_mode = Environment.BG_COLOR
	cam.environment.background_color = Color("101b2c")
	cam.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	cam.environment.ambient_light_color = Color.WHITE
	cam.environment.ambient_light_energy = 0.87
	cam.near = 0.003
	preview.add_child(cam)
	var light := DirectionalLight3D.new()
	light.rotation_degrees = Vector3(-23,-24,0)
	light.light_energy = 1.25
	preview.add_child(light)
	model = Node3D.new()
	preview.add_child(model)
	_copy_model()
	# Keep the approach side unless only the other face accepts the held plug.
	var side: Vector3 = preferred if faces.has(preferred) else faces.keys()[0]
	if not _fits_any(faces[side]):
		for key in faces:
			if _fits_any(faces[key]):
				side = key
				break
	_show_face(side)

func _copy_model() -> void:
	for child in model.get_children():
		child.free()
	for source in unit.find_children("*","GeometryInstance3D",true,false):
		if not source.is_visible_in_tree():
			continue
		var copy := source.duplicate(0) as Node3D
		for child in copy.get_children():
			child.free()
		model.add_child(copy)
		copy.transform = unit.global_transform.affine_inverse()*source.global_transform

func _compatible(p: Dictionary) -> bool:
	return Ports.accepts(game.held_device,field.pending,p) and not field.occupied.has(p.id)

func _fits_any(items: Array) -> bool:
	return items.any(_compatible)

func _show_face(side: Vector3) -> void:
	ports = faces[side]
	zoom = 1.0
	notice = ""
	var initial := ports.find_custom(_compatible)
	if is_pc and side==Vector3.BACK and game.held_device=="":
		initial = ports.find_custom(func(p): return p.kind=="POWER")
	selected = last_slot.get(side,maxi(0,initial))
	_focus()

func _flip() -> void:
	if faces.size()<=1:
		return
	var current: Vector3 = ports[selected].normal
	last_slot[current] = selected
	var sides := faces.keys()
	_show_face(sides[(sides.find(current)+1)%sides.size()])

func _face_name(side: Vector3) -> String:
	if side==Vector3.DOWN:
		return "SPÓD"
	return "TYŁ" if side==Vector3.FORWARD else "PRZÓD"

func _focus() -> void:
	var p: Dictionary = ports[selected]
	var up := Vector3.UP
	var normal := Ports.direction(p)
	if absf(normal.y)>0.98:
		up = Vector3.BACK
	model.basis = Basis.looking_at(-normal,up).inverse()*unit.global_basis.orthonormalized()
	var center: Vector3 = model.basis*p.pos
	var extent := AABB(center,Vector3.ZERO)
	for port in ports:
		if port.normal==p.normal:
			extent = extent.expand(model.basis * port.pos)
	var width := maxf(0.20, maxf(extent.size.x+0.086,(extent.size.y*1.70+0.05)*preview.size.aspect()))
	if is_server and p.normal==Vector3.FORWARD:
		# Include the whole rear panel even with only one off-centre PSU.
		extent = extent.expand(model.basis*Vector3(0.242,unit.height-0.03,-0.32))
		extent = extent.expand(model.basis*Vector3(-0.242,-0.03,-0.32))
		width = maxf(0.525,(extent.size.y*1.65+0.015)*preview.size.aspect())
	var focus := extent.get_center().lerp(center,clampf((zoom-1.0)*1.6,0.0,1.0))
	cam.position = focus + Vector3.BACK*0.52
	cam.fov = rad_to_deg(2*atan(width/zoom/1.04/preview.size.aspect()))
	queue_redraw()

func _screen(i: int) -> Vector2:
	return cam.unproject_position(model.transform*ports[i].pos)

func _button_radius(i: int) -> float:
	var edge := cam.unproject_position(model.transform*ports[i].pos+Vector3.RIGHT*(0.013 if is_pc else 0.0075))
	return maxf(16.0,_screen(i).distance_to(edge))

func _pick(pos: Vector2) -> int:
	var best := -1
	var distance := 34.0
	for i in ports.size():
		if ports[i].kind=="EMPTY" or ports[i].normal != ports[selected].normal:
			continue
		var center := _screen(i)
		if ports[i].kind=="POWER":
			if center.distance_to(pos)<=_button_radius(i):
				return i
			continue
		if ports[i].kind=="I/O" or (is_server and JACK_HALF_SIZE.has(ports[i].kind)):
			var half_size: Vector3 = JACK_HALF_SIZE[ports[i].kind]
			if ports[i].kind=="USB-A":
				half_size.y *= unit.deck_scale
			var corner := cam.unproject_position(model.transform*ports[i].pos+half_size)
			var half := (center-corner).abs()
			if Rect2(center-half,2*half).has_point(pos):
				return i
		var d := center.distance_to(pos)
		if d < distance:
			best = i
			distance = d
	return best

func _choose(i: int) -> void:
	selected = posmod(i,ports.size())
	notice = ""
	_focus()

func _apply(remove: bool) -> void:
	var p: Dictionary = ports[selected]
	if p.kind=="EMPTY":
		return
	if p.kind=="POWER":
		if not remove:
			notice = unit.press_power()
			_copy_model()
			queue_redraw()
		return
	if p.kind=="I/O":
		if not remove:
			Power.toggle(unit,field.occupied)
			_copy_model()
			queue_redraw()
		return
	if field.cabling.specialty(game.held_device) and field.cabling.passive(unit):
		notice = field.cabling.choose(p,remove)
	else:
		notice = field.unplug(ports[selected]) if remove else field.attach(ports[selected])
	if notice == "":
		close()
		if field.cabling.board:
			game.player.input_locked = true
			field.cabling.board.old_mouse = mode
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	else:
		queue_redraw()

func _manage() -> void:
	if Appliance.kind(unit) not in Appliance.SYSTEMS: return
	if Power.online(unit):
		panel = FirmwarePanel.new()
		panel.begin(self)
	else:
		notice = "Podłącz zasilanie, aby uruchomić system urządzenia"
		queue_redraw()

func _arrange() -> void:
	var wire: Node = field.occupied.get(ports[selected].get("id",""))
	if not wire or not wire.rack_node(): return
	notice = wire.next_route()
	queue_redraw()

func handle(event: InputEvent) -> void:
	if panel:
		panel.handle(event)
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_Q,KEY_T: close()
			KEY_RIGHT,KEY_D,KEY_TAB: _choose(selected+1)
			KEY_LEFT,KEY_A: _choose(selected-1)
			KEY_E,KEY_ENTER: _apply(false)
			KEY_R: _apply(true)
			KEY_F: _flip()
			KEY_M: _manage()
			KEY_O: _arrange()
			KEY_PAGEUP: field.change_device(1)
			KEY_PAGEDOWN: field.change_device(-1)
	elif event is InputEventMouseMotion:
		# Releasing the captured cursor can generate an initial event at screen centre.
		if not pointer_moved and event.position.distance_to(size/2)<3:
			return
		pointer_moved = true
		var i := _pick(event.position)
		if i>=0 and i!=selected:
			selected = i
			notice = ""
			queue_redraw()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			zoom = clampf(zoom*(1.3 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1.0/1.3),1.0,5.0)
			_focus()
		elif event.button_index==MOUSE_BUTTON_LEFT:
			if Rect2(22,90,195,34).has_point(event.position) and Appliance.kind(unit) in Appliance.SYSTEMS:
				_manage()
				return
			if Rect2(size.x-219,90,197,34).has_point(event.position):
				_arrange()
				return
			if faces.size()>1 and face_button.has_point(event.position):
				_flip()
				return
			var i := _pick(event.position)
			if i>=0:
				selected = i
				_apply(false)

func close() -> void:
	game.player.input_locked = false
	game.player._interact_held = true
	game.player._remove_held = true
	Input.mouse_mode = mode
	saved_hud.show()
	field.view = null
	overlay.queue_free()

func _line(text: String, y: float, font_size: int, color: Color) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(24,y),text,HORIZONTAL_ALIGNMENT_CENTER,size.x-48,font_size,color)

func shortcut(x: float,text: String) -> void:
	draw_rect(Rect2(x,90,195,34),Color("19364b"))
	draw_string(ThemeDB.fallback_font,Vector2(x,113),text,HORIZONTAL_ALIGNMENT_CENTER,195,16,MINT)

func _draw() -> void:
	if panel:
		panel.draw()
		return
	if not cam:
		return
	draw_texture_rect(preview.get_texture(),Rect2(Vector2.ZERO,size),false)
	for i in ports.size():
		var p: Dictionary = ports[i]
		if p.kind=="EMPTY" or p.normal!=ports[selected].normal:
			continue
		var pos := _screen(i)
		var taken: bool = field.occupied.has(p.id) or p.get("accessory","")!=""
		var ok := Ports.accepts(game.held_device,field.pending,p)
		var tint := AMBER if taken else (MINT if ok else TEXT)
		if p.kind=="POWER":
			tint = MINT if Power.online(unit) else AMBER
		if p.kind=="I/O":
			tint = MINT if unit.get_meta("switch_on") else Color("ff6266")
		if unit.get_meta("links",{}).has(p.id) or unit.get_meta("feeds",{}).has(p.id):
			tint = Color("57ff88")
		if i==selected:
			var radius := clampf(size.x*0.018*zoom,15,62)
			if p.kind=="POWER":
				radius = _button_radius(i)
			# Leave the top corners of the RJ45 jack clear for the two LEDs.
			if p.kind=="RJ45":
				draw_arc(pos,radius,-0.36,PI+0.36,36,tint,3,true)
				draw_arc(pos,radius,1.39*PI,1.61*PI,12,tint,3,true)
			else:
				draw_arc(pos,radius,0,TAU,48,tint,3,true)
		else:
			draw_circle(pos,3,tint)
	draw_rect(Rect2(0,0,size.x,81),Color("0a1220"))
	draw_rect(Rect2(0,size.y-112,size.x,112),Color("0a1220"))
	var jack: Dictionary = ports[selected]
	var empty: bool = jack.kind=="EMPTY"
	var status := "zajęte" if field.occupied.has(jack.get("id","")) else "wolne"
	var lead: String = game.device_label(game.held_device) if game.held_device!="" else "Przegląd złączy"
	var powered := Power.live(unit)
	if empty:
		status = "Brak złączy"
	elif jack.get("accessory","")!="":
		status = Ports.Hardware.label_of(jack.accessory)
	elif jack.kind=="POWER":
		status = unit.power_status()
	elif jack.kind=="I/O":
		status = "WŁĄCZONA" if unit.get_meta("switch_on") else "WYŁĄCZONA"
	elif jack.kind in ["230 V","C13","C19"]:
		status += " • " + ("230 V" if powered and Appliance.output_on(unit,jack.label) else "bez napięcia")
	elif jack.kind=="RJ45" and field.occupied.has(jack.id):
		status = "LINK" if unit.get_meta("links",{}).has(jack.id) else "wpięte • brak sygnału"
		if unit.get_meta("link_limits",{}).get(jack.id)==100: status += " • 100 Mb/s"
		if unit.get_meta("poe_ports",{}).has(jack.id):
			status += " • PoE"
	elif jack.kind.begins_with("CONSOLE") or jack.kind.begins_with("SFP"):
		status = "tylko podgląd"
	elif jack.kind in Power.INLETS:
		status += " • " + ("pod napięciem" if unit.get_meta("feeds",{}).has(jack.id) else "bez napięcia")
	_line(title,30,20,TEXT)
	_line("%s    /    %s    /    %.1f×" % [_face_name(jack.normal),lead,zoom],62,16,MINT)
	if Power.electrical(unit):
		var color := MINT if powered else Color("8ba1b7")
		draw_circle(Vector2(24,56),5,color)
		var power_text := "ZASILANIE" if powered else "BRAK ZASILANIA"
		if unit.has_meta("capacity"):
			var source := "SIEĆ" if unit.get_meta("grid",false) else ("BATERIA" if powered else "UPS WYŁ.")
			power_text = "%s · %d%%" % [source,Power.percent(unit)]
		if unit.has_meta("switch_on"):
			var supply: bool = not unit.get_meta("feeds",{}).is_empty()
			power_text = "WYJŚCIA 230 V" if powered else ("WYJŚCIA WYŁ." if supply else "BRAK ZASILANIA")
		draw_string(ThemeDB.fallback_font,Vector2(38,62),power_text,HORIZONTAL_ALIGNMENT_LEFT,-1,15,color)
	if faces.size()>1:
		face_button = Rect2(size.x-157,40,137,32)
		draw_rect(face_button,Color("19364b"))
		draw_rect(face_button,MINT,false,1)
		var other: Vector3 = faces.keys()[1] if faces.keys()[0]==jack.normal else faces.keys()[0]
		draw_string(ThemeDB.fallback_font,face_button.position+Vector2(0,22),"[F]  "+_face_name(other),HORIZONTAL_ALIGNMENT_CENTER,face_button.size.x,16,TEXT)
	var caption: String = {"I/O":"Listwa","POWER":"Zasilanie PC" if is_pc else "Zasilanie serwera","EMPTY":"Obudowa"}.get(jack.kind,jack.get("label",""))
	_line("%s    •    %s" % [caption,status],size.y-80,22,MINT)
	var hint := "Kliknij złącze lub wybierz strzałkami. Kółko myszy zmienia przybliżenie."
	if jack.kind=="POWER":
		hint = unit.Post.model(unit._slots.motherboard.comp)
		if unit.last_code!="":
			hint += "     /     POST   "+unit.Post.marks(unit.last_code)
		hint += "     /     [B] Poradnik POST po wyjściu"
	elif empty:
		hint = "Na stole zamontuj płytę główną (LAN, VGA, HDMI, USB) i zasilacz (C14)."
	elif is_server:
		if not unit._occupied("motherboard"):
			hint = "Aby podłączyć LAN, VGA, HDMI lub USB, zamontuj płytę główną na stole."
		elif not ports.any(func(p): return p.kind=="C14"):
			hint = "Aby podłączyć zasilanie C14, zamontuj zasilacz na stole."
	if Appliance.kind(unit) in Appliance.SYSTEMS: shortcut(22,"[M]  "+Appliance.SYSTEMS[Appliance.kind(unit)])
	var wire: Node = field.occupied.get(jack.get("id",""))
	if wire and wire.rack_node():
		shortcut(size.x-219,"[O]  Ułóż przewód")
		hint = "%s   •   %s   •   [O] zmień trasę" % [Ports.Hardware.Kit.distance_text(wire.length_cm),wire.routing_label()]
	_line(notice if notice!="" else hint,size.y-48,17,AMBER if notice!="" else TEXT)
	var browse := "[PgUp / PgDn] Urządzenie      " if unit.get_parent().has_method("aimed_slot") else ""
	var controls := "[E] Przełącz listwę" if jack.kind=="I/O" else "[E] Wepnij      [R] Odłącz"
	if jack.kind=="POWER":
		controls = ("[E] Wyłącz " if Power.online(unit) else "[E] Włącz ")+("PC" if is_pc else "serwer")
	if field.cabling.specialty(game.held_device) and field.cabling.passive(unit):
		controls = "[E] Wybierz tor   [R] Usuń kabel nożem Krone"
	if empty:
		controls = "[F] Przycisk zasilania"
	_line(browse+controls+"      [Esc] Wróć",size.y-18,16,TEXT)
