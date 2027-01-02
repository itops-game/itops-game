extends RefCounted
## Authenticated page inside the in-game browser.
const OSConfig := preload("res://scripts/appliance.gd")
const Ports := preload("res://scripts/port_map.gd")
const Power := preload("res://scripts/device_power.gd")
const HW := Ports.Hardware
const Net := preload("res://scripts/network_discovery.gd")
const INK := Color("0d1725")
const CARD := Color("192a40")
const WHITE := Color("f0f6ff")
const DIM := Color("a4b8ce")
const ON := Color("66e5ad")
const WARN := Color("ffac73")
const ACCENTS := {"switch":"68d5ff","router":"9db3ff","firewall":"ff9273","ups":"ffcc72","ap":"73e3cd"}
var field: Node
var view: Control
var unit: Node
var id: String
var kind: String
var accent: Color
var ports: Array
var tab := 0
var page := 0
var actions := {}
var edit := ""
var buffer := ""
var note := ""
var reset_pending := false
var controller := preload("res://scripts/controller_panel.gd").new()
var wireless := preload("res://scripts/wireless_panel.gd").new()
var vlan := preload("res://scripts/vlan_panel.gd").new()

func begin(owner: Control,target: Node) -> void:
	view = owner
	unit = target
	field = unit.get_tree().get_first_node_in_group("game").field
	id = OSConfig.model_id(unit)
	kind = OSConfig.kind(unit)
	accent = Color(ACCENTS[kind])
	ports = Ports.ports_for(unit).filter(func(p): return p.kind in ["C13","C19"] if kind=="ups" else p.kind=="RJ45")
	if not unit.has_meta("events"): OSConfig.record(unit,"Uruchomiono "+OSConfig.SYSTEMS[kind])
	view.queue_redraw()

func scale_ui() -> float:
	return minf((view.size.x-4)/1040.0,(view.size.y-108)/630.0)

func center() -> Vector2:
	return view.size/2+Vector2(0,53)

func label(x: float,y: float,text: String,size := 17,color := WHITE,width := 960) -> void:
	view.draw_string(ThemeDB.fallback_font,Vector2(x,y),text,HORIZONTAL_ALIGNMENT_LEFT,width,size,color)

func button(x: float,y: float,w: float,text: String,key: String,active := false) -> void:
	var rect := Rect2(x,y,w,35)
	actions[key] = rect
	view.draw_rect(rect,accent if active else Color("2a405b"))
	view.draw_string(ThemeDB.fallback_font,Vector2(x,y+23),text,HORIZONTAL_ALIGNMENT_CENTER,w-1,15,INK if active else WHITE)

func cfg(key: String,fallback: Variant = true) -> Variant:
	return OSConfig.value(unit,key,fallback)

func apply(key: String,value: Variant,detail: String) -> void:
	if not Power.online(unit): return
	OSConfig.set_option(unit,key,value)
	changed(detail)

func changed(message: String) -> void:
	OSConfig.record(unit,message)
	note = message
	Power.refresh(field.occupied)
	view.queue_redraw()

func enabled(p: Dictionary) -> bool:
	return OSConfig.output_on(unit,p.label) if kind=="ups" else cfg(p.interface_name)

func state(p: Dictionary) -> String:
	if not enabled(p): return "WYŁ."
	if kind=="ups": return "230 V" if Power.live(unit) else "0 V"
	if unit.get_meta("links",{}).has(p.id): return "LINK"
	return "Brak łącza"

