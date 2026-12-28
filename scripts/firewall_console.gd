extends "res://scripts/desktop_art.gd"
## Local computer snap-in for the Fenora editions.
const FW := preload("res://scripts/fenora_firewall.gd")
const NAV := ["Stan zapory","Reguły przychodzące","Reguły wychodzące","Dozwolone aplikacje","Monitorowanie"]
const X := 249
var editor := preload("res://scripts/firewall_editor.gd").new()
var disk: Dictionary
var tab := 0
var profile := -1
var selected := 0
var offset := 0
var message := ""
var confirm := ""
var entries := []
var last_click := 0

func setup(view: SubViewport) -> void:
	configure(view)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disk = ui.host.startup.disk
	add_child(editor)
	editor.setup(view)
	hide()

func open(index := 0) -> void:
	tab = index
	profile = -1
	selected = 0
	offset = 0
	confirm = ""
	message = ""
	last_click = 0
	editor.hide()
	palette()
	show()
	refresh()

func refresh() -> void:
	var data := FW.policy(disk)
	if tab in [1,2]:
		entries = data.rules.filter(func(item): return item.out==(tab==2))
	elif tab==3:
		entries = data.rules.filter(func(item): return not item.out and item.allow and item.app!=0)
	elif tab==4:
		entries = data.log
	else:
		entries = []
	selected = clampi(selected,0,maxi(0,entries.size()-1))
	offset = clampi(offset,maxi(0,selected-capacity()+1),mini(selected,maxi(0,entries.size()-capacity())))
	queue_redraw()

func capacity() -> int:
	return maxi(1,int((size.y-(346 if tab in [1,2] else 271))/36))

func nav(i: int) -> Rect2:
	return Rect2(13,147+i*47,208,42)

func action(i: int) -> Rect2:
	var right := size.x-24
	match i:
		0: return Rect2(14,60,205,36)
		1: return Rect2(16,size.y-99,202,39)
		2: return Rect2(right-166,125,166,38)
		3,4,5: return Rect2(X+(i-3)*160,size.y-94,151,38)
		6,7,8: return Rect2(X,179+(i-6)*90,right-X,78)
		9: return Rect2(X,124,159,38)
		10: return Rect2(right-216,124,216,38)
		11,12,13,14,15,16: return Rect2(right-210,179+(i-11)*49,210,39)
		17,18: return Rect2(right-142-(18-i)*154,size.y-94,142,38)
	return Rect2()

func row(i: int) -> Rect2:
	return Rect2(X,211+i*36,size.x-X-24,35)

func permission(i: int,j: int) -> Rect2:
	return Rect2(size.x-338+j*105,row(i).position.y+2,97,31)

func good(ok: bool) -> Color:
	if ok:
		return Color("61dab0") if dark else Color("137553")
	return Color("ff9c89") if dark else Color("b73727")

func _draw() -> void:
	if ui.host.startup.get("mode")!="system":
		return
	var data := FW.policy(disk)
	var index := FW.active(ui.host)
	var active: Dictionary = data.profiles[index]
	box(Rect2(1,47,size.x-2,62),panel)
	box(Rect2(1,108,231,size.y-150),panel)
	line(Vector2(232,108),Vector2(232,size.y-42),rule,1)
	chip(action(0),"‹   Komputer lokalny")
	icon("Ochrona",Vector2(X+18,78),34)
	label(X+48,86,"Zapora systemu Fenora",23,ink,355,true)
	var state := "Włączona" if active.enabled else "Wyłączona"
	var color := good(active.enabled)
	label(size.x-320,84,FW.NAMES[index]+"    •    "+state,17,color,292,true,HORIZONTAL_ALIGNMENT_RIGHT)
	label(25,133,"WF.MSC    /    "+disk.config.host,14,muted,195,true)
	for i in NAV.size():
		var r := nav(i)
		if i==tab:
			box(r,accent,6)
		elif r.has_point(ui.pointer.position-global_position):
			box(r,rule,6)
		label(25,r.position.y+27,NAV[i],16,Color.WHITE if i==tab else ink,190,i==tab)
	chip(action(1),"Przywróć domyślne")
	match tab:
		0:
			if profile<0:
				_overview(data,index)
			else:
				_properties(data.profiles[profile],index)
		1,2: _rules()
		3: _exceptions()
		4: _monitor()
	if confirm:
		box(Rect2(X,size.y-111,size.x-X-19,64),paper,6,rule)
		label(X+14,size.y-73,"Usunąć regułę?" if confirm=="delete" else "Przywrócić ustawienia fabryczne?",16,ink,size.x-X-343,true)
		chip(action(17),"Anuluj")
		chip(action(18),"Potwierdź",true)

