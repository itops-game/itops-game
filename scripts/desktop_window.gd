extends "res://scripts/desktop_art.gd"
## One application instance. Position, focus, form edits and jobs survive minimizing.
const Session := preload("res://scripts/os_session.gd")
const Wallpapers := preload("res://scripts/desktop_wallpaper.gd")
var shell: Control
var session: Session
var id: int
var app: String
var minimum := Vector2(796,514)
var maximized := false
var previous: Rect2
var choice := 0

func setup(manager: Control,index: int,client: Session) -> void:
	shell = manager
	id = index
	session = client
	app = shell.apps[id]
	configure(shell.ui)
	if id==0:
		minimum = Vector2(434,260)
		size = Vector2(758,443)
	elif session.terminal():
		minimum = Vector2(600,442)
		size = Vector2(886,476)
	else:
		size = Vector2(906,556)
	position = (shell.work.get_center()-size/2+Vector2((id%3-1)*48,(id%4-1)*18)).round()
	position = position.clamp(shell.work.position,shell.work.end-size)

func place_editor() -> void:
	if id==0:
		ui.editor.position = Vector2(21,65)
		ui.editor.size = size-Vector2(42,120)

func button(index: int) -> Rect2:
	return Rect2(size.x-136+index*44,4,42,38)

func toggle_max() -> void:
	if maximized:
		position = previous.position
		size = previous.size
	else:
		previous = get_rect()
		position = shell.work.position
		size = shell.work.size
	maximized = not maximized
	place_editor()
	queue_redraw()

func _chrome() -> void:
	var active: bool = shell.current==id and not shell.menu
	var top := panel if not active else (Color("34364a") if dark else Color("e6effc"))
	box(Rect2(Vector2.ZERO,size),paper,0 if maximized else 12,rule,0 if maximized else (16 if active else 8))
	box(Rect2(1,1,size.x-2,45),top,10 if not maximized else 0)
	box(Rect2(1,31,size.x-2,16),top)
	icon(app,Vector2(27,24),25)
	var name_text: String = shell.title(id)
	if id==0:
		name_text = ui.note.get("name","Bez tytułu")+"   —   Notatnik"
	elif session.terminal():
		name_text += "    /    "+session.config.admin+"@"+session.config.host
	label(51,31,name_text,18,ink if active else muted,size.x-211,true)
	for i in 3:
		var b := button(i)
		var p := b.get_center()
		var color := ink
		if active and b.has_point(ui.pointer.position-position) and ui.pointer.visible:
			box(b,Color("d74447") if i==2 else rule,6)
			if i==2:
				color = Color.WHITE
		if i==0:
			line(p+Vector2(-7,4),p+Vector2(7,4),color,1.8)
		if i==1:
			if maximized:
				draw_rect(Rect2(p-Vector2(3,8),Vector2(11,11)),color,false,1.5)
				box(Rect2(p-Vector2(7,4),Vector2(11,11)),top)
			draw_rect(Rect2(p-Vector2(7,4) if maximized else p-Vector2(6,6),Vector2(11,11) if maximized else Vector2(12,12)),color,false,1.6)
		if i==2:
			line(p-Vector2(6,6),p+Vector2(6,6),color,1.8)
			line(p-Vector2(6,-6),p+Vector2(6,-6),color,1.8)
	line(Vector2(1,47),Vector2(size.x-1,47),rule,1)

func _footer(text: String) -> void:
	box(Rect2(1,size.y-41,size.x-2,40),panel,9)
	box(Rect2(1,size.y-42,size.x-2,13),panel)
	line(Vector2(1,size.y-42),Vector2(size.x-1,size.y-42),rule,1)
	label(19,size.y-15,text,16,muted,size.x-55)
	if not maximized:
		for i in [8,13]:
			line(size-Vector2(i+6,6),size-Vector2(6,i+6),muted,1.4)

