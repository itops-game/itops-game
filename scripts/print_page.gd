extends Control
## One layout for the physical A4 sheet and the magnified reading view.
const FONT_SIZE := 38
const MAX_WIDTH := 1450
const ROWS := 40
const INK := Color("172232")
const CHANNELS := {"C":Color("00a2c6"),"M":Color("d61d71"),"Y":Color("f7c918"),"K":INK}

static func print_color(code: String,color: bool) -> String:
	if color or code=="GRAY":
		return code
	return "GRAY" if code=="CMYK" else "K"

static func bar_color(page: Dictionary,i: int) -> Color:
	var color: Color = CHANNELS["CMYK"[i]]
	return Color.from_hsv(0,0,color.get_luminance()) if page.channels=="GRAY" else color

static func ink_for(page: Dictionary) -> Color:
	return CHANNELS.get(page.get("channels","K"),INK)

static func swatches(view: CanvasItem,page: Dictionary) -> void:
	if page.get("channels","K") in ["CMYK","GRAY"]:
		for i in 4:
			view.draw_rect(Rect2(i*374,2160,350,48),bar_color(page,i))
var tray: Node
var player: Node
var hud: CanvasLayer
var selected := 0
var flipped := false
var zoom := 2.0
var scroll := 0.0

static func paginate(content: String) -> Array:
	var font := ThemeDB.fallback_font
	var lines := PackedStringArray()
	var pages := []
	var widths := {}
	for paragraph in content.replace("\r\n","\n").replace("\r","\n").replace("\t","    ").split("\n"):
		var line := ""
		var width := 0.0
		for c in paragraph:
			if not widths.has(c):
				widths[c] = font.get_string_size(c,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE).x
			if width+widths[c]>MAX_WIDTH:
				lines.append(line)
				width = 0.0
				line = ""
			width += widths[c]
			line += c
		lines.append(line)
	for offset in range(0,lines.size(),ROWS):
		pages.append("\n".join(lines.slice(offset,offset+ROWS)))
	return pages