func draw() -> void:
	actions.clear()
	view.draw_rect(Rect2(1,106,view.size.x-2,view.size.y-107),Color("070e18"))
	var z := scale_ui()
	view.draw_set_transform(center()-Vector2(520,315)*z,0,Vector2(z,z))
	view.draw_rect(Rect2(0,0,1040,630),INK)
	view.draw_rect(Rect2(0,0,1040,5),accent)
	label(30,52,OSConfig.SYSTEMS[kind],29,accent)
	if kind=="switch": label(174,49,HW.switch_layers(id),17,accent)
	label(265,50,OSConfig.model(unit)+"    /    "+cfg("hostname",id.to_upper().replace("_","-")),19,WHITE,554)
	button(842,24,168,"Wyloguj","close")
	if not Power.online(unit):
		label(42,160,"Brak zasilania • przywróć zasilanie urządzenia.",22,WARN)
		return
	var special: String = {"switch":"Przełączanie","router":"Internet i LAN","firewall":"Reguły zapory","ups":"Zasilanie","ap":"Sieć Wi-Fi"}[kind]
	var tabs := ["Przegląd","Wyjścia" if kind=="ups" else "Interfejsy",special,"Dziennik","System"]
	if kind=="ap": tabs.append("Pasma i kanały")
	if Net.VL.supported(unit): tabs.append("VLAN / L3" if HW.is_l3_switch(id) else ("VLAN" if kind=="switch" else "VLAN / DHCP"))
	if OSConfig.has_wifi(unit): tabs.append("Klienci")
	if kind=="ap": tabs.append("Kontroler")
	if unit.is_in_group("wireless_routers"):
		tabs[2] = "LAN / WAN"
		tabs.append_array(["Wi-Fi","Radio"])
	var span := 990.0/tabs.size()
	for i in tabs.size(): button(30+span*i,83,span-10,tabs[i],"tab"+str(i),tab==i)
	match tab:
		0: overview()
		5:
			if kind=="ap": wireless.draw_bands(self)
			else: vlan.draw(self)
		6: wireless.draw_clients(self)
		7:
			if kind=="ap": controller.draw(self)
			else: wireless.draw(self)
		8: wireless.draw_bands(self)
		1: interfaces()
		2: services()
		3:
			label(32,168,"Ostatnie zdarzenia",21)
			var events: Array = unit.get_meta("events",[])
			for i in mini(9,events.size()):
				label(38,216+i*39,events[i],17,WHITE if i==0 else DIM)
		4:
			row(0,"Nazwa urządzenia",cfg("hostname",id.to_upper().replace("_","-")),"hostname","Zmień")
			row(1,"Adres zarządzania IPv4",OSConfig.cidr(unit)+"   •   Zmiana rozłączy przeglądarkę.","address","Zmień IP")
			row(2,"Konto admin","Hasło wspólne dla HTTPS i konsoli szeregowej.","password","Zmień hasło")
			row(3,"Ustawienia fabryczne","Usuwa lokalną konfigurację tego urządzenia.","reset","Potwierdź" if reset_pending else "Przywróć")
			label(38,503,"Zmiany działają od razu i pozostają w urządzeniu po odłączeniu zasilania.",17,DIM)
	view.draw_line(Vector2(30,572),Vector2(1010,572),CARD,2)
	var hint := "HTTPS    /    admin     •     1–%d   widoki     •     ← →   strony portów" % tabs.size()
	if kind=="ap" and OSConfig.wifi_managed(unit): hint = OSConfig.wifi_lock(unit)
	elif kind=="ap" and tab==7: hint = "Dołączaj AP w tej samej podsieci i sieci VLAN zarządzania."
	elif tab==6 and cfg("wifi_members",{}): hint = "Reguły dotyczą wszystkich AP grupy. Limity sieci są wspólne dla połączonych AP."
	elif tab==6: hint = "Reguły obowiązują na tym urządzeniu. Limity sieci obejmują wszystkie jej pasma i wszystkich klientów."
	elif tab==8 or tab==5 and kind=="ap": hint = "Zmiany działają od razu. Pomarańczowy pasek pod kanałem oznacza większe zakłócenia."
	elif tab==5 and vlan.section==5: hint = "Tryb pasywny ogłasza podsieć bez nawiązywania sąsiedztw. Koszt Auto zależy od szybkości łącza."
	elif tab==5 and vlan.section==4: hint = "Stan bramy pokazuje łączność lokalną. Sprawdź też trasę powrotną na kolejnej bramie."
	elif tab==5 and vlan.section==3: hint = "Reguły dotyczą nowych połączeń między VLAN-ami. Odpowiedzi wracają automatycznie."
	elif tab==5: hint = "Kliknij wartość, aby ją zmienić. Zmiana VLAN-u portu zarządzania może przerwać sesję."
	label(32,606,note if note else hint,16,accent)
	if edit:
		view.draw_rect(Rect2(0,75,1040,555),Color("060c17eb"))
		view.draw_rect(Rect2(194,197,652,215),CARD)
		if edit in ["vlan","wifi","controller"]:
			if edit=="controller": controller.dialog(self)
			elif edit=="wifi": wireless.dialog(self)
			else: vlan.dialog(self)
			view.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)
			return
		label(229,247,{"ssid":"Nazwa sieci Wi-Fi (SSID)","hostname":"Nazwa urządzenia","address":"Adres IPv4 i maska","password":"Nowe hasło admin • tylko do gry"}[edit],22)
		view.draw_rect(Rect2(229,270,580,46),INK)
		label(244,301,("•".repeat(buffer.length()) if edit=="password" else buffer)+"│",19,accent)
		var message := "Enter   zapisz     •     Esc   anuluj     •     Delete   wyczyść"
		if edit=="ssid" and buffer.strip_edges()=="Office": message = "Office to nazwa wbudowanej sieci. Wybierz inną nazwę."
		if not buffer.strip_edges(): message = "Wpisz wartość. Esc anuluje zmianę."
		if edit=="address" and OSConfig.management_error(unit,buffer): message = OSConfig.management_error(unit,buffer)
		if edit=="password" and buffer.strip_edges().length()<4: message = "Wpisz 4–32 znaki. Po zmianie zaloguj się ponownie."
		label(229,368,message,16,DIM)
	view.draw_set_transform(Vector2.ZERO,0,Vector2.ONE)

