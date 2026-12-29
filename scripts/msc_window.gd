extends "res://scripts/desktop_window.gd"
## Fenora management console. Rows are rebuilt from live virtual devices and profiles.
const Tools := Session.MSC
const Media := Session.Media
const Accounts := Media.Accounts
const Files := Media.Files
const Shares := preload("res://scripts/network_shares.gd")
const LEFT := 280
var section := "compmgmt.msc"
var entries := []
var offset := 0
var notice := ""
var headers := []
var filter_index := 0
var last_click := 0
var selected_id := ""
var disk: Dictionary
var cfg: Dictionary
var firewall := preload("res://scripts/firewall_console.gd").new()
var directory_console := preload("res://scripts/domain_console.gd").new()
var tools := {}
var wizard := preload("res://scripts/volume_dialog.gd").new()

func pages() -> Array:
	return ["devmgmt.msc","diskmgmt.msc"] if unix else tools.keys()

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	tools = Tools.snapins(ui.server)
	add_child(directory_console)
	directory_console.setup(self)
	disk = session.disk
	cfg = disk.config
	minimum = Vector2(940,556)
	size = Vector2(1088,616)
	position = (shell.work.get_center()-size/2).round()
	add_child(wizard)
	wizard.setup(ui)
	add_child(firewall)
	firewall.setup(ui)
	open_page("devmgmt.msc" if unix else section)

func firewall_modal() -> bool:
	return firewall.visible and (firewall.editor.visible or firewall.confirm!="")

func open_page(file: String) -> void:
	if file not in pages():
		return
	wizard.hide()
	directory_console.cancel()
	firewall.hide()
	firewall.editor.hide()
	section = file
	if section=="wf.msc":
		firewall.open()
	filter_index = 0
	choice = 0
	offset = 0
	last_click = 0
	selected_id = ""
	notice = ""
	refresh_list()

func add_row(key: String,title: String,state: String,extra: String,detail: String,actions := [],data := {}) -> void:
	entries.append({"key":key,"title":title,"state":state,"extra":extra,"detail":detail,"actions":actions,"data":data})

func tabs() -> Array:
	match section:
		"dsa.msc": return ["Konta","Grupy","Jednostki","Stacje"]
		"gpmc.msc": return ["Obiekty","Łącza","Osoba","Komputer","Zasoby","Wdrożenia","Skrypty"]
		"secpol.msc": return ["Konta","Logowanie"]
		"gpedit.msc": return ["System","USB","Sieć"]
		"fsmgmt.msc": return ["Udziały","Sesje"]
		"lusrmgr.msc": return ["Użytkownicy","Grupy"]
		"eventvwr.msc": return ["Wszystkie","System","Ochrona","Zadania"]
	return []

func flag(key: String,title: String,category: String,detail: String) -> void:
	var state: bool = cfg.get(key,false)
	add_row(key,title,_on(state),category,detail,[_switch_label(state)])

func number_policy(key: String,title: String,category: String,detail: String,initial: int,low: int,high: int,unit: String) -> void:
	add_row(key,title,str(cfg.get(key,initial))+unit,category,detail,["Zwiększ","Zmniejsz"],{"initial":initial,"low":low,"high":high,"unit":unit})

