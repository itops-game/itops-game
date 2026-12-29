extends "res://scripts/desktop_art.gd"
## Login, lock and one-operation elevation inside the virtual display.
const Domain := preload("res://scripts/domain_directory.gd")
const OTHER := "Inny użytkownik"
var domain_login := ""
var typing_login := false
const Accounts := preload("res://scripts/os_accounts.gd")
const Wallpaper := preload("res://scripts/desktop_wallpaper.gd")
var disk: Dictionary
var mode := ""
var users := []
var index := 0
var password := ""
var first := ""
var error := ""
var reason := ""
var callback := Callable()

func setup(view: SubViewport) -> void:
	configure(view)
	size = Vector2(view.size)
	disk = ui.system.disk
	login()

func login(locked := false) -> void:
	if not locked:
		Domain.apply(ui.host,false)
	mode = "lock" if locked else "login"
	users = [disk.config.admin] if locked else disk.users.keys().filter(func(k):return not disk.users[k].has("domain_id"))
	if not locked and disk.config.has("domain_id"):
		users.push_front(OTHER)
	index = 0 if OTHER in users else maxi(0,users.find(disk.config.admin))
	_reset()

func request(action: String,run: Callable) -> void:
	if mode!="" or not (ui.shell or ui.tty):
		return
	var current := Accounts.current(disk)
	mode = "sudo" if unix else "uac"
	reason = action
	callback = run
	if unix and not current.admin:
		mode = "denied"
	users = [current.login]
	if not unix and not current.admin:
		users = disk.users.keys().filter(func(key):return disk.users[key].admin and not disk.users[key].has("domain_id"))
		if disk.config.has("domain_id"):
			users.append(OTHER)
	index = 0
	_reset()

func _reset() -> void:
	domain_login = ""
	typing_login = users[index]==OTHER or ui.text_mode and mode=="login"
	password = ""
	first = ""
	error = ""
	palette()
	show()
	move_to_front()
	ui.pointer.move_to_front()
	ui.update_focus()
	queue_redraw()

func _close() -> void:
	password = ""
	first = ""
	callback = Callable()
	mode = ""
	hide()
	ui.update_focus()

func selected() -> Dictionary:
	return disk.users.get(users[index],{})

func needs_password() -> bool:
	return mode!="denied" and (mode!="uac" or not Accounts.current(disk).admin)

func arrow(i: int) -> Rect2:
	var y := 304 if mode in ["login","lock"] else 309
	return Rect2(421+i*392,y,46,43)

func confirm_rect() -> Rect2:
	return Rect2(463,470,354,49) if mode in ["login","lock"] else Rect2(666,458,214,48)

func cancel_rect() -> Rect2:
	return Rect2(400,458,244,48)

func _switch_user(step: int) -> void:
	if users.size()>1:
		index = posmod(index+step,users.size())
		_reset()

func _submit() -> void:
	if mode=="denied":
		_close()
		return
	if ui.text_mode and typing_login:
		if domain_login not in users:
			error = "Nieznany użytkownik."
			domain_login = ""
			return
		index = users.find(domain_login)
		typing_login = false
		error = ""
		return
	var user := selected()
	if not user and users[index]!=OTHER:
		if mode=="login": login()
		error = "Konto jest niedostępne."
		return
	if user.get("disabled",false) or user.get("manual_lock",false):
		error = "Konto jest wyłączone lub zablokowane."
		password = ""
		return
	var online: bool = users[index]==OTHER or user.has("domain_id")
	# Admin consent has no password field. Check the live domain session instead.
	if online and mode=="uac" and not needs_password():
		if not Domain.valid_session(ui.host,user):
			error = "Sesja domenowa wygasła lub kontroler jest niedostępny."
			return
	elif online:
		if typing_login:
			typing_login = false
			return
		var address: String = domain_login if users[index]==OTHER else user.login
		if mode=="uac" and not ("@" in address or "\\" in address):
			address += "@"+disk.config.domain
		var result := Domain.authenticate(ui.host,address,password,mode!="uac")
		error = result.error
		password = ""
		if error:
			return
		if mode=="lock" and result.user.identity!=user.identity:
			error = "Nieprawidłowe konto."
			return
		user = result.user
		if mode=="uac" and not user.admin:
			error = "Wymagany administrator."
			return
		if result.get("cached",false):
			Domain.Media.log_event(disk,"Ochrona • Logowanie offline • "+user.login)
	if not online and not user.has("digest") and mode=="login":
		if password.length()<4:
			error = "Wpisz co najmniej 4 znaki."
			return
		if first=="":
			first = password
			password = ""
			error = ""
			return
		if first!=password:
			password = ""
			first = ""
			error = "Hasła różnią się. Ustaw hasło ponownie."
			return
		Accounts.set_password(user,password)
	if not online and needs_password():
		error = Accounts.login_error(disk,user,password)
		if disk.config.get("audit_login",false):
			var result := "Sukces" if not error else "Odmowa"
			preload("res://scripts/os_media.gd").log_event(disk,"Ochrona • "+result+" • "+mode+" • "+user.login)
		if error:
			password = ""
			return
	var previous := mode
	var run := callback
	_close()
	if previous=="login":
		ui.start_session(user.login)
	elif previous!="lock" and run.is_valid():
		preload("res://scripts/os_media.gd").log_event(disk,("sudo" if unix else "UAC")+" • "+user.login+" • "+reason)
		run.call()
		if ui.shell:
			ui.shell.files_changed()
		elif ui.tty: ui.tty.queue_redraw()