func overview() -> void:
	var linked := 0
	var used := 0
	for p in ports:
		if field.occupied.has(p.id): used += 1
		if state(p) in ["LINK","230 V"]: linked += 1
	var spec: Dictionary = HW.NETWORK.get(id,{})
	var source := "PoE" if kind=="ap" else "Sieć 230 V"
	var data := [["Zasilanie",source],["Aktywne porty","%d / %d" % [linked,ports.size()]],["Podłączone kable",str(used)]]
	if kind=="ups":
		data = [["Źródło","Sieć 230 V" if unit.get_meta("grid",false) else "Akumulator"],["Akumulator","%d%%" % Power.percent(unit)],["Moc pozorna","%d VA" % spec.va]]
	elif kind=="switch":
		data[2] = ["Tryb pracy","L2"]
		if Net.VL.l3(unit): data[2] = ["Routing między VLAN-ami","Włączony" if cfg("ip_routing",false) else "Wyłączony"]
	elif kind=="router": data[2] = ["WAN",HW.link_label(OSConfig.wan(unit)) if cfg("wan") else "Wyłączony"]
	elif kind=="firewall": data[2] = ["Ruch do internetu","Zezwalaj" if cfg("wan") else "Blokuj"]
	elif kind=="ap": data[2] = ["Radio",HW.ACCESS_POINTS[id].wifi if cfg("radio") else "Wyłączone"]
	for i in 3:
		var x := 30+i*330
		view.draw_rect(Rect2(x,149,320,105),CARD)
		label(x+20,183,data[i][0],16,DIM)
		label(x+20,227,data[i][1],25,accent,288)
	label(33,305,"Gniazda wyjściowe" if kind=="ups" else "Porty RJ45",21)
	for i in ports.size():
		var p: Dictionary = ports[i]
		var x := 32+(i%16)*61
		var y := 331+(i/16)*60
		var color := ON if state(p) in ["LINK","230 V"] else (WARN if not enabled(p) else DIM)
		button(x,y,52,"%02d"%(i+1),"port"+str(i))
		view.draw_rect(Rect2(x,y+35,52,4),color)
	label(34,539,"Zielony  •  aktywne      /      szary  •  brak łącza      /      pomarańczowy  •  wyłączone",16,DIM)

