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

const Ops := preload("res://scripts/file_operations.gd")
var trash := false
var saving := false
var marks := []
var range_start := {}
var box_from := Vector2.ZERO
var marquee := Rect2()
var prior := []
var drag_files := []
var open_on_release := false

func compact() -> bool:
	return size.x<785 and not network_view

func left_edge() -> int:
	return 164 if compact() else 215

func second_rect() -> Rect2:
	return Rect2(size.x-153,57,137,35)

func select_only(item: Dictionary) -> void:
	marks.clear()
	selected = item
	range_start = item

func picked() -> Array:
	return marks.duplicate() if marks else ([selected] if selected else [])

func marked(item: Dictionary) -> bool:
	return is_same(selected,item) or marks.any(func(it):return is_same(it,item))

func mark_all(list: Array) -> void:
	marks = list.duplicate()
	selected = marks[-1] if marks else {}
	last_hit = 0

func choose(item: Dictionary,ctrl: bool,shift: bool) -> void:
	if shift and range_start:
		var list := entries()
		var a := list.find_custom(func(it):return is_same(it,range_start))
		var b := list.find_custom(func(it):return is_same(it,item))
		if a>=0 and b>=0:
			mark_all(list.slice(mini(a,b),maxi(a,b)+1))
			selected = item
			return
	if ctrl:
		var group := picked()
		var i := group.find_custom(func(it):return is_same(it,item))
		if i<0: group.append(item)
		else: group.remove_at(i)
		mark_all(group)
		range_start = item
	else: select_only(item)

func extend_box(p: Vector2) -> void:
	if not marquee.has_area() and box_from.distance_to(p)<5: return
	open_on_release = false
	var end := p.clamp(Vector2(left_edge(),177),size-Vector2(24,44))
	marquee = Rect2(box_from,end-box_from).abs().grow(1)
	var list := entries()
	var group := prior.duplicate()
	for i in mini(capacity(),list.size()-offset):
		var item: Dictionary = list[i+offset]
		if marquee.intersects(item_rect(i)) and not group.any(func(x):return is_same(x,item)): group.append(item)
	mark_all(group)
	queue_redraw()

func end_box() -> void:
	drag_files = []
	marquee = Rect2()
	prior = []
	if open_on_release and selected: open_item()
	open_on_release = false
	queue_redraw()

func empty_bin() -> void:
	var all := entries()
	if all:
		mark_all(all)
		prompt = "Opróżnij Kosz"
	else: notice = "Kosz jest pusty."
	queue_redraw()

func restore_bin() -> void:
	if not selected: return
	notice = Ops.change_bin(ui.host,picked(),true)
	if not notice:
		select_only({})
		shell.files_changed()
	queue_redraw()

func bin_button(i: int) -> Rect2:
	var span := (size.x-30)/3
	return Rect2(16+i*span,101,span-5,35)

func bin_action(i: int) -> void:
	if i==0: restore_bin()
	elif i==1 and selected: prompt = "Usuń trwale"
	elif i==2: empty_bin()

func select_destination() -> void:
	if not directory: return
	get_parent().save_to(directory)


func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	directory = session.disk.root
	if app=="Pliki": minimum.x = 590

func places() -> Array:
	if trash: return [{"name":"Kosz","item":{},"icon":"Kosz"}]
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
	if not picking and not saving:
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
	if trash: return Ops.bin(ui.host).map(func(r):return r.entry.file)
	if network_view:
		return nearby
	var result := []
	if directory:
		if not Files.readable(Files.locate(ui.host,directory)):
			return []
		for item in directory.items:
			if saving and item.kind!="folder": continue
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
		if not picking and not saving:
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
	select_only(highlight)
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
	if trash: return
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
	return Rect2(left_edge(),178+i*39,size.x-left_edge()-25,37)

func place_rect(i: int) -> Rect2:
	var step := minf(39,(size.y-202)/11)
	return Rect2(14,150+i*step,left_edge()-30,step-1)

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
	if trash and not selected: prompt = ""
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
	if marks:
		var list := entries()
		marks = marks.filter(func(m):return list.any(func(x):return is_same(m,x)))
	if selected and _index(entries())<0:
		selected = marks[-1] if marks else {}
		prompt = ""
		popup = Rect2()

const Paths := preload("res://scripts/explorer_paths.gd")
var pending_path := []
var editing_path := false

