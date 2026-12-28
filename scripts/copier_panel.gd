extends Control
## Front panel for the floor model. Transfers only to a signed-in, installed host.
const DARK := Color("102133")
const TEXT := Color("14293b")
const MUTED := Color("496475")
const ACCENT := Color("006865")
var unit: Node
var game: Node
var hud: CanvasLayer
var mode: int
var machines := []
var destination: Node
var clock := 0.0
var warning := ""
var scale_ui := 1.0
var origin := Vector2.ZERO

func begin(printer: Node,owner_game: Node) -> void:
	unit = printer
	game = owner_game
	hud = game.hud_hint.get_parent().get_parent()
	hud.hide()
	game.player.input_locked = true
	game.player.velocity = Vector3.ZERO
	mode = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	refresh()

func refresh() -> void:
	machines = unit.destinations()
	if not is_instance_valid(destination) or destination not in machines:
		destination = machines.front() if machines else null
	queue_redraw()

func _process(delta: float) -> void:
	clock += delta
	if clock>0.45:
		clock = 0
		refresh()
	if unit.scan:
		queue_redraw()

func close() -> void:
	hide()
	set_process_input(false)
	Input.mouse_mode = mode
	hud.show()
	game.player.input_locked = false
	game.player._wheel_held = true
	unit.panel = null
	get_parent().queue_free()

func rect(i: int) -> Rect2:
	if i>=9:
		return [Rect2(44,91,36,32),Rect2(250,91,36,32),Rect2(44,437,114,39),Rect2(165,437,121,39)][i-9]
	if i>=5:
		return Rect2(335+(i-5)*133,122,123,40)
	return [Rect2(44,389,242,39),Rect2(335,198,522,56),Rect2(335,344,522,45),Rect2(335,400,522,56),Rect2(770,17,100,40)][i]

func box(r: Rect2,c: Color,radius := 9) -> void:
	var style := StyleBoxFlat.new()
	style.bg_color = c
	style.set_corner_radius_all(radius)
	draw_style_box(style,r)

func label(x: float,y: float,caption: String,px: int,c: Color,width: float,bold := false) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),caption,HORIZONTAL_ALIGNMENT_LEFT,width,px,c)
	if bold:
		draw_string(ThemeDB.fallback_font,Vector2(x+0.65,y),caption,HORIZONTAL_ALIGNMENT_LEFT,width,px,c)

func button(i: int,caption: String,color: Color,enabled := true) -> void:
	var r := rect(i)
	box(r,color if enabled else Color("dde5e8"),7)
	draw_string(ThemeDB.fallback_font,Vector2(r.position.x,r.get_center().y+6),caption,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,17,Color.WHITE if enabled else MUTED)

