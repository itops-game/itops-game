extends "res://scripts/desktop_art.gd"
## Publishing is an elevated operation. Signing in to an SMB host does not
## switch either local desktop to a different profile.
const Shares := preload("res://scripts/network_shares.gd")
const Files := Shares.Files
var shell: Control
var target := {}
var existing := false
var share_name := ""
var grants := {}
var index := 0
var users := []
var enable := false
var explorer: Control
var peer_id := 0
var login := ""
var password := ""
var field := -1
var replace := false
var error := ""

func setup(manager: Control) -> void:
	shell = manager
	configure(shell.ui)
	size = shell.size
	hide()

func _show_form() -> void:
	error = ""
	palette()
	show()
	move_to_front()
	ui.update_focus()
	queue_redraw()

func manage(folder: Dictionary) -> void:
	if unix:
		return
	var info := Files.local_info(ui.host,folder)
	if not info or not info.parent or folder.kind!="folder":
		shell.permissions.alert("Wybierz lokalny folder do udostępnienia.")
		return
	target = folder
	var disk: Dictionary = info.disk
	var share := Shares.published(disk,folder)
	existing = not share.is_empty()
	users = Shares.Accounts.Groups.principals(disk)
	index = disk.users.keys().find(disk.config.admin)
	share_name = share.get("name",folder.name)
	grants = share.get("grants",{}).duplicate()
	if not existing:
		grants[users[index].identity] = 2
	enable = not existing or (disk.config.files and disk.config.smb_rule)
	field = -1
	_show_form()

func connect_to(window: Control,device: Dictionary) -> void:
	var id: int = device.id
	var peer := instance_from_id(id) if is_instance_id_valid(id) else null
	var issue: String = shell.shares.endpoint_error(peer)
	if issue!="":
		shell.permissions.alert(issue)
		return
	if shell.shares.focus(peer):
		window.after_login()
		return
	peer_id = id
	share_name = device.name
	explorer = window
	login = ""
	password = ""
	field = 0
	_show_form()

func close() -> void:
	hide()
	peer_id = 0
	explorer = null
	password = ""
	login = ""
	target = {}
	users = []
	grants = {}
	ui.update_focus()

func submit(remove := false) -> void:
	if peer_id:
		var peer := instance_from_id(peer_id) if is_instance_id_valid(peer_id) else null
		error = shell.shares.authenticate(peer,login,password)
		password = ""
		if error=="":
			var view := explorer
			close()
			shell.files_changed()
			view.after_login()
		else:
			field = 1
			queue_redraw()
		return
	var reason := "Zakończenie udostępniania" if remove else "Udostępnianie folderu w sieci"
	ui.authorize(reason,_apply.bind(remove))

func _apply(remove: bool) -> void:
	if remove:
		Shares.unpublish(shell.home.disk,target)
	else:
		error = Shares.publish(ui.host,target,share_name.strip_edges(),grants,enable)
		if error!="":
			queue_redraw()
			return
	close()

func _draw() -> void:
	box(Rect2(Vector2.ZERO,size),Color("030918a4"))
	if peer_id:
		_draw_login()
	else:
		_draw_access()

func entry(i: int) -> Rect2:
	return Rect2(496,284+i*62,411,46) if peer_id else Rect2(491,173,466,44)

func save_rect() -> Rect2:
	return Rect2(729,464,178,46) if peer_id else Rect2(776,550,181,48)

func cancel_rect() -> Rect2:
	return Rect2(561,464,151,46) if peer_id else Rect2(611,550,150,48)

func stop_rect() -> Rect2:
	return Rect2(323,550,253,48)

func arrow(i: int) -> Rect2:
	return Rect2(324+584*i,269,48,42)

func level_rect(i: int) -> Rect2:
	return Rect2(324+i*214,329,204,44)

func rule_rect() -> Rect2:
	return Rect2(324,430,632,46)

func _draw_entry(i: int,value: String,placeholder: String) -> void:
	var r := entry(i)
	var focused := field==i
	box(r,panel,6,tint if focused else rule)
	var text := value.right(31) if value else placeholder
	label(r.position.x+14,r.position.y+30,text+("▏" if focused and value else ""),18,ink if value else muted,r.size.x-25)

func _draw_login() -> void:
	box(Rect2(338,146,604,406),paper,16,rule,14)
	icon("Sieć",Vector2(397,204),49)
	label(443,200,"Połącz z komputerem",23,ink,460,true)
	label(443,231,share_name+"   •   SMB",19,tint,455,true)
	label(373,313,"Użytkownik",18,ink,120)
	label(373,375,"Hasło",18,ink,120)
	_draw_entry(0,login,"Konto na komputerze docelowym")
	_draw_entry(1,"•".repeat(mini(25,password.length())),"Hasło konta w grze")
	label(374,429,error if error else "Użyj danych konta zdalnego. Tab zmienia pole.",16,tint if error else muted,534)
	chip(cancel_rect(),"Anuluj")
	chip(save_rect(),"Połącz",true)

