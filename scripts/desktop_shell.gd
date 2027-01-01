extends "res://scripts/desktop_art.gd"
## The taskbar and launcher sit above a stack of real, independent Control nodes.
const WindowView := preload("res://scripts/desktop_window.gd")
const Wallpaper := preload("res://scripts/desktop_wallpaper.gd")
const Session := preload("res://scripts/os_session.gd")
var home: Session
var apps: Array
var windows := {}
var order := []
var current := -1
var menu := false
var run_box := false
var context := Rect2()
var menu_index := 0
var query := ""
var policy_clock := 0.0
var drag := ""
var anchor := Vector2.ZERO
var work: Rect2
var desktop := Backdrop.new()
var layer := Control.new()
var last_time := ""
var hover := ""
const Printers := preload("res://scripts/printers.gd")
const Shares := preload("res://scripts/smb_connections.gd")
var shares: Shares
var office_clipboard := ""
var printing := preload("res://scripts/print_dialog.gd").new()
var sharing := preload("res://scripts/share_dialog.gd").new()
var check_time := 0.0
var permissions := preload("res://scripts/permissions_dialog.gd").new()
var network := preload("res://scripts/network_flyout.gd").new()
var items := preload("res://scripts/desktop_items.gd").new()
var shortcuts := []
var context_entries := []
var context_app := -1
const Software := Session.Software
var pending_iso := {}
var pending_office := {}
const Operations := preload("res://scripts/file_operations.gd")
const SECOND := 100
const BIN := 101
var clipboard := {}
var clip_items := []
var copying := {}
var mouse_ctrl := false
var mouse_shift := false
var drop_view: Control
var drop_at := Vector2.ZERO
var cutting := false
var last_title := -1
var title_time := 0

class Backdrop extends "res://scripts/desktop_art.gd":
	var shell: Control
	func _draw() -> void:
		var variant: int = shell.home.config.get("wallpaper",int(unix)+2*int(ui.server))
		var texture := Wallpaper.get_texture(variant)
		if texture:
			draw_texture_rect(texture,Rect2(Vector2.ZERO,size),false)
		for index in shell.shortcuts:
			var r: Rect2 = shell.shortcut(index)
			_draw_item(r,shell.apps[index],shell.title(index),shell.hover=="icon"+str(index))
		var files: Control = shell.items
		_draw_item(files.tile(files.bin_cell()),"Kosz","Kosz",shell.hover=="trash")
		for cell in files.grid:
			var file: Dictionary = files.grid[cell]
			var symbol: String = {"folder":"Pliki","docx":"Word","xlsx":"Excel","pdf":"Czytnik PDF","iso":"ISO","installer":"Instalator"}.get(file.kind,"Notatnik")
			_draw_item(files.tile(cell),symbol,file.name,shell.hover=="file"+str(cell) or is_same(files.selected,file))
		if files.directory.items.size()>files.grid.size() and shell.home.config.show_files:
			label(28,shell.work.end.y-7,"Pozostałe pliki znajdziesz w folderze Pulpit.",14,Color.WHITE,600)
		if ui.server:
			var tag: String = shell.home.image.name+"   /   "+shell.home.config.host
			label(740,shell.work.end.y-24,tag,19,Color("e0f0ffd6"),514,true,HORIZONTAL_ALIGNMENT_RIGHT)

	func _draw_item(r: Rect2,symbol: String,title: String,active: bool) -> void:
		if active:
			box(r,Color("d4eeff34"),7,Color("e2f5ff80"))
		var center := r.get_center()
		var small: bool = shell.home.config.small_icons
		icon(symbol,center-Vector2(0,12),38 if small else 49)
		var font: Font = ui.bold
		var px := 15 if small else 17
		while px>14 and font.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-4:
			px -= 1
		var text := title
		while text.length()>6 and font.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-4:
			text = text.left(text.length()-6)+"…"+title.right(4)
		var at := Vector2(r.position.x,center.y+(29 if small else 35))
		draw_string_outline(font,at,text,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,4,Color("03112870"))
		label(at.x,at.y,text,px,Color.WHITE,r.size.x,true,HORIZONTAL_ALIGNMENT_CENTER)

func setup(view: SubViewport) -> void:
	configure(view)
	home = ui.system
	shares = Shares.new(ui.host)
	if home.config.dhcp:
		Session.Server.renew(ui.host)
	if not unix:
		Session.MSC.on_login(ui.host)
	apps = home.navigation()
	shortcuts = home.config.shortcuts
	if not home.config.has("pins"):
		home.config.pins = range(app_count())
	work = Rect2(72,44,1208,676) if unix else Rect2(0,0,1280,660)
	size = Vector2(ui.size)
	desktop.shell = self
	desktop.configure(ui)
	desktop.size = size
	layer.mouse_filter = MOUSE_FILTER_IGNORE
	layer.size = size
	ui.add_child(desktop)
	ui.add_child(layer)
	ui.add_child(self)
	items.attach(self)
	add_child(items)
	add_child(network)
	network.setup(self)
	add_child(permissions)
	permissions.setup(self)
	add_child(sharing)
	sharing.setup(self)
	add_child(printing)
	printing.setup(self)
	last_time = clock_text()
	apply_devices()

func clock_text() -> String:
	return Time.get_time_string_from_system(false).left(8 if home.config.seconds else 5)

func apply_devices() -> void:
	ui.pointer.scale = Vector2.ONE*home.config.pointer_size
	ui.editor.add_theme_font_size_override("font_size",home.config.editor_size)
	last_time = clock_text()
	items.rebuild()
	desktop.queue_redraw()
	redraw()

func app_count() -> int:
	return apps.size()-int(apps.back()=="Instalator")

func task_ids() -> Array:
	var result := []
	for id in apps.size():
		if id in order or (id<app_count() and id in home.config.pins):
			result.append(id)
	for id in [SECOND,BIN]:
		if id in order: result.append(id)
	return result

func toggle_pin(id: int) -> void:
	if id<0 or id>=app_count():
		return
	if id in home.config.pins:
		home.config.pins.erase(id)
	else:
		home.config.pins.append(id)
	hover = ""
	redraw()

func toggle_shortcut(id: int) -> void:
	if id<0 or id>=app_count():
		return
	if id in shortcuts:
		shortcuts.erase(id)
	else:
		shortcuts.append(id)
	apply_devices()