func interfaces() -> void:
	label(34,159,"Gniazdo             Stan                   Obciążenie" if kind=="ups" else "Port                    Stan                   Limit                     Zasilanie           Urządzenie",16,DIM)
	for row_id in 6:
		var i := page*6+row_id
		if i>=ports.size(): break
		var p: Dictionary = ports[i]
		var y := 177+row_id*56
		view.draw_rect(Rect2(30,y,980,50),CARD)
		label(42,y+32,p.label,16)
		button(161,y+7,120,state(p),"enable"+str(i),enabled(p))
		var wire: Node = field.occupied.get(p.id)
		var peer := "—"
		if wire:
			var remote: Node = wire.ends[1 if wire.ends[0].id==p.id else 0].unit
			peer = OSConfig.model(remote) if OSConfig.kind(remote) in OSConfig.SYSTEMS else str(remote.get("case_id") if remote.get("case_id") else remote.get_meta("network_id",remote.name))
		if kind=="ups":
			label(325,y+32,peer,17,DIM)
		else:
			var speed: int = cfg("rate_"+p.interface_name,40000)
			button(311,y+7,135,"Auto" if speed==40000 else HW.link_label(speed),"speed"+str(i))
			if unit.get_meta("poe",false):
				button(467,y+7,115,"PoE  "+("WŁ." if cfg("poe_"+p.interface_name) else "WYŁ."),"poe"+str(i))
			label(608,y+32,peer,16,DIM,257)
			for link in unit.get_meta("lan_paths",[]):
				if link.dev!=p.interface_name or not is_instance_id_valid(link.id): continue
				var rate := mini(link.limit,Net.hop_mbps(unit,instance_from_id(link.id),link.dev,link.other,link.cable))
				label(869,y+32,HW.link_label(rate),15,WARN if rate==100 else ON,137)
				break
	if ports.size()>6:
		button(30,523,147,"← Wstecz","prev")
		button(869,523,141,"Dalej →","next")
		label(470,546,"%d / %d" % [page+1,ceili(ports.size()/6.0)],17,DIM)

func row(i: int,title: String,description: String,key: String,text: String,active := false) -> void:
	var y := 147+i*80
	view.draw_rect(Rect2(30,y,980,72),CARD)
	label(48,y+29,title,18)
	label(48,y+54,description,15,DIM,714)
	button(779,y+18,208,text,key,active)

func policy(i: int,title: String,detail: String,key: String) -> void:
	row(i,title,detail,key,"Zezwalaj" if cfg(key) else "Blokuj",cfg(key))

func services() -> void:
	if kind=="ap":
		wireless.draw(self)
	elif kind=="ups":
		row(0,"Zasilanie wyjść","Odłączenie wyjść wyłączy zasilane przez nie urządzenia.","outputs","Włączone" if cfg("outputs") else "Wyłączone",cfg("outputs"))
		row(1,"Alarm niskiego poziomu baterii","Próg ostrzeżenia na wyświetlaczu podczas pracy bateryjnej.","alarm","%d%%" % cfg("alarm",20))
		var charge := Power.percent(unit)
		label(44,385,"Akumulator     %d%%    /    rezerwa około %d s" % [charge,int(unit.get_meta("charge"))],22)
		view.draw_rect(Rect2(44,417,950,19),CARD)
		view.draw_rect(Rect2(44,417,9.5*charge,19),WARN if charge<=cfg("alarm",20) else ON)
	elif kind=="firewall":
		policy(0,"LAN → WAN","Dostęp do internetu przez tę zaporę.","wan")
		policy(1,"Ruch lokalny","Przekazywanie ruchu między hostami sieci lokalnej.","lan")
		policy(2,"Wykrywanie urządzeń","Widoczność hostów w widoku Sieć.","discovery")
	elif kind=="switch":
		policy(0,"Komunikacja między hostami","Blokada izoluje hosty lokalne i pozostawia ruch do internetu.","lan")
		policy(1,"Wykrywanie urządzeń","Przekazywanie zapytań o komputery i drukarki.","discovery")
		var next_row := 2
		if HW.has_poe(id):
			next_row = 3
			row(2,"Zasilanie PoE","%d aktywnych odbiorników. Ustaw zasilanie dla każdego portu osobno." % unit.get_meta("poe_ports",{}).size(),"tab1","Interfejsy")
		if Net.VL.l3(unit):
			row(next_row,"Routing między VLAN-ami","Skonfiguruj adresy interfejsów VLAN (SVI) i bramy klientów w VLAN / L3.","v:routing","Włączony" if cfg("ip_routing",false) else "Wyłączony",cfg("ip_routing",false))
		else:
			row(next_row,"Przełączanie L2","Ruch między VLAN-ami wymaga zewnętrznej bramy.","tab5","Porty i VLAN-y")
	else:
		var start := 0
		if kind=="router":
			policy(0,"Uplink WAN","Połączenie z symulowanym operatorem.","wan")
			row(1,"Limit pobierania","Łączna przepustowość dla klientów korzystających z tego routera.","wan_rate",HW.link_label(OSConfig.wan(unit)))
			start = 2
		if unit.is_in_group("wireless_routers"):
			row(start,"Radio Wi-Fi","Rozgłaszanie sieci bezprzewodowej.","radio","Włączone" if cfg("radio") else "Wyłączone",cfg("radio"))
			row(start+1,"Sieć Wi-Fi",OSConfig.ssid(unit),"tab7","Ustawienia Wi-Fi")
		policy(start+2 if unit.is_in_group("wireless_routers") else start,"Komunikacja lokalna","Ruch pomiędzy klientami.","lan")


	if Net.VL.l3(unit):
		button(779,524,208,"Reguły między VLAN-ami","v:rules")

