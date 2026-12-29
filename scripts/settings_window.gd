extends "res://scripts/desktop_window.gd"
## Controls change this machine's OS only.
const TABS := ["Administracja","Personalizacja","Sieć i Internet","Pulpit","Aplikacje","Urządzenia","Konta"]
const DESKTOP := [
	["Małe ikony","small_icons"],["Pokaż pliki i foldery na pulpicie","show_files"],
	["Otwieraj pliki jednym kliknięciem","single_click"],["Sekundy na zegarze","seconds"],
	["Pokaż datę","date"],["Rozmiar tekstu w Notatniku","editor_size",[18,21,25,30,36]," px"],
	["Folder pobierania w przeglądarce","download_folder",["Pobrane","Pulpit","Dokumenty"],""]
]
const INPUTS := [
	["Prędkość myszy","mouse_speed",[0.5,0.75,1.0,1.25,1.5,2.0],"×"],
	["Rozmiar wskaźnika","pointer_size",[0.75,1.0,1.25,1.5,2.0],"×"],
	["Czas dwukliku","double_ms",[300,400,500,650,800]," ms"],
	["Przewijanie listy plików","scroll_rows",[1,2,3,5,8]," wierszy"],
	["Odwróć kierunek przewijania","invert_scroll"],["Przywróć ustawienia myszy","reset"]
]
const Accounts := Session.Media.Accounts
var remote_page := 0
var tab := 0
var personal: bool:
	get: return tab==1
var removing := false
var package_id := "puls"
const Software := Session.Software
var notice := ""

var printers := preload("res://scripts/printer_panel.gd").new()
var accounts := preload("res://scripts/account_panel.gd").new()

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	add_child(accounts)
	accounts.setup(ui)
	accounts.hide()
	add_child(printers)
	printers.setup(ui)

func settings_tab(index: int) -> Rect2:
	var span := (size.x-32)/TABS.size()
	return Rect2(16+index*span,62,span-3,39)

func select_tab(index: int) -> void:
	if index==7 and unix:
		return
	remote_page = 0
	if index==2:
		shell.launch(3)
		return
	session.editing = ""
	session.message = ""
	session.refresh()
	printers.hide()
	tab = index
	accounts.reset()
	accounts.visible = tab==6
	notice = ""
	removing = false
	choice = 0
	queue_redraw()

func _settings_tabs() -> void:
	for i in TABS.size():
		var r := settings_tab(i)
		var selected := tab==i
		if selected or r.has_point(ui.pointer.position-position):
			box(r,panel,6)
		if selected:
			box(Rect2(r.position.x+9,r.end.y-3,r.size.x-18,3),tint,1)
		label(r.position.x,r.position.y+26,TABS[i],17,tint if selected else ink,r.size.x,selected,HORIZONTAL_ALIGNMENT_CENTER)

func swatch(i: int) -> Rect2:
	var w := (size.x-94)*0.25
	return Rect2(26+(w+14)*i,169,w,w*0.5625)

func _personalize() -> void:
	label(28,145,"Tło pulpitu",21,ink,380,true)
	for i in 4:
		var r := swatch(i)
		var selected: bool = session.config.get("wallpaper",int(unix)+2*int(ui.server))==i
		if selected or choice==i:
			box(r.grow(5),tint if selected else muted,6)
		draw_texture_rect(Wallpapers.get_texture(i),r,false)
		label(r.position.x,r.end.y+32,["Fala","Zmierzch","Ocean","Północ"][i],17,ink,r.size.x,selected,HORIZONTAL_ALIGNMENT_CENTER)
	var y := size.y-125
	box(Rect2(22,y,size.x-44,60),panel,8,tint if choice==4 else rule)
	label(40,y+37,"Tryb ciemny",19,ink,300,true)
	_switch(Vector2(size.x-79,y+30),dark)
	_footer("Personalizacja jest zablokowana przez zasady grupy." if session.config.get("no_theme",false) else ("Tapetą zarządza administrator domeny." if session.disk.get("gpo_sources",{}).has("wallpaper") else "Wygląd jest zapisywany na dysku tej maszyny."))