func _draw() -> void:
	scale_ui = minf(1.25,minf((size.x-28)/900,(size.y-24)/548))
	origin = ((size-Vector2(900,548)*scale_ui)/2).round()
	draw_rect(Rect2(Vector2.ZERO,size),Color("041426bd"))
	draw_set_transform(origin,0,Vector2.ONE*scale_ui)
	box(Rect2(0,0,900,548),DARK,16)
	box(Rect2(8,73,884,467),Color("eef4f7"),12)
	label(32,45,"VELA    /    Color 820",23,Color.WHITE,270,true)
	label(335,44,unit.status(),19,Color("79f6dc"),405,true)
	button(4,"Esc   Wróć",Color("294359"))
	var count: int = unit.originals.size()
	button(9,"‹",DARK,count>1 and not unit.scan)
	button(10,"›",DARK,count>1 and not unit.scan)
	label(95,113,"Arkusz %d / %d" % [unit.selected+1,count] if count else "Podajnik A4",16,TEXT,150,true)
	box(Rect2(61,131,212,251),Color("d4dfe3"))
	box(Rect2(60,126,210,251),Color.WHITE,4)
	if unit.original:
		var preview: Dictionary = unit.scan.pages[unit.scan.index] if unit.scan else unit.original
		var words: PackedStringArray = preview.text.split("\n")
		for i in mini(14,words.size()):
			label(73,152+i*14,words[i],11,unit.Page.ink_for(preview),185)
		label(73,361,preview.title,13,MUTED,185)
		if unit.scan:
			draw_rect(Rect2(60,126+unit.scan.elapsed*124,210,3),Color("00b8a7"))
	else:
		label(83,230,"Podajnik jest pusty",16,MUTED,180,true)
		label(83,265,"Weź wydruk [G]",15,MUTED,180)
		label(83,288,"i włóż go tutaj [E]",15,MUTED,180)
		label(83,311,"lub użyj tacy poniżej.",15,MUTED,180)
	button(0,"G   Odbierz oryginał" if unit.original else "G   Włóż z tacy (%d)" % unit.output.size(),DARK,not unit.scan and (not unit.original.is_empty() or not unit.output.is_empty()))
	var can_add: bool = unit.output and not unit.scan and count<unit.CAPACITY
	button(11,"+ Z tacy",ACCENT,can_add)
	button(12,"Cała taca (%d)" % unit.output.size(),ACCENT,can_add)
	label(335,109,"Kserowanie",22,TEXT,236,true)
	label(655,108,"Papier A4    %d / 250" % unit.paper,17,MUTED,200)
	for i in 4:
		var code := "CMYK"[i]
		var r := rect(5+i)
		var percent: int = unit.toner_percent(code)
		box(r,Color.WHITE,6)
		label(r.position.x+9,146,"%s   %d%%" % [code,percent],16,TEXT if percent else Color("ad3d25"),108,true)
		draw_rect(Rect2(r.position.x+8,152,107,5),Color("dfe6ee"))
		draw_rect(Rect2(r.position.x+8,152,107*percent/100.0,5),unit.Page.CHANNELS[code])
	var ready: bool = unit.Power.live(unit) and not unit.scan and not unit.feeding and not unit.original.is_empty()
	var reason: String = unit.supply_error(unit.original.get("channels","K"))
	label(335,186,reason if reason else "Kliknij kolor, aby wydrukować próbkę na A4.",16,Color("a94422") if reason else MUTED,520)
	button(1,"K    Kopiuj przód wybranego arkusza",ACCENT,ready and reason=="")
	label(335,298,"Skanowanie do komputera",23,TEXT,515,true)
	label(335,326,"Jeden PDF   •   Stron: %d   •   Dokumenty / Skan.pdf" % unit.scan_pages().size(),16,MUTED,516)
	var name_text := "Brak komputera w sieci"
	if is_instance_valid(destination):
		var cfg: Dictionary = destination.startup.disk.config
		name_text = "‹     %s    /    %s      (%d z %d)     ›" % [cfg.host,cfg.admin,machines.find(destination)+1,machines.size()]
	button(2,name_text,Color("354f68"),not machines.is_empty())
	button(3,"S    Skanuj i zapisz",ACCENT,ready and is_instance_valid(destination))
	var hint := "← →   Zmień komputer     •     Skanowanie nie zużywa papieru ani toneru."
	if not machines:
		hint = "Podłącz LAN, zainstaluj drukarkę i zaloguj się na komputerze."
	if unit.result:
		hint = unit.result
	if unit.scan:
		hint = "Odczyt strony %d z %d    •    %d%%" % [unit.scan.index+1,unit.scan.pages.size(),int(100*(unit.scan.index+unit.scan.elapsed/2)/unit.scan.pages.size())]
	label(45,516,warning if warning else hint,17,Color("a94422") if warning else ACCENT,820,true)

func activate(i: int,step := 1) -> void:
	warning = ""
	match i:
		0:
			if unit.original:
				if unit.collect_original(game):
					close()
					return
				warning = "Poczekaj na zakończenie odczytu."
			else:
				warning = unit.from_tray()
		1: warning = unit.start_scan()
		2:
			if machines:
				destination = machines[posmod(machines.find(destination)+step,machines.size())]
		3:
			warning = unit.start_scan(destination) if is_instance_valid(destination) else "Brak dostępnego komputera. Sprawdź LAN i instalację drukarki."
		4:
			close()
			return
		9,10:
			if unit.originals and not unit.scan:
				unit.selected = posmod(unit.selected+(-1 if i==9 else 1),unit.originals.size())
		11,12:
			warning = unit.from_tray(i==12)
		5,6,7,8:
			warning = unit.test_color("CMYK"[i-5])
	refresh()

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_G: activate(0)
			KEY_UP: activate(9)
			KEY_DOWN: activate(10)
			KEY_A: activate(12)
			KEY_INSERT: activate(11)
			KEY_K: activate(1)
			KEY_LEFT,KEY_RIGHT: activate(2,-1 if event.keycode==KEY_LEFT else 1)
			KEY_S: activate(3)
			KEY_ESCAPE,KEY_F: close()
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point: Vector2 = (event.position-origin)/scale_ui
		for i in 13:
			if rect(i).has_point(point):
				activate(i,-1 if point.x<rect(i).get_center().x else 1)
				return