func cycle(key: String,values: Array,initial: int) -> int:
	return values[(values.find(cfg(key,initial))+1)%values.size()]

func action(key: String) -> void:
	note = ""
	if key=="close":
		view.device_site.logout()
		return
	if not Power.online(unit): return
	if key!="reset": reset_pending = false
	if key=="v:rules": tab = 5
	if not key.begins_with("c:forget/") and key!="c:leave": controller.pending = ""
	if OSConfig.wifi_managed(unit) and (key=="radio" or key.begins_with("w:") and key not in ["w:live","w:devices","w:networks","w:prev","w:next"] and not key.begins_with("w:band")):
		note = OSConfig.wifi_lock(unit)
		view.queue_redraw()
		return
	if key.begins_with("c:") and kind=="ap": controller.action(self,key.trim_prefix("c:"))
	elif key.begins_with("w:") and OSConfig.has_wifi(unit): wireless.action(self,key.trim_prefix("w:"))
	elif key.begins_with("v:"): vlan.action(self,key.trim_prefix("v:"))
	elif key.begins_with("tab"):
		wireless.draft = {}
		wireless.rule = {}
		wireless.removing = -1
		tab = key.right(1).to_int()
	elif key.begins_with("port"):
		tab = 1
		page = key.trim_prefix("port").to_int()/6
	elif key in ["prev","next"]: page = posmod(page+(1 if key=="next" else -1),maxi(1,ceili(ports.size()/6.0)))
	elif key in ["password","address"]:
		edit = key
		buffer = OSConfig.cidr(unit) if key=="address" else ""
	elif key in ["hostname","ssid"]:
		edit = key
		buffer = OSConfig.ssid(unit) if key=="ssid" else cfg(key,id.to_upper().replace("_","-"))
	elif key=="reset":
		if reset_pending:
			controller.Controller.reset(unit)
			unit.set_meta("firmware",{})
			unit.set_meta("vlan_leases",{})
			OSConfig.invalidate(unit)
			reset_pending = false
			changed("Przywrócono ustawienia fabryczne")
		else:
			reset_pending = true
			note = "Potwierdź usunięcie ustawień tego urządzenia."
	elif key=="wan_rate":
		var maximum: int = HW.WAN_MBPS[HW.NETWORK[id].tier]
		var rates := [10,100,300,600,1000,2000,10000].filter(func(r): return r<=maximum)
		var rate := cycle(key,rates,maximum)
		apply(key,rate,"Limit WAN • "+HW.link_label(rate))
	elif key=="alarm":
		var level := cycle(key,[10,20,30,40,50],20)
		apply(key,level,"Próg alarmu • %d%%" % level)
	elif key in ["radio","lan","wan","discovery","outputs"]:
		var title: String = {"radio":"Wi-Fi","lan":"Ruch lokalny","wan":"WAN","outputs":"Zasilanie wyjść","discovery":"Wykrywanie"}[key]
		apply(key,not cfg(key),title+(" • wyłączono" if cfg(key) else " • włączono"))
	else:
		var i := key.to_int()
		var p: Dictionary = ports[i]
		var name: String = p.get("interface_name",p.label)
		if key.begins_with("speed"):
			var rates := [40000,100,1000,2500].filter(func(r): return r==40000 or r<HW.network_mbps(id))
			var rate := cycle("rate_"+name,rates,40000)
			apply("rate_"+name,rate,p.label+" • "+("Auto" if rate==40000 else HW.link_label(rate)))
		else:
			var poe := key.begins_with("poe")
			var item := ("poe_" if poe else "")+name
			apply(item,not cfg(item),p.label+(" PoE" if poe else "")+(" • wyłączono" if cfg(item) else " • włączono"))
	view.queue_redraw()

