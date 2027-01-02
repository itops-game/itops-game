extends Control
## Transfer the whole item record, including the wiring, USB data or cut length.
const Ports := preload("res://scripts/port_map.gd")
const Hardware := Ports.Hardware
const Kit := Hardware.Kit
const COUNT := 12
const MINT := Color("58f3cf")
const LIGHT := Color("e6f4ff")
const DIM := Color("98afc4")
var field: Node
var game: Node
var slots := []
var selected := 0
var old_mouse: int
var note := ""

func setup(owner_field: Node) -> void:
	field = owner_field
	game = field.game
	slots.resize(COUNT)
	var layer := CanvasLayer.new()
	layer.layer = 18
	field.add_child(layer)
	layer.add_child(self)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()

func label(id: String,media: Dictionary) -> String:
	if id in Kit.DUCTS: return Kit.duct_label(id,media)
	if id in Hardware.CABLE_MBPS: return Ports.patch_label(id,media)
	if id.begins_with("reel"): return game.device_label(id)
	if id=="printed_a4": return "A4 · "+str(media.get("title",""))
	return Hardware.label_of(id)

func store(id: String,media: Dictionary) -> bool:
	var i := slots.find(null)
	if i<0: return false
	slots[i] = {"id":id,"data":media}
	return true

func allowed(id: String) -> bool:
	if Hardware.NETWORK.get(id,{}).get("kind","") in ["patch","guide","pdu"]: return true
	return id in ["","printed_a4"] or (id in Kit.ITEMS and id!="monitor") or Hardware.is_part(id) or id in Hardware.ACCESS_POINTS

func exchange(index: int) -> void:
	var id: String = game.held_device
	if field.pending or field.cabling.start:
		note = "Najpierw zakończ prowadzenie przewodu albo anuluj je klawiszem Q."
	elif not allowed(id):
		note = "Ten sprzęt trzeba przenosić w rękach."
	elif index<0:
		note = "Plecak jest pełny. Wybierz zajęte miejsce, aby zamienić przedmioty."
	elif not id and slots[index]==null:
		note = "Puste miejsce"
	else:
		var old = slots[index]
		slots[index] = {"id":id,"data":game.held_media} if id else null
		game._clear_held_visual()
		game.held_device = old.id if old else ""
		game.held_media = old.data if old else {}
		game._update_held()
		selected = index
		note = ("W ręku • "+label(old.id,old.data)) if old else ("Schowano • "+label(id,slots[index].data))
	if not visible: game._message(note)
	queue_redraw()

func toggle() -> void:
	visible = not visible
	field.player.input_locked = visible
	field.player._interact_held = true
	if visible:
		note = ""
		old_mouse = Input.mouse_mode
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		field.player.velocity = Vector3.ZERO
	else:
		Input.mouse_mode = old_mouse

func factor() -> float:
	return minf(size.x/1000,size.y/650)

func box(i: int) -> Rect2:
	return Rect2(31+455*(i%2),133+64*(i/2),443,56)

func handle(e: InputEvent) -> bool:
	if e is InputEventKey and e.pressed and not e.echo:
		if e.keycode==KEY_I or (visible and e.keycode==KEY_ESCAPE):
			toggle()
		elif e.keycode==KEY_X:
			if game.held_device: exchange(slots.find(null))
			else: game._message("Najpierw weź przedmiot do ręki")
		elif e.keycode>=KEY_1 and e.keycode<=KEY_9:
			exchange(e.keycode-KEY_1)
		elif visible:
			match e.keycode:
				KEY_LEFT,KEY_RIGHT: selected = selected ^ 1
				KEY_UP: selected = posmod(selected-2,COUNT)
				KEY_DOWN: selected = (selected+2)%COUNT
				KEY_ENTER,KEY_KP_ENTER: exchange(selected)
			queue_redraw()
		else: return false
		return true
	if visible and e is InputEventMouse:
		var p: Vector2 = (e.position-size/2)/factor()+Vector2(480,300)
		var click: bool = e is InputEventMouseButton and e.pressed and e.button_index==MOUSE_BUTTON_LEFT
		if click and Rect2(821,22,109,39).has_point(p): toggle()
		for i in COUNT:
			if box(i).has_point(p):
				selected = i
				if click: exchange(i)
				queue_redraw()
				break
	return visible

func caption(x: float,y: float,txt: String,px: int,color: Color,w := 890) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),txt,HORIZONTAL_ALIGNMENT_LEFT,w,px,color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("06101bba"))
	draw_set_transform(size/2-Vector2(480,300)*factor(),0,Vector2.ONE*factor())
	draw_rect(Rect2(0,0,960,600),Color("101e30"))
	draw_rect(Rect2(0,0,960,4),MINT)
	caption(31,49,"Plecak technika",26,LIGHT)
	caption(305,48,"%d / %d miejsc" % [COUNT-slots.count(null),COUNT],18,MINT)
	caption(829,46,"Esc · zamknij",15,DIM)
	draw_rect(Rect2(31,72,898,44),Color("20364b"))
	caption(47,101,"W ręku    "+(game.device_label(game.held_device) if game.held_device else "—"),18,LIGHT,860)
	for i in COUNT:
		var r := box(i)
		var item = slots[i]
		var p := r.position
		draw_rect(r,Color("22435a") if i==selected else Color("192c41"))
		if selected==i: draw_rect(r,MINT,false,2)
		caption(p.x+16,p.y+34,"%02d" % (i+1),16,MINT if item else DIM)
		if item:
			var title := label(item.id,item.data)
			var info := title.split(" · ",true,1)
			caption(p.x+55,p.y+(24 if info.size()>1 else 34),info[0],17,LIGHT,370)
			if info.size()>1: caption(p.x+55,p.y+44,info[1],14,DIM,370)
		else: caption(p.x+55,p.y+34,"Wolne",16,DIM)
	caption(31,548,note if note else "Kliknij miejsce lub użyj strzałek i Enter, aby odłożyć, wyjąć albo zamienić przedmiot.",17,MINT)
	caption(31,580,"X   Schowaj do pierwszego wolnego miejsca         1–9   Szybki wybór         I   Plecak",16,DIM)