func security_policies() -> void:
	headers = ["Zasada lokalna","Ustawienie","Kategoria"]
	if filter_index==0:
		number_policy("password_min","Minimalna długość hasła","Hasła","Od 4 do 32 znaków. Dotyczy nowych haseł.",4,4,32," znaków")
		flag("complex","Wymagaj złożoności hasła","Hasła","Bez loginu. Trzy grupy spośród małych i wielkich liter, cyfr i symboli.")
		number_policy("password_history","Pamiętaj ostatnie hasła","Hasła","Liczba haseł, których nie można ponownie użyć. Zero wyłącza historię.",0,0,12,"")
		number_policy("lock_limit","Próg blokady konta","Blokada konta","Po tylu nieudanych logowaniach konto zostanie zablokowane. Zero wyłącza blokady.",0,0,20,"")
		number_policy("lock_minutes","Czas trwania blokady","Blokada konta","Okres blokady po przekroczeniu progu. Administrator może odblokować konto wcześniej.",5,1,60," min")
		number_policy("lock_reset","Resetuj licznik błędów po","Blokada konta","Po tym czasie od ostatniego błędu licznik kolejnych nieudanych logowań wraca do zera.",5,1,60," min")
	else:
		flag("audit_login","Inspekcja logowania","Inspekcja","Zapisuj próby logowania, odblokowania i uwierzytelnienia w dzienniku Ochrona.")
		flag("admins_only","Zdalnie tylko administratorzy","Prawa logowania","Odmów logowania przez pulpit zdalny kontom standardowym, nawet jeśli należą do grupy.")
		flag("deny_guests","Odmów gościom dostępu zdalnego","Prawa logowania","Odmowa dla grupy Goście ma pierwszeństwo przed pozostałymi uprawnieniami.")
		for user in disk.users.values():
			if Accounts.locked(disk,user):
				add_row("unlock:"+user.login,user.login,"Zablokowane","Konto lokalne","Usuń blokadę konta i wyzeruj licznik błędów.",["Odblokuj"],user)

func group_policies() -> void:
	headers = ["Konfiguracja komputera","Stan zasady","Kategoria"]
	match filter_index:
		0:
			flag("no_cmd","Zablokuj wiersz poleceń","System","Blokuje polecenia z Konsoli. Narzędzia MMC pozostają dostępne z menu Start.")
			flag("no_run","Usuń polecenie Uruchom","Menu Start","Blokuje otwieranie okna Uruchom skrótem Ctrl+R lub Win+R.")
			flag("no_install","Zablokuj instalację aplikacji","Instalator","Blokuje instalowanie nowych programów i przerywa trwające instalacje.")
			flag("no_theme","Zablokuj personalizację","Pulpit","Zabrania zmiany tła pulpitu i trybu ciemnego w ustawieniach.")
		1:
			flag("no_usb_write","Odmów zapisu na USB","Nośniki wymienne","Blokuje zapis plików i tworzenie nośników rozruchowych.")
			flag("no_usb_read","Odmów odczytu z USB","Nośniki wymienne","Blokuje odczyt plików z pendrive’a w tym systemie.")
			flag("no_usb_exec","Odmów uruchamiania z USB","Nośniki wymienne","Blokuje uruchamianie programów bezpośrednio z pendrive’a.")
		2:
			flag("deny_remote","Zabroń połączeń zdalnych","Pulpit zdalny","Zatrzymuje usługę i blokuje jej włączenie. Po zdjęciu blokady włącz usługę ręcznie.")
			flag("force_nla","Wymuś uwierzytelnianie NLA","Pulpit zdalny","Wymaga uwierzytelniania na poziomie sieci przed zestawieniem sesji.")

func refresh_list() -> void:
	entries = []
	headers = ["Nazwa","Stan","Szczegóły"]
	match section:
		"compmgmt.msc":
			headers = ["Narzędzie","Zakres","Polecenie"]
			for file in tools:
				if file!=section:
					add_row(file,tools[file][1],"Lokalny",file,tools[file][0]+"   •   "+cfg.host,["Otwórz"])
		"services.msc":
			headers = ["Nazwa wyświetlana","Stan","Typ uruchomienia"]
			for key in Tools.SERVICES:
				if key not in ["files","updates","remote"] and not session.image.server:
					continue
				var spec: Array = Tools.SERVICES[key]
				var mode := Tools.service_mode(cfg,key)
				var actions := ["Zatrzymaj","Uruchom ponownie","Zmień typ"] if cfg[key] else ["Uruchom","Zmień typ"]
				add_row(key,spec[0],"Uruchomiona" if cfg[key] else "Zatrzymana",Tools.START[mode],spec[1]+"   •   "+spec[2],actions)
		"devmgmt.msc": _devices()
		"diskmgmt.msc": _disks()
		"lusrmgr.msc": _accounts()
		"fsmgmt.msc": _shares()
		"eventvwr.msc": _events()
		"wf.msc":
			firewall.refresh()
		"secpol.msc": security_policies()
		"gpedit.msc": group_policies()
		"taskschd.msc":
			headers = ["Biblioteka zadań","Wyzwalacz","Ostatni wynik"]
			for key in Tools.JOBS:
				var job := Tools.schedule(disk,key)
				add_row(key,Tools.JOBS[key],Tools.TRIGGERS[job.mode],"Sukces" if job.has("ran") else "Brak",job.last,["Uruchom teraz","Zmień wyzwalacz","Dziennik"])
	if section in Tools.ServerSnap or section=="rsop.msc":
		directory_console.fill()
	var idx := entries.find_custom(func(row): return row.key==selected_id)
	_select(idx if idx>=0 else choice)
	queue_redraw()

