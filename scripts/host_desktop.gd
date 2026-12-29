extends SubViewport
## One interactive image per machine, shared by HDMI, VGA and the selected KVM.
const DomainScripts := preload("res://scripts/domain_scripts.gd")
const Shell := preload("res://scripts/desktop_shell.gd")
var shell: Shell
const Console := preload("res://scripts/linux_tty.gd")
var tty: Console
var text_mode := false
var enterprise := preload("res://scripts/domain_workspace.gd").new()
const Login := preload("res://scripts/access_screen.gd")
var auth: Login
var read_only := false
var keyboard_ready := false
var editor_drag := false
var note := {}
var note_snapshot := ""
var editor := TextEdit.new()
var background := Control.new()
var pointer := Polygon2D.new()
const Session := preload("res://scripts/os_session.gd")
var system: Session
var server: bool
var unix: bool
var clock := 0.0
var bold := FontVariation.new()
var host: Node
var pressed := false
var controller_id := 0
var privacy: SubViewport

func local_texture() -> Texture2D:
	if not controller_id:
		return get_texture()
	if not privacy:
		privacy = SubViewport.new()
		privacy.size = Vector2i(1280,720)
		privacy.disable_3d = true
		add_child(privacy)
		var cover := ColorRect.new()
		cover.size = Vector2(1280,720)
		cover.color = Color("102b51")
		privacy.add_child(cover)
		var caption := Label.new()
		caption.text = "Trwa sesja pulpitu zdalnego"
		caption.add_theme_font_size_override("font_size",32)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.size = cover.size
		privacy.add_child(caption)
	return privacy.get_texture()

func outgoing() -> bool:
	return shell and shell.client() and shell.client().links.has("remote")

func client_active() -> bool:
	return outgoing() and not auth.visible and not shell.menu and shell.current==shell.client().id and not shell.network.visible and not shell.printing.visible and not shell.permissions.visible and not shell.sharing.visible and not shell.context.has_area()

func _ready() -> void:
	host = get_parent()
	DomainScripts.start(host)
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
	editor.hide()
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
	style_editor(system.config.get("dark",server or unix))
	add_child(editor)
	if system.mode=="system":
		editor.text_changed.connect(_save_note)
		editor.caret_changed.connect(_note_changed)
		editor.text_changed.connect(_note_changed)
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
	if system.mode=="system":
		text_mode = server and unix and "lunaris-desktop" not in system.disk.lunaris.installed
		auth = Login.new()
		add_child(auth)
		auth.setup(self)

func start_session(login: String) -> void:
	var disk := system.disk
	Session.Media.Accounts.switch_profile(disk,login)
	Session.Domain.apply(host)
	enterprise.begin(system)
	Session.Media.log_event(disk,"Zalogowano • "+login)
	system = Session.new(host,0)
	if text_mode:
		system.change_page(system.navigation().find("Terminal"))
		tty = Console.new()
		add_child(tty)
		tty.start(self,system)
		pointer.hide()
		return
	style_editor(system.config.get("dark",server or unix))
	var docs := Session.Files.named(disk.root,"Dokumenty")
	set_note(Session.Files.named(docs,"Notatki.txt"))
	shell = Shell.new()
	shell.setup(self)
	DomainScripts.run(host,"logon")
	shell.files_changed()
	pointer.move_to_front()
	_sync_view()

func sign_out() -> void:
	var disk := system.disk
	Session.Media.log_event(disk,"Wylogowano • "+disk.config.admin)
	DomainScripts.run(host,"logoff")
	enterprise.finish(system)
	Session.Domain.apply(host,false)
	pressed = false
	editor_drag = false
	editor.hide()
	if editor.get_parent()!=self:
		editor.reparent(self,false)
	set_note({})
	for node in [tty] if tty else [shell.desktop,shell.layer,shell]:
		node.hide()
		node.queue_free()
	shell = null
	tty = null
	text_mode = server and unix and "lunaris-desktop" not in disk.lunaris.installed
	system = Session.new(host,0)
	pointer.scale = Vector2.ONE
	auth.login()
	_sync_view()

func lock_screen() -> void:
	if shell:
		shell.menu = false
		shell.drag = ""
		auth.login(true)

func authorize(reason: String,run: Callable) -> void:
	if auth and (shell or tty):
		auth.request(reason,run)

func set_note(file: Dictionary) -> void:
	if file and not Session.Files.readable(Session.Files.locate(host,file)):
		file = {}
	note = file
	read_only = not file.is_empty() and not Session.Files.writable(Session.Files.locate(host,file))
	note_snapshot = note.get("text","")
	editor.text = note_snapshot
	editor.clear_undo_history()

func sync_note() -> void:
	if not shell or not note:
		return
	var info := Session.Files.locate(host,note)
	if not Session.Files.readable(info):
		set_note({})
	elif note.text!=note_snapshot and editor.text==note_snapshot:
		set_note(note)
	else:
		var locked := not Session.Files.writable(info)
		if read_only!=locked:
			read_only = locked
			update_focus()

