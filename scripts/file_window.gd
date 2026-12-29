extends "res://scripts/desktop_window.gd"
## Explorer and the read-only ISO picker both browse the actual mounted media.
const Files := Session.Files
const Shares := preload("res://scripts/network_shares.gd")
const TOOLS := ["Nowy folder","Nowy TXT","Kopiuj","Wytnij","Wklej","Zmień nazwę","Usuń","Uprawnienia","Udostępnij"]
var directory := {}
var selected := {}
var offset := 0
var prompt := ""
var buffer := ""
var replace := false
var popup := Rect2()
var last_hit := 0
var picking := false
var notice := ""
var network_view := false
var exports_view := false
var mounted := false
var nearby := []
var network_time := 0.0
const Discovery := preload("res://scripts/network_discovery.gd")

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	directory = session.disk.root

func places() -> Array:
	var result := [{"name":"Ten komputer" if not unix else "Komputer","item":{},"icon":"Sprzęt"},
		{"name":"Dysk systemowy","item":session.disk.root,"icon":"Pliki"}]
	for name_text in ["Pobrane","Dokumenty","Obrazy","Pulpit"]:
		var folder := Files.named(session.disk.root,name_text)
		if folder.get("kind")=="folder":
			result.append({"name":name_text,"item":folder,"icon":"Pliki"})
	if session.disk.config.directory and session.disk.has("sysvol"):
		result.append({"name":"SYSVOL","item":session.disk.sysvol,"icon":"Pliki"})
		result.append({"name":"NETLOGON","item":session.disk.netlogon,"icon":"Sieć"})
	for port in Session.Media.sticks(ui.host):
		result.append({"name":ui.host.target_label(port),"item":Files.root(ui.host.medium(port)),"icon":"Puls USB"})
	if not picking:
		result.append({"name":"Sieć","item":{},"icon":"Sieć","network":true})
	return result

func show_exports() -> void:
	browse({})
	network_view = true
	exports_view = true
	nearby = []
	refresh_network(1.0)

func show_network(message := "") -> void:
	browse({})
	network_view = true
	nearby = []
	refresh_network(1.0)
	notice = message

func disconnect_rect() -> Rect2:
	return Rect2(size.x-213,59,190,31)

func refresh_network(delta: float) -> void:
	network_time -= delta
	if network_time>0:
		return
	network_time = 1.0
	var devices: Array = shell.shares.accessible() if exports_view else Discovery.scan(ui.host)
	if exports_view and not shell.shares.boot:
		show_network(shell.shares.reason)
		return
	if devices!=nearby:
		selected = {}
		nearby = devices
		notice = ""
	queue_redraw()

func entries() -> Array:
	if network_view:
		return nearby
	var result := []
	if directory:
		if not Files.readable(Files.locate(ui.host,directory)):
			return []
		for item in directory.items:
			if not picking or item.kind=="folder" or (item.kind=="iso" and item.name.to_lower().ends_with(".iso")):
				result.append(item)
		result.sort_custom(func(a,b):
			if (a.kind=="folder")!=(b.kind=="folder"):
				return a.kind=="folder"
			return a.name.naturalnocasecmp_to(b.name)<0)
	else:
		for slot in Files.slots(ui.host):
			var media: Dictionary = ui.host.medium(slot)
			result.append(Files.root(media))
			for volume in media.get("volumes",[]):
				result.append(volume.root)
		if not picking:
			result.append_array(shell.shares.maps)
			var client: Control = shell.client()
			if client:
				for kind in ["ftp","iscsi"]:
					if kind in client.links and client.alive(kind):
						result.append(client.volume(kind).root)
	return result

func browse(folder: Dictionary, highlight := {}) -> void:
	var info := Files.locate(ui.host,folder)
	if folder and not Files.readable(info):
		shell.permissions.alert("Brak prawa odczytu lub wejścia do folderu.")
		return
	editing_path = false
	network_view = false
	exports_view = false
	mounted = info.has("remote")
	directory = folder
	selected = highlight
	offset = 0
	last_hit = 0
	popup = Rect2()
	prompt = ""
	notice = ""
	if highlight:
		var list := entries()
		offset = maxi(0,_index(list)-capacity()+1)
	queue_redraw()

func up() -> void:
	if exports_view:
		show_network()
	elif network_view:
		browse({})
	elif directory:
		var info := Files.locate(ui.host,directory)
		if info.has("protocol") and not info.parent:
			browse({})
		elif mounted and (not info or not info.parent):
			show_exports()
		else:
			browse(info.get("parent",{}),directory if info else {})

