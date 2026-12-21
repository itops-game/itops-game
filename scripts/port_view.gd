extends Control
## A straight-on inspection camera keeps the working face clear of walls and doors.
const Ports := preload("res://scripts/port_map.gd")
const MINT := Color("58f3cf")
const AMBER := Color("ffc269")
const TEXT := Color("e2eeff")
var field: Node
var game: Node
var unit: Node3D
var ports: Array
var selected := 0
var zoom := 1.0
var mode: int
var cam: Camera3D
var model: Node3D
var preview: SubViewport
var notice := ""
var title := ""
var overlay: CanvasLayer
var saved_hud: CanvasLayer

func begin(controller: Node, device: Node3D, available: Array) -> void:
	field = controller
	game = field.game
	unit = device
	ports = available
	title = unit.get_meta("device_type","")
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
	for source in unit.find_children("*","GeometryInstance3D",true,false):
		if not source.is_visible_in_tree():
			continue
		var copy := source.duplicate(0) as Node3D
		for child in copy.get_children():
			child.free()
		model.add_child(copy)
		copy.transform = unit.global_transform.affine_inverse()*source.global_transform
	for i in ports.size():
		if Ports.accepts(game.held_device,field.pending,ports[i]) and not field.occupied.has(ports[i].id):
			selected = i
			break
	_focus()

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
	var focus := extent.get_center().lerp(center,clampf((zoom-1.0)*1.6,0.0,1.0))
	cam.position = focus + Vector3.BACK*0.52
	cam.fov = rad_to_deg(2*atan(width/zoom/1.04/preview.size.aspect()))
	queue_redraw()

func _screen(i: int) -> Vector2:
	return cam.unproject_position(model.transform*ports[i].pos)

func _pick(pos: Vector2) -> int:
	var best := -1
	var distance := 34.0
	for i in ports.size():
		if ports[i].normal != ports[selected].normal:
			continue
		var d := _screen(i).distance_to(pos)
		if d < distance:
			best = i
			distance = d
	return best

func _choose(i: int) -> void:
	selected = posmod(i,ports.size())
	notice = ""
	_focus()

func _apply(remove: bool) -> void:
	notice = field.unplug(ports[selected]) if remove else field.attach(ports[selected])
	if notice == "":
		close()
	else:
		queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE,KEY_Q,KEY_T: close()
			KEY_RIGHT,KEY_D,KEY_TAB: _choose(selected+1)
			KEY_LEFT,KEY_A: _choose(selected-1)
			KEY_E,KEY_ENTER: _apply(false)
			KEY_R: _apply(true)
			KEY_PAGEUP: field.change_device(1)
			KEY_PAGEDOWN: field.change_device(-1)
	elif event is InputEventMouseMotion:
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

func _draw() -> void:
	if not cam:
		return
	draw_texture_rect(preview.get_texture(),Rect2(Vector2.ZERO,size),false)
	for i in ports.size():
		var p: Dictionary = ports[i]
		if p.normal!=ports[selected].normal:
			continue
		var pos := _screen(i)
		var taken: bool = field.occupied.has(p.id)
		var ok := Ports.accepts(game.held_device,field.pending,p)
		var tint := AMBER if taken else (MINT if ok else TEXT)
		if i==selected:
			draw_arc(pos,clampf(size.x*0.018*zoom,15,62),0,TAU,48,tint,3,true)
		else:
			draw_circle(pos,3,tint)
	draw_rect(Rect2(0,0,size.x,81),Color("0a1220"))
	draw_rect(Rect2(0,size.y-112,size.x,112),Color("0a1220"))
	var jack: Dictionary = ports[selected]
	var status := "zajęte" if field.occupied.has(jack.id) else "wolne"
	var lead: String = game.device_label(game.held_device) if game.held_device!="" else "Przegląd złączy"
	_line(title,33,21,TEXT)
	_line("%s    /    %.1f×" % [lead,zoom],62,17,MINT)
	_line("%s    •    %s" % [jack.label,status],size.y-80,22,MINT)
	_line(notice if notice!="" else "Kliknij złącze lub wybierz strzałkami. Kółko myszy zmienia przybliżenie.",size.y-48,17,AMBER if notice!="" else TEXT)
	var browse := "[PgUp / PgDn] Urządzenie      " if unit.get_parent().has_method("aimed_slot") else ""
	_line(browse+"[E] Wepnij      [R] Odłącz przewód      [Esc] Wróć",size.y-18,16,TEXT)