func _path() -> String:
	if trash: return "Kosz"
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
	if not picking and not trash and app=="Pliki":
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
	var allow_second := app=="Pliki" and not picking and not saving and not (mounted or drive or connected)
	if allow_second: chip(second_rect(),"Obok siebie" if id==shell.SECOND else "Drugie okno")
	var width: float = size.x-(480 if mounted or drive else (320 if connected else (255 if allow_second else 120)))
	var address := buffer+"▏" if editing_path else _path()
	label(90,81,address.right(maxi(8,int(width/10))),17,tint if editing_path else ink,width)
	if (mounted or drive) and not Files.locate(ui.host,directory).has("protocol"):
		chip(map_rect(),"Odłącz dysk" if drive else ("Zamontuj" if unix else "Mapuj dysk"),not drive)
	if connected:
		chip(disconnect_rect(),"Rozłącz SMB")
	if trash:
		for i in 3: chip(bin_button(i),["Przywróć","Usuń trwale","Opróżnij Kosz"][i],i==0,not list.is_empty() if i==2 else not selected.is_empty())
	elif saving:
		label(23,126,"Wybierz folder pobierania",18,tint,size.x-360,true)
		chip(cancel_rect(),"Anuluj")
		chip(action_rect(),"Zapisz tutaj",true,not directory.is_empty())
	elif network_view:
		var title := "Udostępnione foldery" if exports_view else "Urządzenia w sieci lokalnej"
		label(23,126,title+"    •    "+str(nearby.size()),19,tint,size.x-248,true)
		chip(action_rect(),"Odśwież",true)
	elif picking:
		label(23,126,"Wybierz obraz ISO",19,tint,size.x-360,true)
		chip(cancel_rect(),"Anuluj")
		chip(action_rect(),"Wybierz ISO",true,selected.get("kind")=="iso")
	else:
		for i in tool_count():
			var short_names := ["+ Folder","+ TXT","Kopiuj","Wytnij","Wklej","Nazwa","Usuń","Prawa","Udział"]
			chip(tool_rect(i),short_names[i] if compact() else TOOLS[i],i==0,allowed(i))
	box(Rect2(10,144,left_edge()-21,size.y-194),panel,7)
	var links := places()
	for i in links.size():
		var r := place_rect(i)
		var dest: Dictionary = links[i].item
		if (mounted and links[i].get("network",false)) or (links[i].get("network",false)==network_view and (is_same(dest,directory) or (not dest and not directory))):
			box(r,paper,6,rule)
		icon(links[i].icon,Vector2(34,r.get_center().y),22)
		var caption: String = links[i].name
		if compact():
			caption = {"Ten komputer":"Komputer","Dysk systemowy":"System"}.get(caption,caption)
		label(53,r.get_center().y+6,caption,16,ink,left_edge()-68)
	if network_view:
		_draw_network()
		return
	label(left_edge()+16,167,"Nazwa",16,muted,200,true)
	if not compact(): label(size.x-305,167,"Lokalizacja" if trash else "Typ",16,muted,145,true)
	var records := Ops.bin(ui.host) if trash else []
	var show_state: bool = not directory and not picking and not shell.shares.maps.is_empty()
	label(size.x-145,167,("Rozmiar / stan" if show_state else "Wolne") if not directory and not trash else "Rozmiar",16,muted,125,true)
	for i in mini(list.size()-offset,capacity()):
		var item: Dictionary = list[offset+i]
		var r := item_rect(i)
		var y := r.get_center().y
		var focus := marked(item)
		if focus or r.has_point(ui.pointer.position-position):
			box(r,panel.lerp(accent,0.18) if focus else panel,6,tint if focus else rule)
		var kind: String = item.kind
		var text: String = item.name
		var symbol: String = {"folder":"Pliki","docx":"Word","xlsx":"Excel","pdf":"Czytnik PDF","iso":"ISO","installer":"Instalator"}.get(kind,"Notatnik")
		var description: String = {"installer":"Instalator","folder":"Folder","iso":"Obraz ISO","text":"Dokument tekstowy","docx":"Dokument DOCX","xlsx":"Arkusz XLSX","pdf":"Dokument PDF","loader":"EFI","payload":"Obraz instalacji"}.get(kind,"Plik")
		if kind=="text" and item.name.get_extension().to_lower() in ["cmd","bat","ps1"]:
			description = "Skrypt "+item.name.get_extension().to_upper()
		if kind=="text" and item.name.get_extension().to_lower()=="csv": description = "Dane CSV"
		var length := ""
		if trash:
			var record: Dictionary = records[offset+i]
			description = ui.host.target_label(record.slot)+"/"+"/".join(record.entry.path)
			length = Files.size_text(Files.byte_size(item))
		elif kind=="network":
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
		if not directory and not trash and kind!="network":
			var media: Dictionary = Files.locate(ui.host,item).media
			if media.has("gb"):
				var free := maxi(0,Files.available_bytes(media))
				var fill := clampf(1.0-free/(media.gb*1e9),0,1)
				length = Files.size_text(free)+" / "+str(media.gb)+" GB" if free>=1000000000 else Files.size_text(free)
				var track := Rect2(left_edge()+45,y+11,size.x-left_edge()-(200 if compact() else 364),4)
				box(track,rule,2)
				box(Rect2(track.position,Vector2(maxf(2,track.size.x*fill),4)),accent if fill<0.9 else Color("de594a"),2)
		icon(symbol,Vector2(left_edge()+21,y),25)
		label(left_edge()+45,y+(3 if not directory else 6),text,16,ink,size.x-left_edge()-(200 if compact() else 366),focus)
		if not compact(): label(size.x-305,y+6,description,16,muted,156)
		label(size.x-145,y+6,length,16,muted,125)
	if marquee.has_area(): box(marquee,Color(accent,0.17),1,tint)
	if list.is_empty():
		label(232,222,"Kosz jest pusty" if trash else ("Brak folderów i obrazów ISO" if picking else "Folder jest pusty"),18,muted,400)
	if list.size()>capacity():
		var height := capacity()*39.0
		box(Rect2(size.x-21,178,6,height),panel,3)
		box(Rect2(size.x-21,178+height*offset/list.size(),6,height*capacity()/list.size()),muted,3)
	var info := "Liczba elementów: %d    •    " % list.size()
	info += "Kliknij lub naciśnij Enter, aby otworzyć." if session.config.single_click else "Kliknij dwukrotnie lub naciśnij Enter, aby otworzyć."
	if not trash and not directory and selected and selected.kind!="network":
		var volume: Dictionary = Files.locate(ui.host,selected).media
		if volume.has("gb"):
			info = "Wolne miejsce   •   %.2f GB z %d GB" % [Files.available_bytes(volume)/1000000000.0,volume.gb]
	if shell.clipboard and not picking and not saving:
		info = ("Wycięto" if shell.cutting else "Skopiowano")+"   •   "+(str(shell.clip_items.size())+" elementów" if shell.clip_items.size()>1 else shell.clipboard.name)
	if trash: info = "Elementów w Koszu • %d    /    Opróżnij Kosz, aby zwolnić miejsce." % list.size()
	if marks.size()>1:
		var total := 0
		for file in marks: total += Files.byte_size(file)
		info = "Zaznaczono %d z %d    •    " % [marks.size(),list.size()]+Files.size_text(total)
	if saving and directory:
		var media: Dictionary = Files.locate(ui.host,directory).media
		info = Files.path(ui.host,directory)
		if media.has("gb"): info = "Wolne • "+Files.size_text(maxi(0,Files.available_bytes(media)))+"    /    "+info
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
	if size.x>=785: label(size.x-380,167,"Typ",16,muted,155,true)
	label(size.x-200,167,"IPv4 / interfejs",16,muted,170,true)
	for i in mini(nearby.size()-offset,capacity()):
		var item: Dictionary = nearby[offset+i]
		var r := item_rect(i)
		var y := r.get_center().y
		var focus := is_same(item,selected)
		if focus or r.has_point(ui.pointer.position-position):
			box(r,panel,6,tint if focus else rule)
		icon("Drukarki" if item.has("printer_id") else ("Sprzęt" if item.type in ["Serwer","Komputer"] else "Sieć"),Vector2(236,y),25)
		label(260,y+6,item.name,17,ink,size.x-(655 if size.x>=785 else 470),focus)
		var linked: bool = item.has("id") and shell.shares.sessions.values().any(func(link): return is_instance_valid(link.peer) and link.peer.get_instance_id()==item.id)
		if size.x>=785: label(size.x-380,y+6,item.type+(" • SMB" if linked else ""),16,tint if linked else muted,172)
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
	if prompt=="Usuń" or trash:
		label(p.x-219,p.y-33,selected.name if marks.size()<2 else "Liczba elementów • "+str(marks.size()),18,ink,438,true)
		var permanent: bool = trash or mounted or Files.locate(ui.host,directory).get("chain",[{}])[0].has("sysvol")
		label(p.x-219,p.y+5,"Usunąć trwale razem z zawartością?" if permanent else "Przenieść do Kosza razem z zawartością?",18,muted,440)
	else:
		box(Rect2(p-Vector2(219,50),Vector2(438,47)),panel,6,tint)
		label(p.x-206,p.y-20,buffer+"▏",18,ink,410)
		label(p.x-216,p.y+28,notice,16,muted,435)
	chip(dialog_button(false),"Anuluj")
	chip(dialog_button(true),"Usuń" if prompt=="Usuń" or trash else "Zapisz",true)