func _theme_action(i: int) -> void:
	if session.config.get("no_theme",false) or (i!=4 and session.disk.get("gpo_sources",{}).has("wallpaper")):
		return
	choice = i
	if i==4:
		session.config.dark = not dark
	else:
		session.config.wallpaper = i
	shell.appearance()

func _draw() -> void:
	_chrome()
	_settings_tabs()
	match tab:
		0: _rows()
		7: draw_remote()
		1: _personalize()
		4: _programs()
		6:
			accounts.palette()
			accounts.queue_redraw()
		5:
			if printers.visible:
				printers.palette()
				printers.queue_redraw()
			else:
				_preferences()
		_: _preferences()

func device_button(i: int) -> Rect2:
	var span := (size.x-38)/3
	return Rect2(19+i*span,112,span-5,42)

func open_printers() -> void:
	select_tab(5)
	printers.open()
	queue_redraw()

func row_rect(i: int) -> Rect2:
	if tab==5:
		var step := (size.y-216)/INPUTS.size()
		return Rect2(19,163+i*step,size.x-38,step-4)
	if tab!=3:
		return super.row_rect(i)
	var step := (size.y-166)/DESKTOP.size()
	return Rect2(19,111+i*step,size.x-38,step-4)

func _preferences() -> void:
	if tab==5:
		for i in 3:
			chip(device_button(i),["Drukarki","Menedżer urządzeń","Zarządzanie dyskami"][i],i==0)
	var fields := DESKTOP if tab==3 else INPUTS
	for i in fields.size():
		var field: Array = fields[i]
		var r := row_rect(i)
		var y := r.get_center().y
		var active := choice==i
		if active or r.has_point(ui.pointer.position-position):
			box(r,panel,7)
		if active:
			box(Rect2(19,y-14,4,28),tint,2)
		label(38,y+7,field[0]+("   • GPO" if session.disk.get("gpo_sources",{}).has(field[1]) else ""),19,ink,size.x-290,active)
		if field[1]=="reset":
			chip(Rect2(size.x-214,y-19,175,38),"Przywróć")
		elif field.size()==2:
			_switch(Vector2(size.x-73,y),session.config[field[1]])
		else:
			chip(Rect2(size.x-214,y-19,175,38),str(session.config[field[1]])+field[3]+"    ›")
	_footer("Zmiany obowiązują od razu. Kliknij wiersz lub wybierz go strzałkami i naciśnij Enter.")

func _preference(i: int) -> void:
	var field: Array = (DESKTOP if tab==3 else INPUTS)[i]
	var k: String = field[1]
	if session.disk.get("gpo_sources",{}).has(k):
		return
	var config := session.config
	if k=="reset":
		config.merge({"mouse_speed":1.0,"pointer_size":1.0,"scroll_rows":2,"double_ms":500,"invert_scroll":false},true)
	elif field.size()==2:
		config[k] = not config[k]
	else:
		var options: Array = field[2]
		config[k] = options[(options.find(config[k])+1)%options.size()]
	choice = i
	shell.apply_devices()
	changed()

func app_rect(i: int) -> Rect2:
	var cols := 6 if shell.app_count()>10 else 5
	var span := (size.x-48)/cols
	var height := minf(94,(size.y-317)/ceilf(float(shell.app_count())/cols))
	return Rect2(24+i%cols*span,154+floori(float(i)/cols)*height,span-7,height-6)

func product_rect(i: int) -> Rect2:
	return Rect2(33+i*49,size.y-135,45,52)

func choose_package(i: int) -> void:
	package_id = Software.native(unix)[i]
	choice = shell.app_count()
	removing = false
	notice = ""
	queue_redraw()

