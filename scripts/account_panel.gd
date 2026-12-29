extends "res://scripts/desktop_art.gd"
## Local account tools and a signed-in domain user's password change.
const Accounts := preload("res://scripts/os_accounts.gd")
const Media := preload("res://scripts/os_media.gd")
const RIGHTS := ["Brak dostępu","Odczyt","Modyfikacja"]
const MODES := ["2770   rwxrws---","2775   rwxrwsr-x","2777   rwxrwsrwx"]
var disk: Dictionary
var login := ""
var form := ""
var fields := ["","",""]
var field := 0
var elevated := false
var message := ""
var choice := 0

func setup(view: SubViewport) -> void:
	configure(view)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disk = ui.system.disk
	reset()

func reset() -> void:
	login = disk.config.admin
	_edit("")

func _edit(value: String) -> void:
	form = value
	fields = ["","",""]
	field = 0
	choice = 0
	elevated = false
	message = ""
	queue_redraw()

func select_user(step: int) -> void:
	var users: Array = disk.users.keys()
	login = users[posmod(users.find(login)+step,users.size())]
	message = ""
	queue_redraw()

func control(i: int) -> Rect2:
	match i:
		0: return Rect2(24,128,45,43)
		1: return Rect2(size.x-276,128,45,43)
		2: return Rect2(size.x-215,128,189,43)
	var height := (size.y-245)/6
	return Rect2(24,191+(i-3)*height,size.x-48,height-4)

func field_rect(i: int) -> Rect2:
	return Rect2(286,174+i*53,size.x-327,42)

func action(save: bool) -> Rect2:
	return Rect2(size.x-(212 if save else 401),size.y-110,174,44)

func _draw() -> void:
	if not visible:
		return
	if form=="groups":
		_groups()
	elif form=="":
		_overview()
	else:
		_form()
	box(Rect2(1,size.y-42,size.x-2,41),panel,7)
	var help := "← →   Zmień konto    •    ↑ ↓   Wybierz opcję    •    Enter   Zatwierdź" if not form else "Tab   Następne pole    •    Enter   Dalej    •    F2   Anuluj"
	if form=="groups":
		help = "← →   Zmień konto    •    ↑ ↓   Grupa    •    Enter   Zmień członkostwo    •    F2   Wróć"
	label(20,size.y-15,message if message!="" else help,16,tint if message!="" else muted,size.x-48)

func _overview() -> void:
	var user: Dictionary = disk.users[login]
	var active: bool = login==disk.config.admin
	chip(control(0),"‹",false,disk.users.size()>1)
	chip(control(1),"›",false,disk.users.size()>1)
	chip(control(2),"+   Dodaj konto",choice==0)
	draw_circle(Vector2(111,149),24,accent,true,-1,true)
	label(89,157,login.left(1).to_upper(),22,Color.WHITE,44,true,HORIZONTAL_ALIGNMENT_CENTER)
	label(153,145,login+("   •   Twoje konto" if active else ""),20,ink,size.x-439,true)
	var path := ("/home/"+login+"     •     UID "+str(user.uid)) if unix else "C:\\Users\\"+login
	label(153,169,path+"     •     "+str(disk.users.keys().find(login)+1)+" / "+str(disk.users.size()),15,muted,size.x-439)
	var rows := [
		["Grupa sudo" if unix else "Typ konta", ("Członek" if user.admin else "Poza grupą") if unix else Accounts.role(disk,user)],
		["Grupa zespol   /   Wspólne" if unix else "Wspólne   /   Uprawnienia NTFS", ("Członek" if user.team else "Poza grupą") if unix else RIGHTS[user.access]],
		["Wspólne   /   root:zespol" if unix else "Grupy lokalne", MODES[disk.others] if unix else "Pokaż grupy"],
		["Hasło lokalne","Zmień hasło" if active else "Resetuj hasło"],
		["Usuń konto i jego pliki","Bieżące konto" if active else "Usuń konto"],
		["Użytkownicy i grupy","Edytuj członkostwo"]
	]
	for i in rows.size():
		var r := control(i+3)
		var enabled: bool = i!=4 or not active
		var focused := choice==i+1
		if focused or r.has_point(ui.pointer.position-global_position):
			box(r,panel,6)
		var y := r.get_center().y
		label(42,y+6,rows[i][0],18,ink,size.x-382,focused)
		if enabled:
			chip(Rect2(size.x-284,y-19,245,38),rows[i][1]+"   ›",focused)
		else:
			label(size.x-285,y+6,rows[i][1],17,muted,235,false,HORIZONTAL_ALIGNMENT_CENTER)