func _draw() -> void:
	_chrome()
	if id==0:
		_footer("Wiersz %d     Kolumna %d       •       %d znaków       •       %s" % [ui.editor.get_caret_line()+1,ui.editor.get_caret_column()+1,ui.editor.text.length(),"Tylko do odczytu" if ui.read_only else "Zapis automatyczny"])
	elif id==1:
		_hardware()
	elif session.terminal():
		_terminal()
	elif session.job or session.confirm:
		_transfer()
	else:
		_rows()

func drive_rect(i: int,count: int) -> Rect2:
	var x := size.x*0.49
	var step := minf(70,(size.y-182)/maxi(1,count))
	return Rect2(x+18,113+i*step,size.x-x-46,step)

func _hardware() -> void:
	var host: Node = ui.host
	var x := size.x*0.49
	var data := [
		["System",session.image.name],
		["Płyta główna",Session.Media.Post.model(host._slots.motherboard.comp)],
		["Procesor",Session.Hardware.label_of(host._slots.cpu.comp)],
		["Pamięć RAM","%d GB  /  DDR%d" % [host.installed_total("gb","ram"),host._board().ddr]],
		["Grafika","%d GB VRAM" % host.installed_total("gb","gpu") if host.installed_total("gb","gpu") else "Wbudowana"],
		["Aktywne łącza LAN",str(host.get_meta("links",{}).size())]
	]
	icon("Sprzęt",Vector2(52,91),45)
	label(91,88,session.config.host,23,ink,x-98,true)
	label(91,111,Session.Hardware.label_of(host.case_id),16,muted,x-98)
	for i in data.size():
		var y := 151+i*(size.y-187)/6
		label(28,y,data[i][0],15,muted,x-40)
		label(28,y+23,data[i][1],18,ink,x-40,true)
	box(Rect2(x+10,65,size.x-x-30,size.y-125),panel,9)
	label(x+30,99,"Dyski i urządzenia",21,ink,320,true)
	var devices := Session.Media.disks(host)+Session.Media.sticks(host)
	devices.append_array(shell.shares.maps)
	for i in devices.size():
		var rect := drive_rect(i,devices.size())
		var step := rect.size.y
		if shell.current==id and rect.has_point(ui.pointer.position-position) and ui.pointer.visible:
			box(rect,paper,6,rule)
		if devices[i] is Dictionary:
			var drive: Dictionary = devices[i]
			var status := "Online" if drive.online else "Offline"
			label(x+30,rect.position.y+minf(20,step*0.83),drive.name+"   "+drive.host+" / "+drive.share+"   •   "+status,mini(17,int(step)-2),tint if drive.online else muted,size.x-x-64,true)
			continue
		var slot: String = devices[i]
		var medium: Dictionary = host.medium(slot)
		var image: String = medium.get("edition","")
		if Session.Files.bootable(medium):
			image = medium.iso
		var name_text := "Pusty" if medium.get("root",{}).get("items",[]).is_empty() else "Dane"
		if image!="":
			name_text = Session.Media.IMAGES[image].name
		var y := rect.position.y+minf(19,step*0.83)
		var text: String = host.target_label(slot)+"    •    "+name_text
		if slot==session.boot.slot:
			text += "   (system)"
		label(x+30,y,text,mini(18,int(step)-2),tint if slot==session.boot.slot else ink,size.x-x-64,true)
		if step>=43:
			var details := Session.Hardware.label_of(host._slots[slot].comp)
			if medium.has("root") and medium.has("gb"):
				details += "   •   wolne "+Session.Files.size_text(maxi(0,Session.Files.available_bytes(medium)))
			label(x+30,y+22,details,16,muted,size.x-x-64)
	_footer(session.message if session.message!="" else "POST OK     •     "+str(devices.size())+" nośników     •     "+session.status+"     •     Kliknij nośnik, aby otworzyć pliki.")

func can_close() -> bool:
	if session.editing_terminal() and session.linux_cli.editor.dirty():
		session.linux_cli.editor.notice = "Niezapisane zmiany • zamknij edytor przez Ctrl+X lub Esc i :q!"
		queue_redraw()
		return false
	return true

