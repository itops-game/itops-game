extends Control
## Interactive 8P8C and punch-down trainer. Indices identify physical conductors.
const NAMES := ["B/P","Pom.","B/Z","Nieb.","B/N","Ziel.","B/Br","Brąz."]
const PAIR := ["ef8425","ef8425","25a66f","3385e9","3385e9","25a66f","955b43","955b43"]
const Mapping := preload("res://scripts/wire_map.gd")
const ORDER := [Mapping.CROSS,Mapping.STRAIGHT]
var first_end := []
var report := {}
const DRAW_ORDER := [0,1,2,5,4,3,6,7]
const WHITE := Color("f3f7ff")
const MUTED := Color("acc0d2")
const MINT := Color("58f3cf")
var tools: Node
var target: Node
var mode: String
var index: int
var lsa := preload("res://scripts/lsa_board.gd").new()
var standard := 1
var pins := []
var stage := 0
var warning := ""
var old_mouse: int
var end := 0
const Kit := preload("res://scripts/installation_kit.gd")
const MEASURE := -2
const PRESETS := [50,100,150,200,300,500,1000]
var length_input := ""
var in_cm := false
var replace_input := true
var length_cm := 0

func begin(controller: Node,operation: String,device: Node,side: int) -> void:
	tools = controller
	mode = operation
	target = device
	index = side
	if mode=="plug":
		stage = MEASURE
		var patch: String = target.items[index].replace("reel","patch")
		set_length(mini(target.Ports.length_cm(patch,{}),target.remaining_cm(index)))
	elif mode=="repair":
		end = target.top_media(index).get("cut_end",-1)
		if end<0: stage = -1
	elif mode=="test":
		report = Mapping.test(target.terminations,side)
	elif mode=="patch_test":
		report = Mapping.test(target.patch_layout(index))
	old_mouse = Input.mouse_mode
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	tools.field.player.input_locked = true
	tools.field.player.velocity = Vector3.ZERO
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func close() -> void:
	tools.board = null
	tools.field.player.input_locked = false
	tools.field.player._interact_held = true
	Input.mouse_mode = old_mouse
	get_parent().queue_free()

func scale_ui() -> float:
	return minf(size.x/990,size.y/620)

func caption(x: float,y: float,txt: String,px := 17,color := WHITE,w := 860) -> void:
	draw_string(ThemeDB.fallback_font,Vector2(x,y),txt,HORIZONTAL_ALIGNMENT_LEFT,w,px,color)

func tile(x: float,y: float,w: float,txt: String,active := false) -> void:
	draw_rect(Rect2(x,y,w,42),MINT if active else Color("263d54"))
	draw_string(ThemeDB.fallback_font,Vector2(x,y+27),txt,HORIZONTAL_ALIGNMENT_CENTER,w,16,Color("10202e") if active else WHITE)

func stripe(x: float,y: float,id: int,h: float) -> void:
	draw_rect(Rect2(x-8,y,16,h),Color(PAIR[id]))
	if id%2==0:
		for i in range(0,int(h)-5,10): draw_rect(Rect2(x-8,y+i,16,5),WHITE)

func set_length(cm: int) -> void:
	length_input = str(cm) if in_cm else Kit.metres_text(cm)
	replace_input = true

func input_cm() -> int:
	if in_cm: return length_input.to_int()
	if not length_input.contains(","): return length_input.to_int()*100
	var fraction := (length_input.get_slice(",",1)+"00").left(2)
	return length_input.get_slice(",",0).to_int()*100+fraction.to_int()