func _on(value: bool) -> String:
	return "Włączona" if value else "Wyłączona"

func _switch_label(value: bool) -> String:
	return "Wyłącz" if value else "Włącz"

func _devices() -> void:
	headers = ["Urządzenie","Stan","Lokalizacja"]
	var printers := preload("res://scripts/printers.gd")
	for printer in printers.installed(disk):
		var online: bool = printers.reachable(ui.host,printer.ip)
		add_row("printer_"+printer.ip,printer.name,"Gotowa" if online else "Offline",printer.ip,"Drukarka sieciowa   •   IPP   •   Kolejka: %d" % printer.queue.size(),["Drukarki"])
	var host: Node = ui.host
	var lan: bool = host.bios_settings.get("lan",true)
	var active: bool = not cfg.get("lan_disabled",false)
	add_row("lan_disabled","Kontroler Ethernet",("Aktywny" if active else "Wyłączony") if lan else "Blokada BIOS","Sieć LAN","Łącze LAN   •   "+("Połączono" if Media.lan_up(host) else "Brak łącza"),[_switch_label(active),"Ustawienia sieci"] if lan else [])
	for slot in host._slots:
		var part: Dictionary = host._slots[slot]
		var comp: String = part.comp
		if comp=="":
			continue
		var actions := []
		var state := "Sprawne"
		var desc: String = host.target_label(slot)+"   •   "+Session.Hardware.label_of(comp)
		if part.get("faulty",false):
			state = "Błąd sprzętu"
		elif not host.bios_settings.get(slot,true):
			state = "Blokada BIOS"
		elif comp in ["wifi_pcie","wifi_usb"]:
			if not host.bios_settings.get("radio",true):
				state = "Blokada BIOS"
			else:
				var enabled: bool = not cfg.get("radio_disabled",false)
				state = "Aktywne" if enabled else "Wyłączone"
				actions = [_switch_label(enabled),"Ustawienia sieci"]
				desc += "   •   Ustawienie dotyczy wszystkich kart Wi-Fi."
		elif slot in Media.disks(host) or slot in Media.sticks(host):
			actions = ["Zarządzaj dyskami"]
		add_row(slot,Session.Hardware.label_of(comp),state,host.target_label(slot),desc,actions)

func _disks() -> void:
	headers = ["Dysk / partycja","System plików","Pojemność"]
	for slot in Media.disks(ui.host)+Media.sticks(ui.host):
		var medium: Dictionary = ui.host.medium(slot)
		var base: String = ui.host.target_label(slot)
		var model: String = Session.Hardware.label_of(ui.host._slots[slot].comp)
		for volume in [medium]+medium.get("volumes",[]):
			var part := "   /   P%d" % volume.partition if volume.has("partition") else ""
			var system := is_same(volume,disk)
			var gb := Tools.volume_size(ui.host,slot,volume)
			var capacity := "%d GB" % gb if gb else "—"
			var detail: String = model
			if gb:
				detail += "   •   %.2f GB wolnego" % Tools.free_space(ui.host,slot,volume)
			if system and volume.get("efi_gb",0)>0:
				detail += "   •   EFI %d GB" % volume.efi_gb
			var allowed: bool = slot in Files.slots(ui.host)
			if not allowed:
				detail += "   •   Inna instalacja systemu"
			var fs: String = volume.get("fs",("ext4" if unix else "NTFS") if system else ("USB" if slot in Media.sticks(ui.host) else "Dane"))
			var source := {"slot":slot,"medium":medium,"volume":volume}
			var actions := ["Otwórz"] if allowed else []
			if allowed and Tools.max_volume(ui.host,source)>0:
				actions.append("Nowa partycja")
			var name_text: String = volume.get("label",base+part)
			if system:
				name_text += "   (/)" if unix else "   (C:)"
			elif volume.has("label"):
				name_text += "   •   "+base+part
			add_row(slot+part,name_text,fs,capacity,detail,actions,source)
		if slot in Files.slots(ui.host) and medium.get("free_gb",0)>0:
			var source := {"slot":slot,"medium":medium,"volume":{}}
			var possible := Tools.max_volume(ui.host,source)>0
			var help := "Wybierz rozmiar, etykietę i system plików." if possible else "Osiągnięto limit partycji."
			add_row("unallocated" if is_same(medium,disk) else slot+"_free",base+"   /   Nieprzydzielone","—","%d GB" % medium.free_gb,help,["Nowa partycja"] if possible else [],source)