func package_rect() -> Rect2:
	return Rect2(size.x-218,size.y-131,175,44)

func abort_rect() -> Rect2:
	return Rect2(size.x-354,size.y-131,125,44)

func _programs() -> void:
	label(28,137,"Skróty na pulpicie",20,ink,size.x-260,true)
	label(size.x-270,137,"Kliknij, aby dodać lub usunąć",16,muted,240,false,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in shell.app_count():
		var r := app_rect(i)
		var pinned: bool = i in shell.shortcuts
		var hot: bool = r.has_point(ui.pointer.position-position) or choice==i
		box(r,panel if pinned else paper,8,tint if hot else rule)
		icon(shell.apps[i],r.get_center()-Vector2(0,11),minf(34,r.size.y-32))
		if pinned:
			draw_circle(r.position+Vector2(r.size.x-16,15),6,tint,true,-1,true)
		label(r.position.x+4,r.end.y-14,shell.title(i),16,ink,r.size.x-8,pinned,HORIZONTAL_ALIGNMENT_CENTER)
	var y := size.y-109
	box(Rect2(23,y-45,size.x-46,90),panel,8,rule)
	var products := Software.native(unix)
	var installed := package_id in Software.installed(session.config)
	for i in products.size():
		var r := product_rect(i)
		box(r,paper,6,tint if products[i]==package_id else rule)
		icon(Software.PRODUCTS[products[i]].name,r.get_center(),30)
	var name_text := Software.label(package_id)
	var width := size.x-(606 if removing else 472)
	label(240,y-3,name_text,20,ink,width,true)
	var desc := "Zainstalowano   •   "+Software.size_text(package_id) if installed else "Dostępny na "+("puls.com" if package_id=="puls" else Software.SITE)
	label(240,y+24,"Odinstalować program?" if removing else desc,16,muted,width)
	if removing:
		chip(abort_rect(),"Anuluj",choice>shell.app_count())
	chip(package_rect(),("Potwierdź" if removing else "Odinstaluj") if installed else "Otwórz stronę",choice==shell.app_count())
	_footer(notice if notice!="" else "Kropka oznacza skrót na pulpicie. Usunięcie skrótu zachowuje program.")

func _application(i: int) -> void:
	notice = ""
	choice = i
	if i<shell.app_count():
		removing = false
		shell.toggle_shortcut(i)
	elif i>shell.app_count():
		removing = false
		choice = shell.app_count()
	elif package_id not in Software.installed(session.config):
		shell.visit_tools(package_id)
	elif not removing:
		removing = true
		choice += 1
	else:
		removing = false
		ui.authorize("Odinstalowanie "+Software.label(package_id),_uninstall.bind(package_id))
	changed()

func _uninstall(key: String) -> void:
	notice = "Odinstalowano "+Software.label(key)+"." if shell.remove_package(key) else "Najpierw zakończ operację lub zapisz otwarty dokument."
	choice = shell.app_count()
	changed()

func activate(p: Vector2) -> void:
	for i in TABS.size():
		if settings_tab(i).has_point(p):
			select_tab(i)
			return
	match tab:
		0:
			if row_rect(1).has_point(p) and session.editing=="":
				select_tab(6)
			else:
				super.activate(p)
		7:
			for i in 10:
				if remote_button(i).has_point(p):
					remote_action(i)
					return
		6: accounts.activate(p)
		1:
			for i in 4:
				if swatch(i).has_point(p):
					_theme_action(i)
			if Rect2(22,size.y-125,size.x-44,60).has_point(p):
				_theme_action(4)
		4:
			for i in shell.app_count():
				if app_rect(i).has_point(p):
					_application(i)
					return
			for i in Software.native(unix).size():
				if product_rect(i).has_point(p):
					choose_package(i)
					return
			if package_rect().has_point(p):
				_application(shell.app_count())
			elif removing and abort_rect().has_point(p):
				_application(shell.app_count()+1)
		_:
			if tab==5:
				if printers.visible:
					printers.press(p)
					queue_redraw()
					return
				for i in 3:
					if device_button(i).has_point(p):
						if i==0:
							open_printers()
						else:
							shell.open_devices("devmgmt.msc" if i==1 else "diskmgmt.msc")
						return
			for i in (DESKTOP.size() if tab==3 else INPUTS.size()):
				if row_rect(i).has_point(p):
					_preference(i)
					return

func key(event: InputEventKey) -> void:
	var code := event.keycode
	if printers.visible:
		printers.key(event)
		queue_redraw()
		return
	if tab==7:
		if code in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN]:
			choice = posmod(choice+(1 if code in [KEY_DOWN,KEY_RIGHT] else -1),10)
			queue_redraw()
		elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			remote_action(choice)
		elif code==KEY_BACKSPACE:
			select_tab(0)
		return
	if tab==6 and not (event.ctrl_pressed and code in [KEY_LEFT,KEY_RIGHT]):
		accounts.key(event)
		return
	if tab==4 and choice>=shell.app_count() and code in [KEY_LEFT,KEY_RIGHT] and not event.ctrl_pressed:
		var products := Software.native(unix)
		choose_package(posmod(products.find(package_id)+(1 if code==KEY_RIGHT else -1),products.size()))
	elif code in [KEY_LEFT,KEY_RIGHT] and session.editing=="":
		var tabs := [0,1,3,4,5,6]
		select_tab(tabs[posmod(tabs.find(tab)+(1 if code==KEY_RIGHT else -1),tabs.size())])
	elif tab==0:
		if session.row==1 and session.editing=="" and code in [KEY_ENTER,KEY_KP_ENTER]:
			select_tab(6)
		else:
			super.key(event)
	elif code in [KEY_UP,KEY_DOWN]:
		var count: int = shell.app_count()+1+int(removing) if tab==4 else (5 if personal else (DESKTOP.size() if tab==3 else INPUTS.size()))
		choice = posmod(choice+(1 if code==KEY_DOWN else -1),count)
		queue_redraw()
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		match tab:
			1: _theme_action(choice)
			4: _application(choice)
			_: _preference(choice)