func _form() -> void:
	var adding := form=="add"
	var deleting := form=="delete"
	var title := "Nowe konto lokalne" if adding else ("Usuń konto   /   " if deleting else "Hasło   /   ")+login
	label(37,149,title,23,ink,size.x-74,true)
	if deleting:
		label(38,217,"Usunąć konto i wszystkie pliki prywatne użytkownika "+login+"?",20,ink,size.x-76,true)
		label(38,265,"Pliki w folderze Wspólne pozostaną na dysku.",18,muted,size.x-76)
	else:
		var names := ["Login" if adding else "Obecne hasło","Nowe hasło","Powtórz hasło"]
		for i in 3:
			if i==0 and not adding and login!=disk.config.admin:
				continue
			var r := field_rect(i)
			label(40,r.position.y+28,names[i],18,ink,236)
			box(r,panel,6,tint if i==field else rule)
			var value: String = fields[i] if adding and i==0 else "•".repeat(mini(30,fields[i].length()))
			label(302,r.position.y+28,value+("▏" if i==field else ""),19,ink,r.size.x-32)
		if adding:
			label(40,361,"Grupa sudo" if unix else "Typ konta",18,ink,230)
			chip(field_rect(3),Accounts.role(disk,{"admin":elevated})+"   ›",field==3)
		else:
			label(40,359,"Użyj fikcyjnego hasła do gry • %d–48 znaków" % disk.config.get("password_min",4),17,muted,size.x-80)
	chip(action(false),"Anuluj")
	chip(action(true),"Usuń" if deleting else "Utwórz" if adding else "Zapisz",true)

func _report(result: String,success: String) -> void:
	if result=="":
		Media.log_event(disk,success)
		Accounts.mount(disk)
		_edit("")
		ui.shell.files_changed()
	message = success if result=="" else result
	queue_redraw()

func _apply(operation: String) -> void:
	var user: Dictionary = disk.users[login]
	match operation:
		"add":
			var result := Accounts.add(disk,fields[0],fields[1],elevated)
			if result=="":
				login = fields[0]
			_report(result,"Utworzono konto • "+login)
		"password":
			Accounts.set_password(user,fields[1],disk.config.get("password_history",0))
			_report("","Zmieniono hasło • "+login)
		"delete":
			var old := login
			var result := Accounts.remove(disk,user)
			login = disk.config.admin
			_report(result,"Usunięto konto • "+old)
		"role":
			_report(Accounts.set_role(disk,user,not user.admin),"Zmieniono uprawnienia • "+login)
		"access":
			if unix:
				user.team = not user.team
			else:
				user.access = (user.access+1)%3
			_report("","Zmieniono dostęp do Wspólne • "+login)
		"mode":
			disk.others = (disk.others+1)%3
			_report("","Wspólne • chmod "+MODES[disk.others].left(4))

func submit() -> void:
	if not form:
		return
	if form=="password" and disk.users[login].has("domain_id"):
		if fields[1]!=fields[2]:
			message = "Hasła muszą być jednakowe."
			queue_redraw()
			return
		var issue := preload("res://scripts/domain_directory.gd").change_password(ui.host,fields[0],fields[1])
		_report(issue,"Zmieniono hasło domenowe • "+login)
		return
	if form!="delete":
		message = Accounts.password_problem(disk,fields[0] if form=="add" else login,fields[1])
		if fields[1]!=fields[2]:
			message = "Hasła muszą być jednakowe."
		if message!="":
			queue_redraw()
			return
		if form=="password" and login==disk.config.admin:
			if not Accounts.verify(Accounts.current(disk),fields[0]):
				message = "Nieprawidłowe obecne hasło."
				queue_redraw()
				return
			_apply(form)
			return
	var title: String = {"add":"Dodanie konta","delete":"Usunięcie konta","password":"Reset hasła"}[form]
	ui.authorize(title+"   /   "+(fields[0] if form=="add" else login),_apply.bind(form))

func pick(i: int) -> void:
	if (i==7 or (i==6 and login!=disk.config.admin)) and disk.users[login].has("domain_id"):
		message = "Kontem zarządza administrator domeny."
		queue_redraw()
		return
	match i:
		0,1: select_user(-1 if i==0 else 1)
		2: _edit("add")
		3: ui.authorize("Zmiana typu konta   /   "+login,_apply.bind("role"))
		4: ui.authorize("Uprawnienia do Wspólne   /   "+login,_apply.bind("access"))
		5:
			if unix:
				ui.authorize("chmod   /   Wspólne",_apply.bind("mode"))
			else:
				_edit("groups")
		8: _edit("groups")
		6:
			_edit("password")
			if login!=disk.config.admin:
				field = 1
		7:
			if login!=disk.config.admin:
				_edit("delete")
	queue_redraw()