func capacity() -> int:
	return maxi(1,int((size.y-236)/39.0))

func _index(list: Array) -> int:
	for i in list.size():
		if is_same(selected,list[i]):
			return i
	return -1

func item_rect(i: int) -> Rect2:
	return Rect2(215,178+i*39,size.x-240,37)

func place_rect(i: int) -> Rect2:
	var step := minf(39,(size.y-202)/11)
	return Rect2(14,150+i*step,185,step-1)

func tool_rect(i: int) -> Rect2:
	var width := (size.x-32)/tool_count()
	return Rect2(16+width*i,101,width-3,35)

func action_rect() -> Rect2:
	return Rect2(size.x-184,101,161,35)

func cancel_rect() -> Rect2:
	return Rect2(size.x-336,101,139,35)

func dialog_button(yes: bool) -> Rect2:
	return Rect2(size.x/2+(48 if yes else -132),size.y/2+49,159,40)

func popup_item(i: int) -> Rect2:
	return Rect2(popup.position+Vector2(5,5+i*34),Vector2(180,34))

func _sync_directory() -> void:
	if directory and not Files.readable(Files.locate(ui.host,directory)):
		if mounted:
			if shell.shares.valid():
				show_exports()
				notice = "Udział lub folder jest niedostępny."
			else:
				show_network(shell.shares.reason)
		else:
			browse({})
			notice = "Folder lub nośnik jest niedostępny."
	if selected and _index(entries())<0:
		selected = {}
		prompt = ""
		popup = Rect2()

const Paths := preload("res://scripts/explorer_paths.gd")
var pending_path := []
var editing_path := false

func _path() -> String:
	if directory and Files.locate(ui.host,directory).has("protocol"):
		return Files.path(ui.host,directory)
	return Paths.address(self)

func after_login() -> void:
	var parts := pending_path
	pending_path = []
	show_exports()
	if not parts:
		return
	var share: String = parts.pop_front()
	for entry in nearby:
		if entry.name.to_lower()==share.to_lower() and shell.shares.enter(entry.share):
			Paths.follow(self,entry.share.folder,parts)
			return
	notice = "Udział nie istnieje lub nie masz uprawnień."

func edit_path() -> void:
	if not picking and app=="Pliki":
		editing_path = true
		buffer = _path()
		replace = true
		notice = "Wpisz ścieżkę i zatwierdź Enterem."

func map_rect() -> Rect2:
	return Rect2(size.x-377,59,157,31)

func drive_target() -> Dictionary:
	if mounted:
		return shell.shares.mapped()
	return selected if selected.get("kind")=="network" else {}

func open_drive(drive: Dictionary) -> void:
	Paths.open_drive(self,drive)
	queue_redraw()

func tool_count() -> int:
	return TOOLS.size()-int(unix)

func _draw() -> void:
	_chrome()
	_browser()