func remote_button(i: int) -> Rect2:
	var x := floorf(size.x*0.49)
	match i:
		0,1: return Rect2(26,174+68*i,x-44,60)
		2: return Rect2(26,370,x-44,40)
		3: return Rect2(x+10,418,45,38)
		4: return Rect2(size.x-78,418,45,38)
		5: return Rect2(size.x-168,114,142,40)
	return Rect2(x+10,188+(i-6)*55,size.x-x-42,51)

func draw_remote() -> void:
	var cfg := session.config
	var users: Array = session.disk.users.values()
	var pages := maxi(1,ceili(users.size()/4.0))
	remote_page = mini(remote_page,pages-1)
	var x := floorf(size.x*0.49)
	label(26,144,"Ustawienia pulpitu zdalnego",24,ink,size.x-225,true)
	chip(remote_button(5),"‹  Wstecz",choice==5)
	for i in 2:
		var r := remote_button(i)
		var forced: bool = cfg.get("deny_remote" if i==0 else "force_nla",false)
		var active: bool = cfg.remote if i==0 else (forced or cfg.get("nla",true))
		box(r,panel,8,tint if choice==i else rule)
		label(38,r.position.y+24,"Pulpit zdalny" if i==0 else "Wymagaj NLA",18,ink,r.size.x-90,true)
		var desc := "Dostęp do tego komputera" if i==0 else "Uwierzytelnianie na poziomie sieci"
		label(38,r.position.y+46,"Zarządzane przez zasady grupy" if forced else desc,14,muted,r.size.x-88)
		_switch(Vector2(r.end.x-40,r.get_center().y),active)
	label(28,330,cfg.host+"   •   TCP 3389",17,ink,x-44,true)
	label(28,354,session.service_state(true),16,tint,x-44)
	chip(remote_button(2),"Otwórz reguły zapory",choice==2)
	label(28,436,"Administratorzy mają dostęp domyślnie.",15,muted,x-44)
	label(28,458,"Odmowa w zasadach ma pierwszeństwo.",15,muted,x-44)
	label(x+10,178,"Użytkownicy pulpitu zdalnego",18,ink,size.x-x-38,true)
	for j in 4:
		var index := remote_page*4+j
		if index>=users.size():
			break
		var user: Dictionary = users[index]
		var r := remote_button(j+6)
		var member: bool = Accounts.REMOTE_GROUP in user.groups
		var reason := Accounts.remote_denial(session.disk,user)
		if not reason and cfg.remote:
			reason = Session.MSC.remote_error(ui.host,user,Session.Discovery.address(ui.host),true)
		box(r,panel,7,tint if choice==j+6 else rule)
		label(r.position.x+12,r.position.y+21,user.login,16,ink,r.size.x-123,true)
		label(r.position.x+12,r.position.y+41,reason if reason else Accounts.role(session.disk,user)+" • uprawniony",14,muted,r.size.x-120)
		var action := "Usuń" if member else "Dodaj"
		label(r.end.x-105,r.position.y+31,"Admin" if user.admin and not member else action,16,muted if user.admin and not member else tint,90,true,HORIZONTAL_ALIGNMENT_RIGHT)
	chip(remote_button(3),"‹",choice==3,remote_page>0)
	chip(remote_button(4),"›",choice==4,remote_page<pages-1)
	label(x+62,444,"%d / %d" % [remote_page+1,pages],16,muted,size.x-x-147,false,HORIZONTAL_ALIGNMENT_CENTER)
	_footer(notice if notice else "Dodaj lub usuń konto z grupy. Nowe konta utworzysz w zakładce Konta.")

