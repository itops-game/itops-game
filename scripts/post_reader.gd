extends Control
signal closed
const Post := preload("res://scripts/post_codes.gd")
const Audio := preload("res://scripts/machine_audio.gd")
const INK := Color("123543")
const MUTED := Color("536365")
const TEAL := Color("00675f")
const ORANGE := Color("d45327")
const PAPER := Color("fcf6e8")
const RULE := Color("d6cfbc")
const DESIGN := Vector2(1180,664)
const EXIT := Rect2(1030,14,119,38)
var page := 0
var row := 0
var hover := -1
var speaker := AudioStreamPlayer.new()
var bold := FontVariation.new()

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.7
	add_child(speaker)
	speaker.volume_db = -12
	speaker.finished.connect(queue_redraw)

func _scale_factor() -> float:
	return minf(size.x/DESIGN.x,size.y/DESIGN.y)

func _entry(i: int) -> Rect2:
	return Rect2(77,212+i*58,470,52)

func _code(i: int) -> Rect2:
	return Rect2(632,189+i*58,471,55)

func _turn(i: int) -> void:
	speaker.stop()
	page = posmod(i,Post.PROFILES.size())
	row = 0
	queue_redraw()

func _play(i: int) -> void:
	row = posmod(i,Post.LABELS.size())
	speaker.stream = Audio._signal_clip(Post.PROFILES[page].codes[row])
	speaker.play()
	queue_redraw()

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_ESCAPE, KEY_B: closed.emit()
			KEY_LEFT, KEY_A, KEY_PAGEUP: _turn(page-1)
			KEY_RIGHT, KEY_D, KEY_PAGEDOWN: _turn(page+1)
			KEY_UP: _play(row-1)
			KEY_DOWN: _play(row+1)
			KEY_SPACE, KEY_ENTER: _play(row)
			KEY_1,KEY_2,KEY_3,KEY_4,KEY_5,KEY_6: _play(event.keycode-KEY_1)
	elif event is InputEventMouse:
		var point: Vector2 = (event.position-size/2)/_scale_factor()+DESIGN/2
		hover = -1
		for i in Post.PROFILES.size():
			if _entry(i).has_point(point):
				hover = i
		for i in Post.LABELS.size():
			if _code(i).has_point(point):
				hover = 10+i
		if EXIT.has_point(point):
			hover = 20
		mouse_default_cursor_shape = CURSOR_POINTING_HAND if hover>=0 else CURSOR_ARROW
		queue_redraw()
		if event is InputEventMouseButton and event.pressed:
			match event.button_index:
				MOUSE_BUTTON_WHEEL_UP: _turn(page-1)
				MOUSE_BUTTON_WHEEL_DOWN: _turn(page+1)
				MOUSE_BUTTON_LEFT:
					if hover==20:
						closed.emit()
					elif hover>=10:
						_play(hover-10)
					elif hover>=0:
						_turn(hover)

func _text(x: float, y: float, value: String, height: int, color: Color, strong := false) -> void:
	draw_string(bold if strong else ThemeDB.fallback_font,Vector2(x,y),value,HORIZONTAL_ALIGNMENT_LEFT,-1,height,color)

func _box(x: float,y: float,w: float,h: float,color: Color) -> void:
	draw_rect(Rect2(x,y,w,h),color)

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO,size),Color("06101bce"))
	var factor := _scale_factor()
	draw_set_transform((size-DESIGN*factor)/2,0,Vector2.ONE*factor)
	_text(39,40,"IT OPS    /    BIBLIOTECZKA SERWISOWA",15,Color("d4e5e9"),true)
	draw_rect(EXIT,ORANGE if hover==20 else Color("24414c"))
	_text(1042,39,"Esc   Zamknij",15,Color.WHITE)
	_box(34,79,1124,537,Color("00000055"))
	_box(27,65,1126,539,INK)
	_box(37,71,1106,524,Color("c3b9a0"))
	_box(42,70,1096,519,Color("dfd5be"))
	_box(47,65,543,518,Color("f6efdb"))
	_box(590,65,543,518,PAPER)
	for i in 22:
		_box(589-i,65,2*i+2,518,Color(0.18,0.14,0.04,0.009))
	_box(589,65,2,518,Color("ab9b78"))
	draw_colored_polygon(PackedVector2Array([Vector2(510,65),Vector2(544,65),Vector2(544,131),Vector2(527,118),Vector2(510,131)]),ORANGE)
	_text(79,106,"DIAGNOSTYKA   /   01",14,TEAL,true)
	_text(77,153,"Sygnały POST",37,INK,true)
	_text(79,185,"Wybierz typ sprzętu i model płyty głównej.",17,MUTED)
	for i in Post.PROFILES.size():
		var entry: Dictionary = Post.PROFILES[i]
		var y := _entry(i).position.y
		var active := page==i
		draw_rect(_entry(i),INK if active else (Color("eae1ca") if hover==i else Color.TRANSPARENT))
		if active:
			_box(77,y,5,52,ORANGE)
		_text(92,y+24,entry.type+"   /   "+entry.brand,18,PAPER if active else INK,true)
		var boards: Array = entry.boards
		_text(92,y+44,Post.model(boards[0])+"    ·    "+Post.model(boards[1]),15,Color("c0dedb") if active else MUTED)
		_text(503,y+32,"%02d" % (i+1),17,Color("ffb48a") if active else MUTED,true)
		_box(77,y+54,470,1,RULE)
	var profile: Dictionary = Post.PROFILES[page]
	_text(633,106,"KODY DŹWIĘKOWE    /    %02d" % (page+1),14,TEAL,true)
	_text(631,149,profile.brand+"   /   "+profile.type,29,INK,true)
	if profile.type=="PC OEM":
		var prefix := Post.marks(profile.codes[Post.Result.OK].left(2))
		_text(634,177,"Pierwsze dwa tony ( %s ) oznaczają markę." % prefix,16,MUTED)
	else:
		_text(634,177,"Kliknij wiersz, żeby odsłuchać sygnał.",16,MUTED)
	for i in Post.LABELS.size():
		var y := _code(i).position.y
		var active := row==i and speaker.playing
		if active or hover==10+i:
			draw_rect(_code(i),Color("e6eee5"))
		var tint := TEAL if i==0 else ORANGE
		_text(639,y+32,str(i+1),15,MUTED)
		var x := 661
		for mark in profile.codes[i]:
			var width := 18 if mark=="-" else 6
			_box(x,y+23,width,9,tint)
			x += width+5
		_text(749,y+23,Post.LABELS[i],17,INK,true)
		_text(749,y+44,Post.ACTIONS[i],14,MUTED)
		draw_circle(Vector2(1082,y+31),15,TEAL if active else INK)
		draw_colored_polygon(PackedVector2Array([Vector2(1079,y+25),Vector2(1079,y+37),Vector2(1088,y+31)]),PAPER)
		_box(632,y+56,471,1,RULE)
	_box(635,550,6,9,ORANGE)
	_text(651,560,"krótki",15,MUTED)
	_box(721,550,18,9,ORANGE)
	_text(753,560,"długi",15,MUTED)
	_text(857,560,"Błąd powoduje restart.",15,TEAL,true)
	_text(137,642,"←  →   Zmień płytę          1–6   Odsłuchaj kod          Spacja   Powtórz          B   Schowaj poradnik",17,PAPER)