func _draw_access() -> void:
	box(Rect2(285,73,710,564),paper,16,rule,14)
	icon("Pliki",Vector2(346,124),44)
	label(386,120,"Udostępnianie w sieci",24,ink,520,true)
	label(387,146,shell.home.config.host+"   /   "+target.name,16,muted,568)
	label(324,201,"Nazwa udziału",18,ink,162)
	_draw_entry(0,share_name,"Nazwa folderu w sieci")
	label(324,251,"Konto lub grupa lokalna",17,muted,300,true)
	var user: Dictionary = users[index]
	chip(arrow(0),"‹")
	chip(arrow(1),"›")
	label(378,298,user.login+"    ·    "+str(index+1)+" / "+str(users.size()),20,ink,524,true,HORIZONTAL_ALIGNMENT_CENTER)
	var group: bool = user.get("group",false)
	var level: int = grants.get(user.identity,0) if group else mini(2,Shares.Accounts.Groups.effective(shell.home.disk,user,grants))
	for i in 3:
		chip(level_rect(i),Shares.LEVELS[i],i==level)
	var info := Files.local_info(ui.host,target)
	var effective := level
	if info and not group:
		info.account = user
		if not Files.readable(info):
			effective = 0
		elif not Files.writable(info):
			effective = mini(level,1)
	label(325,405,"Obowiązują też indywidualne prawa do plików." if group else "Dostęp po uwzględnieniu praw lokalnych   •   "+Shares.LEVELS[effective],16,muted,632)
	if shell.home.config.files and shell.home.config.smb_rule:
		chip(rule_rect(),"SMB w sieci lokalnej   •   Włączone w ustawieniach administracji",false,false)
	else:
		chip(rule_rect(),("✓   " if enable else "○   ")+"Włącz usługę SMB i zezwól na SMB w zaporze dla sieci lokalnej",enable)
	var hint := "Strzałki zmieniają konto lub grupę. Delete usuwa jawny wpis."
	if effective<level:
		hint = "Lokalne prawa ograniczają dostęp. Sprawdź opcję Uprawnienia."
	label(325,514,error if error else hint,16,tint if error or effective<level else muted,630)
	if existing:
		chip(stop_rect(),"Przestań udostępniać")
	chip(cancel_rect(),"Anuluj")
	chip(save_rect(),"Zapisz" if existing else "Udostępnij",true)

func press(p: Vector2) -> void:
	error = ""
	if cancel_rect().has_point(p):
		close()
	elif save_rect().has_point(p):
		submit()
	elif peer_id:
		for i in 2:
			if entry(i).has_point(p):
				field = i
	elif entry(0).has_point(p):
		field = 0
		replace = true
	else:
		field = -1
		if existing and stop_rect().has_point(p):
			submit(true)
		elif rule_rect().has_point(p) and not (shell.home.config.files and shell.home.config.smb_rule):
			enable = not enable
		for i in 2:
			if arrow(i).has_point(p):
				index = posmod(index+2*i-1,users.size())
		for i in 3:
			if level_rect(i).has_point(p):
				grants[users[index].identity] = i
	queue_redraw()

func key(event: InputEventKey) -> void:
	var code := event.keycode
	error = ""
	if code==KEY_F4:
		close()
	elif code==KEY_TAB:
		field = 1-field if peer_id else (-1 if field==0 else 0)
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		if peer_id and field==0:
			field = 1
		elif not peer_id and field==0:
			field = -1
		else:
			submit()
	elif field>=0 and (code==KEY_BACKSPACE or (event.unicode>=32 and event.unicode!=127)):
		var value := (login if field==0 else password) if peer_id else ("" if replace else share_name)
		replace = false
		value = value.left(-1) if code==KEY_BACKSPACE else value+String.chr(event.unicode)
		if not peer_id:
			share_name = value.left(64)
		elif field==0:
			login = value.left(20)
		else:
			password = value.left(48)
	elif not peer_id and field==-1:
		if code in [KEY_LEFT,KEY_RIGHT]:
			index = posmod(index+(-1 if code==KEY_LEFT else 1),users.size())
		elif code==KEY_DELETE:
			grants.erase(users[index].identity)
		elif code in [KEY_0,KEY_1,KEY_2]:
			grants[users[index].identity] = code-KEY_0
	queue_redraw()
