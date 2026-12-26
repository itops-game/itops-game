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
var context := Rect2()
var menu_index := 0
var drag := ""
var anchor := Vector2.ZERO
var work: Rect2
var desktop := Backdrop.new()
var layer := Control.new()
var last_time := ""
var hover := ""
var shortcuts := []
var clipboard := {}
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
			if shell.hover=="icon"+str(index):
				box(r,Color("d4eeff24"),7,Color("e2f5ff50"))
			var center := r.get_center()
			icon(shell.apps[index],center-Vector2(0,12),49)
			var title: String = shell.title(index)
			var f: Font = ui.bold
			var px := 17
			while f.get_string_size(title,HORIZONTAL_ALIGNMENT_LEFT,-1,px).x>r.size.x-4:
				px -= 1
			var at := Vector2(r.position.x,center.y+35)
			draw_string_outline(f,at,title,HORIZONTAL_ALIGNMENT_CENTER,r.size.x,px,4,Color("03112870"))
			label(at.x,at.y,title,px,Color.WHITE,r.size.x,true,HORIZONTAL_ALIGNMENT_CENTER)
		if ui.server:
			var tag: String = shell.home.image.name+"   /   "+shell.home.config.host
			label(740,shell.work.end.y-24,tag,19,Color("e0f0ffd6"),514,true,HORIZONTAL_ALIGNMENT_RIGHT)

func setup(view: SubViewport) -> void:
	configure(view)
	home = ui.system
	apps = home.navigation()
	shortcuts = [1,apps.find("Pliki"),2,apps.find("Puls USB"),0,5 if ui.server else 4]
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
	last_time = Time.get_time_string_from_system(false).left(5)

func title(id: int) -> String:
	match apps[id]:
		"Pliki": return "Pliki" if unix else "Eksplorator"
		"Sprzęt": return "Komputer" if unix else "Ten komputer"
		"Administracja": return "Ustawienia"
		"Sieć": return "Sieć i Internet"
	return apps[id]

func shortcut(id: int) -> Rect2:
	return Rect2(84 if unix else 12,(56 if unix else 14)+shortcuts.find(id)*104,138,94)

func task(id: int) -> Rect2:
	if unix:
		return Rect2(8,56+id*64,56,56)
	return Rect2(640-(apps.size()+1)*29+(id+1)*58,665,52,50)

func start_button() -> Rect2:
	return Rect2(0,0,190,44) if unix else task(-1)

func tray() -> Rect2:
	return Rect2(1045,0,235,44) if unix else Rect2(1030,660,236,60)

func menu_rect() -> Rect2:
	return Rect2(12,52,690,436) if unix else Rect2(295,213,690,436)