func activate(p: Vector2) -> void:
	if form=="groups":
		if control(0).has_point(p) or control(1).has_point(p):
			select_user(-1 if control(0).has_point(p) else 1)
		elif control(2).has_point(p):
			_edit("")
		elif group_nav(0).has_point(p) or group_nav(1).has_point(p):
			choice = posmod(choice+(-1 if group_nav(0).has_point(p) else 1),Accounts.Groups.names(disk).size())
		else:
			for i in 6:
				var pos: int = choice-choice%6+i
				if control(3+i).has_point(p) and pos<Accounts.Groups.names(disk).size():
					choice = pos
					_toggle_group()
	elif not form:
		for i in 9:
			if control(i).has_point(p):
				pick(i)
				return
	elif action(false).has_point(p):
		_edit("")
	elif action(true).has_point(p):
		submit()
	elif form!="delete":
		for i in 4:
			if field_rect(i).has_point(p):
				if i==3 and form=="add":
					elevated = not elevated
					field = 3
				elif i<3 and (i!=0 or form=="add" or login==disk.config.admin):
					field = i
	queue_redraw()

func key(event: InputEventKey) -> void:
	var code := event.keycode
	if code==KEY_F2:
		_edit("")
	elif form=="groups":
		if code in [KEY_LEFT,KEY_RIGHT]:
			select_user(-1 if code==KEY_LEFT else 1)
		elif code in [KEY_DOWN,KEY_UP]:
			choice = posmod(choice+(1 if code==KEY_DOWN else -1),Accounts.Groups.names(disk).size())
		elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			_toggle_group()
	elif not form:
		if code in [KEY_LEFT,KEY_RIGHT]:
			select_user(-1 if code==KEY_LEFT else 1)
		elif code in [KEY_DOWN,KEY_UP]:
			choice = posmod(choice+(1 if code==KEY_DOWN else -1),7)
		elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			pick(choice+2)
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		if field<2 and form!="delete":
			field += 1
		else:
			submit()
	elif form!="delete":
		if code in [KEY_TAB,KEY_UP,KEY_DOWN]:
			var start := 1 if form=="password" and login!=disk.config.admin else 0
			field = start+posmod(field-start+(-1 if code==KEY_UP or event.shift_pressed else 1),(4 if form=="add" else 3)-start)
		elif field==3:
			if code==KEY_SPACE:
				elevated = not elevated
		elif code==KEY_BACKSPACE:
			fields[field] = fields[field].left(-1)
		elif event.unicode>=32 and event.unicode!=127:
			fields[field] = (fields[field]+String.chr(event.unicode)).left(20 if form=="add" and field==0 else 48)
	queue_redraw()

func group_nav(i: int) -> Rect2:
	return Rect2(size.x-392+54*i,128,48,43)

func _groups() -> void:
	var all := Accounts.Groups.names(disk)
	var selected := Accounts.Groups.memberships(disk,disk.users[login])
	chip(control(0),"‹")
	chip(control(1),"›")
	chip(control(2),"Wróć")
	label(86,156,login+"   •   Grupy   "+str(choice+1)+" / "+str(all.size()),19,ink,size.x-484,true)
	chip(group_nav(0),"↑")
	chip(group_nav(1),"↓")
	for i in 6:
		var pos: int = choice-choice%6+i
		if pos>=all.size():
			break
		var group: String = all[pos]
		var r := control(i+3)
		var fixed: bool = group in Accounts.Groups.AUTO or (unix and group==login)
		if choice==pos or r.has_point(ui.pointer.position-global_position):
			box(r,panel,6)
		label(42,r.get_center().y+6,group,18,ink,size.x-265,choice==pos)
		chip(Rect2(size.x-213,r.position.y,185,r.size.y),"Automatycznie" if fixed else ("Członek" if group in selected else "Dodaj"),group in selected,not fixed)

func _toggle_group() -> void:
	var group: String = Accounts.Groups.names(disk)[choice]
	if group in Accounts.Groups.AUTO or (unix and group==login):
		message = "Członkostwo automatyczne."
		return
	var user: Dictionary = disk.users[login]
	var enable: bool = group not in Accounts.Groups.memberships(disk,user)
	ui.authorize(login+"   /   "+group,_change_group.bind(user,group,enable))

func _change_group(user: Dictionary,group: String,enable: bool) -> void:
	message = Accounts.membership(disk,user,group,enable)
	if message=="":
		message = ("Dodano do grupy " if enable else "Usunięto z grupy ")+group
		Accounts.mount(disk)
		Media.log_event(disk,user.login+" • "+message)
		ui.shell.files_changed()
	queue_redraw()