func browse_folder(folder: Dictionary) -> void:
	launch(apps.find("Pliki"))
	windows[current].browse(folder)

func visit_tools(package_id := "puls") -> void:
	launch(2)
	var browser: Control = windows[2]
	browser.session.browsing = true
	if package_id=="puls":
		browser._visit(browser.PULS)
	else:
		browser.show_office(package_id)

func open_package(file: Dictionary) -> void:
	var error := Session.Files.Rights.package_error(Session.Files.locate(ui.host,file))
	if error!="":
		permissions.alert(error)
		return
	if file.package in Software.installed(home.config):
		launch(apps.find(Software.PRODUCTS[file.package].name))
		return
	launch(apps.find("Instalator"),true)
	var wizard: Control = windows[current]
	if wizard.session.job:
		permissions.alert("Trwa instalacja innego programu.")
		return
	wizard.source = file
	wizard.pin = true
	wizard.session.message = ""
	wizard.queue_redraw()

func remove_package(package_id := "puls") -> bool:
	var id := apps.find(Software.PRODUCTS[package_id].name)
	if id<0:
		return false
	if id in windows:
		var w: Control = windows[id]
		if w.session.job or (w.has_method("can_close") and (w.dirty or w.edit)):
			return false
		hide_app(id,true)
	# Installed programs occupy the last menu slots. Shift remaining window
	# IDs and each account's saved shortcuts together, including the wizard.
	var preferences := [home.config,home.disk.defaults]
	for user in home.disk.users.values():
		preferences.append(user.prefs)
	var adjusted := []
	for prefs in preferences:
		for key in ["pins","shortcuts"]:
			if not prefs.has(key):
				continue
			var ids: Array = prefs[key]
			if adjusted.any(func(other): return is_same(ids,other)):
				continue
			adjusted.append(ids)
			ids.erase(id)
			for i in ids.size():
				if ids[i]>id:
					ids[i] -= 1
	for previous in range(id+1,apps.size()):
		if not windows.has(previous):
			continue
		var view: Control = windows[previous]
		windows.erase(previous)
		view.id = previous-1
		view.session.page = view.id
		windows[view.id] = view
	for i in order.size():
		if id<order[i] and order[i]<SECOND:
			order[i] -= 1
	if id<current and current<SECOND:
		current -= 1
	Software.installed(home.config).erase(package_id)
	if package_id=="puls":
		home.config.puls = false
	apps = home.navigation()
	Session.Media.log_event(home.disk,"Odinstalowano "+Software.label(package_id))
	apply_devices()
	return true

func title(id: int) -> String:
	if id==BIN: return "Kosz"
	if id==SECOND: return "Pliki (2)" if unix else "Eksplorator (2)"
	match apps[id]:
		"Zadania": return "Monitor systemu" if unix else "Menedżer zadań"
		"MMC": return "Narzędzia MMC"
		"Pliki": return "Pliki" if unix else "Eksplorator"
		"Sprzęt": return "Komputer" if unix else "Ten komputer"
		"Administracja": return "Ustawienia"
		"Role serwera": return "Usługi systemowe" if unix else "Menedżer serwera"
		"Sieć": return "Sieć i Internet"
	return apps[id]

func shortcut(id: int) -> Rect2:
	return items.tile(shortcuts.find(id))

func task(id: int) -> Rect2:
	var ids := task_ids()
	var index := ids.find(id)
	if id>=0 and index<0:
		return Rect2()
	if unix:
		var step := minf(64,656.0/maxi(1,ids.size()))
		return Rect2(8,56+index*step,56,minf(56,step-2))
	var span := minf(58.0,800.0/(ids.size()+1))
	return Rect2(640-(ids.size()+1)*span*0.5+(index+1)*span,665,minf(52,span),50)

func start_button() -> Rect2:
	return Rect2(0,0,190,44) if unix else task(-1)

func tray() -> Rect2:
	return Rect2(1210,0,62,44) if unix else Rect2(1088,660,50,60)

func open_devices(page: String) -> void:
	if page in ["devmgmt.msc","diskmgmt.msc"]:
		launch(apps.find("Urządzenia" if unix else "MMC"))
		windows[current].open_page(page)

func print_document(file := {},pages := []) -> void:
	var printer := Printers.preferred(home.disk)
	if not printer:
		show_queue("","Dodaj drukarkę i ponownie użyj Ctrl+P.")
	elif file and pages:
		printing.open(printer,file.name,pages,file)
	elif ui.editor.text.is_empty():
		show_queue(printer.ip,"Dokument jest pusty.")
	else:
		printing.open(printer,ui.note.get("name","Bez tytułu"),Printers.document_pages(ui.editor.text),ui.note)

func show_queue(ip: String,message: String) -> void:
	launch(4)
	windows[4].open_printers()
	var panel_view: Control = windows[4].printers
	if ip:
		panel_view.select(ip)
	panel_view.message = message
	panel_view.queue_redraw()

func open_msc(file: String) -> void:
	if unix or file not in Session.MSC.snapins(ui.server):
		return
	launch(apps.find("MMC"))
	windows[current].open_page(file)

func client() -> Control:
	return windows.get(apps.find("Pulpit zdalny"))

func remote_query(term: String) -> bool:
	return not unix and (term=="ms-settings:remotedesktop" or ("ustaw" in term and "zdaln" in term))

func open_connection(address := "") -> void:
	if unix:
		return
	launch(apps.find("Pulpit zdalny"))
	if address and not client().links.has("remote"):
		client().fields[0] = address
		client().field = 1

func open_result(id: int) -> void:
	var term := query.strip_edges().to_lower()
	if apps[id]=="Pulpit zdalny":
		open_connection()
		if term in ["ftp","vpn","iscsi"]:
			client().mode = client().TYPES.find(term)
	elif id==4 and remote_query(term):
		launch(4)
		windows[4].select_tab(7)
	elif id==4 and term.begins_with("druk"):
		launch(4)
		windows[4].open_printers()
	elif unix and apps[id]=="Urządzenia":
		open_devices("diskmgmt.msc" if "dysk" in term or "partyc" in term else "devmgmt.msc")
	elif apps[id]=="MMC":
		var file := Session.MSC.search(query.strip_edges().to_lower(),ui.server)
		if term in ["dysk","dyski"] or "partyc" in term:
			file = "diskmgmt.msc"
		open_msc(file if file else "compmgmt.msc")
	else:
		launch(id)

