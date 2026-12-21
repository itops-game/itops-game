extends SubViewport
## One interactive image per machine, shared by HDMI, VGA and the selected KVM.
const Hardware := preload("res://scripts/hardware.gd")
const Post := preload("res://scripts/post_codes.gd")
const NOTES := Rect2(36,159,230,62)
const INFO := Rect2(36,231,230,62)
const EDIT := Rect2(314,167,900,362)
var editor := TextEdit.new()
var background := Control.new()
var pointer := Polygon2D.new()
var server: bool
var details := false
var bold := FontVariation.new()
var host: Node
var pressed := false

func _ready() -> void:
	host = get_parent()
	server = host.case_id in Hardware.CASES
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
	add_child(editor)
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
	if keyboard and not details:
		if not editor.has_focus():
			editor.grab_focus()
	elif editor.has_focus():
		editor.release_focus()

func focus(active: bool) -> void:
	if not active:
		set_devices(false,false)
	background.queue_redraw()
	render_target_update_mode = UPDATE_ALWAYS if active else UPDATE_ONCE

func _page(info: bool) -> void:
	details = info
	editor.visible = not details
	background.queue_redraw()

func _mouse(event: InputEventMouseButton) -> void:
	if event.button_index==MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		pointer.color = Color("61f5d2") if pressed else Color.WHITE
		if pressed and (NOTES.has_point(pointer.position) or INFO.has_point(pointer.position)):
			_page(INFO.has_point(pointer.position))
			return
	if details:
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
		if not details:
			push_input(motion,true)
	elif mouse and event is InputEventMouseButton:
		_mouse(event)
	elif keyboard and event is InputEventKey and event.pressed:
		if event.keycode==KEY_TAB:
			if not event.echo:
				_page(not details)
		elif not details:
			push_input(event.duplicate(),true)
	set_devices(mouse,keyboard)

func _text(x: int,y: int,s: String,px: int,c: Color,heavy := false) -> void:
	background.draw_string(bold if heavy else ThemeDB.fallback_font,Vector2(x,y),s,HORIZONTAL_ALIGNMENT_LEFT,-1,px,c)

func _box(x: int,y: int,w: int,h: int,c: Color) -> void:
	background.draw_rect(Rect2(x,y,w,h),c)

func _paint() -> void:
	var mint := Color("58ead0") if server else Color("76d6ff")
	var ink := Color("e1edf9") if server else Color("152f4a")
	var muted := Color("95afc7") if server else Color("516b83")
	var rule := Color("294056") if server else Color("d7e3ed")
	_box(0,0,1280,720,Color("061422") if server else Color("0d3356"))
	for i in 12:
		background.draw_arc(Vector2(1110,849),205+i*33,PI,TAU,64,Color("429dce2a"),2,true)
	_box(0,0,1280,72,Color("091a2b"))
	for i in 3:
		_box(42+i*11,35-i*7,7,10+i*7,mint)
	_text(92,47,"IT OPS",26,Color.WHITE,true)
	_text(296,46,Hardware.label_of(host.case_id),24,Color("d9e8f7"),true)
	_text(998,45,"SERWER" if server else "STACJA ROBOCZA",19,mint,true)
	_text(42,133,"OBSZAR ROBOCZY",17,mint,true)
	for i in 2:
		var r := INFO if i==1 else NOTES
		var active := details==(i==1)
		if active:
			background.draw_rect(r,Color("19526a") if server else Color("19588b"))
			_box(36,int(r.position.y),5,62,mint)
		var y := int(r.position.y)+21
		background.draw_rect(Rect2(57,y,21,21),mint,false,2)
		for j in 2:
			_box(62,y+6+j*7,11 if i==0 else 4,2,mint)
		_text(96,y+18,"Sprzęt" if i else "Notatnik",23,Color.WHITE,active)
	_text(44,562,"Tab   /   Zmień widok",18,Color("b1cce0"))
	_box(295,107,954,496,Color("00000033"))
	_box(290,101,954,496,Color("0e2235") if server else Color("f9fcff"))
	_text(314,140,"Informacje o sprzęcie" if details else "Notatnik",25,ink,true)
	_text(952,138,Post.model(host._slots.motherboard.comp),19,muted)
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
	else:
		_text(314,578,"Wiersz %d     Kolumna %d" % [editor.get_caret_line()+1,editor.get_caret_column()+1],18,muted)
		_text(1013,578,"Znaki    %d" % editor.text.length(),18,muted)
