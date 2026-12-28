extends "res://scripts/desktop_art.gd"
const Printers := preload("res://scripts/printers.gd")
var disk: Dictionary
var current_ip := ""
var adding := false
var address := ""
var message := ""
var offset := 0
var job_offset := 0

func setup(view: SubViewport) -> void:
	configure(view)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	disk = ui.system.disk
	hide()

func open() -> void:
	adding = not Printers.installed(disk)
	select(Printers.preferred(disk).get("ip",""))
	address = ""
	palette()
	show()
	queue_redraw()

func select(ip: String) -> void:
	current_ip = ip
	job_offset = 0
	message = ""
	for i in disk.printers.size():
		if disk.printers[i].ip==ip:
			offset = clampi(offset,maxi(0,i-capacity()+1),i)
	queue_redraw()

func capacity() -> int:
	return maxi(1,int((size.y-245)/60))

func back_rect() -> Rect2:
	return Rect2(20,112,101,39)

func add_rect() -> Rect2:
	return Rect2(size.x-217,112,196,39)

func row(i: int) -> Rect2:
	return Rect2(23,174+i*60,253,56)

func option(i: int) -> Rect2:
	var span := (size.x-334)/3
	return Rect2(306+i*span,254,span-5,37)

func discover_rect(i: int) -> Rect2:
	return Rect2(307,213+i*44,size.x-352,40)

func ip_rect() -> Rect2:
	return Rect2(307,344,size.x-505,43)

func install_rect() -> Rect2:
	return Rect2(size.x-186,344,142,43)

func cancel_rect(i: int) -> Rect2:
	return Rect2(size.x-125,333+i*37,83,32)

func page_button(i: int) -> Rect2:
	return Rect2(25+i*127,size.y-99,120,36)

func queue_button(i: int) -> Rect2:
	return Rect2(size.x-121+i*43,296,37,30)

func _draw() -> void:
	chip(back_rect(),"‹   Wróć")
	label(141,138,"Drukarki i kolejka wydruku",21,ink,size.x-372,true)
	chip(add_rect(),"+   Dodaj drukarkę",adding)
	box(Rect2(17,164,265,size.y-220),panel,9)
	box(Rect2(292,164,size.x-311,size.y-220),panel,9)
	var printers := Printers.installed(disk)
	var selected := Printers.find(disk,current_ip)
	var preferred := Printers.preferred(disk)
	offset = clampi(offset,0,maxi(0,printers.size()-capacity()))
	for i in mini(capacity(),printers.size()-offset):
		var pr: Dictionary = printers[i+offset]
		var r := row(i)
		if is_same(selected,pr) and not adding:
			box(r,paper,7,tint)
		icon("Drukarki",Vector2(50,r.get_center().y),34)
		label(77,r.position.y+23,pr.name,17,ink,187,true)
		label(77,r.position.y+44,pr.ip+("   •   Domyślna" if is_same(pr,preferred) else ""),14,muted,195)
	if printers.size()>capacity():
		chip(page_button(0),"Poprzednie",false,offset>0)
		chip(page_button(1),"Następne",false,offset+capacity()<printers.size())
	if not printers:
		label(35,212,"Brak zainstalowanych drukarek",16,muted,225)
	if adding:
		_add_view()
	elif selected:
		_queue_view(selected,is_same(selected,preferred))
	box(Rect2(1,size.y-42,size.x-2,41),panel,7)
	var hint := "Wybierz urządzenie z sieci biura albo wpisz adres IP." if adding else "Ctrl+P w Notatniku wysyła dokument na domyślną drukarkę."
	label(20,size.y-15,message if message else hint,16,tint if message else muted,size.x-55)

func _add_view() -> void:
	var devices := Printers.discover(ui.host)
	label(308,196,"Dostępne w sieci biura",19,ink,size.x-365,true)
	for i in devices.size():
		var ip: String = devices[i]
		chip(discover_rect(i),Printers.OFFICE[ip]+"    •    "+ip+"    ›",address==ip)
	if not devices:
		label(308,246,"Sprawdź zasilanie i kabel LAN drukarki.",16,muted,size.x-360)
	label(308,329,"Adres IPv4   /   IPP",16,ink,300,true)
	box(ip_rect(),paper,6,tint)
	label(321,372,address+"▏",18,ink,ip_rect().size.x-22)
	chip(install_rect(),"Zainstaluj",true,address!="")
	label(308,419,"Wpisanie adresu nie zastępuje połączenia z drukarką.",15,muted,size.x-360)

func _queue_size() -> int:
	return maxi(1,int((size.y-393)/37))