func _terminal() -> void:
	if session.editing_terminal():
		session.linux_cli.editor.draw(self)
		return
	box(Rect2(1,48,size.x-2,size.y-90),Color("201328") if unix else Color("012456" if app=="PowerShell" else "0d1421"))
	var step := minf(32,(size.y-105)/11)
	var end := maxi(0,session.history.size()-session.scroll)
	var visible_lines := session.history.slice(maxi(0,end-10),end)
	for i in visible_lines.size():
		label(21,72+i*step,visible_lines[i],18,Color("dce5f7"),size.x-42)
	label(21,72+visible_lines.size()*step,(session.prompt()+session.input_text()+"▌").right(maxi(25,int((size.x-52)/11))),19,Color("8cf0bd") if unix else Color("90cdff"),size.x-42,true)
	_footer(session.hint())

func row_rect(i: int) -> Rect2:
	if session.confirm or session.job:
		return Rect2(size.x-407+i*192,size.y-122,179,52)
	var step := (size.y-166)/float(maxi(6,session.rows.size()))
	return Rect2(19,111+i*step,size.x-38,step-4)

func _switch(center: Vector2,enabled: bool) -> void:
	box(Rect2(center-Vector2(25,13),Vector2(50,26)),accent if enabled else muted,13)
	draw_circle(center+Vector2(12 if enabled else -12,0),9.5,Color.WHITE,true,-1,true)

