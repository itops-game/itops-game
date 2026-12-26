extends SubViewport
## One interactive image per machine, shared by HDMI, VGA and the selected KVM.
const Hardware := preload("res://scripts/hardware.gd")
const Post := preload("res://scripts/post_codes.gd")
const NOTES := Rect2(36,153,239,52)
const INFO := Rect2(36,209,239,52)
const EDIT := Rect2(314,167,900,362)
var editor := TextEdit.new()
var background := Control.new()
var pointer := Polygon2D.new()
const Session := preload("res://scripts/os_session.gd")
var system: Session
var server: bool
var unix: bool
var clock := 0.0
var details := false
var bold := FontVariation.new()
var host: Node
var pressed := false

func _ready() -> void:
	host = get_parent()
	system = Session.new(host)
	server = system.image.get("server",false)
	unix = system.image.get("unix",false)
	size = Vector2i(1280,720)
	disable_3d = true
	handle_input_locally = true
	render_target_update_mode = UPDATE_ONCE
	bold.base_font = ThemeDB.fallback_font
	bold.variation_embolden = 0.8
	background.size = Vector2(size)
	background.draw.connect(_paint)
	add_child(background)
	editor.position = EDIT.position
	editor.size = EDIT.size
	editor.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	editor.placeholder_text = "Zacznij pisać…"
	editor.context_menu_enabled = false
	editor.editable = false
	editor.drag_and_drop_selection_enabled = false
	editor.caret_blink = true
	editor.add_theme_font_size_override("font_size",25)
	editor.add_theme_constant_override("line_spacing",7)
	for key in ["normal","focus","read_only"]:
		editor.add_theme_stylebox_override(key,StyleBoxEmpty.new())
	editor.add_theme_color_override("font_color",Color("d8e9f8") if server else Color("193452"))
	editor.add_theme_color_override("font_readonly_color",Color("d8e9f8") if server else Color("193452"))
	editor.add_theme_color_override("font_placeholder_color",Color("8ca3b8") if server else Color("61788c"))
	editor.add_theme_color_override("caret_color",Color("52e1bf") if server else Color("0169bc"))
	editor.add_theme_color_override("selection_color",Color("205a92") if server else Color("add9ff"))
	editor.caret_changed.connect(background.queue_redraw)
	editor.text_changed.connect(background.queue_redraw)
	if system.mode=="system":
		editor.text = system.disk.note
		editor.text_changed.connect(func():system.disk.note = editor.text)
	add_child(editor)
	_sync_view()
	pointer.polygon = PackedVector2Array([Vector2.ZERO,Vector2(1,28),Vector2(8,21),Vector2(15,34),Vector2(21,31),Vector2(14,18),Vector2(25,18)])
	var border := Line2D.new()
	border.points = pointer.polygon
	border.closed = true
	border.width = 3
	border.default_color = Color("101e32")
	border.joint_mode = Line2D.LINE_JOINT_ROUND
	border.antialiased = true
	pointer.add_child(border)
	pointer.position = Vector2(561,329)
	pointer.hide()
	add_child(pointer)

func set_devices(mouse: bool, keyboard: bool) -> void:
	if not mouse and pressed:
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		_mouse(release)
	pointer.visible = mouse
	if editor.editable!=keyboard:
		editor.editable = keyboard
	if keyboard and editor.visible:
		if not editor.has_focus():
			editor.grab_focus()
	elif editor.has_focus():
		editor.release_focus()

func focus(active: bool) -> void:
	if not active:
		set_devices(false,false)
	background.queue_redraw()
	render_target_update_mode = UPDATE_ALWAYS if active else UPDATE_ONCE

func _process(delta: float) -> void:
	clock += delta
	if clock < (0.08 if system.job else 0.35):
		return
	if system.tick(clock):
		_sync_view()
	clock = 0.0

func _sync_view() -> void:
	details = system.mode=="system" and system.page==1
	editor.visible = system.mode=="system" and system.page==0
	background.queue_redraw()
	if render_target_update_mode!=UPDATE_ALWAYS:
		render_target_update_mode = UPDATE_ONCE

func _page(info: bool) -> void:
	system.change_page(1 if info else 0)
	_sync_view()

func _nav_rect(i: int) -> Rect2:
	return Rect2(NOTES.position+Vector2(0,i*56),NOTES.size)

func _row_rect(i: int) -> Rect2:
	var offset := 4 if system.job or system.confirm else 0
	return Rect2(308,166+(offset+i)*62,918,55)

func _select() -> bool:
	if system.mode=="system" and not system.confirm and not system.job:
		for i in system.navigation().size():
			if _nav_rect(i).has_point(pointer.position):
				system.change_page(i)
				_sync_view()
				return true
	for i in system.rows.size():
		if _row_rect(i).has_point(pointer.position):
			system.activate(i)
			_sync_view()
			return true
	return false