func _accounts() -> void:
	if filter_index==0:
		headers = ["Nazwa użytkownika","Typ konta","Sesja"]
		for user in disk.users.values():
			var groups := Accounts.Groups.memberships(disk,user)
			add_row(user.login,user.login,Accounts.role(disk,user),"Bieżąca" if user.login==cfg.admin else "—",", ".join(groups),["Właściwości","Członkostwo","Nowe konto"])
	else:
		headers = ["Grupa lokalna","Członkowie","Typ"]
		for group in Accounts.Groups.names(disk):
			var members := []
			for user in disk.users.values():
				if group in Accounts.Groups.memberships(disk,user):
					members.append(user.login)
			add_row(group,group,str(members.size()),"Automatyczna" if group in Accounts.Groups.AUTO else "Lokalna",", ".join(members) if members else "Brak członków.",["Członkostwo"])

func _shares() -> void:
	if filter_index==0:
		headers = ["Udział","Protokół","Reguły dostępu"]
		for share in Shares.exports(disk):
			if share.has("system"):
				add_row(share.name,share.name,"SMB","AD DS",Files.path(ui.host,share.folder),["Otwórz"],share)
				continue
			var info := Shares.origin(ui.host,share.folder)
			if not info:
				continue
			var own := Files.local_info(ui.host,share.folder)
			add_row(share.name,share.name,"SMB" if cfg.files else "Usługa wył.",str(share.grants.size()),Files.path(ui.host,share.folder) if own else "Folder innego profilu",["Uprawnienia","Otwórz","Zatrzymaj udział"] if own else ["Zatrzymaj udział"],share)
	else:
		headers = ["Komputer","Użytkownik","Protokół"]
		for entry in Tools.incoming(ui.host):
			var link = entry.link
			var active: String = link.active.get("name","Brak otwartego udziału")
			add_row(str(link.get_instance_id()),entry.host,link.login,"SMB",active,["Zakończ sesję"],entry)

func _events() -> void:
	headers = ["Zdarzenie","Dziennik","Data i godzina"]
	for event in disk.get("events",[]):
		var message: String = event.message
		var group := "System"
		if message.begins_with("Zadanie"):
			group = "Zadania"
		elif message.get_slice(" • ",0) in ["SMB","Uprawnienia","Ochrona","UAC","Zalogowano","Wylogowano"] or message.to_lower().contains("logowanie"):
			group = "Ochrona"
		if filter_index and group!=tabs()[filter_index]:
			continue
		add_row(event.time+message,message,group,event.time,message)

func _select(index: int) -> void:
	choice = clampi(index,0,maxi(0,entries.size()-1))
	selected_id = entries[choice].key if entries else ""
	offset = clampi(offset,maxi(0,choice-capacity()+1),mini(choice,maxi(0,entries.size()-capacity())))

func row_step() -> int:
	return 33 if section=="gpmc.msc" and filter_index==6 else 35

func capacity() -> int:
	return maxi(1,int((size.y-344)/row_step()))

func nav_rect(i: int) -> Rect2:
	var h := minf(38,(size.y-173)/pages().size())
	return Rect2(11,127+i*h,LEFT-21,h-2)