func input_event(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index==MOUSE_BUTTON_LEFT:
		var p: Vector2 = ui.pointer.position
		if users[index]==OTHER and Rect2(473,302,334,50).has_point(p):
			typing_login = true
		elif users[index]==OTHER and Rect2(463,362,354,60).has_point(p):
			typing_login = false
		elif confirm_rect().has_point(p):
			_submit()
		elif mode in ["sudo","uac"] and cancel_rect().has_point(p):
			_close()
		elif arrow(0).has_point(p):
			_switch_user(-1)
		elif arrow(1).has_point(p):
			_switch_user(1)
	elif event is InputEventKey and event.pressed:
		if ui.text_mode and event.ctrl_pressed and event.keycode==KEY_C:
			if mode=="login": login()
			else: _close()
		elif ui.text_mode and event.keycode in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_TAB]: return
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			_submit()
		elif users[index]==OTHER and event.keycode==KEY_TAB:
			typing_login = not typing_login
		elif event.keycode==KEY_TAB and mode in ["sudo","uac","denied"]:
			_close()
		elif event.keycode in [KEY_LEFT,KEY_RIGHT,KEY_TAB,KEY_UP,KEY_DOWN]:
			_switch_user(-1 if event.keycode in [KEY_LEFT,KEY_UP] else 1)
		elif typing_login:
			if event.keycode==KEY_BACKSPACE:
				domain_login = domain_login.left(-1)
			elif event.unicode>32 and event.unicode!=127 and domain_login.length()<72:
				domain_login += String.chr(event.unicode)
			error = ""
		elif event.keycode==KEY_BACKSPACE:
			password = password.left(-1)
			error = ""
		elif needs_password() and event.unicode>=32 and event.unicode!=127 and password.length()<48:
			password += String.chr(event.unicode)
			error = ""
	queue_redraw()

func _identity(y: float,color: Color) -> void:
	if users.size()>1:
		chip(arrow(0),"‹")
		chip(arrow(1),"›")
	if users[index]==OTHER:
		box(Rect2(473,304,334,46),paper,8,tint if typing_login else rule)
		var hint := "DOMENA\\login lub login@domena"
		label(485,334,hint if not domain_login else domain_login.right(28)+("▏" if typing_login else ""),16,muted if not domain_login else ink,311)
	else:
		label(473,y,users[index],22,color,334,true,HORIZONTAL_ALIGNMENT_CENTER)

func _password(y: int,hint: String) -> void:
	box(Rect2(463,y,354,48),paper,8,rule if typing_login else tint)
	label(478,y+31,hint if password=="" else "•".repeat(mini(28,password.length()))+"▏",18,muted if password=="" else ink,324)

