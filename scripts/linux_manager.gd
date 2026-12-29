extends "res://scripts/desktop_window.gd"
## Lunaris Server frontend to the same units and packet filters as Terminal.
const Linux := Session.Media.Linux
const CLI := Session.LinuxTerminal
const LEFT := 266
var unit := ""
var notice := ""
var elapsed := 0.0

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	minimum = Vector2(1020,595)
	size = Vector2(1120,632)
	position = (shell.work.get_center()-size/2).round()
	select_unit(0)

func select_unit(index: int) -> void:
	choice = posmod(index,Linux.UNITS.size())
	unit = Linux.UNITS.keys()[choice]
	notice = ""
	queue_redraw()

func nav(i: int) -> Rect2:
	return Rect2(11,120+i*41,LEFT-21,38)

func edit_rect(i: int) -> Rect2:
	return Rect2(size.x-255+112*i,326,105,43)

func button_rect(i: int) -> Rect2:
	var span := (size.x-LEFT-51)/4.0
	return Rect2(LEFT+29+span*i,size.y-112,span-8,43)

func top(i: int) -> Rect2:
	return Rect2(size.x-310+i*143,61,131,37)

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed>=1 and visible:
		elapsed = 0
		queue_redraw()

func allowed() -> bool:
	var def: Array = Linux.UNITS[unit]
	return Linux.permits(session.disk,false,def[1],Linux.number(session.disk,unit))

func _draw() -> void:
	_chrome()
	var disk := session.disk
	var data := Linux.state(disk)
	var spec: Array = Linux.UNITS[unit]
	var on := Linux.active(disk,unit)
	var installed: bool = unit in data.installed
	var enabled: bool = unit in data.enabled
	var green := Color("58dcb2") if dark else Color("13775a")
	box(Rect2(1,47,size.x-2,65),Color("402240"))
	icon("Role serwera",Vector2(39,80),36)
	label(74,88,"Usługi systemowe    /    "+session.config.host,22,Color.WHITE,size.x-389,true)
	chip(top(0),"Terminal")
	chip(top(1),"Reguły UFW")
	box(Rect2(1,112,LEFT-1,size.y-154),panel)
	for i in Linux.UNITS.size():
		var key: String = Linux.UNITS.keys()[i]
		var r := nav(i)
		if choice==i: box(r,accent,7)
		var dot := Color("50deb1") if Linux.active(disk,key) else (Color("ffb759") if data.failures.has(key) else muted)
		draw_circle(r.position+Vector2(15,19),5,dot)
		label(r.position.x+29,r.position.y+25,Linux.UNITS[key][0],17,Color.WHITE if choice==i else ink,r.size.x-34,i==choice)
	var x := LEFT+29
	var width := size.x-x-30
	label(x,154,spec[0],26,ink,width-218,true)
	label(x+width-212,152,unit+".service",16,muted,210,false,HORIZONTAL_ALIGNMENT_RIGHT)
	label(x,184,spec[5],17,muted,width)
	var state := "Działa" if on else ("Błąd" if data.failures.has(unit) else ("Zatrzymana" if installed else "Brak pakietu"))
	var values := [state,"Włączony" if enabled else "Wyłączony",Linux.port(unit,disk),"Zezwala" if allowed() else "Blokuje"]
	for i in 4:
		var r := Rect2(x+i*(width+8)/4,203,(width+8)/4-8,77)
		box(r,panel,7,rule)
		label(r.position.x+14,229,["Stan","Autostart","Port","Zapora"][i],15,muted,r.size.x-25)
		var color := ink
		if i==0: color = green if on else tint
		if i==3: color = green if allowed() else tint
		label(r.position.x+14,261,values[i],20,color,r.size.x-24,true)
	label(x,313,"Plik konfiguracyjny",16,ink,width,true)
	label(x,354,Linux.Config.PATHS[unit],18,ink,width-235)
	chip(edit_rect(0),"nano")
	chip(edit_rect(1),"vim")
	line(Vector2(x,391),Vector2(x+width,391),rule,1)
	var detail := "Adres IPv4    "+Session.Discovery.address(ui.host)
	if unit=="kea-dhcp4": detail += "    •    Dzierżawy    "+str(disk.get("leases",{}).size())
	if unit=="wg-quick@wg0": detail += "    •    Partnerzy    "+str(data.live.get(unit,{}).get("peers",{}).size())
	label(x,425,detail,17,muted,width)
	label(x,462,data.failures.get(unit,"Po zapisaniu zmian wykonaj    sudo systemctl reload "+unit),17,tint,width)
	var labels := ["Zatrzymaj" if on else ("Uruchom" if installed else "Zainstaluj"),"Wyłącz autostart" if enabled else "Włącz autostart","Zablokuj port" if allowed() else "Otwórz port","Dziennik"]
	for i in 4:
		if i==1 and not installed: continue
		chip(button_rect(i),labels[i],i==0)
	_footer(notice if notice else "↑ ↓   Wybierz usługę     •     Enter   Uruchom lub zatrzymaj     •     Port może być współdzielony")

func terminal(command: String) -> void:
	shell.launch(shell.apps.find("Terminal"))
	var window: Control = shell.windows[shell.current]
	if command and not window.session.linux_cli.prompt():
		window.session._execute(command)
		window.queue_redraw()

func perform(i: int) -> void:
	if i==0 and unit not in Linux.state(session.disk).installed:
		terminal("")
		var cli = shell.windows[shell.current].session
		if not cli.linux_cli.prompt(): cli.command = "sudo apt install "+Linux.package(unit)
		return
	if i==3:
		terminal("journalctl -u "+unit)
		return
	var data := Linux.state(session.disk)
	var op := ""
	match i:
		0: op = "stop" if unit in data.active else "start"
		1:
			if unit not in data.installed: return
			op = "disable" if unit in data.enabled else "enable"
		2: op = "deny" if allowed() else "allow"
	ui.authorize("sudo • "+op+" "+unit,apply_action.bind(unit,op))

func apply_action(name: String,op: String) -> void:
	match op:
		"allow","deny":
			notice = Linux.ufw(session.disk,[op,Linux.port(name,session.disk)]) if "ufw" in Linux.state(session.disk).installed else "Brak pakietu. Użyj sudo apt install ufw."
			if not notice:
				Session.Media.log_event(session.disk,"ufw • "+op+" "+Linux.port(name,session.disk))
				if allowed()!=(op=="allow"): notice = "Sprawdź reguły iptables lub stan UFW."
		_: notice = CLI.control(ui.host,name,op)
	if not notice: notice = "Zapisano zmiany."
	shell.files_changed()
	queue_redraw()

func activate(p: Vector2) -> void:
	for i in Linux.UNITS.size():
		if nav(i).has_point(p):
			select_unit(i)
			return
	for i in 2:
		if top(i).has_point(p):
			terminal("ufw status" if i else "lunactl")
			return
	for i in 2:
		if edit_rect(i).has_point(p):
			terminal("sudo "+("nano" if i==0 else "vim")+" "+Linux.Config.PATHS[unit])
			return
	for i in 4:
		if button_rect(i).has_point(p): perform(i)

func key(event: InputEventKey) -> void:
	if event.keycode in [KEY_UP,KEY_DOWN]:
		select_unit(choice+(-1 if event.keycode==KEY_UP else 1))
	elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		perform(0)
	elif event.keycode in [KEY_N,KEY_V] and not event.echo:
		activate(edit_rect(0 if event.keycode==KEY_N else 1).get_center())