func _browser() -> void:
	_sync_directory()
	var list := entries()
	offset = clampi(offset,0,maxi(0,list.size()-capacity()))
	chip(Rect2(15,57,51,35),"↑",false,network_view or not directory.is_empty())
	box(Rect2(76,57,size.x-92,35),panel,6,rule)
	var connected: bool = (mounted or exports_view) and not shell.shares.boot.is_empty()
	var drive := drive_target()
	var width: float = size.x-(480 if mounted or drive else (320 if connected else 120))
	var address := buffer+"▏" if editing_path else _path()
	label(90,81,address.right(maxi(8,int(width/10))),17,tint if editing_path else ink,width)
	if (mounted or drive) and not Files.locate(ui.host,directory).has("protocol"):
		chip(map_rect(),"Odłącz dysk" if drive else ("Zamontuj" if unix else "Mapuj dysk"),not drive)
	if connected:
		chip(disconnect_rect(),"Rozłącz SMB")
	if network_view:
		var title := "Udostępnione foldery" if exports_view else "Urządzenia w sieci lokalnej"
		label(23,126,title+"    •    "+str(nearby.size()),19,tint,size.x-248,true)
		chip(action_rect(),"Odśwież",true)
	elif picking:
		label(23,126,"Wybierz obraz ISO",19,tint,size.x-360,true)
		chip(cancel_rect(),"Anuluj")
		chip(action_rect(),"Wybierz ISO",true,selected.get("kind")=="iso")
	else:
		for i in tool_count():
			chip(tool_rect(i),TOOLS[i],i==0,allowed(i))
	box(Rect2(10,144,194,size.y-194),panel,7)
	var links := places()
	for i in links.size():
		var r := place_rect(i)
		var dest: Dictionary = links[i].item
		if (mounted and links[i].get("network",false)) or (links[i].get("network",false)==network_view and (is_same(dest,directory) or (not dest and not directory))):
			box(r,paper,6,rule)
		icon(links[i].icon,Vector2(34,r.get_center().y),22)
		label(53,r.get_center().y+6,links[i].name,16,ink,140)
	if network_view:
		_draw_network()
		return
	label(231,167,"Nazwa",16,muted,200,true)
	label(size.x-305,167,"Typ",16,muted,128,true)
	var show_state: bool = not directory and not picking and not shell.shares.maps.is_empty()
	label(size.x-145,167,"Rozmiar / stan" if show_state else "Rozmiar",16,muted,125,true)
	for i in mini(list.size()-offset,capacity()):
		var item: Dictionary = list[offset+i]
		var r := item_rect(i)
		var y := r.get_center().y
		var focus := is_same(item,selected)
		if focus or r.has_point(ui.pointer.position-position):
			box(r,panel,6,tint if focus else rule)
		var kind: String = item.kind
		var text: String = item.name
		var symbol: String = {"folder":"Pliki","docx":"Word","xlsx":"Excel","pdf":"Czytnik PDF","iso":"ISO","installer":"Instalator"}.get(kind,"Notatnik")
		var description: String = {"installer":"Instalator","folder":"Folder","iso":"Obraz ISO","text":"Dokument tekstowy","docx":"Dokument DOCX","xlsx":"Arkusz XLSX","pdf":"Dokument PDF","loader":"EFI","payload":"Obraz instalacji"}.get(kind,"Plik")
		if kind=="text" and item.name.get_extension().to_lower() in ["cmd","bat","ps1"]:
			description = "Skrypt "+item.name.get_extension().to_upper()
		if kind=="text" and item.name.get_extension().to_lower()=="csv": description = "Dane CSV"
		var length := ""
		if kind=="network":
			text = item.name+"   "+item.host+" / "+item.share
			description = "Dysk sieciowy"
			length = "Online" if item.online else "Offline"
			symbol = "Sieć"
		elif not directory and Files.locate(ui.host,item).has("protocol"):
			var source := Files.locate(ui.host,item)
			text = source.remote
			symbol = "Sieć"
			description = "Witryna FTP" if source.protocol=="ftp" else "Dysk iSCSI"
			length = "%d GB" % source.media.gb if source.media.has("gb") else "Online"
		elif not directory:
			var mount := Files.locate(ui.host,item)
			var slot: String = mount.slot
			symbol = "Puls USB" if slot.begins_with("usb") else "Sprzęt"
			text = ui.host.target_label(slot)+"   •   "+Session.Hardware.label_of(ui.host._slots[slot].comp)
			description = "Pendrive" if symbol=="Puls USB" else "Dysk"
			if mount.media.has("partition"):
				text = ui.host.target_label(slot)+"   /   P%d" % mount.media.partition
				if mount.media.has("label"):
					text = mount.media.label+"   •   "+text
				description = ("System" if mount.media.has("edition") else "Dane")+"   •   "+mount.media.fs
				length = "%d GB" % mount.media.gb
		elif kind=="folder" and not mounted and Shares.published(session.disk,item):
			description = "Udostępniony"
		elif kind=="installer":
			description = "Program "+item.format.to_upper() if item.format!="deb" else "Pakiet DEB"
			length = Files.Software.size_text(item.package)
		elif kind in ["iso","payload"]:
			length = Session.Media.IMAGES[item.image].size
		elif kind in ["pdf","docx","xlsx"]:
			length = "%d B" % Files.byte_size(item)
		elif kind=="text":
			length = "%d B" % item.text.to_utf8_buffer().size()
		icon(symbol,Vector2(236,y),25)
		label(260,y+6,text,17,ink,size.x-581,focus)
		label(size.x-305,y+6,description,16,muted,156)
		label(size.x-145,y+6,length,16,muted,121)
	if list.is_empty():
		label(232,222,"Brak folderów i obrazów ISO" if picking else "Folder jest pusty",18,muted,400)
	if list.size()>capacity():
		var height := capacity()*39.0
		box(Rect2(size.x-21,178,6,height),panel,3)
		box(Rect2(size.x-21,178+height*offset/list.size(),6,height*capacity()/list.size()),muted,3)
	var info := "Liczba elementów: %d    •    " % list.size()
	info += "Kliknij lub naciśnij Enter, aby otworzyć." if session.config.single_click else "Kliknij dwukrotnie lub naciśnij Enter, aby otworzyć."
	if not directory and selected and selected.kind!="network":
		var volume: Dictionary = Files.locate(ui.host,selected).media
		if volume.has("gb"):
			info = "Wolne miejsce   •   %.2f GB z %d GB" % [Files.available_bytes(volume)/1000000000.0,volume.gb]
	if shell.clipboard and not picking:
		info = ("Wycięto" if shell.cutting else "Skopiowano")+"   •   "+shell.clipboard.name
	if directory and not Files.writable(Files.locate(ui.host,directory)):
		info = "Tylko do odczytu   •   "+info
	_footer(notice if notice!="" else info)
	if popup.has_area():
		box(popup,paper,9,rule,10)
		for i in tool_count():
			var r := popup_item(i)
			if r.has_point(ui.pointer.position-position):
				box(r,panel,5)
			label(r.position.x+12,r.position.y+23,TOOLS[i],16,ink if allowed(i) else muted,160)
	if prompt!="":
		_dialog()