func tab_rect(i: int) -> Rect2:
	var span := 121 if section=="lusrmgr.msc" else 101
	return Rect2(size.x-18-(tabs().size()-i)*span,103,span-5,32)

func item_rect(i: int) -> Rect2:
	return Rect2(LEFT+14,179+i*row_step(),size.x-LEFT-32,row_step()-1)

func action_rect(i: int) -> Rect2:
	return Rect2(LEFT+28+i*184,size.y-99,176,39)

func refresh_rect() -> Rect2:
	return Rect2(size.x-137,55,118,32)

func share_rect() -> Rect2:
	return Rect2(LEFT+241,103,153,32)

func _draw() -> void:
	_chrome()
	if directory_console.visible:
		directory_console.palette()
		directory_console.size = size
		directory_console.queue_redraw()
	if firewall.visible:
		firewall.palette()
		firewall.queue_redraw()
		_footer(firewall.message if firewall.message else "wf.msc     •     ← →   Widok      ↑ ↓   Wybierz      Ins   Nowa reguła      Enter   Właściwości")
		return
	box(Rect2(1,48,size.x-2,46),panel)
	box(Rect2(1,94,LEFT-1,size.y-137),panel)
	line(Vector2(LEFT,94),Vector2(LEFT,size.y-42),rule,1)
	icon("Sprzęt",Vector2(28,71),24)
	label(49,77,cfg.host,17,ink,LEFT-60,true)
	label(LEFT+18,77,"System   /   Sprzęt" if unix else "Konsola   /   "+section,16,muted,size.x-LEFT-170)
	chip(refresh_rect(),"Odśwież   F5")
	label(21,116,"URZĄDZENIA" if unix else "DRZEWO KONSOLI",14,muted,240,true)
	for i in pages().size():
		var file: String = pages()[i]
		var nav := nav_rect(i)
		var active := file==section
		if active or nav.has_point(ui.pointer.position-position):
			box(nav,accent if active else rule,5)
		icon(tools[file][2],Vector2(nav.position.x+20,nav.get_center().y),minf(22,nav.size.y-2))
		label(nav.position.x+39,nav.get_center().y+6,tools[file][1],15 if ui.server else 16,Color.WHITE if active else ink,nav.size.x-44,active)
	var available := size.x-LEFT-40-tabs().size()*(121 if section=="lusrmgr.msc" else 101)
	label(LEFT+18,127,"GPO" if section=="gpmc.msc" else tools[section][0],21,ink,210 if section=="fsmgmt.msc" else available,true)
	for i in tabs().size():
		chip(tab_rect(i),tabs()[i],filter_index==i)
	if section=="fsmgmt.msc" and filter_index==0:
		chip(share_rect(),"Nowy udział…")
	var w := size.x-LEFT-32
	var cols := [LEFT+25,LEFT+20+w*0.49,LEFT+20+w*0.72]
	var widths := [w*0.49-15,w*0.23-10,w*0.28-12]
	box(Rect2(LEFT+14,143,w,34),panel,4)
	for j in 3:
		label(cols[j],166,headers[j],15,muted,widths[j],true)
	offset = mini(offset,maxi(0,entries.size()-capacity()))
	for i in mini(entries.size()-offset,capacity()):
		var entry: Dictionary = entries[offset+i]
		var r := item_rect(i)
		var active := offset+i==choice
		if active or r.has_point(ui.pointer.position-position):
			box(r,panel,4,tint if active else rule)
		for j in 3:
			var value: String = [entry.title,entry.state,entry.extra][j]
			label(cols[j],r.position.y+23,value,16,tint if active and j==0 else ink,widths[j],active and j==0)
	if entries.size()>capacity():
		var height := float(capacity()*row_step())
		box(Rect2(size.x-12,179,5,height),panel,2)
		box(Rect2(size.x-12,179+height*offset/entries.size(),5,height*capacity()/entries.size()),muted,2)
	if entries:
		var entry: Dictionary = entries[choice]
		box(Rect2(LEFT+13,size.y-164,w,117),panel,8,rule)
		var detail: String = entry.detail
		var split := maxi(48,int((w-32)/9.3))
		if detail.length()>split:
			var at := detail.rfind(" ",split)
			if at>split/2:
				split = at
		label(LEFT+28,size.y-137,detail.left(split),16,ink,w-30)
		label(LEFT+28,size.y-116,detail.substr(split).strip_edges(),16,ink,w-30)
		for i in entry.actions.size():
			chip(action_rect(i),entry.actions[i],i==0)
	else:
		label(LEFT+26,222,"Brak pozycji w tym widoku.",18,muted,w-40)
	var hint := "↑ ↓   Wybierz     •     Enter   Pierwsza akcja     •     ← →   Zmień narzędzie"
	_footer(notice if notice else "%d / %d     •     %s" % [choice+1 if entries else 0,entries.size(),hint])

