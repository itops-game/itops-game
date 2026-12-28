extends "res://scripts/desktop_art.gd"
## Edits a detached copy. Only a confirmed UAC callback changes the disk.
const FW := preload("res://scripts/fenora_firewall.gd")
const FIELDS := ["local_port","remote_port","local_ip","remote_ip","name"]
const CAPTIONS := ["Port lokalny","Port zdalny","Adres lokalny","Adres zdalny","Nazwa reguły"]
var draft := {}
var step := 0
var field := -1
var replace := true
var error := ""

func setup(view: SubViewport) -> void:
	configure(view)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hide()

func open(rule: Dictionary) -> void:
	draft = rule.duplicate(true)
	step = 0
	error = ""
	focus_field(1 if rule.out else 0)
	palette()
	show()
	queue_redraw()

func origin() -> Vector2:
	return ((size-Vector2(694,454))/2+Vector2(0,22)).round()

func rect(i: int) -> Rect2:
	var p := origin()
	if i<4:
		return Rect2(p+Vector2(200,158+i*45),Vector2(460,37))
	if i==4:
		return Rect2(p+Vector2(200,70),Vector2(460,41))
	if i in [5,6]:
		return Rect2(p+Vector2(200 if i==5 else 616,57),Vector2(44,37))
	if i in [7,8,9,10]:
		return Rect2(p+Vector2(200+(i-7)*116,105),Vector2(112,38))
	if i in [11,12]:
		return Rect2(p+Vector2(200+(i-11)*233,133),Vector2(227,40))
	if i in [13,14,15]:
		return Rect2(p+Vector2(200+(i-13)*155,197),Vector2(150,40))
	return Rect2(p+Vector2(206+(i-16)*154,392),Vector2(146,41))

func ports() -> bool:
	return draft.protocol in ["TCP","UDP"]

func focus_field(i: int) -> void:
	field = i if i>=2 or ports() else 2
	replace = true

func _draw() -> void:
	box(Rect2(1,47,size.x-2,size.y-48),Color("06162e99"),9)
	var p := origin()
	box(Rect2(p,Vector2(694,454)),paper,12,rule,10)
	var caption := "Właściwości reguły" if draft.id else ("Nowa reguła wychodząca" if draft.out else "Nowa reguła przychodząca")
	label(p.x+30,p.y+36,caption,22,ink,490,true)
	label(p.x+534,p.y+35,"Krok %d z 2" % (step+1),16,muted,126,true,HORIZONTAL_ALIGNMENT_RIGHT)
	if step==0:
		label(p.x+30,p.y+82,"Program",17,ink)
		chip(rect(5),"‹")
		chip(rect(6),"›")
		label(p.x+247,p.y+82,FW.PROGRAMS[draft.app],17,ink,366,true,HORIZONTAL_ALIGNMENT_CENTER)
		label(p.x+30,p.y+130,"Protokół",17,ink)
		for i in 4:
			chip(rect(7+i),FW.PROTOCOLS[i],draft.protocol==FW.PROTOCOLS[i])
		label(p.x+30,p.y+357,"Puste pole = dowolny zakres. Porty np. 80,443,8000-8080.",15,muted,645)
		label(p.x+30,p.y+378,"Adresy IPv4, np. 192.168.10.0/24, pojedynczy adres lub LocalSubnet.",15,muted,650)
	else:
		label(p.x+30,p.y+160,"Akcja",17,ink)
		chip(rect(11),"Zezwalaj na połączenie",draft.allow)
		chip(rect(12),"Blokuj połączenie",not draft.allow)
		label(p.x+30,p.y+223,"Profile",17,ink)
		for i in 3:
			var checked: bool = (draft.profiles & (1<<i))!=0
			chip(rect(13+i),("✓   " if checked else "")+FW.NAMES[i],checked)
		box(Rect2(p+Vector2(30,259),Vector2(630,83)),panel,6)
		label(p.x+46,p.y+288,FW.PROGRAMS[draft.app]+"    •    "+draft.protocol,17,ink,595,true)
		label(p.x+46,p.y+319,"Lokalnie   "+endpoint("local")+"       Zdalnie   "+endpoint("remote"),16,muted,595)
		chip(rect(17),"‹   Wstecz")
	for i in ([0,1,2,3] if step==0 else [4]):
		var r := rect(i)
		var usable: bool = i>=2 or ports()
		var value: String = draft[FIELDS[i]] if usable else "Nie dotyczy"
		label(p.x+30,r.get_center().y+6,CAPTIONS[i],16,ink)
		box(r,paper if usable else panel,6,tint if field==i else rule)
		if field==i and replace and value:
			box(r.grow(-3),panel,5)
		label(r.position.x+13,r.get_center().y+6,value.right(41)+("▏" if field==i else "") if value or field==i else "Dowolny",16,ink if usable and value else muted,432)
	chip(rect(16),"Anuluj")
	chip(rect(18),"Dalej   ›" if not step else "Zapisz",true)
	if error:
		box(Rect2(p+Vector2(25,346),Vector2(644,39)),paper)
		label(p.x+30,p.y+372,error,16,Color("d45439"),630,true)

