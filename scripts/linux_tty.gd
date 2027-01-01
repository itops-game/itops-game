extends "res://scripts/desktop_window.gd"
## Keyboard-only virtual console. No launcher, window manager or pointer.
const BG := Color("0d1117")
const FG := Color("dce5ed")
const GREEN := Color("80dfab")
const BLUE := Color("89bfff")
const COLS := 111
var commands := []
var at := 0
var offset := 0
var account := {}

func start(view: SubViewport,client: Session) -> void:
	configure(view)
	size = Vector2(view.size)
	session = client
	session.history.clear()
	session.history.append("Lunaris Server 24 LTS   "+session.config.host+"   tty1")
	session.history.append("")
	session.history.append("Witaj, "+session.config.admin+". Wpisz help, aby wyświetlić polecenia.")
	session.history.append("Sieć     ip addr     ip route     nmcli device status")
	session.history.append("Pakiety  sudo apt update     sudo apt install openssh-server")
	session.history.append("")

func _draw() -> void:
	box(Rect2(Vector2.ZERO,size),BG)
	if session.editing_terminal():
		session.linux_cli.editor.draw(self)
		return
	var prompt := session.prompt()
	if account: prompt = "Powtórz hasło: " if account.has("first") else "Nowe hasło: "
	var input := prompt+("" if account or session.linux_cli.request or session.serial.secret() or session.wifi_secret() else session.command)
	var caret := maxi(0,input.length()-offset)
	var lines := []
	for item in session.history:
		for i in range(0,maxi(1,item.length()),COLS): lines.append(item.substr(i,COLS))
	var current := lines.size()
	for i in range(0,input.length()+1,COLS): lines.append(input.substr(i,COLS))
	var limit := maxi(0,lines.size()-27)
	var first := limit-clampi(session.scroll,0,limit)
	var font := session.linux_cli.editor.mono
	for i in range(first,mini(first+27,lines.size())):
		var y := 33+(i-first)*25
		var text: String = lines[i]
		var color := FG
		if i>=current: color = GREEN
		elif text.begins_with("Lunaris Server") or text.begins_with(session.config.admin+"@"): color = BLUE
		draw_string(font,Vector2(22,y),text,HORIZONTAL_ALIGNMENT_LEFT,1236,18,color)
		if i==current+int(caret/COLS):
			var x := 22+font.get_string_size(text.left(caret%COLS),HORIZONTAL_ALIGNMENT_LEFT,-1,18).x
			draw_rect(Rect2(x,y+3,10,2),GREEN)
	if session.scroll: label(20,706,"Przewijanie • PgDn wraca do wiersza poleceń",15,BLUE,900)

func begin_account(op: String,login: String) -> void:
	if op=="delete":
		var issue := Session.Media.Accounts.remove(session.disk,session.disk.users[login])
		session.history.append(issue if issue else "Usunięto konto "+login)
	else: account = {"op":op,"login":login}
	queue_redraw()

func password(value: String) -> void:
	if not account.has("first"):
		account.first = value
		return
	var name_text: String = account.login
	var disk := session.disk
	var issue := Session.Media.Accounts.password_problem(disk,name_text,value)
	if value!=account.first: issue = "Hasła różnią się."
	if not issue:
		if account.op=="add": issue = Session.Media.Accounts.add(disk,name_text,value,false)
		else: Session.Media.Accounts.set_password(disk.users[name_text],value,disk.config.get("password_history",0))
	session.history.append(issue if issue else "Zapisano konto "+name_text)
	account.clear()

func key(event: InputEventKey) -> void:
	queue_redraw()
	if session.editing_terminal():
		session.key(event)
		return
	var code := event.keycode
	var secret := session.serial.secret() or not account.is_empty() or not session.linux_cli.request.is_empty()
	if event.ctrl_pressed:
		match code:
			KEY_C:
				if session.serial.state: session.serial = Session.Serial.new()
				session.command = ""
				account.clear()
				session.linux_cli.request.clear()
				session.history.append("^C")
				offset = 0
			KEY_L: session.history.clear()
			KEY_D:
				if not secret and not session.command: session._execute("exit")
			KEY_A: offset = session.command.length()
			KEY_E: offset = 0
		return
	if code==KEY_ESCAPE and session.serial.state:
		session.key(event)
		offset = 0
		return
	if code in [KEY_PAGEUP,KEY_PAGEDOWN]:
		session.scroll = clampi(session.scroll+(22 if code==KEY_PAGEUP else -22),0,session.history.size())
		return
	session.scroll = 0
	if code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		if account:
			password(session.command)
			session.command = ""
		else:
			if not secret and not session.wifi_secret() and not session.linux_cli.link and session.command.strip_edges():
				commands.append(session.command)
				if commands.size()>100: commands.pop_front()
			session.key(event)
		at = commands.size()
		offset = 0
		return
	if not secret and code in [KEY_UP,KEY_DOWN]:
		at = clampi(at+(-1 if code==KEY_UP else 1),0,commands.size())
		session.command = commands[at] if at<commands.size() else ""
		offset = 0
		return
	var pos := session.command.length()-offset
	match code:
		KEY_HOME: offset = session.command.length()
		KEY_END: offset = 0
		KEY_LEFT: offset = mini(session.command.length(),offset+1)
		KEY_RIGHT: offset = maxi(0,offset-1)
		KEY_BACKSPACE:
			if pos>0: session.command = session.command.erase(pos-1)
		KEY_DELETE:
			if offset>0:
				session.command = session.command.erase(pos)
				offset -= 1
		_:
			if event.unicode>=32 and event.unicode!=127 and session.command.length()<(63 if secret else 384):
				session.command = session.command.insert(pos,String.chr(event.unicode))