func scroll(amount: int) -> void:
	if directory_console.visible:
		directory_console.cycle(amount)
		return
	if firewall.visible:
		firewall.scroll(amount)
		return
	if wizard.visible:
		return
	_select(choice+amount)
	queue_redraw()

func select_tab(index: int) -> void:
	if section=="gpmc.msc" and filter_index==0 and entries and entries[choice].data.has("rules"):
		directory_console.gpo = entries[choice].data
	filter_index = index
	selected_id = ""
	choice = 0
	offset = 0
	notice = ""
	last_click = 0
	refresh_list()

func activate(p: Vector2) -> void:
	if directory_console.visible:
		directory_console.press(p)
		return
	if firewall.visible:
		firewall.press(p)
		return
	if wizard.visible:
		wizard.press(p)
		return
	for i in pages().size():
		if nav_rect(i).has_point(p):
			open_page(pages()[i])
			return
	for i in tabs().size():
		if tab_rect(i).has_point(p):
			select_tab(i)
			return
	if refresh_rect().has_point(p):
		notice = "Odświeżono widok."
		refresh_list()
		return
	if section=="fsmgmt.msc" and filter_index==0 and share_rect().has_point(p):
		shell.browse_folder(disk.root)
		shell.windows[shell.current].notice = "Zaznacz lokalny folder i kliknij Udostępnij."
		return
	if not entries:
		return
	for i in mini(capacity(),entries.size()-offset):
		if item_rect(i).has_point(p):
			var now := Time.get_ticks_msec()
			var double: bool = last_click>0 and now-last_click<cfg.double_ms and choice==offset+i
			last_click = now
			notice = ""
			_select(offset+i)
			if double:
				perform(0)
			queue_redraw()
			return
	for i in entries[choice].actions.size():
		if action_rect(i).has_point(p):
			perform(i)
			return

func key(event: InputEventKey) -> void:
	if directory_console.visible:
		directory_console.key(event)
		return
	if firewall.visible:
		firewall.key(event)
		return
	if wizard.visible:
		wizard.key(event)
		return
	var code := event.keycode
	notice = ""
	if code in [KEY_LEFT,KEY_RIGHT]:
		var keys := pages()
		open_page(keys[posmod(keys.find(section)+(1 if code==KEY_RIGHT else -1),keys.size())])
	elif code in [KEY_UP,KEY_DOWN]:
		scroll(1 if code==KEY_DOWN else -1)
	elif code in [KEY_PAGEUP,KEY_PAGEDOWN]:
		scroll(capacity() if code==KEY_PAGEDOWN else -capacity())
	elif code==KEY_F5:
		refresh_list()
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		perform(0)
	queue_redraw()