func allowed(i: int) -> bool:
	if trash or saving or (marks.size()>1 and i in [5,7,8]): return false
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
			shell.clip_items = picked()
			shell.clipboard = shell.clip_items[0]
			shell.cutting = i==3
		4:
			shell.paste_files(self)

func commit() -> void:
	var filename := buffer.strip_edges()
	match prompt:
		"Usuń","Usuń trwale","Opróżnij Kosz":
			notice = Ops.change_bin(ui.host,picked(),false) if trash else Ops.discard(ui.host,picked())
			if not notice: select_only({})
			prompt = ""
		"Zmień nazwę": notice = Files.rename_item(ui.host,selected,filename)
		"Nowy folder","Nowy TXT":
			if prompt=="Nowy TXT" and filename!="" and not filename.to_lower().ends_with(".txt") and not (filename.get_extension().to_lower() in ["bat","cmd","ps1","csv"] and not unix):
				filename += ".txt"
			var item := Files.folder(filename) if prompt=="Nowy folder" else Files.text_file(filename)
			notice = Files.put(ui.host,directory,item)
			if notice=="":
				select_only(item)
	if notice=="":
		prompt = ""
		offset = maxi(0,_index(entries())-capacity()+1)
		shell.files_changed()

func open_item() -> void:
	if trash: return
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
	if network_view or app!="Pliki" or prompt or picking or p.x<left_edge() or p.y<175:
		return
	var list := entries()
	var hit := {}
	for i in mini(capacity(),list.size()-offset):
		if item_rect(i).has_point(p): hit = list[i+offset]
	if not hit or not marked(hit): select_only(hit)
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
	if trash:
		for i in 3:
			if bin_button(i).has_point(p):
				bin_action(i)
				return
	if saving:
		if cancel_rect().has_point(p): hide()
		elif action_rect().has_point(p): select_destination()
		if p.y<144 and p.y>=100: return
	if app=="Pliki" and not mounted and not drive_target() and not exports_view and second_rect().has_point(p):
		shell.extra_files(shell.SECOND,directory)
		return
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
	var multi := (trash or directory) and not network_view and not picking and not saving
	drag_files = []
	if multi and Rect2(left_edge()-8,174,size.x-left_edge(),size.y-217).has_point(p):
		shell.drag = "select"
		box_from = p
		prior = picked() if shell.mouse_ctrl else []
		open_on_release = false
	for i in mini(capacity(),list.size()-offset):
		if item_rect(i).has_point(p):
			var now := Time.get_ticks_msec()
			var double: bool = last_hit>0 and is_same(selected,list[i+offset]) and now-last_hit<session.config.double_ms
			var modified: bool = multi and (shell.mouse_ctrl or shell.mouse_shift)
			if multi and not trash:
				drag_files = picked() if marked(list[i+offset]) else [list[i+offset]]
			choose(list[i+offset],multi and shell.mouse_ctrl,multi and shell.mouse_shift)
			last_hit = 0 if modified else now
			if not modified and (network_view or double or session.config.single_click):
				if multi: open_on_release = true
				else: open_item()
			return
	if multi and shell.drag=="select" and not shell.mouse_ctrl: select_only({})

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
		elif prompt!="Usuń" and not trash:
			if code==KEY_BACKSPACE:
				buffer = "" if replace else buffer.left(-1)
				replace = false
			elif event.unicode>=32 and event.unicode!=127:
				buffer = (("" if replace else buffer)+String.chr(event.unicode)).left(64)
				replace = false
	elif saving and code in [KEY_TAB,KEY_ESCAPE]:
		hide()
	elif saving and event.ctrl_pressed and code==KEY_ENTER:
		select_destination()
	elif event.ctrl_pressed and code==KEY_A and (directory or trash) and not network_view and not picking and not saving:
		mark_all(entries())
	elif trash and code==KEY_DELETE:
		bin_action(1)
	elif trash and code in [KEY_ENTER,KEY_KP_ENTER]:
		restore_bin()
	elif code in [KEY_UP,KEY_DOWN]:
		var list := entries()
		if list:
			var index := posmod(_index(list)+(1 if code==KEY_DOWN else -1),list.size())
			choose(list[index],false,event.shift_pressed and not picking and not saving and not network_view)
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
				KEY_E:
					if app=="Pliki": shell.extra_files(shell.SECOND,directory)
	changed()
