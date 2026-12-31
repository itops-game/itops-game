extends RefCounted
## One browser navigation, bound to a single simulated device and boot.
const Dashboard := preload("res://scripts/appliance_panel.gd")
const Config := Dashboard.OSConfig
var browser: Control
var ip: String
var unit: Node
var epoch: int
var dashboard: Dashboard
var username := ""
var password := ""
var focus := 0
var warning := ""
var error := ""

func _init(window: Control,address: String,target: Dictionary) -> void:
	browser = window
	ip = address
	unit = target.get("unit")
	if unit: epoch = unit.get_meta("session_epoch",0)
	else: error = target.get("error","Brak odpowiedzi. Sprawdź zasilanie, połączenie i adres IP.")

func logout() -> void:
	dashboard = null
	password = ""
	username = ""
	focus = 0
	warning = "Wylogowano."
	browser.queue_redraw()

func refresh() -> bool:
	if error: return false
	var target := Dashboard.Net.management_target(browser.ui.host,ip)
	if not is_instance_valid(unit) or target.get("unit")!=unit or not Dashboard.Power.online(unit) or epoch!=unit.get_meta("session_epoch",0):
		logout()
		error = target.get("error","Połączenie zakończone. Sprawdź IP i odśwież stronę.")
		return false
	if dashboard: browser.queue_redraw()
	return true

func submit() -> void:
	if not refresh(): return
	if Config.login(unit,username,password,"HTTPS"):
		dashboard = Dashboard.new()
		dashboard.begin(browser,unit)
		warning = ""
	else:
		warning = "Nieprawidłowy login lub hasło."
		focus = 1
	password = ""
	browser.queue_redraw()

func form_rect(index: int) -> Rect2:
	return Rect2(browser.size.x/2-19,top()+101+index*76,346,43)

func top() -> float:
	return 106+(browser.size.y-106-358)/2

func draw() -> void:
	if dashboard and is_instance_valid(unit) and Dashboard.Power.online(unit):
		dashboard.draw()
		return
	var w: float = browser.size.x
	var x := w/2-19
	var y := top()
	browser.draw_rect(Rect2(1,106,w-2,browser.size.y-107),Dashboard.INK)
	if error or not is_instance_valid(unit):
		browser.label(52,y+134,ip+"    /    HTTPS",25,Dashboard.WHITE,w-100,true)
		browser.label(52,y+184,error if error else "Połączenie zakończone.",18,Dashboard.WARN,w-100)
		browser.chip(Rect2(52,y+217,164,43),"Spróbuj ponownie",true)
		return
	var kind := Config.kind(unit)
	var color := Color(Dashboard.ACCENTS[kind])
	browser.box(Rect2(x-332,y+9,269,332),Dashboard.CARD,12)
	browser.draw_rect(Rect2(x-312,y+43,52,5),color)
	browser.label(x-312,y+100,Config.SYSTEMS[kind],31,color,235,true)
	browser.label(x-312,y+137,Config.model(unit),20,Dashboard.WHITE,235)
	browser.label(x-312,y+259,"ZARZĄDZANIE  /  HTTPS",14,Dashboard.DIM,235,true)
	browser.label(x-312,y+297,ip,21,Dashboard.WHITE,235)
	browser.label(x,y+47,"Logowanie",27,Dashboard.WHITE,346,true)
	for i in 2:
		var r := form_rect(i)
		browser.label(x,r.position.y-10,["Użytkownik","Hasło"][i],16,Dashboard.DIM,346)
		browser.box(r,Dashboard.CARD,6,color if i==focus else Dashboard.CARD)
		var text := username if i==0 else "•".repeat(password.length())
		browser.label(x+13,r.position.y+29,(text+("▏" if focus==i else "")).right(27),18,Dashboard.WHITE,317)
	browser.label(x,y+243,warning if warning else "Użyj danych urządzenia z gry.",16,Dashboard.WARN if warning else Dashboard.DIM,346)
	browser.box(form_rect(2),color,6)
	browser.label(x,y+282,"Zaloguj się",18,Dashboard.INK,346,true,HORIZONTAL_ALIGNMENT_CENTER)
	browser.label(x,y+328,"Tab   zmień pole      •      Enter   zatwierdź",15,Dashboard.DIM,360)

func click(p: Vector2) -> void:
	if error:
		if Rect2(52,top()+217,164,43).has_point(p): browser._visit(ip,false)
		return
	if not refresh(): return
	if dashboard:
		var e := InputEventMouseButton.new()
		e.pressed = true
		e.button_index = MOUSE_BUTTON_LEFT
		e.position = p
		dashboard.handle(e)
		refresh()
	else:
		for i in 2:
			if form_rect(i).has_point(p): focus = i
		if form_rect(2).has_point(p): submit()
	browser.queue_redraw()

func key(event: InputEventKey) -> void:
	if error:
		if event.keycode in [KEY_ENTER,KEY_KP_ENTER]: browser._visit(ip,false)
		return
	if not refresh(): return
	if dashboard:
		dashboard.handle(event)
		refresh()
		return
	var text := username if focus==0 else password
	match event.keycode:
		KEY_ENTER,KEY_KP_ENTER:
			if not event.echo:
				if not focus: focus = 1
				else: submit()
			browser.queue_redraw()
			return
		KEY_TAB,KEY_UP,KEY_DOWN:
			focus = 1-focus
			browser.queue_redraw()
			return
		KEY_BACKSPACE: text = text.left(-1)
		KEY_DELETE: text = ""
		_:
			if event.unicode>=32 and event.unicode!=127: text = (text+String.chr(event.unicode)).left(32)
	if focus==0: username = text
	else: password = text
	warning = ""
	browser.queue_redraw()