func perform(index: int) -> void:
	if not entries or index>=entries[choice].actions.size():
		return
	var entry: Dictionary = entries[choice]
	var action: String = entry.actions[index]
	notice = ""
	last_click = 0
	if section in Tools.ServerSnap or section=="rsop.msc":
		directory_console.perform(entry,action)
		return
	if section in ["gpedit.msc","secpol.msc"] and entry.key in disk.get("gpo_sources",{}):
		notice = "Ustawienie narzucone przez obiekt GPO • "+disk.gpo_sources[entry.key]
		queue_redraw()
		return
	match section:
		"compmgmt.msc":
			open_page(entry.key)
			return
		"lusrmgr.msc":
			shell.launch(4)
			var settings: Control = shell.windows[4]
			settings.select_tab(6)
			var panel_view = settings.accounts
			if filter_index==0 and disk.users.has(entry.key):
				panel_view.login = entry.key
			if action=="Członkostwo":
				panel_view.pick(8)
				if filter_index==1:
					panel_view.choice = maxi(0,Accounts.Groups.names(disk).find(entry.key))
			elif action=="Nowe konto":
				panel_view.pick(2)
			panel_view.queue_redraw()
			return
		"diskmgmt.msc":
			if action=="Nowa partycja":
				wizard.open(entry.data)
				return
			var root_folder := Files.root(entry.data.volume)
			if Files.local_info(ui.host,root_folder):
				shell.browse_folder(root_folder)
			else:
				notice = "Odłączono nośnik."
				refresh_list()
			return
		"fsmgmt.msc":
			if action=="Uprawnienia":
				shell.sharing.manage(entry.data.folder)
				return
			if action=="Otwórz":
				shell.browse_folder(entry.data.folder)
				return
		"devmgmt.msc":
			if action=="Drukarki":
				shell.launch(4)
				var settings: Control = shell.windows[4]
				settings.open_printers()
				settings.printers.select(entry.key.trim_prefix("printer_"))
				return
			if action=="Ustawienia sieci":
				shell.launch(3)
				return
			if action=="Zarządzaj dyskami":
				open_page("diskmgmt.msc")
				return
		"taskschd.msc":
			if action=="Dziennik":
				open_page("eventvwr.msc")
				select_tab(3)
				return
	ui.authorize(action+"   /   "+entry.title,_apply.bind(entry,action))

func _apply(entry: Dictionary,action: String) -> void:
	var key: String = entry.key
	var value := ""
	match section:
		"services.msc":
			var op: String = {"Uruchom":"start","Zatrzymaj":"stop","Uruchom ponownie":"restart","Zmień typ":"mode"}[action]
			notice = Tools.change_service(ui.host,key,op)
			value = Tools.START[Tools.service_mode(cfg,key)] if op=="mode" else ("Uruchomiona" if cfg[key] else "Zatrzymana")
		"devmgmt.msc":
			var device := "lan_disabled" if key=="lan_disabled" else "radio_disabled"
			cfg[device] = action=="Wyłącz"
		"secpol.msc":
			if action=="Odblokuj":
				Accounts.clear_lock(entry.data)
			elif entry.data.has("initial"):
				var bounds: Dictionary = entry.data
				cfg[key] = clampi(cfg.get(key,bounds.initial)+(1 if action=="Zwiększ" else -1),bounds.low,bounds.high)
				value = str(cfg[key])+bounds.unit
				if key=="lock_limit" and not cfg[key]:
					for user in disk.users.values():
						Accounts.clear_lock(user)
				if key=="password_history":
					for user in disk.users.values():
						user.previous = user.get("previous",[]).slice(0,maxi(0,cfg[key]-1))
			else:
				cfg[key] = not cfg.get(key,false)
		"gpedit.msc":
			cfg[key] = not cfg.get(key,false)
			if key=="deny_remote" and cfg[key]:
				Tools.remote_setting(ui.host,false)
		"fsmgmt.msc":
			if action=="Zakończ sesję":
				Tools.disconnect_session(ui.host,entry.data)
			else:
				Shares.unpublish(disk,entry.data.folder)
		"taskschd.msc":
			var task := Tools.schedule(disk,key)
			if action=="Uruchom teraz":
				Tools.execute_task(ui.host,key)
				value = task.last
			else:
				task.mode = (task.mode+1)%Tools.TRIGGERS.size()
				task.elapsed = 0.0
				value = Tools.TRIGGERS[task.mode]
	if notice=="":
		notice = entry.title+"   •   "+(value if value else action)
		if action!="Uruchom teraz":
			var source := "Ochrona" if section in ["secpol.msc","gpedit.msc"] else section
			Media.log_event(disk,source+" • "+cfg.admin+" • "+notice)
	shell.files_changed()
	refresh_list()