func _mouse(event: InputEventMouseButton) -> void:
	if event.button_index==MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		pointer.color = Color("61f5d2") if pressed else Color.WHITE
		if pressed and _select():
			return
	if not editor.visible:
		return
	var click := event.duplicate() as InputEventMouseButton
	click.position = pointer.position
	click.global_position = pointer.position
	push_input(click,true)

func send(event: InputEvent, mouse: bool, keyboard: bool, kvm: bool) -> void:
	set_devices(mouse,keyboard)
	if mouse and event is InputEventMouseMotion:
		var motion := event.duplicate() as InputEventMouseMotion
		pointer.position = (pointer.position+motion.relative).clamp(Vector2.ZERO,Vector2(1279,610 if kvm else 719))
		motion.position = pointer.position
		motion.global_position = pointer.position
		motion.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
		if editor.visible:
			push_input(motion,true)
	elif mouse and event is InputEventMouseButton:
		_mouse(event)
	elif keyboard and event is InputEventKey and event.pressed:
		if event.keycode!=KEY_TAB and editor.visible:
			push_input(event.duplicate(),true)
		else:
			system.key(event)
			_sync_view()
	set_devices(mouse,keyboard)

func _text(x: int,y: int,s: String,px: int,c: Color,heavy := false) -> void:
	background.draw_string(bold if heavy else ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _box(x: int,y: int,w: int,h: int,c: Color) -> void:
	background.draw_rect(Rect2(x,y,w,h),c)

func _fit_text(x: int,y: int,s: String,px: int,c: Color,width: int,heavy := false) -> void:
	var font: Font = bold if heavy else ThemeDB.fallback_font
	while px>14 and font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>width:
		px -= 1
	background.draw_string(font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,width,px,c)

func _paint() -> void:
	var mint := Color("58ead0") if server else Color("83ddff")
	var ink := Color("e1edf9") if server else Color("152f4a")
	var muted := Color("9db6ce") if server else Color("516b83")
	var rule := Color("294056") if server else Color("d7e3ed")
	var base := Color("061422") if server else Color("0d3356")
	var accent := Color("19526a") if server else Color("19588b")
	var paper := Color("0e2235") if server else Color("f9fcff")
	if unix:
		mint = Color("ffc477")
		base = Color("201a2a") if server else Color("46223c")
		accent = Color("78405b")
		paper = Color("241f33") if server else Color("fff9f5")
		rule = Color("4d4156") if server else Color("e5dbe2")
	_box(0,0,1280,720,base)
	for i in 12:
		background.draw_arc(Vector2(1110,849),205+i*33,PI,TAU,64,Color("d6818f25") if unix else Color("429dce2a"),2,true)
	_box(0,0,1280,72,Color("170f1d") if unix else Color("091a2b"))
	if unix:
		for i in 3:
			background.draw_arc(Vector2(58,36),16,i*TAU/3,i*TAU/3+1.77,16,mint,5,true)
	else:
		for i in 4:
			_box(42+(i%2)*18,21+int(i/2.0)*18,14,14,mint)
	_text(96,47,system.image.get("name","UEFI"),26,Color.WHITE,true)
	_fit_text(505,46,Hardware.label_of(host.case_id),24,Color("d9e8f7"),428,true)
	var desktop := system.mode=="system"
	_text(960,45,system.config.get("host","ROZRUCH"),19,mint,true)
	if desktop:
		_text(42,128,("Usługi systemu" if server else "Aplikacje") if unix else ("Menedżer serwera" if server else "Menu Start"),20,mint,true)
		var tabs := system.navigation()
		for i in tabs.size():
			var r := _nav_rect(i)
			var active := system.page==i
			if active:
				background.draw_rect(r,accent)
				_box(36,int(r.position.y),5,52,mint)
			var y := int(r.position.y)+15
			_icon(i,Vector2(65,y+10),mint)
			_text(92,y+18,tabs[i],21,Color.WHITE,active)
	else:
		_text(42,137,"ROZRUCH",18,mint,true)
		_text(42,198,"USB   /   UEFI" if system.mode=="install" else "Brak systemu",24,Color.WHITE,true)
		for j in 3:
			_box(42+j*66,230,59,5,mint if j==0 or (system.confirm and j==1) or system.job else accent)
		_text(42,285,"POST ukończony",18,mint)
		_text(42,318,"Dyski   •   %d" % Session.Media.disks(host).size(),18,Color.WHITE)
	_box(295,107,954,496,Color("00000033"))
	_box(290,101,954,496,paper)
	_fit_text(314,140,system.heading,25,ink,645,true)
	_fit_text(980,138,system.status,19,muted,246)
	_box(290,153,954,2,rule)
	_box(290,544,954,2,rule)
	if details:
		var data := [
			["Płyta główna",Post.model(host._slots.motherboard.comp)],
			["Procesor",Hardware.label_of(host._slots.cpu.comp)],
			["Pamięć RAM","%d GB   /   DDR%d" % [host.installed_total("gb","ram"),host._board().ddr]],
			["Grafika","%d GB VRAM" % host.installed_total("gb","gpu") if host.installed_total("gb","gpu") else "Wbudowana"],
			["Dyski",str(host._slots.keys().filter(func(id):return Post.is_disk(host,id)).size())],
			["Aktywne łącza LAN",str(host.get_meta("links",{}).size())]
		]
		for i in data.size():
			_text(315,201+58*i,data[i][0],21,muted)
			_text(620,201+58*i,data[i][1],21,ink,true)
		_text(314,578,"POST   /   OK",18,muted,true)
	elif editor.visible:
		_text(314,578,"Wiersz %d     Kolumna %d" % [editor.get_caret_line()+1,editor.get_caret_column()+1],18,muted)
		_text(1013,578,"Znaki    %d" % editor.text.length(),18,muted)
	else:
		_controls(ink,muted,rule,accent)
		_fit_text(314,578,system.hint(),19,muted,900)
	if desktop and not system.job and not system.confirm:
		_text(44,637,"Tab  /  Zmień widok",17,Color("d3def2"))
		_text(314,637,system.config.admin+"    •    "+system.config.host,18,mint,true)

func _icon(i: int,p: Vector2,c: Color) -> void:
	if i==2:
		background.draw_arc(p,11,0,TAU,32,c,2,true)
		background.draw_line(p-Vector2(10,0),p+Vector2(10,0),c,2)
		background.draw_line(p-Vector2(0,10),p+Vector2(0,10),c,2)
	elif i==3:
		for j in 3:
			background.draw_arc(p+Vector2(0,10),5+j*6,PI*1.25,PI*1.75,16,c,2,true)
	else:
		background.draw_rect(Rect2(p-Vector2(10,10),Vector2(20,20)),c,false,2)
		for j in 2:
			background.draw_rect(Rect2(p+Vector2(-6,-4+j*7),Vector2(11 if i%2==0 else 5,2)),c)

func _controls(ink: Color,muted: Color,rule: Color,accent: Color) -> void:
	if system.terminal():
		_box(290,155,954,389,Color("14101d") if unix else Color("071829"))
		for i in system.history.size():
			_fit_text(318,187+33*i,system.history[i],21,Color("ecf2f8"),892)
		_fit_text(318,187+33*system.history.size(),system.prompt()+system.command+"▌",21,Color("89f9bc") if unix else Color("7fd9ff"),890,true)
		return
	if system.job or system.confirm:
		var action: Dictionary = system.job if system.job else system.confirm
		if system.job:
			var progress: float = action.elapsed/action.duration
			var stage := "Pobieranie plików"
			if action.kind=="install":
				stage = ["Przygotowywanie partycji","Kopiowanie plików","Konfiguracja usług","Instalacja programu rozruchowego"][mini(3,int(progress*4))]
			if action.kind=="burn":
				stage = "Weryfikacja zapisu" if progress>0.8 else "Tworzenie nośnika UEFI"
			_text(328,249,stage,25,ink,true)
			_text(1102,249,"%d %%" % int(progress*100),24,ink,true)
			_box(328,281,873,14,rule)
			_box(328,281,int(progress*873),14,Color("da7449") if unix else Color("1697c4"))
			_text(328,349,"Po instalacji komputer uruchomi się z dysku." if action.kind=="install" else "Zaczekaj na zakończenie operacji.",20,muted)
		else:
			var label := "Pendrive USB 64 GB" if action.kind=="burn" else Hardware.label_of(host._slots[action.slot].comp)
			_fit_text(328,242,host.target_label(action.slot)+"   /   "+label,25,ink,870,true)
			_text(328,297,"Wszystkie dane na tym nośniku zostaną usunięte.",23,ink)
			_text(328,350,"Nowy obraz    •    "+Session.Media.IMAGES[action.iso].name,21,muted)
	for i in system.rows.size():
		var r := _row_rect(i)
		var y := int(r.position.y)
		var item: Array = system.rows[i]
		var active: bool = i==system.row and item[2]!=""
		if active:
			background.draw_rect(r,rule)
			_box(308,y,5,55,Color("db754a") if unix else Color("178ec2"))
		else:
			_box(316,y+56,902,1,rule)
		_fit_text(328,y+36,item[0],21,ink,510 if item[1]!="" else 870,active)
		if item[2] in Session.Media.IMAGES or item[2] in ["apply","confirm","reboot","install"]:
			_box(949,y+6,258,43,accent)
			_text(968,y+35,item[1],19,Color.WHITE,true)
		else:
			_fit_text(858,y+36,item[1],20,ink if active else muted,350,active)