func _draw_measure() -> void:
	var stock: int = target.remaining_cm(index)
	var cm := input_cm()
	var ok := cm>0 and cm<=stock
	var accent := MINT if ok else Color("ffac73")
	caption(36,105,Kit.ITEMS[target.items[index]],19,MUTED)
	caption(655,105,"Na szpuli   "+Kit.distance_text(stock),19)
	draw_rect(Rect2(36,135,868,98),Color("1a3045"))
	caption(62,173,"Długość przewodu",17,MUTED)
	caption(62,213,length_input+("" if replace_input else "│"),30,accent)
	tile(392,163,76,"m",not in_cm)
	tile(478,163,76,"cm",in_cm)
	tile(600,163,122,"− 10 cm")
	tile(736,163,142,"+ 10 cm")
	caption(36,272,"Wpisz długość lub wybierz gotowy odcinek",17,MUTED)
	for i in PRESETS.size():
		tile(36+125*i,293,115,Kit.distance_text(PRESETS[i]),cm==PRESETS[i])
	caption(36,389,"Po wykonaniu kabla",18,MUTED)
	caption(653,389,Kit.distance_text(stock-cm) if ok else "—",22,accent)
	draw_rect(Rect2(36,411,868,10),Color("344a60"))
	if ok: draw_rect(Rect2(36,411,868.0*(stock-cm)/stock,10),MINT)
	var note := "Zużyjesz dwa wtyki RJ45 i wybrany odcinek dopiero po zaciśnięciu obu końców."
	if cm<=0: note = "Podaj długość większą od zera."
	elif cm>stock: note = "Brakuje "+Kit.distance_text(cm-stock)+" kabla na szpuli. Wybierz krótszy odcinek."
	caption(36,459,note,17,MUTED if ok else accent)
	tile(36,493,206,"Cała szpula")
	tile(580,493,324,"Enter   •   Zarób wtyki",ok)

func _measure_event(event: InputEvent) -> void:
	var unit := -1
	var step := 0
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if key==KEY_ESCAPE:
			close()
			return
		if key in [KEY_ENTER,KEY_KP_ENTER]: advance()
		elif key==KEY_BACKSPACE:
			length_input = length_input.left(-1)
			replace_input = false
		elif key==KEY_DELETE:
			length_input = ""
			replace_input = false
		elif key==KEY_TAB: unit = 0 if in_cm else 1
		elif key==KEY_LEFT: step = -10
		elif key==KEY_RIGHT: step = 10
		else:
			var digit := ""
			if key>=KEY_0 and key<=KEY_9: digit = str(key-KEY_0)
			elif key>=KEY_KP_0 and key<=KEY_KP_9: digit = str(key-KEY_KP_0)
			elif not in_cm and key in [KEY_COMMA,KEY_PERIOD,KEY_KP_PERIOD]: digit = ","
			if digit:
				var entry := "" if replace_input else length_input
				if digit=="," and entry=="": entry = "0"
				entry += digit
				if entry.count(",")<=1 and (not entry.contains(",") or entry.get_slice(",",1).length()<=2) and entry.length()<=7:
					length_input = entry
					replace_input = false
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point: Vector2 = (event.position-size/2)/scale_ui()+Vector2(470,285)
		if Rect2(806,24,100,42).has_point(point):
			close()
			return
		if Rect2(36,135,340,98).has_point(point): replace_input = true
		if Rect2(392,163,76,42).has_point(point): unit = 0
		if Rect2(478,163,76,42).has_point(point): unit = 1
		if Rect2(600,163,122,42).has_point(point): step = -10
		if Rect2(736,163,142,42).has_point(point): step = 10
		for i in PRESETS.size():
			if Rect2(36+125*i,293,115,42).has_point(point): set_length(PRESETS[i])
		if Rect2(36,493,206,42).has_point(point): set_length(target.remaining_cm(index))
		if Rect2(580,493,324,42).has_point(point): advance()
	else: return
	if unit>=0:
		var cm := input_cm()
		in_cm = unit==1
		set_length(cm)
	if step: set_length(maxi(0,input_cm()+step))
	queue_redraw()

