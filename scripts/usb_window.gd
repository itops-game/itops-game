extends "res://scripts/file_window.gd"
## Desktop imaging utility with a shared, read-only ISO file picker.
var choice_index := 1

func choose_source(file: Dictionary) -> void:
	if session.job or session.confirm:
		return
	picking = false
	session.source_file = file
	session.message = ""
	choice_index = 2
	queue_redraw()

func device_rect() -> Rect2:
	return Rect2(36,164,size.x-72,46)

func pick_rect() -> Rect2:
	return Rect2(size.x-213,250,177,47)

func start_rect() -> Rect2:
	return Rect2(size.x-237,size.y-113,201,48)

func _draw() -> void:
	_chrome()
	if session.job or session.confirm:
		_transfer()
		return
	if picking:
		_browser()
		return
	icon("Puls USB",Vector2(58,91),45)
	label(98,98,"Tworzenie nośnika rozruchowego",23,ink,size.x-150,true)
	label(37,149,"Urządzenie docelowe",17,muted,325,true)
	var slot: String = session.port
	var connected := slot in Session.Media.sticks(ui.host)
	var device := "Podłącz pendrive USB"
	if connected:
		var medium: Dictionary = ui.host.medium(slot)
		var old: String = medium.iso if Files.bootable(medium) else ""
		var description: String = Session.Media.IMAGES[old].name if old!="" else "Dane"
		device = ui.host.target_label(slot)+"     •     Pendrive 64 GB     /     "+description+"      ›"
	chip(device_rect(),device,choice_index==0,connected)
	label(37,239,"Obraz źródłowy",17,muted,325,true)
	var source := Files.path(ui.host,session.source_file)
	box(Rect2(36,250,size.x-263,47),panel,7,rule)
	label(49,280,"Wskaż plik .iso" if source=="" else source.right(61),17,ink,size.x-290)
	chip(pick_rect(),"Wybierz ISO…",choice_index==1)
	for i in 3:
		var x := 37+i*(size.x-74)/3
		label(x,344,["Partycjonowanie","System docelowy","Tryb zapisu"][i],16,muted,221)
		label(x,374,["GPT","UEFI   /   x64","Obraz ISO"][i],20,ink,221,true)
	var error := session.burn_error(session.source_file,slot)
	label(38,size.y-82,"Gotowy do zapisu" if error=="" else "Oczekiwanie na nośnik i obraz",19,tint,size.x-300,true)
	chip(start_rect(),"Rozpocznij",true,error=="")
	_footer(session.message if session.message!="" else (error if error!="" else "Zapis usunie wszystkie dane z wybranego pendrive’a."))

func _select(i: int) -> void:
	choice_index = i
	session.message = ""
	if i==0:
		var sticks := Session.Media.sticks(ui.host)
		if sticks:
			session.port = sticks[(sticks.find(session.port)+1)%sticks.size()]
	elif i==1:
		var folder := Files.named(session.disk.root,session.config.download_folder)
		browse(folder if folder.get("kind")=="folder" else session.disk.root)
		picking = true
	else:
		session.prepare_usb()
	changed()

func activate(p: Vector2) -> void:
	if session.job or session.confirm:
		for i in session.rows.size():
			if row_rect(i).has_point(p):
				session.activate(i)
				changed()
				return
	elif picking:
		super.activate(p)
	elif device_rect().has_point(p):
		_select(0)
	elif pick_rect().has_point(p):
		_select(1)
	elif start_rect().has_point(p):
		_select(2)

func key(event: InputEventKey) -> void:
	if session.job or session.confirm:
		session.key(event)
		changed()
	elif picking:
		if event.keycode==KEY_BACKSPACE and not directory:
			picking = false
			queue_redraw()
		else:
			super.key(event)
	elif event.keycode in [KEY_UP,KEY_DOWN]:
		choice_index = posmod(choice_index+(1 if event.keycode==KEY_DOWN else -1),3)
		queue_redraw()
	elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		_select(choice_index)