func _save_note() -> void:
	if not shell or read_only:
		return
	if not note and editor.text!="":
		var docs := Session.Files.named(system.disk.root,"Dokumenty")
		if docs.get("kind")!="folder":
			docs = system.disk.root
		var file := Session.Files.text_file(Session.Files.unique(docs,"Notatki.txt"))
		if Session.Files.put(host,docs,file)!="":
			return
		note = file
		shell.files_changed()
	var info := Session.Files.locate(host,note)
	if note and (not Session.Files.writable(info) or note.text!=note_snapshot):
		set_note(note)
		shell.permissions.alert("Plik zmienił się lub utracono dostęp. Odświeżono widok.")
		return
	if note and Session.Files.writable(info):
		if info.media.has("gb") and editor.text.to_utf8_buffer().size()>Session.Files.available_bytes(info.media)+Session.Files.byte_size(note):
			editor.text = note.text
			shell.permissions.alert("Brak miejsca na partycji. Zachowano poprzednią treść.")
			return
		note.text = editor.text
		note_snapshot = note.text

func style_editor(dark: bool) -> void:
	editor.add_theme_color_override("font_color",Color("d8e9f8") if dark else Color("193452"))
	editor.add_theme_color_override("font_readonly_color",Color("d8e9f8") if dark else Color("193452"))
	editor.add_theme_color_override("font_placeholder_color",Color("8ca3b8") if dark else Color("61788c"))
	editor.add_theme_color_override("caret_color",Color("52e1bf") if dark else Color("0169bc"))
	editor.add_theme_color_override("selection_color",Color("205a92") if dark else Color("add9ff"))

func _note_changed() -> void:
	if shell and shell.windows.has(0):
		shell.windows[0].queue_redraw()

func set_devices(mouse: bool, keyboard: bool) -> void:
	if not mouse and pressed:
		var release := InputEventMouseButton.new()
		release.button_index = MOUSE_BUTTON_LEFT
		_mouse(release)
	pointer.visible = mouse and not text_mode
	keyboard_ready = keyboard
	update_focus()

func update_focus() -> void:
	var keyboard := keyboard_ready and shell!=null and shell.current==0 and not shell.menu and not shell.network.visible and not shell.permissions.visible and not shell.sharing.visible and not shell.printing.visible and not read_only and not auth.visible
	if editor.editable!=keyboard:
		editor.editable = keyboard
	if keyboard and editor.is_visible_in_tree():
		if not editor.has_focus():
			editor.grab_focus()
	elif editor.has_focus():
		editor.release_focus()

func focus(active: bool) -> void:
	if controller_id and not active:
		return
	if not active:
		set_devices(false,false)
		if shell:
			shell.hover = ""
			shell.desktop.queue_redraw()
			shell.queue_redraw()
			if shell.current!=-1:
				shell.windows[shell.current].queue_redraw()
	background.queue_redraw()
	render_target_update_mode = UPDATE_ALWAYS if active else UPDATE_ONCE

func _process(delta: float) -> void:
	clock += delta
	if tty: return
	if shell:
		if system.disk.config.directory and Session.Media.Accounts.current(system.disk).get("retired",false):
			sign_out()
			return
		if clock>=0.1:
			shell.tick(clock)
			clock = 0.0
	elif clock>=(0.08 if system.job else 0.35):
		if system.tick(clock):
			_sync_view()
		clock = 0.0

func _sync_view() -> void:
	if shell:
		shell.tick(0.0)
		shell.redraw()
	else:
		background.queue_redraw()
		if render_target_update_mode!=UPDATE_ALWAYS:
			render_target_update_mode = UPDATE_ONCE

func _row_rect(i: int) -> Rect2:
	var offset := 4 if system.job or system.confirm else 0
	return Rect2(308,166+(offset+i)*62,918,55)