func _draw_network() -> void:
	if exports_view:
		label(231,167,"Nazwa udziału",16,muted,300,true)
		label(size.x-230,167,"Dostęp do folderu",16,muted,205,true)
		for i in mini(nearby.size()-offset,capacity()):
			var item: Dictionary = nearby[offset+i]
			var r := item_rect(i)
			var y := r.get_center().y
			var focus := is_same(item,selected)
			if focus or r.has_point(ui.pointer.position-position):
				box(r,panel,6,tint if focus else rule)
			icon("Pliki",Vector2(236,y),25)
			label(260,y+6,item.name,17,ink,size.x-502,focus)
			label(size.x-230,y+6,"Modyfikacja" if item.level==2 else "Odczyt",16,tint,205,true)
		if not nearby:
			label(232,222,"To konto nie ma dostępnych udziałów.",18,muted,size.x-265)
		_footer(notice if notice else "Wybierz folder. Prawa do plików mogą być bardziej ograniczone.")
		return
	label(231,167,"Nazwa",16,muted,200,true)
	label(size.x-380,167,"Typ",16,muted,155,true)
	label(size.x-200,167,"IPv4 / interfejs",16,muted,170,true)
	for i in mini(nearby.size()-offset,capacity()):
		var item: Dictionary = nearby[offset+i]
		var r := item_rect(i)
		var y := r.get_center().y
		var focus := is_same(item,selected)
		if focus or r.has_point(ui.pointer.position-position):
			box(r,panel,6,tint if focus else rule)
		icon("Drukarki" if item.has("printer_id") else ("Sprzęt" if item.type in ["Serwer","Komputer"] else "Sieć"),Vector2(236,y),25)
		label(260,y+6,item.name,17,ink,size.x-655,focus)
		var linked: bool = item.has("id") and shell.shares.sessions.values().any(func(link): return is_instance_valid(link.peer) and link.peer.get_instance_id()==item.id)
		label(size.x-380,y+6,item.type+(" • SMB" if linked else ""),16,tint if linked else muted,172)
		label(size.x-200,y+6,item.info,16,muted,170)
	if nearby.is_empty():
		var online := Session.Media.lan_up(ui.host) or Discovery.association(ui.host)!=""
		label(232,222,"Nie znaleziono innych urządzeń." if online else "Brak połączenia z siecią lokalną.",18,muted,size.x-265)
	_footer(notice if notice else selected.get("detail","Kliknij komputer lub serwer, żeby połączyć się z jego udziałami SMB."))

func _dialog() -> void:
	var p := size/2
	box(Rect2(1,47,size.x-2,size.y-48),Color("09122b60"),6)
	box(Rect2(p-Vector2(250,123),Vector2(500,241)),paper,12,rule,12)
	label(p.x-219,p.y-78,prompt,22,ink,427,true)
	if prompt=="Usuń":
		label(p.x-219,p.y-33,selected.name,18,ink,438,true)
		label(p.x-219,p.y+5,"Usunąć ten element razem z zawartością?",18,muted,440)
	else:
		box(Rect2(p-Vector2(219,50),Vector2(438,47)),panel,6,tint)
		label(p.x-206,p.y-20,buffer+"▏",18,ink,410)
		label(p.x-216,p.y+28,notice,16,muted,435)
	chip(dialog_button(false),"Anuluj")
	chip(dialog_button(true),"Usuń" if prompt=="Usuń" else "Zapisz",true)