func _overview(data: Dictionary,index: int) -> void:
	label(X,151,"Zapora i ochrona sieci",22,ink,328,true)
	label(X+320,149,FW.network(ui.host),16,muted,size.x-X-347,false,HORIZONTAL_ALIGNMENT_RIGHT)
	for i in 3:
		var item: Dictionary = data.profiles[i]
		var r := action(6+i)
		var c := good(item.enabled)
		box(r,panel,9,tint if i==index else rule)
		draw_circle(r.position+Vector2(26,27),8,c,true,-1,true)
		label(X+48,r.position.y+33,"Profil "+FW.NAMES[i].to_lower()+("   (aktywny)" if i==index else ""),19,ink,342,true)
		label(r.end.x-250,r.position.y+32,"Włączona" if item.enabled else "Wyłączona",16,c,118,true)
		label(r.end.x-142,r.position.y+32,"Właściwości  ›",16,tint,136,true)
		var incoming := "Blokuj wszystko" if item.block_all else ("Zezwalaj" if item.inbound else "Blokuj")
		var outgoing := "Zezwalaj" if item.outbound else "Blokuj"
		label(X+48,r.position.y+60,"Przychodzące    "+incoming+"        /        Wychodzące    "+outgoing if item.enabled else "Filtrowanie wyłączone dla tego profilu",16,muted,r.size.x-62)
	label(X,477,"Reguły blokujące mają pierwszeństwo przed zezwalającymi.",16,muted,size.x-X-35)

func _properties(item: Dictionary,index: int) -> void:
	chip(action(9),"‹   Wszystkie")
	label(X+175,150,FW.NAMES[profile],19,ink,220,true)
	chip(action(10),"Profil aktywny" if index==profile else "Użyj dla tej sieci",false,index!=profile)
	var names := ["Stan zapory","Blokuj wszystkie przychodzące, także wyjątki","Domyślnie przychodzące","Domyślnie wychodzące","Rejestruj odrzucone połączenia","Rejestruj dozwolone połączenia"]
	var keys := ["enabled","block_all","inbound","outbound","drops","accepted"]
	for i in 6:
		var r := action(11+i)
		var enabled: bool = item[keys[i]]
		label(X,r.position.y+26,names[i],16,ink,r.position.x-X-8)
		var caption := ("Zezwalaj" if enabled else "Blokuj") if i in [2,3] else ("Wł." if enabled else "Wył.")
		chip(r,caption,enabled,i!=2 or not item.block_all)

func heading(caption: String) -> void:
	label(X,151,caption,21,ink,size.x-X-210,true)
	box(Rect2(X,172,size.x-X-24,37),panel,5)