func _mouse(event: InputEventMouseButton) -> void:
	if shell and event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:
		if shell.permissions.visible or shell.sharing.visible or shell.printing.visible:
			return
		if shell.network.visible:
			shell.network.scroll(-1 if event.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
			return
		var target := shell._pointed(pointer.position)
		if not shell.menu and target.begins_with("window"):
			var window: Control = shell.windows[target.to_int()]
			if window.has_method("scroll"):
				var step: int = shell.home.config.scroll_rows
				if shell.home.config.invert_scroll:
					step *= -1
				window.scroll(-step if event.button_index==MOUSE_BUTTON_WHEEL_UP else step)
				return
	if event.button_index==MOUSE_BUTTON_RIGHT and shell:
		if event.pressed:
			shell.right_click(pointer.position)
		return
	if event.button_index==MOUSE_BUTTON_LEFT:
		pressed = event.pressed
		pointer.color = Color("61f5d2") if pressed else Color.WHITE
		if not shell:
			if pressed:
				for i in system.rows.size():
					if _row_rect(i).has_point(pointer.position):
						system.activate(i)
						_sync_view()
						break
			return
		if pressed:
			editor_drag = not shell.press(pointer.position,event.ctrl_pressed,event.shift_pressed)
			if not editor_drag:
				return
		else:
			shell.release_pointer(pointer.position)
			if not editor_drag:
				return
			editor_drag = false
	if not shell or shell.current!=0 or shell.menu:
		return
	var click := event.duplicate() as InputEventMouseButton
	click.position = pointer.position
	click.global_position = pointer.position
	push_input(click,true)

func send(event: InputEvent, mouse: bool, keyboard: bool, _kvm: bool,source_id := 0) -> void:
	if controller_id!=source_id:
		return
	set_devices(mouse,keyboard)
	if text_mode:
		if keyboard and event is InputEventKey and event.pressed:
			if auth.visible: auth.input_event(event)
			elif tty: tty.key(event)
		return
	if not (event is InputEventMouseMotion) and client_active() and shell.client().forward(event,mouse,keyboard):
		return
	if mouse and event is InputEventMouseMotion:
		pointer.position = (pointer.position+event.relative*(float(shell.home.config.mouse_speed) if shell else 1.0)).clamp(Vector2.ZERO,Vector2(size)-Vector2.ONE)
		if client_active() and shell.drag=="" and shell.client().forward(event,mouse,keyboard):
			return
		if auth and auth.visible:
			auth.queue_redraw()
		elif shell:
			shell.motion(pointer.position)
			if shell.current!=-1:
				shell.windows[shell.current].queue_redraw()
			if shell.current==0 and not shell.menu and not shell.permissions.visible and not shell.sharing.visible and not shell.printing.visible and not shell.network.visible and shell.drag=="":
				var motion := event.duplicate() as InputEventMouseMotion
				motion.position = pointer.position
				motion.global_position = pointer.position
				motion.button_mask = MOUSE_BUTTON_MASK_LEFT if editor_drag else 0
				push_input(motion,true)
	elif auth and auth.visible:
		if (mouse and event is InputEventMouseButton) or (keyboard and event is InputEventKey):
			auth.input_event(event)
	elif mouse and event is InputEventMouseButton:
		_mouse(event)
	elif keyboard and event is InputEventKey and event.pressed:
		if shell and event.ctrl_pressed and event.shift_pressed and event.keycode==KEY_L:
			lock_screen()
		elif shell:
			shell.key(event)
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
	if system.mode=="system":
		return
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
	_fit_text(505,46,Session.Hardware.label_of(host.case_id),24,Color("d9e8f7"),428,true)
	_text(960,45,"ROZRUCH",19,mint,true)
	_text(42,137,"ROZRUCH",18,mint,true)
	_text(42,198,"USB   /   UEFI" if system.mode=="install" else "Brak systemu",24,Color.WHITE,true)
	for j in 3:
		_box(42+j*66,230,59,5,mint if j==0 or (system.confirm and j==1) or system.job else accent)
	_text(42,285,"POST ukończony",18,mint)
	_text(42,318,"Dyski   •   %d" % Session.Media.disks(host).size(),18,Color.WHITE)
	if system.mode=="install" and system.plan.capacity>0:
		var plan = system.plan
		_text(42,385,"GPT   /   %d GB" % plan.capacity,19,mint,true)
		_text(42,418,"EFI    •    1 GB",17,Color.WHITE)
		var parts: Array = plan.sizes if plan.sizes else [plan.capacity-1]
		var x := 42
		for i in parts.size():
			var color := mint if i==plan.system else Color("98c4ff")
			var length := roundi(200.0*parts[i]/plan.capacity)
			_box(x,440,maxi(1,length-2),9,color)
			x += length
			_text(42,485+30*i,"P%d   %s   %d GB" % [i+1,"System" if i==plan.system else "Dane",parts[i]],17,color)
	_box(295,107,954,496,Color("00000033"))
	_box(290,101,954,496,paper)
	_fit_text(314,140,system.heading,25,ink,645,true)
	_fit_text(980,138,system.status,19,muted,246)
	_box(290,153,954,2,rule)
	_box(290,544,954,2,rule)
	_controls(ink,muted,rule,accent)
	_fit_text(314,578,system.hint(),19,muted,900)

func _controls(ink: Color,muted: Color,rule: Color,accent: Color) -> void:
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
			var label := "Pendrive USB 64 GB" if action.kind=="burn" else Session.Hardware.label_of(host._slots[action.slot].comp)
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
		if item[2] in Session.Media.IMAGES or item[2] in ["apply","confirm","reboot","install","parts_ok","password_ok","system_part"]:
			_box(949,y+6,258,43,accent)
			_text(968,y+35,item[1],19,Color.WHITE,true)
		else:
			_fit_text(858,y+36,item[1],20,ink if active else muted,350,active)

func _exit_tree() -> void:
	enterprise.detach()