func _draw() -> void:
	if mode=="":
		return
	if ui.text_mode:
		var mono: Font = ui.system.linux_cli.editor.mono
		var y := 35
		var title: String = "Lunaris Server 24 LTS   "+disk.config.host+"   tty1"
		var hint := ""
		if mode=="login":
			box(Rect2(Vector2.ZERO,size),Color("0d1117"))
			hint = disk.config.host+" login: "+domain_login
			if not typing_login:
				hint += "\n"+("Powtórz nowe hasło: " if first else ("Nowe hasło: " if not selected().has("digest") else "Hasło: "))
		else:
			box(Rect2(0,612,1280,108),Color("101c28"))
			y = 638
			title = reason
			hint = "[sudo] hasło użytkownika "+disk.config.admin+": " if mode!="denied" else "Brak uprawnień sudo. Naciśnij Enter."
		draw_string(mono,Vector2(22,y),title,HORIZONTAL_ALIGNMENT_LEFT,1236,18,Color("89bfff"))
		for part in hint.split("\n"):
			y += 28
			draw_string(mono,Vector2(22,y),part,HORIZONTAL_ALIGNMENT_LEFT,1236,18,Color("dce5ed"))
		if error: draw_string(mono,Vector2(22,y+27),error,HORIZONTAL_ALIGNMENT_LEFT,1236,18,Color("ff9575"))
		return
	if mode in ["login","lock"]:
		_login_view()
		return
	box(Rect2(Vector2.ZERO,size),Color("040914b8"))
	box(Rect2(358,172,564,376),paper,14,rule,16)
	box(Rect2(358,172,564,78),Color("743052" if unix else "155ba9"),12)
	label(390,221,"Uwierzytelnianie   /   sudo" if unix else "Kontrola konta użytkownika",24,Color.WHITE,506,true)
	label(390,288,reason,20,ink,500,true,HORIZONTAL_ALIGNMENT_CENTER)
	_identity(340,ink)
	if mode=="denied":
		label(392,400,"To konto nie należy do grupy sudo.",19,muted,496,false,HORIZONTAL_ALIGNMENT_CENTER)
	else:
		if needs_password():
			_password(363,"Twoje hasło" if unix else "Hasło administratora")
		else:
			label(395,393,"Zezwolić na wprowadzenie zmian?",20,muted,490,false,HORIZONTAL_ALIGNMENT_CENTER)
		chip(cancel_rect(),"Anuluj   ·   Tab")
	label(390,440,error,16,Color("e16a52"),500,true,HORIZONTAL_ALIGNMENT_CENTER)
	chip(confirm_rect(),"Zamknij" if mode=="denied" else ("Uwierzytelnij" if unix else "Zezwól"),true)

func _login_view() -> void:
	draw_texture_rect(Wallpaper.get_texture(int(unix)+2*int(ui.server)),Rect2(Vector2.ZERO,size),false)
	box(Rect2(Vector2.ZERO,size),Color("13091966" if unix else "04153177"))
	if unix:
		box(Rect2(0,0,1280,52),Color("16131df2"))
		box(Rect2(391,111,498,493),Color("201d2bea"),18,Color("ffffff24"),12)
	label(32,35,ui.system.image.name,19,Color.WHITE,430,true)
	label(765,35,disk.config.host,18,Color.WHITE,480,true,HORIZONTAL_ALIGNMENT_RIGHT)
	draw_circle(Vector2(640,218),63,Color("d36142" if unix else "196bc6"),true,-1,true)
	draw_circle(Vector2(640,201),20,Color.WHITE,true,-1,true)
	draw_arc(Vector2(640,253),29,PI,TAU,48,Color.WHITE,12,true)
	_identity(336,Color.WHITE)
	var initial: bool = users[index]!=OTHER and not selected().has("digest")
	if users[index]==OTHER:
		label(280,124,"Zaloguj do domeny   •   "+disk.config.domain,22,Color.WHITE,720,true,HORIZONTAL_ALIGNMENT_CENTER)
	var hint := "Powtórz hasło" if first!="" else "Nowe hasło do gry" if initial else "Hasło"
	_password(373,hint)
	label(405,450,error if error!="" else ("Użyj fikcyjnego hasła do gry • 4–48 znaków" if initial else ""),16,Color("ffb498") if error!="" else Color.WHITE,470,true,HORIZONTAL_ALIGNMENT_CENTER)
	chip(confirm_rect(),("Dalej" if first=="" else "Ustaw hasło i zaloguj") if initial else ("Odblokuj" if mode=="lock" else "Zaloguj się"),true)
	var help := "←  →    Zmień konto     •     Enter    Zatwierdź" if users.size()>1 else "Enter    Zatwierdź"
	if users[index]==OTHER:
		help = "Tab   Zmień pole     •     ← →   Konto lokalne"
	label(405,567,help,16,Color("eef4ff"),470,false,HORIZONTAL_ALIGNMENT_CENTER)