func endpoint(prefix: String) -> String:
	var address: String = draft[prefix+"_ip"]
	var port: String = draft[prefix+"_port"]
	return (address if address else "*")+(":"+port if ports() and port else "")

func advance() -> void:
	if not step:
		if not ports():
			draft.local_port = ""
			draft.remote_port = ""
		for i in 4:
			var value: String = draft[FIELDS[i]].strip_edges()
			if not (FW.valid_ports(value) if i<2 else FW.valid_ips(value)):
				error = "Nieprawidłowa wartość pola „"+CAPTIONS[i]+"”."
				focus_field(i)
				return
			draft[FIELDS[i]] = value
		step = 1
		focus_field(4)
	elif not draft.name.strip_edges():
		error = "Wpisz nazwę reguły."
	elif not draft.profiles:
		error = "Wybierz przynajmniej jeden profil."
	else:
		draft.name = draft.name.strip_edges()
		get_parent().request("save",draft)

func press(point: Vector2) -> void:
	var ids := [0,1,2,3,5,6,7,8,9,10,16,18] if not step else [4,11,12,13,14,15,16,17,18]
	for i in ids:
		if not rect(i).has_point(point):
			continue
		error = ""
		match i:
			0,1,2,3,4: focus_field(i)
			5,6: draft.app = posmod(draft.app+(1 if i==6 else -1),FW.PROGRAMS.size())
			7,8,9,10:
				draft.protocol = FW.PROTOCOLS[i-7]
				if not ports() and field<2:
					focus_field(2)
			11,12: draft.allow = i==11
			13,14,15: draft.profiles = draft.profiles ^ (1<<(i-13))
			16: hide()
			17:
				step = 0
				focus_field(0)
			18: advance()
		queue_redraw()
		return

func key(event: InputEventKey) -> void:
	error = ""
	var k: String = FIELDS[field]
	match event.keycode:
		KEY_ESCAPE: hide()
		KEY_TAB:
			if not step:
				var count := 4 if ports() else 2
				focus_field(4-count+posmod(field+( -1 if event.shift_pressed else 1),count))
		KEY_ENTER,KEY_KP_ENTER:
			if not event.echo:
				advance()
		KEY_BACKSPACE,KEY_DELETE:
			draft[k] = "" if replace or event.keycode==KEY_DELETE else draft[k].left(-1)
			replace = false
		_:
			if event.ctrl_pressed and event.keycode==KEY_A:
				replace = true
			elif event.unicode>=32 and event.unicode!=127 and not event.ctrl_pressed:
				var value: String = "" if replace else draft[k]
				draft[k] = (value+String.chr(event.unicode)).left(48 if field==4 else 80)
				replace = false
	queue_redraw()
