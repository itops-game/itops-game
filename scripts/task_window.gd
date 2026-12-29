extends "res://scripts/desktop_window.gd"
## Resource estimates are for the guest PC. No host OS processes are inspected.
const RAM := {"Przeglądarka":360,"Notatnik":48,"Pliki":96,"Administracja":110,"Zadania":80,"MMC":115}
var processes := []
var selected := -1
var stats := false
var cpu_history := []
var ram_history := []
var installed := 0
var used := 0
var cpu := 0.0
var confirm_id := -1
var notice := ""

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	size = Vector2(954,568)
	position = (shell.work.get_center()-size/2).round()

func sample() -> void:
	installed = maxi(1,ui.host.installed_total("gb","ram"))*1024
	used = 640 if unix else 1180
	cpu = 1.0
	processes = []
	for index in range(shell.apps.size())+[shell.SECOND,shell.BIN]:
		if index!=id and index not in shell.order:
			continue
		var view: Control = self if index==id else shell.windows[index]
		var job: Dictionary = view.session.job
		var state := "Uruchomiony" if view.visible else "W tle"
		var load_pct := 0.5 if view.visible else 0.1
		var ram: int = RAM.get(view.app,64)
		if job:
			state = "%s   %d%%" % [Session.JOBS[job.kind],int(100*job.elapsed/job.duration)]
			load_pct = 19.0 if job.kind=="burn" else 9.0
			ram += 128
		elif index==0:
			ram += ceili(ui.editor.text.length()/262144.0)
		elif index==id:
			load_pct = 1.0
		used += ram
		cpu += load_pct
		processes.append({"index":index,"title":shell.title(index),"state":state,"cpu":load_pct,"ram":ram})
	for key in Session.ROLES:
		if session.config[key]:
			used += 96
			cpu += 0.3
	for printer in session.disk.get("printers",[]):
		if printer.queue:
			used += 12
			cpu += 0.4
	used = mini(used,installed)
	cpu = minf(cpu,100)
	cpu_history.append(cpu)
	ram_history.append(100.0*used/installed)
	if cpu_history.size()>60:
		cpu_history.pop_front()
		ram_history.pop_front()
	if selected not in shell.order or selected==id:
		selected = processes[0].index
		confirm_id = -1
	queue_redraw()

func tab_rect(index: int) -> Rect2:
	return Rect2(21+index*159,62,151,38)

func line_rect(index: int) -> Rect2:
	var h := minf(38,(size.y-243)/maxi(1,processes.size()))
	return Rect2(21,154+index*h,size.x-42,h)

func action_rect(index: int) -> Rect2:
	return Rect2(size.x-395+index*188,size.y-95,177,40)

func _draw() -> void:
	_chrome()
	chip(tab_rect(0),"Procesy",not stats)
	chip(tab_rect(1),"Wydajność",stats)
	label(354,88,"CPU   %.1f%%     •     RAM   %.1f / %.0f GB" % [cpu,used/1024.0,installed/1024.0],18,tint,size.x-382,true,HORIZONTAL_ALIGNMENT_RIGHT)
	if stats:
		_chart(117,"Procesor   •   "+Session.Hardware.label_of(ui.host._slots.cpu.comp),cpu_history,tint)
		_chart(117+(size.y-175)/2,"Pamięć RAM   •   DDR%d" % ui.host._board().ddr,ram_history,Color("16a982"))
		_footer("Symulacja obciążenia komputera w grze   •   Ostatnie 60 próbek   •   Skala 0–100%")
		return
	box(Rect2(21,113,size.x-42,39),panel,6)
	var x := [64,size.x*0.36,size.x-245,size.x-135]
	var widths := [x[1]-77,x[2]-x[1]-10,94,105]
	for i in 4:
		label(x[i],139,["Aplikacja","Stan","CPU","Pamięć"][i],16,muted,widths[i],true)
	for i in processes.size():
		var entry: Dictionary = processes[i]
		var r := line_rect(i)
		var focus: bool = selected==entry.index
		if focus or r.has_point(ui.pointer.position-position):
			box(r,panel,5,tint if focus else rule)
		icon(shell.windows[entry.index].app if entry.index in shell.windows else app,Vector2(42,r.get_center().y),minf(24,r.size.y-3))
		for j in 4:
			var value: String = [entry.title,entry.state,"%.1f%%" % entry.cpu,"%d MB" % entry.ram][j]
			label(x[j],r.get_center().y+6,value,16,ink,widths[j],focus and j==0)
	var enabled: bool = selected!=id and selected in shell.order
	label(24,size.y-69,"Aplikacje   •   %d" % processes.size(),18,ink,220,true)
	chip(action_rect(0),"Anuluj" if confirm_id>=0 else "Przełącz do",false,enabled)
	chip(action_rect(1),"Potwierdź" if confirm_id>=0 else "Zakończ zadanie",true,enabled)
	_footer(notice if notice else "Procesy bieżącej sesji   •   Zużycie CPU i RAM jest symulowane.")

func _chart(y: float,title: String,history: Array,color: Color) -> void:
	var r := Rect2(24,y+36,size.x-48,(size.y-175)/2-52)
	label(25,y+22,title,18,ink,size.x-58,true)
	box(r,panel,3,rule)
	for i in range(1,10):
		var x := r.position.x+r.size.x*i/10
		line(Vector2(x,r.position.y),Vector2(x,r.end.y),rule,1)
	for i in range(1,4):
		var h := r.position.y+r.size.y*i/4
		line(Vector2(r.position.x,h),Vector2(r.end.x,h),rule,1)
	var points := PackedVector2Array()
	for i in history.size():
		points.append(Vector2(r.end.x-(history.size()-1-i)*r.size.x/59,r.end.y-history[i]*r.size.y/100))
	if points.size()>1:
		draw_polyline(points,color,3,true)

func _choose(index: int) -> void:
	selected = index
	confirm_id = -1
	notice = ""
	queue_redraw()

func _action(stop: bool) -> void:
	if selected==id or selected not in shell.order:
		return
	if not stop:
		if confirm_id<0:
			shell.launch(selected)
		_choose(selected)
		return
	if confirm_id!=selected:
		confirm_id = selected
		notice = "Zakończyć "+shell.title(selected)+"? Trwające operacje i niezapisane zmiany zostaną utracone."
		queue_redraw()
		return
	var target: Control = shell.windows[selected]
	target.session.job = {}
	target.session.confirm = {}
	if selected==0:
		ui.set_note({})
	Session.Media.log_event(session.disk,"Zakończono zadanie • "+shell.title(selected))
	shell.hide_app(selected,true)
	_choose(-1)
	sample()

func activate(p: Vector2) -> void:
	for i in 2:
		if tab_rect(i).has_point(p):
			stats = i==1
			_choose(selected)
			return
	if stats:
		return
	for i in processes.size():
		if line_rect(i).has_point(p):
			_choose(processes[i].index)
			return
	for i in 2:
		if action_rect(i).has_point(p):
			_action(i==1)
			return

func key(event: InputEventKey) -> void:
	if event.keycode in [KEY_LEFT,KEY_RIGHT]:
		stats = not stats
		_choose(selected)
	elif not stats and not processes.is_empty():
		if event.keycode in [KEY_UP,KEY_DOWN]:
			var i := processes.find_custom(func(row): return row.index==selected)
			_choose(processes[posmod(i+(1 if event.keycode==KEY_DOWN else -1),processes.size())].index)
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_DELETE] and not event.echo:
			_action(event.keycode==KEY_DELETE or confirm_id>=0)