func _rows() -> void:
	if id==3:
		label(28,89,"Karta sieciowa   /   IPv4",23,ink,310,true)
		label(size.x-416,87,session.status,17,muted,195,true,HORIZONTAL_ALIGNMENT_RIGHT)
		if Session.Media.has_radio(ui.host):
			chip(wifi_rect(),"Wi-Fi   •   "+("Włączone" if session.config.wifi else "Wyłączone"),session.config.wifi)
	elif id!=4:
		label(28,89,{"Role serwera":"Zarządzanie usługami","Dziennik":"Ostatnie zdarzenia"}.get(app,app),23,ink,size.x-300,true)
		label(size.x-246,88,session.status,17,muted,214,true,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in session.rows.size():
		var item: Array = session.rows[i]
		var action: String = item[2]
		var r := row_rect(i)
		var p := r.position
		var y := r.get_center().y
		var selected: bool = (i==session.row or (r.has_point(ui.pointer.position-position) and ui.pointer.visible)) and action!="" and shell.current==id
		if selected:
			box(r,panel,7)
			box(Rect2(p.x,y-13,4,26),tint,2)
		else:
			line(Vector2(28,r.end.y+1),Vector2(size.x-28,r.end.y+1),rule,1)
		var x := 34
		if app=="Dziennik":
			draw_circle(Vector2(42,y),4,tint,true,-1,true)
			x = 60
		label(x,y+7,item[0],19,ink,size.x-x-(45 if item[1]=="" else 367),selected)
		if action in ["apply","reboot"]:
			box(Rect2(size.x-247,y-19,207,38),accent,8)
			label(size.x-247,y+6,item[1],17,Color.WHITE,207,true,HORIZONTAL_ALIGNMENT_CENTER)
		elif action in Session.NAMES:
			var editing := session.editing==action
			box(Rect2(size.x-337,y-19,299,38),paper,6,tint if editing else rule)
			label(size.x-324,y+6,item[1],18,ink,272)
		elif action!="" and session.config.get(action) is bool and action!="dhcp":
			label(size.x-324,y+6,item[1],16,muted,193,false,HORIZONTAL_ALIGNMENT_RIGHT)
			_switch(Vector2(size.x-73,y),session.config[action])
		else:
			label(size.x-354,y+6,item[1]+("   ›" if action!="" else ""),18,tint if action!="" else muted,311,action!="",HORIZONTAL_ALIGNMENT_RIGHT)
	_footer(session.hint())

func _transfer() -> void:
	var data: Dictionary = session.job if session.job else session.confirm
	icon(app,Vector2(68,120),58)
	label(119,114,session.heading,25,ink,size.x-147,true)
	label(119,146,session.status,20,muted,size.x-147)
	if session.job:
		var progress := Session.progress(data)
		var downloading: bool = data.kind in ["download","fetch"]
		if downloading:
			label(44,194,data.route,18,muted,size.x-88)
			label(44,231,data.file.name,19,ink,size.x-365,true)
			label(size.x-320,231,Session.Operations.rate_text(data.rate),21,tint,176,true,HORIZONTAL_ALIGNMENT_RIGHT)
		else:
			label(44,231,"Kopiowanie plików programu" if data.kind=="package" else ("Weryfikacja zapisu" if progress>0.8 else "Tworzenie nośnika UEFI"),21,ink,size.x-208)
		label(size.x-140,231,"%d %%" % int(progress*100),22,tint,96,true,HORIZONTAL_ALIGNMENT_RIGHT)
		box(Rect2(44,253,size.x-88,10),rule,5)
		box(Rect2(44,253,(size.x-88)*progress,10),accent,5)
		if downloading:
			var bytes := Session.Files.size_text(int(data.done))+" z "+Session.Files.size_text(data.bytes)
			label(44,301,bytes+"    •    około %d s" % ceili(data.duration-data.elapsed),18,ink,size.x-88,true)
			var path: String = Session.Files.path(ui.host,data.dest) if data.dest else session.config.download_folder
			label(44,338,"Zapis do   "+path,17,muted,size.x-88)
		label(44,379 if downloading else 308,"Możesz zminimalizować okno. Operacja będzie kontynuowana.",18,muted,size.x-80)
	else:
		label(44,222,ui.host.target_label(data.slot)+"    /    Pendrive USB 64 GB",23,ink,size.x-88,true)
		label(44,276,"Wszystkie dane na tym pendrivie zostaną usunięte.",20,muted,size.x-88)
	for i in session.rows.size():
		var r := row_rect(i)
		var primary := i==session.row
		box(r,accent if primary else panel,8,rule)
		label(r.position.x,r.position.y+33,session.rows[i][1],19,Color.WHITE if primary else ink,r.size.x,true,HORIZONTAL_ALIGNMENT_CENTER)
	_footer(session.hint())

func wifi_rect() -> Rect2:
	return Rect2(size.x-199,59,172,40)

func toggle_wifi() -> void:
	if not Session.Media.has_radio(ui.host):
		return
	session.config.wifi = not session.config.wifi
	shell.network.refresh_link()
	session.refresh()
	changed()

func activate(p: Vector2) -> void:
	if id==1:
		var devices := Session.Media.disks(ui.host)+Session.Media.sticks(ui.host)
		devices.append_array(shell.shares.maps)
		for i in devices.size():
			if drive_rect(i,devices.size()).has_point(p):
				if devices[i] is Dictionary:
					shell.launch(shell.apps.find("Pliki"))
					shell.windows[shell.current].open_drive(devices[i])
					return
				if devices[i] not in Session.Files.slots(ui.host):
					session.message = "Uruchom system z tego dysku i zaloguj się."
					queue_redraw()
					return
				shell.launch(shell.apps.find("Pliki"))
				shell.windows[shell.current].browse(Session.Files.root(ui.host.medium(devices[i])))
				return
	if id==3 and wifi_rect().has_point(p):
		toggle_wifi()
		return
	for i in session.rows.size():
		if row_rect(i).has_point(p):
			session.activate(i)
			changed()
			return

func key(event: InputEventKey) -> void:
	if id==3 and session.editing=="" and event.keycode==KEY_W and not event.echo:
		toggle_wifi()
		return
	session.key(event)
	changed()

func changed() -> void:
	for other in shell.order:
		var w: Control = shell.windows[other]
		if w!=self and not w.session.job:
			w.session.refresh()
			w.queue_redraw()
	shell.desktop.queue_redraw()
	shell.redraw()
	queue_redraw()
