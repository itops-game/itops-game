extends "res://scripts/desktop_art.gd"
## Property sheet drawn over Explorer or the desktop. Stage changes until Save.
const Files := preload("res://scripts/virtual_files.gd")
const Rights := Files.Rights
var shell: Control
var target := {}
var acl := {}
var mode := 0
var clear_mode := false
var index := 0
var users := []
var info := {}
var error := ""

func setup(manager: Control) -> void:
	shell = manager
	configure(shell.ui)
	size = shell.size
	hide()

func open(file: Dictionary) -> void:
	info = Files.local_info(ui.host,file)
	if not info:
		alert("Nie znaleziono pliku lub folderu.")
		return
	target = file
	error = ""
	users = Rights.Groups.principals(info.disk)
	index = info.disk.users.keys().find(info.disk.config.admin)
	mode = target.get("mode",Rights.native_mode(target,info))
	clear_mode = not target.has("mode")
	acl = target.get("acl",{}).duplicate()
	_show_panel()

func alert(message: String) -> void:
	error = message
	_show_panel()

func _show_panel() -> void:
	palette()
	show()
	move_to_front()
	ui.update_focus()
	queue_redraw()

func close() -> void:
	hide()
	info = {}
	target = {}
	users = []
	ui.update_focus()

func save(approved := false) -> void:
	var live := Files.local_info(ui.host,target)
	if not live:
		alert("Odłączono nośnik lub usunięto element.")
		return
	var user := Rights.current(live.disk)
	if not approved and not Rights.is_owner(target,user):
		ui.authorize("Zmiana uprawnień   /   "+target.name,save.bind(true))
		return
	if unix:
		if clear_mode:
			target.erase("mode")
			target.erase("posix_acl")
		else:
			target.mode = mode
	else:
		target.acl = acl.duplicate()
	preload("res://scripts/os_media.gd").log_event(live.disk,"Uprawnienia • "+user.login+" • "+target.name)
	close()
	shell.files_changed()

func principal(step: int) -> void:
	index = posmod(index+step,users.size())
	queue_redraw()

func mask() -> int:
	var user: Dictionary = users[index]
	if user.get("group",false):
		return acl.get(user.identity,0)
	return Rights.Groups.effective(info.disk,user,acl,Rights.calculate(info,user,true))

func bit_rect(i: int) -> Rect2:
	if unix:
		return Rect2(608+(i%3)*106,306+floori(i/3.0)*50,99,42)
	return Rect2(361+(i%2)*285,318+floori(i/2.0)*62,272,52)

func arrow(i: int) -> Rect2:
	return Rect2(360+i*516,246,46,43)

func save_rect() -> Rect2:
	return Rect2(765,528,158,46)

func cancel_rect() -> Rect2:
	return Rect2(594,528,152,46)

func reset_rect() -> Rect2:
	return Rect2(358,528,216,46)

func _draw() -> void:
	box(Rect2(Vector2.ZERO,size),Color("030918a4"))
	if error!="":
		box(Rect2(318,246,644,224),paper,14,rule,10)
		label(349,299,"Nie można wykonać operacji",23,ink,567,true)
		label(349,352,error,18,muted,580)
		chip(Rect2(720,394,208,46),"Zamknij",true)
		return
	box(Rect2(320,108,640,504),paper,15,rule,14)
	label(359,158,"Uprawnienia   /   "+("Lunaris" if unix else "Fenora"),24,ink,533,true)
	label(360,197,target.name if target.name!="" else ui.host.target_label(info.slot),20,tint,560,true)
	label(360,224,"Właściciel   •   "+target.get("owner_name","System"),16,muted,555)
	if unix:
		_linux()
	else:
		_windows()
	chip(reset_rect(),"Przywróć domyślne" if unix else "Dziedzicz z folderu")
	chip(cancel_rect(),"Anuluj")
	chip(save_rect(),"Zapisz",true)

func _linux() -> void:
	var digits := "%d%d%d" % [(mode>>6)&7,(mode>>3)&7,mode&7]
	label(364,283,"Tryb   "+digits+("   •   domyślny" if clear_mode else ""),18,tint,230,true)
	for j in 3:
		label(607+j*106,283,["Odczyt","Zapis","Wejście" if target.kind=="folder" else "Wykonanie"][j],16,ink,102,true,HORIZONTAL_ALIGNMENT_CENTER)
		label(363,333+j*50,["Właściciel","Grupa   /   "+Rights.group_of(target,info),"Pozostali"][j],18,ink,234)
	for i in 9:
		var on := bool(mode & (1<<(8-i)))
		chip(bit_rect(i),"rwx"[i%3] if on else "–",on)
	label(361,493,"Usuwanie i zmiana nazwy zależą od praw do folderu nadrzędnego.",16,muted,560)

func _windows() -> void:
	chip(arrow(0),"‹")
	chip(arrow(1),"›")
	var user: Dictionary = users[index]
	var rights := mask()
	label(413,275,user.login+"    ·    "+str(index+1)+" / "+str(users.size()),20,ink,455,true,HORIZONTAL_ALIGNMENT_CENTER)
	for i in 4:
		var on := bool(rights & [4,2,1,8][i])
		var text: String = ["Odczyt","Zapis","Przechodzenie" if target.kind=="folder" else "Wykonanie","Usuwanie"][i]
		chip(bit_rect(i),text+("    •    Tak" if on else "    •    Nie"),on)
	var state := "Uprawnienia jawne" if acl.has(user.identity) else "Uprawnienia dziedziczone"
	if user.get("group",false) and not acl.has(user.identity):
		state = "Brak wpisu grupowego"
	label(361,478,state+"   /   "+user.login,17,muted,555)
	label(361,504,"Strzałki zmieniają konto lub grupę. Kliknij prawo, aby je zmienić.",16,muted,560)

func toggle_bit(i: int) -> void:
	if unix:
		clear_mode = false
		mode ^= 1<<(8-i)
	else:
		acl[users[index].identity] = mask() ^ [4,2,1,8][i]
	queue_redraw()

func press(p: Vector2) -> void:
	if error!="":
		close()
	elif cancel_rect().has_point(p):
		close()
	elif save_rect().has_point(p):
		save()
	elif reset_rect().has_point(p):
		if unix:
			mode = Rights.native_mode(target,info)
			clear_mode = true
		else:
			acl.erase(users[index].identity)
	elif not unix and arrow(0).has_point(p):
		principal(-1)
	elif not unix and arrow(1).has_point(p):
		principal(1)
	else:
		for i in (9 if unix else 4):
			if bit_rect(i).has_point(p):
				toggle_bit(i)
	queue_redraw()

func key(event: InputEventKey) -> void:
	if event.echo:
		return
	var code := event.keycode
	if code in [KEY_TAB,KEY_F4] or (error!="" and code==KEY_ENTER):
		close()
	elif error!="":
		return
	elif code in [KEY_ENTER,KEY_KP_ENTER]:
		save()
	elif not unix and code in [KEY_LEFT,KEY_RIGHT]:
		principal(-1 if code==KEY_LEFT else 1)
	elif code>=KEY_1 and code<KEY_1+(9 if unix else 4):
		toggle_bit(code-KEY_1)