static func paper(page: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "A4"
	var surface := MeshInstance3D.new()
	var sheet := BoxMesh.new()
	sheet.size = Vector3(0.210,0.00055,0.297)
	surface.mesh = sheet
	var white := StandardMaterial3D.new()
	white.albedo_color = Color("faf9f2")
	white.roughness = 0.97
	surface.material_override = white
	root.add_child(surface)
	_imprint(root,page)
	if page.has("reverse_side"):
		var back := Node3D.new()
		back.name = "Back"
		back.rotation.z = PI
		root.add_child(back)
		_imprint(back,page.reverse_side)
	return root

static func _imprint(root: Node3D,page: Dictionary) -> void:
	var printout := Label3D.new()
	printout.name = "Text"
	printout.font = ThemeDB.fallback_font
	printout.font_size = FONT_SIZE
	printout.pixel_size = 0.00012
	printout.outline_size = 0
	printout.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	printout.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	printout.modulate = ink_for(page)
	printout.text = page.text
	printout.position = Vector3(-0.09,0.00065,-0.133)
	printout.rotation.x = -PI/2
	printout.double_sided = false
	root.add_child(printout)
	if page.get("channels","K") in ["CMYK","GRAY"]:
		for i in 4:
			var bar := MeshInstance3D.new()
			var shape := BoxMesh.new()
			shape.size = Vector3(0.042,0.0002,0.0058)
			bar.mesh = shape
			var mat := StandardMaterial3D.new()
			mat.albedo_color = bar_color(page,i)
			bar.material_override = mat
			bar.position = Vector3(-0.069+i*0.04488,0.00058,0.129)
			root.add_child(bar)

func begin(printer: Node, user: Node) -> void:
	tray = printer
	player = user
	selected = tray.output.size()-1
	player.input_locked = true
	player.velocity = Vector3.ZERO
	hud = player.field.game.hud_hint.get_parent().get_parent()
	hud.hide()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _draw() -> void:
	if not is_instance_valid(tray) or selected>=tray.output.size():
		return
	zoom = minf(zoom,maxf(1.0,size.x*1.40/maxf(1.0,size.y-104)))
	var sheet: Dictionary = tray.output[selected]
	var page: Dictionary = sheet.reverse_side if flipped else sheet
	var font := ThemeDB.fallback_font
	draw_rect(Rect2(Vector2.ZERO,size),Color("0a1422e8"))
	var h := (size.y-104)*zoom
	var w := h*210/297
	var x := (size.x-w)*0.5
	scroll = clampf(scroll,0,maxf(0,h-size.y+104))
	var y := 52-scroll
	draw_rect(Rect2(x+5,y+5,w,h),Color("101621"))
	draw_rect(Rect2(x,y,w,h),Color("faf9f2"))
	var k := w/1750
	draw_set_transform(Vector2(x+125*k,y+128*k),0,Vector2(k,k))
	var row := 0
	for line in page.text.split("\n"):
		draw_string(font,Vector2(0,38+row*54),line,HORIZONTAL_ALIGNMENT_LEFT,-1,FONT_SIZE,ink_for(page))
		row += 1
	swatches(self,page)
	draw_set_transform(Vector2.ZERO)
	for pos in [0,size.y-45]:
		draw_rect(Rect2(0,pos,size.x,45),Color("132133"))
	var title := "%s    /    %s    •    strona %d z %d" % [tray.device_type,page.title,page.number,page.pages]
	if sheet.has("reverse_side"):
		title += "    /    Tył" if flipped else "    /    Przód"
	draw_string(font,Vector2(24,30),title,HORIZONTAL_ALIGNMENT_LEFT,size.x-220,18,Color.WHITE)
	draw_string(font,Vector2(size.x-188,30),"Taca    %d / %d" % [selected+1,tray.output.size()],HORIZONTAL_ALIGNMENT_RIGHT,160,17,Color("79dddc"))
	var flip_hint := "F   Odwróć     " if sheet.has("reverse_side") else ""
	draw_string(font,Vector2(0,size.y-17),"← →   Kartki     "+flip_hint+"+ / −   Zoom     Kółko   Przewiń     G   Weź     R   Usuń     Esc   Wróć",HORIZONTAL_ALIGNMENT_CENTER,size.x,mini(17,int(size.x/53)),Color.WHITE)

func close() -> void:
	hide()
	set_process_input(false)
	hud.show()
	player.input_locked = false
	player._interact_held = true
	player._remove_held = true
	tray.reader = null
	get_parent().queue_free()

func _input(event: InputEvent) -> void:
	get_viewport().set_input_as_handled()
	if event is InputEventMouseButton and event.pressed:
		if event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
			scroll += -76 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 76
	if event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_ESCAPE,KEY_E:
				if not event.echo:
					close()
					return
			KEY_LEFT,KEY_PAGEUP,KEY_RIGHT,KEY_PAGEDOWN:
				flipped = false
				selected = posmod(selected+(-1 if event.keycode in [KEY_LEFT,KEY_PAGEUP] else 1),tray.output.size())
				scroll = 0
			KEY_UP,KEY_DOWN:
				scroll += -76 if event.keycode==KEY_UP else 76
			KEY_PLUS,KEY_EQUAL,KEY_KP_ADD:
				zoom = minf(zoom+0.25,minf(2.5,size.x*1.40/(size.y-104)))
			KEY_MINUS,KEY_KP_SUBTRACT:
				zoom = maxf(zoom-0.25,1.0)
			KEY_F:
				if not event.echo and tray.output[selected].has("reverse_side"):
					flipped = not flipped
					scroll = 0
			KEY_G:
				if not event.echo and tray.take_sheet(selected,player.field.game):
					close()
					return
			KEY_R:
				if not event.echo:
					tray.remove_sheet(selected)
					if not tray.output:
						close()
						return
					flipped = false
					selected = mini(selected,tray.output.size()-1)
					scroll = 0
	queue_redraw()