func _queue_view(pr: Dictionary,default_device: bool) -> void:
	var device := Printers.endpoint(ui.host,pr.ip)
	var status: String = "Wstrzymano" if pr.paused else (device.status() if device else "Offline")
	if device and pr.queue and not pr.paused and not device.feeding and not device.scan:
		status = device.supply_error(pr.queue[0].get("channels","K"))
		if status=="":
			status = "Drukowanie"
	label(307,196,pr.name,21,ink,size.x-522,true)
	label(size.x-194,196,status,17,tint,147,true,HORIZONTAL_ALIGNMENT_RIGHT)
	var stock: String = "   •   A4  %d   •   " % device.paper+device.stocks() if device else ""
	label(307,223,pr.ip+stock+"   •   Wydruki  "+str(pr.pages),16,muted,size.x-352)
	chip(option(0),"Domyślna" if default_device else "Ustaw domyślną",false,not default_device)
	chip(option(1),"Strona testowa",true)
	chip(option(2),"Wznów" if pr.paused else "Wstrzymaj")
	label(308,319,"Kolejka   /   %d" % pr.queue.size(),16,ink,174,true)
	chip(Rect2(481,296,151,30),"Usuń drukarkę",false,not pr.queue)
	job_offset = clampi(job_offset,0,maxi(0,pr.queue.size()-_queue_size()))
	if pr.queue.size()>_queue_size():
		chip(queue_button(0),"↑",false,job_offset>0)
		chip(queue_button(1),"↓",false,job_offset+_queue_size()<pr.queue.size())
	for i in mini(_queue_size(),pr.queue.size()-job_offset):
		var job: Dictionary = pr.queue[i+job_offset]
		label(307,355+i*37,"%d × %d str.  •  %s  •  %s  •  %s" % [job.copies,job.sheets.size(),"dupleks" if job.duplex else "1-str.",job.title,job.login],16,ink,size.x-446)
		chip(cancel_rect(i),"Anuluj")
	if not pr.queue:
		label(307,361,"Brak oczekujących dokumentów",16,muted,size.x-360)

func press(p: Vector2) -> void:
	message = ""
	if back_rect().has_point(p):
		hide()
		return
	if add_rect().has_point(p):
		address = ""
		adding = true
		queue_redraw()
		return
	for i in mini(capacity(),disk.printers.size()-offset):
		if row(i).has_point(p):
			adding = false
			select(disk.printers[i+offset].ip)
			return
	if disk.printers.size()>capacity():
		for i in 2:
			if page_button(i).has_point(p):
				offset += (2*i-1)*capacity()
	if adding:
		var devices := Printers.discover(ui.host)
		for i in devices.size():
			if discover_rect(i).has_point(p):
				address = devices[i]
		if install_rect().has_point(p):
			_request_install()
	else:
		var pr := Printers.find(disk,current_ip)
		if not pr:
			return
		if option(0).has_point(p):
			Printers.Media.Accounts.current(disk).printer = current_ip
		elif option(1).has_point(p):
			message = Printers.enqueue(disk,pr,"Strona testowa","VELA    /    Strona testowa\n\n"+pr.name+"\nAdres IP    "+pr.ip+"\nProtokół    IPP\n\nABCDEFGHIJKLMNOPQRSTUVWXYZ\nabcdefghijklmnopqrstuvwxyz\nĄĆĘŁŃÓŚŹŻ    ąćęłńóśźż    0123456789","CMYK" if pr.ip=="192.168.10.16" else "K")
		elif option(2).has_point(p):
			ui.authorize("Kolejka drukarki   /   "+pr.name,_change.bind(pr,"pause"))
		elif Rect2(481,296,151,30).has_point(p) and not pr.queue:
			ui.authorize("Usunięcie drukarki   /   "+pr.name,_change.bind(pr,"remove"))
		else:
			if pr.queue.size()>_queue_size():
				for i in 2:
					if queue_button(i).has_point(p):
						job_offset += 2*i-1
			for i in mini(_queue_size(),pr.queue.size()-job_offset):
				if cancel_rect(i).has_point(p):
					var job: Dictionary = pr.queue[i+job_offset]
					if job.identity==Printers.Media.Accounts.current(disk).identity:
						_cancel(pr,job)
					else:
						ui.authorize("Anulowanie wydruku",_cancel.bind(pr,job))
					break
	queue_redraw()

func _cancel(pr: Dictionary,job: Dictionary) -> void:
	for i in pr.queue.size():
		if is_same(pr.queue[i],job):
			pr.queue.remove_at(i)
			break
	queue_redraw()

func _request_install() -> void:
	message = Printers.problem(disk,address)
	if message=="":
		ui.authorize("Instalacja drukarki   /   "+address,_install.bind(address))
	queue_redraw()

func _install(ip: String) -> void:
	message = Printers.install(disk,ip)
	if not message:
		adding = false
		select(ip)
		message = "Zainstalowano drukarkę   •   "+ip
	queue_redraw()

func _change(pr: Dictionary,action: String) -> void:
	if action=="pause":
		pr.paused = not pr.paused
	else:
		message = Printers.remove(disk,pr.ip)
		if not message:
			open()
	queue_redraw()

func key(event: InputEventKey) -> void:
	if event.keycode==KEY_F2:
		hide()
	elif adding:
		message = ""
		if event.keycode==KEY_BACKSPACE:
			address = address.left(-1)
		elif event.keycode in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
			_request_install()
		elif event.unicode>=32 and String.chr(event.unicode) in "0123456789.":
			address = (address+String.chr(event.unicode)).left(15)
	elif event.keycode in [KEY_UP,KEY_DOWN] and disk.printers:
		var index: int = disk.printers.find(Printers.find(disk,current_ip))
		select(disk.printers[posmod(index+(1 if event.keycode==KEY_DOWN else -1),disk.printers.size())].ip)
	queue_redraw()