func remote_action(i: int) -> void:
	choice = i
	notice = ""
	queue_redraw()
	var cfg := session.config
	if i==5:
		select_tab(0)
		return
	if i==2:
		shell.open_msc("wf.msc")
		return
	if i in [3,4]:
		remote_page = clampi(remote_page+(-1 if i==3 else 1),0,ceili(session.disk.users.size()/4.0)-1)
		return
	var user := {}
	var reason := ""
	var enable := false
	if i>=6:
		var index := remote_page*4+i-6
		if index>=session.disk.users.size():
			return
		user = session.disk.users.values()[index]
		enable = Accounts.REMOTE_GROUP not in user.groups
		if user.admin and enable:
			notice = "Administratorzy mają dostęp bez dodatkowego członkostwa."
			return
		reason = ("Dodaj do grupy • " if enable else "Usuń z grupy • ")+user.login
	else:
		if cfg.get("deny_remote" if i==0 else "force_nla",false):
			notice = "Ustawienie jest zarządzane przez zasady grupy."
			return
		enable = not (cfg.remote if i==0 else cfg.get("nla",true))
		reason = ("Włącz " if enable else "Wyłącz ")+("pulpit zdalny" if i==0 else "wymaganie NLA")
	ui.authorize(reason,apply_remote.bind(i,user,enable,reason))

func apply_remote(i: int,user: Dictionary,enable: bool,reason: String) -> void:
	if i==0:
		notice = Session.MSC.remote_setting(ui.host,enable)
	elif i==1:
		session.config.nla = enable
	elif is_same(session.disk.users.get(user.login),user):
		notice = Accounts.membership(session.disk,user,Accounts.REMOTE_GROUP,enable)
	else:
		notice = "Konto zostało usunięte."
	if not notice:
		notice = "Zapisano   •   "+reason
		Session.Media.log_event(session.disk,"Ochrona • "+session.config.admin+" • "+reason)
	shell.files_changed()
	queue_redraw()