func _draw_cut() -> void:
	var cm: int = target.patch_cm(index)
	caption(36,101,"Wybierz wtyk do odcięcia. Oba widoki pokazują styki od góry.",18,MUTED)
	var layout: Array = target.patch_layout(index)
	for side in 2:
		var x := 36+side*449
		var tint := MINT if end==side else MUTED
		draw_rect(Rect2(x,130,418,238),Color("1a3045"))
		draw_rect(Rect2(x,130,418,238),tint,false,2)
		caption(x+24,168,"[%d]  Wtyk %d" % [side+1,side+1],20,tint)
		caption(x+230,167,["Nadajnik","Moduł zdalny"][side],16,MUTED)
		draw_rect(Rect2(x+42,189,334,155),Color("304d68"))
		for i in 8:
			var cx := x+69+40*i
			caption(cx-5,215,str(i+1),16)
			draw_rect(Rect2(cx-9,226,18,42),Color("dfbb6d"))
			var wire: int = layout[side][i]
			if wire>=0: stripe(cx,268,wire,67)
	caption(36,413,"Długość po cięciu   %d cm   →   %d cm" % [cm,maxi(0,cm-target.CUT_CM)],21)
	caption(36,455,warning if warning else "Cięcie jest trwałe. Zaciśnięcie zużyje 1 nowy wtyk RJ45. W zapasie %d szt." % target.plug_count(),17,Color("ffb475") if warning else MUTED)
	tile(580,493,324,"Enter   •   Odetnij wtyk %d" % (end+1) if end>=0 else "Wybierz wtyk 1 lub 2",end>=0)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("040b17cc"))
	var z := scale_ui()
	draw_set_transform(size/2-Vector2(470,285)*z,0,Vector2(z,z))
	draw_rect(Rect2(0,0,940,570),Color("102032"))
	draw_rect(Rect2(0,0,940,4),MINT)
	var testing := not report.is_empty()
	var title := "Tester • mapa połączeń"
	if mode=="repair":
		title = "Zaciskarka • wymiana wtyku RJ45" if stage<0 else "Zaciskarka • wtyk %d   /   %d cm" % [end+1,target.patch_cm(index)]
	elif mode=="plug":
		title = "Zaciskarka • długość patchcordu" if stage==MEASURE else "Zaciskarka • wtyk RJ45   %d / 2   •   %s" % [end+1,Kit.distance_text(length_cm)]
	elif mode=="lsa": title = "Nóż Krone • listwa LSA   /   "+target.ends[index].label
	elif mode=="patch_test": title += "   /   %d cm" % target.patch_cm(index)
	caption(36,52,title,26)
	tile(806,24,100,"Esc • wyjdź")
	if stage==MEASURE:
		_draw_measure()
		return
	if stage<0:
		_draw_cut()
		return
	if testing:
		var ok: bool = report.speed>100
		var status := "PASS   •   4 pary   •   1 Gb/s lub więcej" if ok else ("FAIL   •   tylko 100 Mb/s" if report.speed==100 else "FAIL   •   brak połączenia")
		caption(36,100,status,20,MINT if ok else Color("ff9965"))
		for i in 8:
			var dest: int = report.pins[i]
			var x := 126+i*98
			caption(x-5,165,str(i+1),22)
			draw_circle(Vector2(x,195),9,MINT)
			draw_circle(Vector2(x,377),9,MINT if ok else MUTED)
			caption(x-5,419,str(i+1),22)
			if dest>=0: draw_line(Vector2(x,195),Vector2(126+98*dest,377),MINT if i==dest else Color("ff9965"),4,true)
			else: caption(x-17,272,"OL",18,Color("ff9965"))
		draw_multiline_string(ThemeDB.fallback_font,Vector2(36,450),report.note,HORIZONTAL_ALIGNMENT_LEFT,860,15,3,MINT if ok else Color("ffb475"))
		caption(36,532,"Górny rząd • nadajnik     /     dolny rząd • moduł zdalny     /     OL • przerwa",17,MUTED)
		return
	if mode=="lsa":
		lsa.draw(self)
		return
	for i in 2: tile(36+i*144,78,132,["T568A","T568B"][i],standard==i)
	caption(346,105,"Styki do góry, zatrzask od spodu" if mode!="lsa" else "Ułóż żyły według numerów i oznaczeń IDC",17,MUTED)
	draw_rect(Rect2(72,144,796,147),Color("334962"))
	for i in 8:
		var x := 126+i*98
		var id: int = ORDER[standard][i]
		draw_rect(Rect2(x-31,157,62,118),Color("162b40"))
		caption(x-5,179,str(i+1),16,MUTED)
		stripe(x,185,id,27)
		for side in [-1,1]: draw_rect(Rect2(x+side*15-4,219,8,46),Color("dfbb6d"))
		if pins.size()>i:
			if pins[i]>=0: stripe(x,215,pins[i],68)
			else: caption(x-6,251,"–",18,MUTED)
		elif pins.size()==i: draw_rect(Rect2(x-31,157,62,118),MINT,false,2)
		caption(x-21,316,NAMES[id],16)
	for i in 8:
		var id: int = DRAW_ORDER[i]
		var x := 126+i*98
		draw_rect(Rect2(x-40,342,80,86),Color("1a3045") if id in pins else Color("30506c"))
		if id not in pins: stripe(x,351,id,39)
		caption(x-24,415,str(i+1)+" "+NAMES[id],14,MUTED if id in pins else WHITE)
	var hint := "Klikaj żyły lub użyj klawiszy 1–8    •    B/ oznacza żyłę biało-kolorową"
	if stage==0: hint = "Zdejmij płaszcz. Zachowaj skręt par możliwie blisko styków."
	elif pins.size()==8: hint = "Sprawdź kolejność żył przed zaciśnięciem."
	caption(36,465,warning if warning else hint,17,Color("ffac73") if warning else MUTED)
	tile(36,493,177,"Cofnij żyłę")
	if stage==1: tile(229,493,203,"0   •   Pomiń styk")
	var action := "Zdejmij płaszcz" if stage==0 else ("Wbij i odetnij • LSA" if mode=="lsa" else ("Przytnij i wsuń" if stage==1 else "Zaciśnij RJ45"))
	tile(580,493,324,"Enter   •   "+action,true)