func _rules() -> void:
	heading(NAV[tab]+"   ("+str(entries.size())+")")
	chip(action(2),"+   Nowa reguła",true)
	var right := size.x-24
	for col in [[X+10,"Nazwa"],[right-370,"Protokół"],[right-255,"Akcja"],[right-128,"Stan"]]:
		label(col[0],197,col[1],15,muted,122,true)
	for i in mini(capacity(),entries.size()-offset):
		var r := row(i)
		var item: Dictionary = entries[offset+i]
		var chosen := selected==offset+i
		if chosen:
			box(r,panel,4,tint)
		var y := r.position.y+23
		label(X+10,y,item.name,16,tint if chosen else ink,right-X-391,chosen)
		label(right-370,y,item.protocol,15,muted,104)
		label(right-255,y,"Zezwalaj" if item.allow else "Blokuj",15,good(item.allow),118,true)
		label(right-128,y,"Włączona" if item.enabled else "Wyłączona",15,ink if item.enabled else muted,123)
	if not entries:
		return
	var current: Dictionary = entries[selected]
	var names := PackedStringArray()
	for i in 3:
		if current.profiles & (1<<i):
			names.append(FW.NAMES[i])
	var w := size.x-X-34
	label(X,size.y-135,FW.PROGRAMS[current.app]+"    •    "+", ".join(names),15,ink,w,true)
	var src: String = (current.local_ip if current.local_ip else "*")+":"+ (current.local_port if current.local_port else "*")
	var dst: String = (current.remote_ip if current.remote_ip else "*")+":"+ (current.remote_port if current.remote_port else "*")
	label(X,size.y-111,"Lokalnie   "+src+"     /     Zdalnie   "+dst,15,muted,w)
	chip(action(3),"Właściwości")
	chip(action(4),"Wyłącz regułę" if current.enabled else "Włącz regułę")
	chip(action(5),"Usuń",false,current.id.is_valid_int())
	label(right-132,size.y-68,"%d / %d" % [selected+1,entries.size()],15,muted,130,false,HORIZONTAL_ALIGNMENT_RIGHT)

func _exceptions() -> void:
	heading("Aplikacje i usługi przychodzące")
	label(X+10,197,"Dozwolony wyjątek",15,muted,250,true)
	for j in 3:
		label(permission(0,j).position.x,197,FW.NAMES[j],15,muted,97,true,HORIZONTAL_ALIGNMENT_CENTER)
	for i in mini(capacity(),entries.size()-offset):
		var item: Dictionary = entries[offset+i]
		label(X+10,row(i).position.y+23,item.name,16,ink,size.x-X-358)
		for j in 3:
			var allowed: bool = item.enabled and (item.profiles & (1<<j))!=0
			chip(permission(i,j),"✓" if allowed else "—",allowed)

func _monitor() -> void:
	heading("Dziennik połączeń")
	chip(action(2),"Wyczyść",false,not entries.is_empty())
	label(X+12,197,"Czas         Kierunek       Protokół         Adres zdalny              Akcja",15,muted,size.x-X-37,true)
	if not entries:
		label(X+12,245,"Brak wpisów. Rejestrowanie ustawisz we właściwościach profilu.",16,muted,size.x-X-45)
		return
	for i in mini(capacity(),entries.size()-offset):
		var data: Dictionary = entries[offset+i]
		var item: Dictionary = data.item
		var r := row(i)
		if i+offset==selected:
			box(r,panel,4,tint)
		var line_y := r.position.y+23
		label(X+12,line_y,data.time.right(8),15,muted,78)
		label(X+97,line_y,"Wych." if item.out else "Przych.",15,ink,77)
		label(X+195,line_y,item.protocol+" "+str(item.port) if item.port else item.protocol,15,ink,111)
		label(X+312,line_y,item.peer if item.peer else "Lokalny",15,ink,152)
		label(X+482,line_y,"Zezwolono" if item.allowed else "Zablokowano",15,good(item.allowed),134,true)
	var entry: Dictionary = entries[selected].item
	label(X,size.y-64,FW.NAMES[entry.profile]+"    •    "+FW.PROGRAMS[entry.app]+"    •    "+entry.reason,16,ink,size.x-X-30,true)