func handle(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var key: int = event.keycode
		if edit:
			if key==KEY_ESCAPE:
				edit = ""
				buffer = ""
			elif key==KEY_BACKSPACE: buffer = buffer.left(-1)
			elif key==KEY_DELETE: buffer = ""
			elif key in [KEY_ENTER,KEY_KP_ENTER]:
				if edit=="controller": controller.submit(self)
				elif edit=="wifi": wireless.submit(self)
				elif edit=="vlan": vlan.submit(self)
				elif edit=="ssid" and OSConfig.has_wifi(unit):
					var p: Dictionary = Net.Media.Wifi.profiles(unit)[0]
					note = Net.Media.Wifi.save(unit,0,buffer,p.vid,p.mode)
					if not note:
						edit = ""
						changed("Zmieniono nazwę sieci")
				elif edit=="address":
					if not OSConfig.management_error(unit,buffer):
						var address := OSConfig.Subnet.parse(buffer)
						OSConfig.set_option(unit,"management_prefix",address.prefix)
						apply("address",address.ip,"Adres IPv4 • "+buffer)
						edit = ""
				elif edit=="password":
					if buffer.strip_edges().length()>=4:
						OSConfig.change_password(unit,buffer)
						edit = ""
						buffer = ""
				elif buffer.strip_edges() and not (edit=="ssid" and buffer.strip_edges()=="Office"):
					apply(edit,buffer.strip_edges(),"Zmieniono "+("SSID" if edit=="ssid" else "nazwę urządzenia"))
					edit = ""
			elif event.unicode>=32 and buffer.length()<(180 if edit in ["vlan","wifi"] else (32 if edit in ["password","address","controller"] else 28)): buffer += String.chr(event.unicode)
			view.queue_redraw()
		elif key==KEY_ESCAPE: action("close")
		elif key==KEY_8 and kind=="ap": action("tab7")
		elif key==KEY_7 and OSConfig.has_wifi(unit): action("tab6")
		elif key in [KEY_8,KEY_9] and unit.is_in_group("wireless_routers"): action("tab"+str(key-KEY_1))
		elif key in [KEY_RIGHT,KEY_LEFT] and tab==6: action("w:next" if key==KEY_RIGHT else "w:prev")
		elif key==KEY_6 and (kind=="ap" or Net.VL.supported(unit)): action("tab5")
		elif key in [KEY_RIGHT,KEY_LEFT] and tab==5 and kind!="ap": action("v:next" if key==KEY_RIGHT else "v:prev")
		elif key>=KEY_1 and key<=KEY_5: action("tab"+str(key-KEY_1))
		elif key in [KEY_RIGHT,KEY_LEFT] and tab==1: action("next" if key==KEY_RIGHT else "prev")
	elif not edit and event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var point: Vector2 = (event.position-center())/scale_ui()+Vector2(520,315)
		for key in actions:
			if actions[key].has_point(point):
				action(key)
				return
