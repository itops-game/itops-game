extends SubViewport
## One firmware video signal per host, shared by every attached display.
const Post := preload("res://scripts/post_codes.gd")
const Hardware := Post.Hardware
const Media := preload("res://scripts/os_media.gd")
const KEYS := {"Deltor":KEY_F2, "Havron":KEY_F10, "Velqiron":KEY_DELETE, "Orvexa":KEY_F1}
const DEFAULTS := {"delay":8, "boot":"", "fans":1, "restore":false, "lan":true, "onboard":true, "expansion":true, "radio":true, "usb0":true, "usb1":true, "usb2":true, "usb3":true, "logo":true}
const FAN_NAMES := ["Cichy","Standardowy","Wydajny"]
var unit: Node
var brand: String
var model: String
var server: bool
var setup_key: Key
var key_label: String
var setup := false
var remaining: float
var draft: Dictionary
var options := {}
var drives := {}
var tabs: Array
var page := 0
var row := 0
var rows: Array
var dialog := ""
var password_step := ""
var typed := ""
var pending := {}
var warning_text := ""
var screen := preload("res://scripts/bios_screen.gd").new()

func _ready() -> void:
	unit = get_parent()
	var board: String = unit._slots.motherboard.comp
	brand = Post.PROFILES[Post.profile(board)].brand
	model = Post.model(board)
	server = unit.case_id in Hardware.CASES
	setup_key = KEYS[brand]
	key_label = "Del" if setup_key==KEY_DELETE else OS.get_keycode_string(setup_key)
	size = Vector2i(1280,720)
	disable_3d = true
	gui_disable_input = true
	render_target_update_mode = UPDATE_ONCE
	draft = DEFAULTS.merged(unit.bios_settings,true)
	remaining = draft.delay
	for id in unit._slots:
		if Post.is_disk(unit,id):
			drives[id] = Hardware.label_of(unit._slots[id].comp)
	if draft.boot!="usb" and not drives.has(draft.boot):
		draft.boot = ""
	options = {"boot":[""]+drives.keys()+["usb"], "delay":[4,8,12,20], "fans":[0,1,2], "restore":[false,true], "lan":[true,false], "logo":[true,false]}
	for setting in ["onboard","expansion","radio","usb0","usb1","usb2","usb3"]:
		options[setting] = [true,false]
	tabs = ["System","CPU i RAM","Dyski","PCIe","Zarządzanie" if server else "Urządzenia","Rozruch","USB","Wyjście"]
	if server:
		tabs.insert(6,"Dziennik")
	tabs.append("Ochrona")
	screen.size = Vector2(size)
	add_child(screen)
	refresh()

func _process(delta: float) -> void:
	if setup:
		return
	var before := ceili(remaining)
	remaining -= delta
	if remaining<=0:
		unit.finish_bios(false)
	elif before!=ceili(remaining):
		redraw()

func redraw() -> void:
	screen.queue_redraw()
	render_target_update_mode = UPDATE_ONCE

func enter() -> void:
	if setup:
		return
	setup = true
	if draft.has("lock"):
		password_step = "unlock"
	set_process(false)
	refresh()

func disk_label(id: String) -> String:
	if id=="usb":
		return "USB  •  Pendrive"
	if id=="nvme":
		return "M.2  •  NVMe"
	if id=="sata":
		return "SATA  01"
	if id.begins_with("bay"):
		return "BAY  %02d" % (int(id.trim_prefix("bay"))+1)
	return "PCIe  •  M.2  %d" % (unit.M2_SLOTS.find(id)+1)

func boot_disk() -> String:
	var id: String = draft.boot if draft.boot!="" else Media.auto_disk(unit)
	if id=="usb":
		return "USB   /   "+Media.usb_label(unit,draft)
	return disk_label(id)+"   /   "+drives[id]

func ram() -> String:
	return "%d GB   DDR%d" % [unit.installed_total("gb","ram"),unit._board().ddr]

func cpu() -> String:
	return Hardware.label_of(unit._slots.cpu.comp).trim_prefix("CPU ")

func _add(label: String, value: String, setting := "") -> void:
	rows.append([label,value,setting])

func _installed(kind: String) -> Array:
	var result := []
	for id in unit._slots:
		if Hardware.kind(unit._slots[id].comp)==kind:
			result.append(id)
	return result