func press(point: Vector2) -> void:
	if editor.visible:
		editor.press(point)
		return
	message = ""
	if confirm:
		if action(18).has_point(point):
			var op := confirm
			confirm = ""
			request(op,entries[selected] if op=="delete" else {})
		elif action(17).has_point(point):
			confirm = ""
		queue_redraw()
		return
	if action(0).has_point(point):
		get_parent().open_page("compmgmt.msc")
		return
	if action(1).has_point(point):
		confirm = "reset"
		queue_redraw()
		return
	for i in NAV.size():
		if nav(i).has_point(point):
			open(i)
			return
	if tab==0:
		if profile<0:
			for i in 3:
				if action(6+i).has_point(point):
					profile = i
		elif action(9).has_point(point):
			profile = -1
		elif action(10).has_point(point) and profile!=FW.active(ui.host):
			request("network",{"name":FW.network(ui.host),"index":profile})
		else:
			var item: Dictionary = FW.policy(disk).profiles[profile]
			for i in 6:
				if action(11+i).has_point(point) and (i!=2 or not item.block_all):
					request("property",{"index":profile,"key":["enabled","block_all","inbound","outbound","drops","accepted"][i]})
	elif action(2).has_point(point):
		if tab in [1,2]:
			editor.open(FW.new_rule(tab==2))
		elif tab==4 and entries:
			request("clear")
	elif tab in [1,2] and entries and action(3).has_point(point):
		editor.open(entries[selected])
	elif tab in [1,2] and entries and action(4).has_point(point):
		var item: Dictionary = entries[selected].duplicate()
		item.enabled = not item.enabled
		request("save",item)
	elif tab in [1,2] and entries and action(5).has_point(point) and entries[selected].id.is_valid_int():
		confirm = "delete"
	else:
		for i in mini(capacity(),entries.size()-offset):
			if not row(i).has_point(point):
				continue
			var now := Time.get_ticks_msec()
			var twice: bool = now-last_click<disk.config.double_ms and selected==offset+i and last_click>0
			selected = offset+i
			last_click = now
			if tab==3:
				for j in 3:
					if permission(i,j).has_point(point):
						var item: Dictionary = entries[selected].duplicate()
						item.profiles = (item.profiles if item.enabled else 0) ^ (1<<j)
						item.enabled = item.profiles!=0
						if not item.enabled:
							item.profiles = 1<<j
						request("save",item)
			elif twice and tab in [1,2]:
				editor.open(entries[selected])
			break
	queue_redraw()

func request(op: String,payload := {}) -> void:
	var reason := "Zapora   /   "+str({"reset":"Przywróć domyślne","delete":"Usuń regułę","network":"Zmień profil sieci","property":"Zmień właściwości","clear":"Wyczyść dziennik","save":"Zapisz regułę"}.get(op))
	if payload.has("name"):
		reason += "   /   "+payload.name
	ui.authorize(reason,commit.bind(op,payload,reason))

func commit(op: String,payload: Dictionary,reason: String) -> void:
	var data := FW.policy(disk)
	match op:
		"reset":
			FW.reset(disk)
			open()
		"network": data.networks[payload.name] = payload.index
		"property":
			var item: Dictionary = data.profiles[payload.index]
			item[payload.key] = not item[payload.key]
		"save":
			FW.save(disk,payload)
			editor.hide()
			refresh()
			selected = maxi(0,entries.find(payload))
		"delete": data.rules.erase(payload)
		"clear": data.log.clear()
	FW.Media.log_event(disk,"Ochrona • "+disk.config.admin+" • "+reason)
	disk.config.firewall = FW.enabled(ui.host)
	message = "Zapisano zmiany."
	ui.shell.files_changed()
	refresh()

func scroll(amount: int) -> void:
	if not editor.visible and not confirm:
		selected += amount
		refresh()

func key(event: InputEventKey) -> void:
	if editor.visible:
		editor.key(event)
		return
	if confirm:
		if event.keycode==KEY_ESCAPE:
			confirm = ""
			queue_redraw()
		return
	match event.keycode:
		KEY_UP: scroll(-1)
		KEY_DOWN: scroll(1)
		KEY_LEFT,KEY_RIGHT: open(posmod(tab+(1 if event.keycode==KEY_RIGHT else -1),NAV.size()))
		KEY_F5: refresh()
		KEY_ENTER,KEY_KP_ENTER:
			if tab in [1,2] and entries:
				editor.open(entries[selected])
		KEY_INSERT:
			if tab in [1,2]:
				editor.open(FW.new_rule(tab==2))
		KEY_DELETE:
			if tab in [1,2]:
				press(action(5).get_center())