func results() -> Array:
	var hits := []
	var term := query.strip_edges().to_lower()
	if not unix and (term in ["rdp","mstsc","mstsc.exe","ftp","vpn","iscsi"] or "zdaln" in term) and not remote_query(term):
		return [apps.find("Pulpit zdalny")]
	if ui.server and not unix and ("serwer" in term or term=="servermanager"):
		return [apps.find("Role serwera")]
	var snap := "" if unix else Session.MSC.search(term,ui.server)
	if snap!="" and (run_box or Session.MSC.command(term,ui.server)!=""):
		return [apps.find("MMC")]
	if term.begins_with("druk") or remote_query(term):
		return [4]
	if "partyc" in term or term in ["dyski","dysk"]:
		return [apps.find("Urządzenia" if unix else "MMC")]
	var aliases := {"Zadania":"monitor systemu" if unix else "taskmgr.exe menedzer zadan", "Urządzenia":"menedżer urządzeń zarządzanie dyskami", "Pliki":"eksplorator plików explorer foldery", "PowerShell":"powershell.exe pwsh terminal ps1", "Konsola":"cmd.exe terminal", "Terminal":"konsola bash", "Sprzęt":"ten komputer sprzęt", "Sieć":"wifi wi-fi lan ethernet", "Przeglądarka":"internet www", "Notatnik":"edytor tekstu","Word":"winword.exe dokument docx edytor tekstu","Excel":"excel.exe exel arkusz kalkulacyjny xlsx","ONLYOFFICE":"word excel dokument docx arkusz kalkulacyjny xlsx"}
	for id in app_count():
		var keywords: String = title(id)+" "+apps[id]+" "+aliases.get(apps[id],"")
		if term=="" or term in keywords.to_lower() or (apps[id]=="MMC" and snap!=""):
			hits.append(id)
	return hits

func search_box() -> Rect2:
	return Rect2(menu_rect().position+Vector2(185,15),Vector2(474,46))

func menu_rect() -> Rect2:
	return Rect2(12,52,690,436) if unix else Rect2(295,213,690,436)

func menu_item(i: int) -> Rect2:
	var p := menu_rect().position
	var compact := app_count()>10
	var step := 68 if app_count()>15 else (90 if compact else 126)
	return Rect2(p+Vector2(17+i%5*131,78+floori(i/5.0)*step),Vector2(127,step-7))

func account_button(logout: bool) -> Rect2:
	return Rect2(menu_rect().position+Vector2(290 if logout else 196,375),Vector2(91,44))

func power_button(restart: bool) -> Rect2:
	return Rect2(menu_rect().position+Vector2(396 if restart else 572,375),Vector2(171 if restart else 100,44))