func _supplies() -> void:
	var feeds: Dictionary = unit.get_meta("feeds",{})
	var sockets := preload("res://scripts/port_map.gd").ports_for(unit)
	var psus := _installed("psu")
	var i := 0
	for socket in sockets:
		if socket.kind=="C14":
			var part: Dictionary = Hardware.part(unit._slots[psus[i]].comp)
			var state := "AC OK" if feeds.has(socket.id) else "Brak zasilania"
			_add("PSU %02d" % (int(psus[i].trim_prefix("psu"))+1),"%d W    /    %s" % [part.watts,state])
			i += 1

func refresh() -> void:
	rows = []
	match tabs[page]:
		"System":
			_add("Płyta główna",model+"   /   "+str(unit._board().socket))
			_add("Procesor 01",cpu())
			if server:
				_add("Procesor 02",Hardware.label_of(unit._slots.cpu2.comp).trim_prefix("CPU ") if unit._occupied("cpu2") else "Gniazdo wolne")
			_add("Pamięć operacyjna",ram()+"   /   %d DIMM" % _installed("ram").size())
			var cards := _installed("gpu")
			_add("Karty graficzne","Grafika wbudowana" if cards.is_empty() else "%d × GPU   /   %d GB VRAM" % [cards.size(),unit.installed_total("gb","gpu")])
			_add("Dyski","%d   /   %s" % [drives.size(), disk_label(Media.auto_disk(unit)) if draft.boot=="" else disk_label(draft.boot)])
			if server:
				_add("Zasilacze","%d PSU   /   %d zasilane" % [_installed("psu").size(),unit.get_meta("feeds",{}).size()])
			else:
				_add("Zasilacz",Hardware.label_of(unit._slots.psu0.comp))
			_add("Tryb rozruchu","UEFI   /   POST OK")
		"CPU i RAM":
			for id in _installed("cpu"):
				_add(id.to_upper(),Hardware.label_of(unit._slots[id].comp))
			_add("Rdzenie CPU",str(unit.installed_total("cores","cpu")))
			_add("Pamięć łącznie",ram())
			for id in _installed("ram"):
				_add("DIMM  %02d" % (int(id.trim_prefix("ram"))+1),Hardware.label_of(unit._slots[id].comp))
		"Dyski":
			for id in drives:
				_add(disk_label(id),drives[id])
		"PCIe":
			for id in unit._slots:
				var part: String = unit._slots[id].comp
				if Hardware.kind(part) in ["nic","wifi_pcie","gpu","nvme_card"]:
					_add(id.to_upper(),Hardware.label_of(part))
			if rows.is_empty():
				_add("PCI Express","Brak kart rozszerzeń")
			_add("Porty sieciowe",str(unit.lan_port_count()))
			_add("Wbudowana karta LAN","Włączona" if draft.onboard else "Wyłączona","onboard")
			if _installed("nic"):
				_add("Karty LAN PCIe","Włączone" if draft.expansion else "Wyłączone","expansion")
		"Zarządzanie", "Urządzenia":
			_add("Profil wentylatorów",FAN_NAMES[draft.fans],"fans")
			_add("Interfejsy LAN","Włączone" if draft.lan else "Wyłączone","lan")
			_add("Po powrocie zasilania","Włącz" if draft.restore else "Pozostań wyłączony","restore")
			if server:
				var live: int = unit.get_meta("feeds",{}).size()
				_add("Redundancja zasilania","Aktywna" if live>1 else "Brak rezerwy")
				_add("Łącza aktywne",str(unit.get_meta("links",{}).size()))
				_supplies()
			else:
				_add("Wentylatory obudowy",str(_installed("fan").size()))
				_add("Łącza aktywne",str(unit.get_meta("links",{}).size()))
			_add("Karty Wi-Fi","Włączone" if draft.radio else "Wyłączone","radio")
		"USB":
			for i in 4:
				var slot := "usb%d" % i
				var comp: String = unit._slots[slot].comp
				var label: String = unit.target_label(slot)
				if comp!="":
					label += "   /   "+Hardware.label_of(comp)
				elif not server and i==0 and unit.station_keys and unit.station_keys.cable.visible:
					label += "   /   Klawiatura"
				_add(label,"Włączony" if draft[slot] else "Wyłączony",slot)
			_add("Klawiatura w BIOS","Zawsze aktywna")
			_add("Rozruch USB",Media.usb_label(unit,draft))
		"Rozruch":
			_add("Pierwszy nośnik","Automatycznie" if draft.boot=="" else disk_label(draft.boot),"boot")
			_add("Ekran startowy","Logo producenta" if draft.logo else "Informacje POST","logo")
			_add("Czas na wejście do BIOS","%d s" % draft.delay,"delay")
			_add("Wybrany nośnik",boot_disk())
		"Dziennik":
			for entry in unit.post_history:
				_add(entry.time+"    /    POST",Post.LABELS[entry.result]+"    "+Post.marks(entry.code))
			if rows.is_empty():
				_add("Historia POST","Brak zapisów")
		"Ochrona":
			_add("Hasło administratora BIOS","Zmień" if draft.has("lock") else "Ustaw","new")
			if draft.has("lock"):
				_add("Usuń hasło","Potwierdź obecnym hasłem","remove")
			_add("Ochrona","Tylko wejście do ustawień")
		"Wyjście":
			_add("Zapisz i uruchom ponownie","F10","save")
			_add("Wyjdź bez zapisywania","Esc","discard")
			_add("Przywróć ustawienia domyślne","F9","defaults")
	row = clampi(row,0,rows.size()-1)
	redraw()