func allowed(i: int) -> bool:
	if network_view or selected.get("kind")=="network" or i>=tool_count():
		return false
	if i==8:
		return not mounted and not picking and directory and selected.get("kind")=="folder"
	if i==7:
		return not mounted and not picking and not selected.is_empty()
	if mounted and i in [0,1,3,4,5,6] and not Files.writable(Files.locate(ui.host,directory)):
		return false
	return not picking and directory and (i<2 or (shell.clipboard if i==4 else selected))

func tool(i: int) -> void:
	if network_view:
		return
	last_hit = 0
	popup = Rect2()
	if selected and i in [3,5,6] and Files.fixed(session.disk,selected):
		notice = "To jest folder systemowy."
		return
	if not allowed(i):
		if mounted:
			notice = "Uprawnienia i udziały zmienisz na komputerze źródłowym." if i>=7 else "Ta operacja jest niedostępna."
		return
	notice = ""
	match i:
		8: shell.sharing.manage(selected)
		7: shell.permissions.open(selected)
		0,1,5,6:
			prompt = TOOLS[i]
			buffer = selected.name if i>=5 else ""
			replace = true
		2,3:
			shell.clipboard = selected
			shell.cutting = i==3
		4:
			notice = Files.paste(ui.host,directory,shell.clipboard,shell.cutting)
			if notice=="":
				selected = directory.items.back()
				offset = maxi(0,_index(entries())-capacity()+1)
				if shell.cutting:
					shell.clipboard = {}
				notice = "Wklejono   •   "+selected.name
				shell.files_changed()

func commit() -> void:
	var filename := buffer.strip_edges()
	match prompt:
		"Usuń":
			notice = Files.remove(ui.host,selected)
			if notice=="":
				selected = {}
			else:
				prompt = ""
		"Zmień nazwę": notice = Files.rename_item(ui.host,selected,filename)
		"Nowy folder","Nowy TXT":
			if prompt=="Nowy TXT" and filename!="" and not filename.to_lower().ends_with(".txt") and not (filename.get_extension().to_lower() in ["bat","cmd","ps1","csv"] and not unix):
				filename += ".txt"
			var item := Files.folder(filename) if prompt=="Nowy folder" else Files.text_file(filename)
			notice = Files.put(ui.host,directory,item)
			if notice=="":
				selected = item
	if notice=="":
		prompt = ""
		offset = maxi(0,_index(entries())-capacity()+1)
		shell.files_changed()

func open_item() -> void:
	last_hit = 0
	if not selected:
		return
	if network_view:
		if exports_view and selected.has("share"):
			if shell.shares.enter(selected.share):
				browse(selected.share.folder)
				shell.files_changed()
			else:
				refresh_network(1.0)
				notice = "Udział jest niedostępny."
		elif not exports_view and selected.has("printer_id"):
			shell.launch(4)
			var settings: Control = shell.windows[4]
			settings.open_printers()
			var panel_view = settings.printers
			panel_view.adding = not panel_view.Printers.find(session.disk,selected.info)
			panel_view.address = selected.info
			panel_view.select(selected.info)
		elif not exports_view and selected.has("id"):
			pending_path = []
			shell.sharing.connect_to(self,selected)
		return
	if selected.kind=="network":
		open_drive(selected)
		return
	if mounted and selected.kind in ["iso","installer"]:
		notice = "Skopiuj plik na lokalny dysk, aby go uruchomić."
		return
	if not Files.readable(Files.locate(ui.host,selected)):
		shell.permissions.alert("Brak uprawnień do odczytu lub wejścia.")
		return
	match selected.kind:
		"folder": browse(selected)
		"iso": shell.open_iso(selected)
		"installer": shell.open_package(selected)
		"text": shell.open_note(selected)
		"pdf": shell.open_pdf(selected)
		"docx","xlsx": shell.open_office(selected)
		_: notice = "Plik instalatora systemu."

func scroll(amount: int) -> void:
	if not prompt and not popup.has_area():
		offset = clampi(offset+amount,0,maxi(0,entries().size()-capacity()))
		queue_redraw()