func _bar() -> void:
	var bar := Color("14182af5") if dark else Color("ebf4fff5")
	if unix:
		box(Rect2(0,0,1280,44),bar)
		box(Rect2(0,44,72,676),bar)
		if menu or hover=="start":
			box(start_button(),rule,6)
		icon("Start",Vector2(25,22),30)
		label(52,29,"Aplikacje",19,ink,117,true)
		label(440,29,(Time.get_date_string_from_system(false)+"    " if home.config.date else "")+last_time,18,ink,400,true,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		box(Rect2(0,660,1280,60),bar)
		if menu or hover=="start":
			box(start_button(),paper,8)
		icon("Start",start_button().get_center(),37)
	for id in task_ids():
		var r := task(id)
		if id==current or hover=="task"+str(id):
			box(r,paper,8,rule)
		icon(("Kosz" if id==BIN else "Pliki") if id>=SECOND else apps[id],r.get_center(),minf(39,r.size.y-3) if unix else 35)
		if id in order:
			var active: bool = id==current
			var length := 23 if active else 9
			var c := tint if active else muted
			if unix:
				box(Rect2(3,r.get_center().y-length*0.5,4,length),c,2)
			else:
				box(Rect2(r.get_center().x-length*0.5,711,length,4),c,2)
			var job: Dictionary = windows[id].session.job
			if job:
				box(Rect2(r.position.x+4,r.end.y-5,44*Session.progress(job),4),Color("24ca85"),2)
	if hover=="tray":
		box(tray().grow(-3),rule,6)
	var y := 22 if unix else 690
	var x := 1238 if unix else 1112
	var lan := Session.Media.lan_up(ui.host)
	var associated: bool = not lan and network.associated
	if lan or not Session.Media.has_radio(ui.host):
		draw_rect(Rect2(x-14,y-11,28,18),ink,false,2.2)
		line(Vector2(x,y+7),Vector2(x,y+12),ink,2.5)
		line(Vector2(x-8,y+12),Vector2(x+8,y+12),ink,2.5)
		if lan:
			draw_circle(Vector2(x+12,y+6),4,Color("25bd81") if home.net=="Ethernet" else Color("ea982d"))
	else:
		for i in 3:
			draw_arc(Vector2(x,y+9),6+i*6,PI*1.24,PI*1.76,22,ink if i+1<network.bars else rule,2.4,true)
		draw_circle(Vector2(x,y+9),2.6,ink)
	if associated and home.net=="":
		draw_circle(Vector2(x+13,y+8),4,Color("ea982d"))
	elif not lan and home.net=="":
		line(Vector2(x-12,y-11),Vector2(x+12,y+11),Color("eb7154"),3)
	if unix:
		label(1040,29,home.config.admin,18,ink,160,true,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		label(1048,697,"PL",17,muted,37,true)
		label(1140,687 if home.config.date else 697,last_time,17,ink,107,true,HORIZONTAL_ALIGNMENT_RIGHT)
		label(1140,707,Time.get_date_string_from_system(false) if home.config.date else "",15,ink,107,false,HORIZONTAL_ALIGNMENT_RIGHT)
		line(Vector2(1268,669),Vector2(1268,712),muted,1)

func _draw() -> void:
	_bar()
	if drop_view and current!=-1:
		var pos := (drop_at+Vector2(12,14)).clamp(Vector2.ZERO,size-Vector2(246,50))
		box(Rect2(pos,Vector2(244,46)),paper,7,tint,7)
		icon("Pliki",pos+Vector2(25,23),26)
		label(pos.x+48,pos.y+29,("Przenieś" if mouse_shift else "Kopiuj")+"   •   "+str(windows[current].drag_files.size()),16,ink,185,true)
		return
	if copying:
		var progress: float = copying.done/copying.bytes
		var total := Session.Files.size_text(copying.bytes)
		var name: String = copying.files[0].name if copying.files.size()==1 else "Elementów • "+str(copying.files.size())
		box(Rect2(0,0,1280,720),Color("09122b47"))
		box(Rect2(366,229,548,262),paper,12,rule,14)
		icon("Pliki",Vector2(415,274),36)
		label(445,282,"Przenoszenie" if copying.cut else "Kopiowanie",23,ink,308,true)
		label(755,282,"%d%%" % int(progress*100),22,tint,127,true,HORIZONTAL_ALIGNMENT_RIGHT)
		label(398,324,name,17,ink,320)
		label(722,324,Operations.rate_text(copying.rate),19,tint,160,true,HORIZONTAL_ALIGNMENT_RIGHT)
		box(Rect2(399,343,482,12),rule,6)
		if progress>0: box(Rect2(399,343,482*progress,12),accent,6)
		label(398,390,Session.Files.size_text(int(copying.done))+" z "+total+"   •   około %d s" % ceili(copying.duration-copying.elapsed),17,muted,485)
		chip(copy_cancel(),"Anuluj")
		label(398,429,copying.route,16,ink,334,true)
		label(398,457,"Do   "+Session.Files.path(ui.host,copying.dest).right(32),15,muted,334)
		return
	if context.has_area():
		box(context,paper,9,rule,10)
		for i in context_entries.size():
			var r := context_item(i)
			if r.has_point(ui.pointer.position):
				box(r,panel,6)
			var disabled: bool = context_entries[i]=="Wklej" and clipboard.is_empty()
			label(r.position.x+14,r.position.y+26,context_entries[i],17,muted if disabled else ink,218)
		return
	if not menu:
		if hover.begins_with("task") and hover.to_int() in task_ids():
			var id := hover.to_int()
			var r := task(id)
			var tip := Rect2(80,r.position.y+6,180,40) if unix else Rect2(r.get_center().x-90,610,180,40)
			box(tip,paper,8,rule,5)
			label(tip.position.x,tip.position.y+27,title(id),17,ink,180,true,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var menu_box := menu_rect()
	var p := menu_box.position
	box(menu_box,panel,15,rule,14)
	label(p.x+32,p.y+47,"Aplikacje" if unix else ("Uruchom" if run_box else "Start"),25,ink,170,true)
	var search := search_box()
	box(search,paper,9,tint)
	draw_arc(search.position+Vector2(21,21),8,0,TAU,24,muted,2,true)
	line(search.position+Vector2(27,27),search.position+Vector2(34,34),muted,2)
	label(p.x+231,p.y+45,("Wpisz polecenie, np. services.msc" if run_box else "Szukaj aplikacji…") if query=="" else query.right(30)+"▏",18,muted if query=="" else ink,382)
	if query!="":
		label(p.x+624,p.y+46,"×",24,muted,32,true)
	var hits := results()
	if not hits:
		label(p.x+30,p.y+187,"Nie znaleziono aplikacji",21,muted,630,true,HORIZONTAL_ALIGNMENT_CENTER)
	for i in hits.size():
		var id: int = hits[i]
		var r := menu_item(i)
		if menu_index==i:
			box(r,paper,10,rule)
		var term := query.strip_edges().to_lower()
		var snap := Session.MSC.search(term,ui.server) if apps[id]=="MMC" else ""
		if id==4 and remote_query(term):
			snap = "Pulpit zdalny"
		elif id==4 and term.begins_with("druk"):
			snap = "Drukarki"
		elif term in ["dysk","dyski"] or "partyc" in term:
			snap = "Dyski" if unix else "diskmgmt.msc"
		icon("Drukarki" if snap=="Drukarki" else apps[id],r.get_center()-Vector2(0,11),30 if app_count()>15 else (38 if app_count()>10 else 46))
		label(r.position.x,r.end.y-(7 if app_count()>15 else 16),snap if snap else title(id),17,ink,r.size.x,true,HORIZONTAL_ALIGNMENT_CENTER)
	line(p+Vector2(20,355),p+Vector2(670,355),rule,1)
	draw_circle(p+Vector2(48,397),21,accent,true,-1,true)
	label(p.x+28,p.y+404,home.config.admin.left(1).to_upper(),21,Color.WHITE,40,true,HORIZONTAL_ALIGNMENT_CENTER)
	label(p.x+84,p.y+395,home.config.admin,18,ink,106,true)
	label(p.x+84,p.y+416,home.config.host,15,muted,106)
	chip(account_button(false),"Zablokuj")
	chip(account_button(true),"Wyloguj")
	for restart in [true,false]:
		var button := power_button(restart)
		box(button,paper,8,rule)
		label(button.position.x+10,p.y+403,"Uruchom ponownie" if restart else "Wyłącz",15,ink,151 if restart else 54,true)
		if not restart:
			power_symbol(p+Vector2(649,398),ink)

func redraw() -> void:
	queue_redraw()
	if ui.render_target_update_mode!=SubViewport.UPDATE_ALWAYS:
		ui.render_target_update_mode = SubViewport.UPDATE_ONCE

func appearance() -> void:
	palette()
	desktop.palette()
	items.palette()
	desktop.queue_redraw()
	for w in windows.values():
		w.palette()
		w.queue_redraw()
	ui.style_editor(dark)
	redraw()

func copy_cancel() -> Rect2:
	return Rect2(745,418,137,45)

func paste_files(view: Control) -> void:
	var sources := clip_items if clip_items and is_same(clip_items[0],clipboard) else [clipboard]
	start_copy(view,sources,cutting,true)

func start_copy(view: Control,sources: Array,cut: bool,from_clipboard: bool) -> void:
	var plan := Operations.prepare(ui.host,view.directory,sources,cut)
	plan.from_clipboard = from_clipboard
	if plan.has("error"):
		view.notice = plan.error
		return
	plan.view = view
	if plan.duration>0:
		copying = plan
		if copying.network: Operations.Traffic.rebalance(ui.host)
		redraw()
	else: complete_copy(plan)

func complete_copy(plan: Dictionary) -> void:
	var view: Control = plan.view
	view.notice = Operations.finish(ui.host,plan)
	if not view.notice:
		view.select_only(plan.dest.items.back())
		view.offset = maxi(0,view._index(view.entries())-view.capacity()+1)
		if plan.cut and plan.from_clipboard:
			clipboard = {}
			clip_items.clear()
		view.notice = "Wklejono   •   "+(view.selected.name if plan.files.size()==1 else str(plan.files.size())+" elementów")
		if view==items and plan.duration>0: items.place_selected()
		files_changed()
	elif plan.duration>0: permissions.alert(view.notice)
	view.queue_redraw()
	redraw()

func tick(delta: float) -> void:
	if not is_same(home.boot,ui.host.startup) or not ui.host.startup.has("disk"): return
	if copying:
		var error := Operations.advance(ui.host,copying,delta)
		if error:
			copying = {}
			Operations.Traffic.rebalance(ui.host)
			permissions.alert(error)
		elif copying.done>=copying.bytes and copying.elapsed>=0.65:
			var plan := copying
			copying = {}
			Operations.Traffic.rebalance(ui.host)
			complete_copy(plan)
		redraw()
	if home.config.has("domain_id") or home.config.directory:
		policy_clock += delta
		if policy_clock>=10.0:
			policy_clock = 0.0
			if home.config.directory:
				Session.Domain.Replica.sync(ui.host)
			if home.config.has("domain_id"):
				Session.Domain.apply(ui.host)
				files_changed()
	network.update()
	Printers.tick(ui.host,delta)
	if not unix:
		Session.MSC.tick(ui.host,delta)
	check_time -= delta
	if check_time<=0:
		check_time = 0.5
		var web_id := apps.find("Przeglądarka")
		if web_id in order and windows[web_id].device_site: windows[web_id].device_site.refresh()
		var tasks_id := apps.find("Zadania")
		if tasks_id in order:
			windows[tasks_id].sample()
		if 4 in order and windows[4].printers.visible:
			windows[4].printers.queue_redraw()
		var console_id := apps.find("Urządzenia" if unix else "MMC")
		if console_id in order and windows[console_id].visible:
			windows[console_id].refresh_list()
		if shares.sessions or shares.maps or home.disk.shares or ui.enterprise.mounts:
			shares.refresh()
			refresh_access()
			for id in order:
				var window: Control = windows[id]
				if window.app=="Pliki":
					window._sync_directory()
					window.queue_redraw()
				elif window.app=="Sprzęt":
					window.queue_redraw()
				elif window.app=="Dziennik":
					window.session.refresh()
					window.queue_redraw()
		ui.sync_note()
	var time := clock_text()
	var net := Session.Media.uplink(ui.host,home.config)
	if time!=last_time or net!=home.net:
		last_time = time
		home.net = net
		redraw()
	var refresh_files := false
	for id in order:
		var w: Control = windows[id]
		if w.get("network_view"):
			w.refresh_network(delta)
		if w.session.tick(delta):
			if not w.session.job:
				refresh_files = true
			w.queue_redraw()
			redraw()
	# Appending a package moves the hidden installer one slot to the right.
	if windows.has(app_count()) and not windows[app_count()].session.job and apps.size()<home.navigation().size():
		var id := app_count()
		var active := current==id
		if windows.has(id):
			hide_app(id,true)
		apps = home.navigation()
		if id not in home.config.pins:
			home.config.pins.append(id)
		var is_puls: bool = apps[id]=="Puls USB"
		if active:
			launch(id)
			if is_puls:
				if Session.Files.readable(Session.Files.locate(ui.host,pending_iso)):
					windows[id].choose_source(pending_iso)
				windows[id].session.message = "Zainstalowano Puls USB. Wybierz obraz i pendrive."
			elif pending_office.get("app")==apps[id]:
				var doc: Dictionary = pending_office.file
				if Session.Files.readable(Session.Files.locate(ui.host,doc)):
					windows[id].request("open",doc)
		if is_puls:
			pending_iso = {}
		elif pending_office.get("app")==apps[id]:
			pending_office = {}
		apply_devices()
	if refresh_files:
		files_changed()

func _focus(id: int) -> void:
	network.hide()
	context = Rect2()
	hover = ""
	desktop.queue_redraw()
	menu = false
	drag = ""
	var old := current
	current = id
	if id!=-1:
		var w: Control = windows[id]
		w.show()
		w.move_to_front()
		order.erase(id)
		order.append(id)
		ui.system = w.session
		w.session.refresh()
		if w.app=="Zadania":
			w.sample()
		elif w.app=="Przeglądarka" and w.session.net!="":
			Session.Firewall.web(ui.host)
		w.queue_redraw()
	else:
		ui.system = home
	if old!=-1:
		windows[old].queue_redraw()
	ui.update_focus()
	redraw()

func open_office(file: Dictionary) -> void:
	if not Session.Files.readable(Session.Files.locate(ui.host,file)):
		permissions.alert("Brak uprawnień do odczytu.")
		return
	var code := Software.for_document(unix,file.kind)
	if code not in Software.installed(home.config) and "onlyoffice" in Software.installed(home.config):
		code = "onlyoffice"
	var product: String = Software.PRODUCTS[code].name
	if code not in Software.installed(home.config):
		pending_office = {"app":product,"file":file}
		visit_tools(code)
		if current==2 and not windows[2].session.job:
			windows[2].session.message = "Aby otworzyć "+file.name+", zainstaluj "+product+"."
		return
	launch(apps.find(product))
	windows[current].request("open",file)

func office_active() -> bool:
	return current!=-1 and not menu and windows[current].app in ["Word","Excel","ONLYOFFICE"]

func office_modal() -> bool:
	return office_active() and (windows[current].prompt!="" or windows[current].edit or windows[current].select_all)

func open_pdf(file: Dictionary) -> void:
	if not Session.Files.readable(Session.Files.locate(ui.host,file)):
		permissions.alert("Brak uprawnień do odczytu.")
		return
	launch(apps.find("Czytnik PDF"))
	windows[current].open_file(file)

func open_note(file: Dictionary) -> void:
	if not Session.Files.readable(Session.Files.locate(ui.host,file)):
		permissions.alert("Brak uprawnień do odczytu.")
		return
	ui.set_note(file)
	launch(0)

func open_iso(file: Dictionary) -> void:
	if not Session.Files.readable(Session.Files.locate(ui.host,file)):
		permissions.alert("Brak uprawnień do odczytu obrazu.")
		return
	if not home.config.puls:
		pending_iso = file
		visit_tools()
		return
	launch(apps.find("Puls USB"))
	windows[current].choose_source(file)

func refresh_access() -> void:
	for index in order:
		if windows[index].app in ["Word","Excel","ONLYOFFICE"]:
			windows[index].check_access()
	var pdf := apps.find("Czytnik PDF")
	if pdf in order:
		windows[pdf].check_access()
	items.rebuild()
	desktop.queue_redraw()
	if ui.note and not Session.Files.readable(Session.Files.locate(ui.host,ui.note)):
		ui.set_note({})
	elif ui.note:
		ui.read_only = not Session.Files.writable(Session.Files.locate(ui.host,ui.note))
		ui.update_focus()
	if clipboard and not Session.Files.readable(Session.Files.locate(ui.host,clipboard)):
		clipboard = {}
		clip_items.clear()

func files_changed() -> void:
	refresh_access()
	for id in order:
		var w: Control = windows[id]
		w.session.refresh()
		w.queue_redraw()
	redraw()

func extra_files(id: int,folder := {}) -> void:
	var main := apps.find("Pliki")
	if id==SECOND and main not in windows:
		launch(main)
		windows[main].browse(folder)
	if id not in windows:
		var w := preload("res://scripts/file_window.gd").new()
		layer.add_child(w)
		w.setup(self,main,Session.new(ui.host,main))
		w.id = id
		windows[id] = w
		if id==BIN:
			w.trash = true
			w.directory = {}
			w.app = "Kosz"
		else:
			w.browse(folder)
	if id==SECOND and main in windows:
		var half := floorf(work.size.x/2)
		for index in [main,SECOND]:
			var pane: Control = windows[index]
			pane.maximized = false
			pane.position = work.position+Vector2(half if index==SECOND else 0,0)
			pane.size = Vector2(half,work.size.y)
			pane.show()
			pane.queue_redraw()
	_focus(id)

func launch(id: int,installer := false) -> void:
	if id in [SECOND,BIN]:
		if id in windows: _focus(id)
		else: extra_files(id,home.disk.root)
		return
	if id<0 or id>=apps.size() or (id>=app_count() and not installer and id not in windows):
		return
	if not windows.has(id):
		var w: Control
		match apps[id]:
			"Pulpit zdalny": w = preload("res://scripts/remote_window.gd").new()
			"Role serwera": w = preload("res://scripts/linux_manager.gd").new() if unix else preload("res://scripts/server_manager.gd").new()
			"Word","Excel","ONLYOFFICE": w = preload("res://scripts/office_window.gd").new()
			"Czytnik PDF": w = preload("res://scripts/pdf_window.gd").new()
			"Zadania": w = preload("res://scripts/task_window.gd").new()
			"MMC","Urządzenia": w = preload("res://scripts/msc_window.gd").new()
			"Administracja": w = preload("res://scripts/settings_window.gd").new()
			"Pliki": w = preload("res://scripts/file_window.gd").new()
			"Przeglądarka": w = preload("res://scripts/web_window.gd").new()
			"Instalator": w = preload("res://scripts/package_window.gd").new()
			"Puls USB": w = preload("res://scripts/usb_window.gd").new()
			_: w = WindowView.new()
		layer.add_child(w)
		var client := home if id==0 else Session.new(ui.host,id)
		w.setup(self,id,client)
		windows[id] = w
		if id==0:
			ui.editor.reparent(w,false)
			ui.editor.show()
			w.place_editor()
	_focus(id)

func hide_app(id: int,close := false) -> void:
	var w: Control = windows[id]
	if close and w.has_method("can_close") and not w.can_close():
		_focus(id)
		return
	var discard: bool = close and not w.session.job
	if discard:
		order.erase(id)
	w.hide()
	var next := -1
	for i in range(order.size()-1,-1,-1):
		if windows[order[i]].visible:
			next = order[i]
			break
	_focus(next)
	if discard and id!=0:
		windows.erase(id)
		w.queue_free()

func show_desktop() -> void:
	if order and not order.any(func(id):return windows[id].visible):
		launch(order.back())
		return
	for id in order:
		windows[id].hide()
	_focus(-1)

func toggle_menu() -> void:
	network.hide()
	context = Rect2()
	menu = not menu
	run_box = false
	query = ""
	menu_index = 0
	drag = ""
	ui.update_focus()
	redraw()

func context_item(i: int) -> Rect2:
	return Rect2(context.position+Vector2(5,5+i*40),Vector2(235,40))

func right_click(p: Vector2) -> void:
	if copying: return
	if permissions.visible or sharing.visible or printing.visible:
		return
	if network.visible:
		network.toggle()
	if items.prompt or items.dragging:
		return
	var target := _pointed(p)
	context_app = -1
	context = Rect2()
	if menu:
		var hits := results()
		for i in hits.size():
			if menu_item(i).has_point(p):
				context_app = hits[i]
		toggle_menu()
	elif target.begins_with("window"):
		var id := target.to_int()
		var w: Control = windows[id]
		_focus(id)
		if w.has_method("context_at"):
			w.context_at(p-w.position)
		return
	elif target.begins_with("icon") or target.begins_with("task"):
		context_app = target.to_int()
	if context_app>=0 and context_app<app_count():
		context_entries = ["Otwórz","Usuń skrót z pulpitu" if context_app in shortcuts else "Dodaj skrót na pulpit","Odepnij od paska zadań" if context_app in home.config.pins else "Przypnij do paska zadań"]
		if apps[context_app]=="Pliki": context_entries.append("Drugie okno")
	elif target=="trash":
		context_entries = ["Otwórz Kosz","Opróżnij Kosz"]
	elif target=="tray":
		context_entries = ["Ustawienia sieci"]
		if Session.Media.has_radio(ui.host):
			context_entries.append("Dostępne sieci Wi-Fi")
	elif target.begins_with("file"):
		_focus(-1)
		items.selected = items.grid[target.to_int()]
		context_entries = ["Otwórz","Kopiuj","Wytnij","Zmień nazwę","Usuń","Uprawnienia"]
		if not unix and items.selected.kind=="folder":
			context_entries.append("Udostępnij")
	elif target=="":
		_focus(-1)
		items.selected = {}
		items.next_cell = items.cell_at(p)
		context_entries = ["Personalizacja","Nowy folder","Nowy dokument TXT","Wklej","Dodaj skrót…","Otwórz folder Pulpit","Ustawienia sieci",title(apps.find("Terminal" if unix else "Konsola")),"Pokaż pulpit"]
	else:
		return
	var extent := Vector2(245,10+context_entries.size()*40)
	context = Rect2(p.clamp(work.position,work.end-extent),extent)
	redraw()

func context_action(action: String) -> void:
	match action:
		"Drugie okno":
			launch(apps.find("Pliki"))
			extra_files(SECOND,windows[current].directory)
		"Otwórz Kosz","Opróżnij Kosz":
			launch(BIN)
			if action=="Opróżnij Kosz": windows[BIN].empty_bin()
		"Personalizacja","Dodaj skrót…":
			launch(4)
			windows[4].select_tab(1 if action=="Personalizacja" else 4)
		"Nowy folder": items.tool(0)
		"Nowy dokument TXT": items.tool(1)
		"Kopiuj": items.tool(2)
		"Wytnij": items.tool(3)
		"Wklej":
			if clipboard:
				items.tool(4)
		"Zmień nazwę": items.tool(5)
		"Usuń": items.tool(6)
		"Uprawnienia": permissions.open(items.selected)
		"Udostępnij": sharing.manage(items.selected)
		"Usuń skrót z pulpitu","Dodaj skrót na pulpit": toggle_shortcut(context_app)
		"Otwórz":
			if context_app>=0:
				launch(context_app)
			else:
				items.open_item()
		"Otwórz folder Pulpit": browse_folder(items.directory)
		"Ustawienia sieci": launch(3)
		"Dostępne sieci Wi-Fi": network.toggle()
		"Przypnij do paska zadań","Odepnij od paska zadań": toggle_pin(context_app)
		"Pokaż pulpit": show_desktop()
		_: launch(apps.find("Terminal" if unix else "Konsola"))

func _pointed(p: Vector2) -> String:
	if start_button().has_point(p):
		return "start"
	if tray().has_point(p):
		return "tray"
	for id in task_ids():
		if task(id).has_point(p):
			return "task"+str(id)
	if not unix and p.x>=1266 and p.y>=660:
		return "desktop"
	for i in range(order.size()-1,-1,-1):
		var w: Control = windows[order[i]]
		if w.visible and w.get_rect().has_point(p):
			return "window"+str(order[i])
	var cell := items.cell_at(p)
	if cell==items.bin_cell(): return "trash"
	if items.grid.has(cell) and items.tile(cell).has_point(p):
		return "file"+str(cell)
	for id in shortcuts:
		if shortcut(id).has_point(p):
			return "icon"+str(id)
	return ""

func motion(p: Vector2) -> void:
	if copying:
		redraw()
		return
	if drag=="select" and current!=-1:
		var origin: Control = windows[current]
		var hover_id := _pointed(p)
		drop_view = null
		if origin.drag_files and hover_id.begins_with("window") and hover_id.to_int()!=current:
			var dest: Control = windows[hover_id.to_int()]
			if dest.app=="Pliki" and dest.directory and not dest.prompt and p.y>=dest.position.y+144:
				drop_view = dest
				drop_at = p
				origin.open_on_release = false
				origin.marquee = Rect2()
				origin.mark_all(origin.drag_files)
		if not drop_view: origin.extend_box(p-origin.position)
		redraw()
		return
	if printing.visible:
		printing.queue_redraw()
		return
	if sharing.visible:
		sharing.queue_redraw()
		return
	if permissions.visible:
		permissions.queue_redraw()
		return
	if network.visible:
		network.queue_redraw()
		return
	if items.prompt:
		items.queue_redraw()
		return
	if items.pressed_file:
		items.move_file(p)
		return
	if context.has_area():
		queue_redraw()
		return
	if drag!="" and current!=-1:
		var w: Control = windows[current]
		if drag=="move":
			w.position = (p-anchor).clamp(work.position,work.end-w.size).round()
		elif drag=="resize":
			w.size = (p-w.position+anchor).clamp(w.minimum,work.end-w.position).round()
			w.place_editor()
			w.queue_redraw()
		return
	if menu:
		for id in results().size():
			if menu_item(id).has_point(p) and menu_index!=id:
				menu_index = id
				queue_redraw()
		return
	var target := _pointed(p)
	if target!=hover:
		if target=="trash" or hover=="trash" or target.begins_with("icon") or hover.begins_with("icon") or target.begins_with("file") or hover.begins_with("file"):
			desktop.queue_redraw()
		hover = target
		queue_redraw()

func release_pointer(p: Vector2) -> void:
	var selecting := drag=="select"
	drag = ""
	if selecting and current!=-1:
		var batch: Array = windows[current].drag_files
		windows[current].end_box()
		if drop_view and drop_view.get_rect().has_point(p):
			_focus(drop_view.id)
			start_copy(drop_view,batch,mouse_shift,false)
	drop_view = null
	items.release_file(p)
	mouse_ctrl = false
	mouse_shift = false

func press(p: Vector2,ctrl := false,shift := false) -> bool:
	if copying:
		if copy_cancel().has_point(p):
			copying = {}
			Operations.Traffic.rebalance(ui.host)
			redraw()
		return true
	mouse_ctrl = ctrl
	mouse_shift = shift
	if printing.visible:
		printing.press(p)
		return true
	if sharing.visible:
		sharing.press(p)
		return true
	if permissions.visible:
		permissions.press(p)
		return true
	if network.visible:
		if network.get_rect().has_point(p):
			network.press(p-network.position)
		else:
			network.toggle()
		return true
	if items.prompt:
		items.activate(p)
		return true
	if context.has_area():
		for i in context_entries.size():
			if context_item(i).has_point(p):
				context_action(context_entries[i])
				break
		context = Rect2()
		redraw()
		return true
	if menu:
		if search_box().has_point(p):
			if p.x>search_box().end.x-44:
				query = ""
				menu_index = 0
				redraw()
			return true
		var hits := results()
		for id in hits.size():
			if menu_item(id).has_point(p):
				open_result(hits[id])
				return true
		if account_button(false).has_point(p):
			ui.lock_screen()
		elif account_button(true).has_point(p):
			ui.sign_out()
		elif power_button(false).has_point(p):
			ui.host.press_power()
		elif power_button(true).has_point(p):
			ui.host.finish_bios(true)
		else:
			toggle_menu()
		return true
	var target := _pointed(p)
	var id := target.to_int()
	if target=="start":
		toggle_menu()
	elif target=="tray":
		network.toggle()
	elif target=="desktop":
		show_desktop()
	elif target=="trash":
		launch(BIN)
	elif target.begins_with("task"):
		if id==apps.find("Pliki") and mouse_shift:
			launch(id)
			extra_files(SECOND,windows[id].directory)
		elif current==id:
			hide_app(id)
		else:
			launch(id)
	elif target.begins_with("file"):
		_focus(-1)
		items.press_file(id,p)
	elif target.begins_with("icon"):
		launch(id)
	elif target.begins_with("window"):
		var w: Control = windows[id]
		if current!=id:
			_focus(id)
		var local := p-w.position
		if w.button(2).has_point(local):
			hide_app(id,true)
		elif w.button(1).has_point(local):
			w.toggle_max()
		elif w.button(0).has_point(local):
			hide_app(id)
		elif local.y<46:
			var now := Time.get_ticks_msec()
			if last_title==id and now-title_time<360 and local.distance_to(anchor)<7:
				w.toggle_max()
				last_title = -1
			else:
				title_time = now
				last_title = id
				anchor = local
				if not w.maximized:
					drag = "move"
		elif not w.maximized and local.x>w.size.x-25 and local.y>w.size.y-25:
			anchor = w.size-local
			drag = "resize"
		elif id==0:
			return false
		else:
			w.activate(local)
	else:
		items.selected = {}
		items.next_cell = -1
		_focus(-1)
	return true

func editing_terminal() -> bool:
	return current>=0 and not menu and windows[current].session.editing_terminal()

func device_editing() -> bool:
	if current<0 or menu: return false
	var site = windows[current].get("device_site")
	return site!=null and site.dashboard!=null and not site.dashboard.edit.is_empty()

func firewall_modal() -> bool:
	return current!=-1 and not menu and windows[current].has_method("firewall_modal") and windows[current].firewall_modal()

func key(event: InputEventKey) -> void:
	if drag=="select": return
	if copying:
		if event.keycode in [KEY_ESCAPE,KEY_TAB]:
			copying = {}
			Operations.Traffic.rebalance(ui.host)
			redraw()
		return
	if printing.visible:
		printing.key(event)
		return
	if sharing.visible:
		sharing.key(event)
		return
	if permissions.visible:
		permissions.key(event)
		return
	if network.visible:
		if event.keycode in [KEY_TAB,KEY_F4]:
			network.toggle()
		else: network.key(event)
		return
	if context.has_area():
		context = Rect2()
		redraw()
	var code := event.keycode
	if editing_terminal() and code not in [KEY_F4,KEY_F11]:
		windows[current].key(event)
	elif current>=0 and not menu and code==KEY_TAB and not event.ctrl_pressed and windows[current].get("device_site"):
		windows[current].key(event)
	elif current>=0 and not menu and windows[current].app=="Pulpit zdalny" and code==KEY_TAB:
		windows[current].key(event)
	elif items.prompt:
		items.key(event)
		items.queue_redraw()
	elif event.ctrl_pressed and event.shift_pressed and code in [KEY_ESCAPE,KEY_M] and not event.echo:
		launch(apps.find("Zadania"))
	elif current==0 and not menu and event.ctrl_pressed and code==KEY_P and not event.echo:
		print_document()
	elif not unix and code==KEY_R and (event.ctrl_pressed or event.meta_pressed) and not event.echo:
		if home.config.get("no_run",false):
			permissions.alert("Zasady grupy blokują okno Uruchom.")
			return
		if not menu:
			toggle_menu()
		query = ""
		run_box = true
		menu_index = 0
		redraw()
	elif code==KEY_F3:
		if not event.echo:
			toggle_menu()
	elif menu:
		var hits := results()
		if code in [KEY_ENTER,KEY_KP_ENTER]:
			if hits and not event.echo:
				open_result(hits[menu_index%hits.size()])
		elif code in [KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP,KEY_TAB] and hits:
			var step: int = {KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-5,KEY_DOWN:5}.get(code,1)
			menu_index = posmod(menu_index+step,hits.size())
		elif code==KEY_BACKSPACE or (event.unicode>=32 and event.unicode!=127):
			query = query.left(-1) if code==KEY_BACKSPACE else (query+String.chr(event.unicode)).left(40)
			menu_index = 0
		redraw()
	elif event.ctrl_pressed and code==KEY_D:
		show_desktop()
	elif office_active() and (code==KEY_TAB or windows[current].prompt!=""):
		windows[current].key(event)
	elif firewall_modal() or (current>=0 and not menu and windows[current].get("directory_console") and windows[current].directory_console.visible):
		windows[current].key(event)
	elif code==KEY_TAB and current>=0 and windows[current].get("wizard") and windows[current].wizard.visible:
		windows[current].key(event)
	elif code==KEY_TAB and current==4 and windows[4].tab==6 and windows[4].accounts.form!="":
		windows[4].key(event)
	elif code==KEY_TAB and current>=0 and (windows[current].get("prompt") or windows[current].get("editing_path")):
		windows[current].key(event)
	elif code==KEY_TAB and (current<0 or ui.system.editing==""):
		if not event.echo:
			var step := -1 if event.shift_pressed else 1
			if event.ctrl_pressed and order.size()>1:
				launch(order[0] if step>0 else order[-2])
			else:
				launch(posmod(maxi(current,0)+step,app_count()))
	elif current!=-1 and code==KEY_F4:
		hide_app(current,true)
	elif current!=-1 and code==KEY_F11:
		if not event.echo:
			windows[current].toggle_max()
	elif current==-1:
		if code in [KEY_ENTER,KEY_KP_ENTER,KEY_F2,KEY_DELETE] or (event.ctrl_pressed and code in [KEY_C,KEY_X,KEY_V,KEY_N]):
			items.next_cell = -1
			items.key(event)
			items.queue_redraw()
	elif current==0:
		ui.push_input(event.duplicate(),true)
	elif current!=-1:
		windows[current].key(event)