func menu_item(i: int) -> Rect2:
	var p := menu_rect().position
	return Rect2(p+Vector2(17+i%5*131,78+floori(i/5.0)*126),Vector2(127,116))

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
		label(440,29,Time.get_date_string_from_system(false)+"    "+last_time,18,ink,400,true,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		box(Rect2(0,660,1280,60),bar)
		if menu or hover=="start":
			box(start_button(),paper,8)
		icon("Start",start_button().get_center(),37)
	for id in apps.size():
		var r := task(id)
		if id==current or hover=="task"+str(id):
			box(r,paper,8,rule)
		icon(apps[id],r.get_center(),35 if not unix else 39)
		if id in order:
			var active := id==current
			var length := 23 if active else 9
			var c := tint if active else muted
			if unix:
				box(Rect2(3,r.get_center().y-length*0.5,4,length),c,2)
			else:
				box(Rect2(r.get_center().x-length*0.5,711,length,4),c,2)
			var job: Dictionary = windows[id].session.job
			if job:
				box(Rect2(r.position.x+4,r.end.y-5,44*job.elapsed/job.duration,4),Color("24ca85"),2)
	if hover=="tray":
		box(tray().grow(-3),rule,6)
	var y := 22 if unix else 690
	var x := 1238 if unix else 1112
	var online := home.net!=""
	for i in 3:
		draw_arc(Vector2(x,y+9),6+i*6,PI*1.24,PI*1.76,22,ink if online else muted,2.4,true)
	draw_circle(Vector2(x,y+9),2.4,ink)
	if not online:
		line(Vector2(x-12,y-11),Vector2(x+12,y+11),Color("eb7154"),3)
	if unix:
		label(1040,29,home.config.admin,18,ink,160,true,HORIZONTAL_ALIGNMENT_RIGHT)
	else:
		label(1048,697,"PL",17,muted,37,true)
		label(1140,687,last_time,17,ink,107,true,HORIZONTAL_ALIGNMENT_RIGHT)
		label(1140,707,Time.get_date_string_from_system(false),15,ink,107,false,HORIZONTAL_ALIGNMENT_RIGHT)
		line(Vector2(1268,669),Vector2(1268,712),muted,1)

func _draw() -> void:
	_bar()
	if context.has_area():
		box(context,paper,9,rule,10)
		var entries := ["Personalizacja","Ustawienia sieci",title(apps.find("Terminal" if unix else "Konsola")),"Pokaż pulpit"]
		for i in entries.size():
			var r := context_item(i)
			if r.has_point(ui.pointer.position):
				box(r,panel,6)
			label(r.position.x+14,r.position.y+26,entries[i],18,ink,205)
		return
	if not menu:
		if hover.begins_with("task"):
			var id := hover.to_int()
			var r := task(id)
			var tip := Rect2(80,r.position.y+6,180,40) if unix else Rect2(r.get_center().x-90,610,180,40)
			box(tip,paper,8,rule,5)
			label(tip.position.x,tip.position.y+27,title(id),17,ink,180,true,HORIZONTAL_ALIGNMENT_CENTER)
		return
	var menu_box := menu_rect()
	var p := menu_box.position
	box(menu_box,panel,15,rule,14)
	label(p.x+32,p.y+47,"Aplikacje" if unix else "Start",25,ink,170,true)
	label(p.x+346,p.y+45,home.image.name,18,muted,310,false,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in apps.size():
		var r := menu_item(i)
		if menu_index==i:
			box(r,paper,10,rule)
		icon(apps[i],r.get_center()-Vector2(0,11),46)
		label(r.position.x,r.position.y+94,title(i),17,ink,r.size.x,true,HORIZONTAL_ALIGNMENT_CENTER)
	line(p+Vector2(20,355),p+Vector2(670,355),rule,1)
	draw_circle(p+Vector2(48,397),21,accent,true,-1,true)
	label(p.x+28,p.y+404,home.config.admin.left(1).to_upper(),21,Color.WHITE,40,true,HORIZONTAL_ALIGNMENT_CENTER)
	label(p.x+84,p.y+395,home.config.admin,18,ink,166,true)
	label(p.x+84,p.y+416,home.config.host,15,muted,166)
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
	desktop.queue_redraw()
	for w in windows.values():
		w.palette()
		w.queue_redraw()
	ui.style_editor(dark)
	redraw()

func tick(delta: float) -> void:
	var time := Time.get_time_string_from_system(false).left(5)
	var net := Session.Media.uplink(ui.host,home.config)
	if time!=last_time or net!=home.net:
		last_time = time
		home.net = net
		redraw()
	var refresh_files := false
	for id in order:
		var w: Control = windows[id]
		if w.session.tick(delta):
			if not w.session.job:
				refresh_files = true
			w.queue_redraw()
			redraw()
	if refresh_files:
		files_changed()

func _focus(id: int) -> void:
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
		w.queue_redraw()
	else:
		ui.system = home
	if old!=-1:
		windows[old].queue_redraw()
	ui.update_focus()
	redraw()

func open_note(file: Dictionary) -> void:
	ui.set_note(file)
	launch(0)

func open_iso(file: Dictionary) -> void:
	launch(apps.find("Puls USB"))
	windows[current].choose_source(file)

func files_changed() -> void:
	if ui.note and not Session.Files.locate(ui.host,ui.note):
		ui.set_note({})
	if clipboard and not Session.Files.locate(ui.host,clipboard):
		clipboard = {}
	for id in order:
		var w: Control = windows[id]
		w.session.refresh()
		w.queue_redraw()
	redraw()

func launch(id: int) -> void:
	if not windows.has(id):
		var w: Control
		match apps[id]:
			"Pliki": w = preload("res://scripts/file_window.gd").new()
			"Przeglądarka": w = preload("res://scripts/web_window.gd").new()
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
	context = Rect2()
	menu = not menu
	menu_index = 0
	drag = ""
	ui.update_focus()
	redraw()

func context_item(i: int) -> Rect2:
	return Rect2(context.position+Vector2(5,5+i*40),Vector2(220,40))

func right_click(p: Vector2) -> void:
	var target := _pointed(p)
	if not menu and target.begins_with("window"):
		var id := target.to_int()
		var w: Control = windows[id]
		_focus(id)
		if w.has_method("context_at"):
			w.context_at(p-w.position)
	elif not menu and target=="":
		_focus(-1)
		var extent := Vector2(230,170)
		context = Rect2(p.clamp(work.position,work.end-extent),extent)
	else:
		context = Rect2()
	redraw()

func _pointed(p: Vector2) -> String:
	if start_button().has_point(p):
		return "start"
	if tray().has_point(p):
		return "tray"
	for id in apps.size():
		if task(id).has_point(p):
			return "task"+str(id)
	if not unix and p.x>=1266 and p.y>=660:
		return "desktop"
	for i in range(order.size()-1,-1,-1):
		var w: Control = windows[order[i]]
		if w.visible and w.get_rect().has_point(p):
			return "window"+str(order[i])
	for id in shortcuts:
		if shortcut(id).has_point(p):
			return "icon"+str(id)
	return ""

func motion(p: Vector2) -> void:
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
		for id in apps.size():
			if menu_item(id).has_point(p) and menu_index!=id:
				menu_index = id
				queue_redraw()
		return
	var target := _pointed(p)
	if target!=hover:
		if target.begins_with("icon") or hover.begins_with("icon"):
			desktop.queue_redraw()
		hover = target
		queue_redraw()

func press(p: Vector2) -> bool:
	if context.has_area():
		for i in 4:
			if context_item(i).has_point(p):
				match i:
					0:
						launch(4)
						windows[4].personal = true
						windows[4].queue_redraw()
					1: launch(3)
					2: launch(apps.find("Terminal" if unix else "Konsola"))
					3: show_desktop()
				break
		context = Rect2()
		redraw()
		return true
	if menu:
		for id in apps.size():
			if menu_item(id).has_point(p):
				launch(id)
				return true
		if power_button(false).has_point(p):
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
		launch(3)
	elif target=="desktop":
		show_desktop()
	elif target.begins_with("task"):
		if current==id:
			hide_app(id)
		else:
			launch(id)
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
		_focus(-1)
	return true

func key(event: InputEventKey) -> void:
	if context.has_area():
		context = Rect2()
		redraw()
	var code := event.keycode
	if code==KEY_F3:
		if not event.echo:
			toggle_menu()
	elif menu:
		if code in [KEY_ENTER,KEY_KP_ENTER]:
			launch(menu_index)
		elif code in [KEY_LEFT,KEY_RIGHT,KEY_DOWN,KEY_UP,KEY_TAB]:
			var step: int = {KEY_LEFT:-1,KEY_RIGHT:1,KEY_UP:-5,KEY_DOWN:5}.get(code,1)
			menu_index = posmod(menu_index+step,apps.size())
			queue_redraw()
	elif event.ctrl_pressed and code==KEY_D:
		show_desktop()
	elif code==KEY_TAB and current>=0 and windows[current].get("prompt"):
		windows[current].key(event)
	elif code==KEY_TAB and (current<0 or ui.system.editing==""):
		if not event.echo:
			var step := -1 if event.shift_pressed else 1
			if event.ctrl_pressed and order.size()>1:
				launch(order[0] if step>0 else order[-2])
			else:
				launch(posmod(maxi(current,0)+step,apps.size()))
	elif current!=-1 and code==KEY_F4:
		hide_app(current,true)
	elif current!=-1 and code==KEY_F11:
		if not event.echo:
			windows[current].toggle_max()
	elif current==0:
		ui.push_input(event.duplicate(),true)
	elif current!=-1:
		windows[current].key(event)
