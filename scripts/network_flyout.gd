extends "res://scripts/desktop_art.gd"
## Networks belong to the simulation. No scans of the player's hardware.
const Media := preload("res://scripts/os_media.gd")
var shell: Control
var networks := {}
var offset := 0
var state := ""
var associated := false
var pending := ""
var password := ""
var error := ""
var security := {}

func setup(manager: Control) -> void:
	shell = manager
	configure(shell.ui)
	size = Vector2(394,400)
	position = Vector2(872,56 if unix else 249)
	hide()

func update() -> void:
	var config: Dictionary = shell.home.config
	var card := Media.has_radio(ui.host)
	var lan := Media.lan_up(ui.host)
	var found := Media.networks(ui.host) if config.wifi and card else {}
	associated = card and not Media.Wifi.active(ui.host).is_empty()
	if pending and pending not in found: cancel()
	security.clear()
	if visible and card and config.wifi:
		for p in Media.Wifi.visible(ui.host):
			if p.ssid not in security: security[p.ssid] = Media.Wifi.LABEL[p.mode]
	var list := found if visible else {}
	var key := str([card,lan,config.wifi,config.ssid,list,associated,shell.home.net,security,pending])
	if state!=key:
		state = key
		networks = list
		size.y = 165+mini(4,list.size())*59 if list else 338
		if pending: size.y = 338
		position.y = 56 if unix else 649-size.y
		offset = clampi(offset,0,maxi(0,networks.size()-4))
		queue_redraw()
		for w in shell.windows.values():
			if w.id==3:
				w.session.refresh()
				w.queue_redraw()
		shell.redraw()

func toggle() -> void:
	cancel()
	visible = not visible
	shell.menu = false
	shell.context = Rect2()
	offset = 0
	palette()
	update()
	ui.update_focus()
	shell.redraw()

func toggle_rect() -> Rect2:
	return Rect2(243,17,132,39)

func network_rect(i: int) -> Rect2:
	return Rect2(14,86+i*59,366,55)

func settings_rect() -> Rect2:
	return Rect2(14,size.y-58,366,43)

func scroll(step: int) -> void:
	offset = clampi(offset+step,0,maxi(0,networks.size()-4))
	queue_redraw()

func _draw() -> void:
	box(Rect2(Vector2.ZERO,size),paper,14,rule,12)
	var config: Dictionary = shell.home.config
	var card := Media.has_radio(ui.host)
	var lan := Media.lan_up(ui.host)
	label(21,42,"Sieć i Internet",21,ink,218,true)
	if card:
		chip(toggle_rect(),"Wi-Fi   "+("Wł." if config.wifi else "Wył."),config.wifi)
	label(22,70,("Ethernet   •   "+("Internet" if shell.home.net=="Ethernet" else "Sieć lokalna")) if lan else "Ethernet   •   Kabel odłączony",16,muted,354)
	if pending:
		label(23,110,pending,20,ink,355,true)
		label(23,140,"Hasło sieci    •    "+security.get(pending,""),16,muted,350)
		box(Rect2(21,151,350,43),panel,7,tint)
		label(32,179,"•".repeat(mini(28,password.length()))+"│",17,ink,327)
		label(23,218,error if error else "Użyj tylko hasła z gry.",15,muted,350)
		chip(Rect2(21,239,164,43),"Anuluj")
		chip(Rect2(199,239,172,43),"Połącz",true)
		return
	if not card or not config.wifi:
		icon("Sieć",Vector2(197,162),50)
		label(15,228,"Wi-Fi wyłączone" if card else "Brak sprawnej karty Wi-Fi",19,ink,364,true,HORIZONTAL_ALIGNMENT_CENTER)
		label(15,258,"Włącz Wi-Fi, aby zobaczyć sieci." if card else "Zamontuj kartę PCIe lub adapter USB.",16,muted,364,false,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		for i in mini(4,networks.size()-offset):
			var name_text: String = networks.keys()[offset+i]
			var selected: bool = associated and config.ssid==name_text
			var rect := network_rect(i)
			var y := rect.get_center().y
			box(rect,panel,8,tint if selected else rule)
			icon("Sieć",Vector2(43,y),31)
			label(68,y-2,name_text,17,ink,181,true)
			var status: String = security.get(name_text,"")
			if selected: status += " • Połączono" if networks[name_text] else " • Lokalna"
			label(68,y+19,status,14,muted,182)
			chip(Rect2(254,y-18,114,36),"Rozłącz" if selected else "Połącz",selected)
		if networks.size()>4:
			label(20,337,"Przewiń listę kółkiem myszy",14,muted,350)
	chip(settings_rect(),"Ustawienia sieci i Internetu   ›")

func press(p: Vector2) -> void:
	update()
	var config: Dictionary = shell.home.config
	if pending:
		if toggle_rect().has_point(p):
			cancel()
			config.wifi = false
			refresh_link()
		elif Rect2(21,239,164,43).has_point(p): cancel()
		elif Rect2(199,239,172,43).has_point(p): submit()
		return
	if settings_rect().has_point(p):
		toggle()
		shell.launch(3)
		return
	if not Media.has_radio(ui.host):
		return
	if toggle_rect().has_point(p):
		config.wifi = not config.wifi
	else:
		for i in mini(4,networks.size()-offset):
			if network_rect(i).has_point(p):
				var ssid: String = networks.keys()[offset+i]
				if associated and config.ssid==ssid: config.ssid = ""
				elif Media.Wifi.lookup(ui.host,ssid).get("mode")!="open":
					pending = ssid
					update()
					return
				else: Media.Wifi.join(ui.host,ssid)
				break
	refresh_link()

func cancel() -> void:
	pending = ""
	password = ""
	error = ""
	queue_redraw()

func key(event: InputEventKey) -> void:
	if not pending: return
	match event.keycode:
		KEY_ESCAPE: cancel()
		KEY_ENTER,KEY_KP_ENTER: submit()
		KEY_BACKSPACE: password = password.left(-1)
		_:
			if event.unicode>=32 and event.unicode!=127 and password.length()<63: password += String.chr(event.unicode)
	queue_redraw()

func submit() -> void:
	error = Media.Wifi.join(ui.host,pending,password)
	password = ""
	if error:
		queue_redraw()
		return
	cancel()
	refresh_link()

func refresh_link() -> void:
	var config: Dictionary = shell.home.config
	var adapter := Media.adapter(ui.host,"wlan0")
	if adapter.dhcp and (Media.managed(ui.host) or not Media.lan_up(ui.host)) and (adapter.has("vlan_binding") or Media.VL.edges(ui.host,"wlan0")):
		preload("res://scripts/server_roles.gd").renew(ui.host,"wlan0")
	shell.home.net = Media.uplink(ui.host,config)
	update()
	shell.files_changed()