func context_at(p: Vector2) -> void:
	if network_view or app!="Pliki" or prompt or picking or p.x<210 or p.y<175:
		return
	var list := entries()
	selected = {}
	for i in mini(capacity(),list.size()-offset):
		if item_rect(i).has_point(p):
			selected = list[i+offset]
	var extent := Vector2(190,10+tool_count()*34)
	popup = Rect2(p.clamp(Vector2(0,48),size-extent),extent)
	queue_redraw()

func activate(p: Vector2) -> void:
	_sync_directory()
	_click(p)
	changed()

func _click(p: Vector2) -> void:
	if prompt:
		if dialog_button(true).has_point(p):
			commit()
		elif dialog_button(false).has_point(p):
			prompt = ""
			notice = ""
		return
	if popup.has_area():
		for i in tool_count():
			if popup_item(i).has_point(p):
				tool(i)
				break
		popup = Rect2()
		return
	notice = ""
	editing_path = false
	var drive := drive_target()
	if (mounted or drive) and not Files.locate(ui.host,directory).has("protocol") and map_rect().has_point(p):
		if drive:
			shell.shares.unmount(drive)
			if not mounted:
				selected = {}
			notice = "Usunięto mapowanie dysku."
		else:
			notice = shell.shares.mount()
		shell.files_changed()
		return
	if (mounted or exports_view) and shell.shares.boot and disconnect_rect().has_point(p):
		shell.shares.end_session()
		show_network("Rozłączono sesję SMB.")
		shell.files_changed()
		return
	if Rect2(76,57,size.x-92,35).has_point(p):
		edit_path()
		return
	if Rect2(15,57,51,35).has_point(p):
		up()
		return
	if network_view:
		if action_rect().has_point(p):
			refresh_network(1.0)
	elif picking:
		if cancel_rect().has_point(p):
			picking = false
		elif action_rect().has_point(p) and selected.get("kind")=="iso":
			open_item()
	else:
		for i in tool_count():
			if tool_rect(i).has_point(p):
				tool(i)
				return
	var links := places()
	for i in links.size():
		if place_rect(i).has_point(p):
			browse(links[i].item)
			if links[i].get("network",false):
				network_view = true
				refresh_network(1.0)
			return
	var list := entries()
	for i in mini(capacity(),list.size()-offset):
		if item_rect(i).has_point(p):
			var now := Time.get_ticks_msec()
			var double: bool = last_hit>0 and is_same(selected,list[i+offset]) and now-last_hit<session.config.double_ms
			selected = list[i+offset]
			last_hit = now
			if network_view or double or session.config.single_click:
				open_item()
			return

func key(event: InputEventKey) -> void:
	_sync_directory()
	var code := event.keycode
	popup = Rect2()
	if not prompt and event.ctrl_pressed and code==KEY_L:
		edit_path()
	elif editing_path:
		if code in [KEY_ENTER,KEY_KP_ENTER]:
			editing_path = false
			notice = ""
			Paths.navigate(self,buffer)
		elif code in [KEY_TAB,KEY_ESCAPE]:
			editing_path = false
			notice = ""
		elif code==KEY_BACKSPACE or (event.unicode>=32 and event.unicode!=127):
			if replace:
				buffer = ""
			buffer = buffer.left(-1) if code==KEY_BACKSPACE else (buffer+String.chr(event.unicode)).left(1024)
			replace = false
	elif prompt:
		if code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			commit()
		elif code==KEY_TAB:
			prompt = ""
			notice = ""
		elif prompt!="Usuń":
			if code==KEY_BACKSPACE:
				buffer = "" if replace else buffer.left(-1)
				replace = false
			elif event.unicode>=32 and event.unicode!=127:
				buffer = (("" if replace else buffer)+String.chr(event.unicode)).left(64)
				replace = false
	elif code in [KEY_UP,KEY_DOWN]:
		var list := entries()
		if list:
			var index := posmod(_index(list)+(1 if code==KEY_DOWN else -1),list.size())
			selected = list[index]
			offset = clampi(offset,maxi(0,index-capacity()+1),index)
	elif not event.echo:
		if code in [KEY_ENTER,KEY_KP_ENTER]:
			if event.alt_pressed:
				tool(7)
			else:
				open_item()
		elif code==KEY_BACKSPACE:
			up()
		elif code==KEY_DELETE:
			tool(6)
		elif code==KEY_F2:
			tool(5)
		elif event.ctrl_pressed:
			match code:
				KEY_C: tool(2)
				KEY_X: tool(3)
				KEY_V: tool(4)
				KEY_N: tool(0 if event.shift_pressed else 1)
	changed()