func handle(key: Key,unicode := 0) -> void:
	if password_step!="":
		_password_key(key,unicode)
		refresh()
		return
	if dialog!="":
		if key==KEY_ESCAPE:
			dialog = ""
		elif key==KEY_ENTER or key==KEY_KP_ENTER:
			if dialog=="defaults":
				var lock_data: Dictionary = draft.get("lock",{})
				draft = DEFAULTS.duplicate()
				if lock_data:
					draft.lock = lock_data
				dialog = ""
			else:
				if dialog=="save":
					unit.bios_settings = draft.duplicate()
				unit.finish_bios(dialog=="save")
				return
		refresh()
		return
	match key:
		KEY_LEFT,KEY_RIGHT,KEY_TAB:
			page = posmod(page+(-1 if key==KEY_LEFT else 1),tabs.size())
			row = 0
		KEY_UP,KEY_DOWN:
			row = posmod(row+(-1 if key==KEY_UP else 1),rows.size())
		KEY_F9: dialog = "defaults"
		KEY_F10: dialog = "save"
		KEY_ESCAPE: dialog = "discard"
		KEY_ENTER,KEY_KP_ENTER,KEY_PLUS,KEY_EQUAL,KEY_MINUS,KEY_KP_ADD,KEY_KP_SUBTRACT:
			var id: String = rows[row][2]
			if options.has(id):
				var values: Array = options[id]
				var step := -1 if key in [KEY_MINUS,KEY_KP_SUBTRACT] else 1
				draft[id] = values[posmod(values.find(draft[id])+step,values.size())]
			elif id in ["new","remove"]:
				password_step = "current" if id=="new" and draft.has("lock") else id
			elif id!="":
				dialog = id
	refresh()

func _password_key(key: Key,unicode: int) -> void:
	warning_text = ""
	if key==KEY_ESCAPE:
		typed = ""
		pending = {}
		if password_step=="unlock":
			unit.finish_bios(false)
		else:
			password_step = ""
	elif key==KEY_BACKSPACE:
		typed = typed.left(-1)
	elif key in [KEY_ENTER,KEY_KP_ENTER]:
		match password_step:
			"unlock","remove","current":
				if not Media.Accounts.verify(draft.lock,typed):
					warning_text = "Nieprawidłowe hasło."
				else:
					if password_step=="remove":
						draft.erase("lock")
					password_step = "new" if password_step=="current" else ""
			"new":
				if typed.length()<4:
					warning_text = "Wprowadź co najmniej 4 znaki."
				else:
					pending = {}
					Media.Accounts.set_password(pending,typed)
					password_step = "confirm"
			"confirm":
				if Media.Accounts.verify(pending,typed):
					draft.lock = pending
					password_step = ""
				else:
					warning_text = "Hasła różnią się. Wpisz nowe hasło ponownie."
					password_step = "new"
				pending = {}
		typed = ""
	elif unicode>=32 and unicode!=127:
		typed = (typed+String.chr(unicode)).left(32)