func advance() -> void:
	if mode=="lsa":
		lsa.advance(self)
		return
	if stage==MEASURE:
		if input_cm()<=0 or input_cm()>target.remaining_cm(index): return
		length_cm = input_cm()
		stage = 0
	elif stage<0:
		if end<0: return
		warning = target.cut_plug(index,end)
		if not warning: stage = 0
	elif stage==0:
		stage = 1
	elif not pins:
		warning = "Wybierz żyłę lub pomiń styk klawiszem 0."
		return
	else:
		while pins.size()<8: pins.append(-1)
		secure()

func secure() -> void:
	if mode=="lsa":
		target.terminations[index] = pins.duplicate()
		var unit: Node = target.ends[index].unit
		if unit.has_method("refresh_contacts"): unit.refresh_contacts()
		tools.Power.refresh(tools.field.occupied)
		tools.game._message("Zarobiono tor • sprawdź oba końce testerem")
		close()
	elif stage==1:
		stage = 2
	elif mode=="repair":
		if target.replace_plug(index,end,pins):
			tools.game._message("Nowy wtyk %d • %d cm • sprawdź przewód testerem" % [end+1,target.patch_cm(index)])
			close()
		else: warning = "Potrzebny nowy wtyk RJ45 na regale A."
	elif end==0:
		first_end = pins.duplicate()
		end = 1
		pins = []
		stage = 0
	elif target.complete_patch(tools.game,index,[first_end,pins.duplicate()],length_cm):
		close()
	else: warning = "Sprawdź zapas kabla, wtyków i miejsce na półce."

func handle(event: InputEvent) -> void:
	if stage==MEASURE:
		_measure_event(event)
		return
	var pick := -1
	var skip := false
	var undo := false
	var submit := false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_ESCAPE:
			close()
			return
		if event.keycode>=KEY_1 and event.keycode<=KEY_8: pick = event.keycode-KEY_1
		skip = event.keycode==KEY_0
		undo = event.keycode==KEY_BACKSPACE
		submit = event.keycode in [KEY_ENTER,KEY_KP_ENTER]
	elif event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point: Vector2 = (event.position-size/2)/scale_ui()+Vector2(470,285)
		if Rect2(806,24,100,42).has_point(point):
			close()
			return
		if mode=="lsa" and lsa.busy: return
		if stage<0:
			for side in 2:
				if Rect2(36+449*side,130,418,238).has_point(point): pick = side
		for i in 8:
			if stage>=0 and Rect2(86+i*98,342,80,86).has_point(point): pick = i
		for i in 2:
			if stage>=0 and Rect2(36+i*144,78,132,42).has_point(point):
				standard = i
				pins = []
				stage = mini(stage,1)
		skip = Rect2(229,493,203,42).has_point(point)
		undo = Rect2(36,493,177,42).has_point(point)
		submit = Rect2(580,493,324,42).has_point(point)
	else: return
	if report or mode=="lsa" and lsa.busy: return
	var old_size := pins.size()
	warning = ""
	if stage<0 and pick in [0,1]: end = pick
	if undo and pins:
		pins.pop_back()
		stage = 1
	if skip and stage==1 and pins.size()<8: pins.append(-1)
	if pick>=0 and pins.size()<8 and stage==1 and DRAW_ORDER[pick] not in pins: pins.append(DRAW_ORDER[pick])
	if mode=="lsa" and pins.size()>old_size: lsa.place(self)
	if submit: advance()
	queue_redraw()
