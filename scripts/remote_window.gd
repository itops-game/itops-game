extends "res://scripts/desktop_window.gd"
## One in-game remote console. Input is forwarded only through a live, authorised session.
const Roles := preload("res://scripts/server_roles.gd")
const Accounts := Session.Media.Accounts
const TYPES := ["remote","vpn","ftp","iscsi","directory"]
const LABELS := ["Pulpit zdalny","VPN","FTP","iSCSI","Domena"]
var fields := ["","",""]
var field := 0
var mode := 0
var notice := ""
var links := {}
var elapsed := 0.0
var dragging := false
var replace := true

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	fields[0] = session.disk.users[session.config.admin].get("last_host","")
	minimum = Vector2(796,514)

func tab_rect(i: int) -> Rect2:
	return Rect2(24,153+i*53,203,45)

func input_rect(i: int) -> Rect2:
	return Rect2(265,174+i*78,size.x-306,43)

func submit_rect() -> Rect2:
	return Rect2(size.x-225,size.y-105,184,46)

func screen() -> Rect2:
	var scale_factor := minf((size.x-4)/1280,(size.y-92)/720)
	var area := Vector2(1280,720)*scale_factor
	return Rect2(Vector2((size.x-area.x)/2,88),area)

func leave_rect() -> Rect2:
	return Rect2(size.x-145,49,133,33)

func _draw() -> void:
	_chrome()
	if links.has("remote"):
		var link: Dictionary = links.remote
		if not alive("remote"):
			return
		box(Rect2(1,47,size.x-2,size.y-48),Color("0d2038"))
		label(21,72,link.host.startup.disk.config.host+"     /     "+link.user.login+"      •      Ctrl+Alt+End   Rozłącz",16,Color.WHITE,size.x-178,true)
		chip(leave_rect(),"Rozłącz",true)
		draw_texture_rect(link.host.desktop.get_texture(),screen(),false)
		return
	box(Rect2(1,47,size.x-2,76),Color("124a87"))
	icon("Pulpit zdalny",Vector2(50,85),43)
	label(89,94,"Podłączanie pulpitu zdalnego" if mode==0 else "Połączenia sieciowe   /   "+LABELS[mode],25,Color.WHITE,size.x-115,true)
	for i in TYPES.size():
		chip(tab_rect(i),LABELS[i]+("  •" if links.has(TYPES[i]) else ""),i==mode)
	var connected := links.has(TYPES[mode])
	for i in 3:
		var r := input_rect(i)
		label(r.position.x,r.position.y-10,["Komputer lub adres IP","Użytkownik","Hasło"][i],16,muted,392,true)
		box(r,panel,6,tint if field==i else rule)
		var value: String = fields[i] if i!=2 else "•".repeat(fields[i].length())
		var hint: String = ["np. srv-01 lub 192.168.10.20","login lub DOMENA\\login","Hasło konta na serwerze"][i]
		label(r.position.x+13,r.position.y+28,(value.right(39)+("▏" if field==i else "")) if value else hint,18,ink if value else muted,r.size.x-28)
	var action := "Rozłącz" if connected else "Połącz"
	if mode==4:
		action = "Opuść domenę" if session.config.has("domain") else "Dołącz do domeny"
	chip(submit_rect(),action,true)
	var status: String = ["Uwierzytelnianie na poziomie sieci (NLA)","Tunel SSTP do serwera","Folder otworzy się w Eksploratorze","Podłącz dysk LUN 0 jako administrator","Podaj adres kontrolera i konto administratora"][mode]
	if mode==4 and session.config.has("domain"):
		status = "Domena • "+session.config.domain
	if connected:
		status = "Połączono • "+links[TYPES[mode]].name
	label(265,size.y-76,status,15,muted,size.x-498)
	_footer(notice if notice else "Tab   Następne pole     •     Enter   Dalej lub połącz     •     F11   Maksymalizuj")

func activate(p: Vector2) -> void:
	if links.has("remote"):
		if leave_rect().has_point(p):
			drop("remote")
		return
	for i in TYPES.size():
		if tab_rect(i).has_point(p):
			mode = i
			field = 0
			replace = true
			fields[2] = ""
			notice = ""
	for i in 3:
		if input_rect(i).has_point(p):
			field = i
			replace = true
	if submit_rect().has_point(p):
		submit()
	queue_redraw()

func key(event: InputEventKey) -> void:
	if links.has("remote"):
		return
	var code := event.keycode
	if code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo and (field==2 or links.has(TYPES[mode])):
		submit()
	elif code in [KEY_TAB,KEY_ENTER,KEY_KP_ENTER]:
		field = posmod(field+(-1 if event.shift_pressed else 1),3)
		replace = true
	elif code==KEY_BACKSPACE:
		fields[field] = "" if replace else fields[field].left(-1)
		replace = false
	elif not event.ctrl_pressed and event.unicode>=32 and event.unicode!=127:
		fields[field] = (("" if replace else fields[field])+String.chr(event.unicode)).left(48 if field==2 else 64)
		replace = false
	queue_redraw()

func submit() -> void:
	var kind: String = TYPES[mode]
	if kind=="directory" and ("directory" in Roles.roles(session.disk) or session.config.directory):
		notice = "Kontrolerami zarządzaj przez dssite.msc."
		queue_redraw()
		return
	if kind=="directory" and session.config.has("domain"):
		if Accounts.current(session.disk).has("domain_id"):
			notice = "Przed opuszczeniem domeny zaloguj się lokalnie."
			queue_redraw()
			return
		fields[2] = ""
		ui.authorize("Opuść domenę "+session.config.domain,leave_domain)
		return
	if kind in links:
		drop(kind)
		return
	var secret: String = fields[2]
	fields[2] = ""
	field = 2
	notice = enter(kind,secret)
	queue_redraw()

func enter(kind: String,secret: String) -> String:
	if kind=="remote" and ui.controller_id:
		return "Zagnieżdżona sesja pulpitu jest niedostępna."
	var peer := Roles.resolve(ui.host,fields[0])
	if not peer:
		return "Nie znaleziono jednoznacznego hosta. Sprawdź adres, nazwę i sieć."
	if not Roles.available(ui.host,peer,kind):
		return "Usługa niedostępna. Sprawdź adresację, usługę i zaporę."
	var disk: Dictionary = peer.startup.disk
	var account: String = fields[1]
	if kind=="directory" and disk.has("replica") and not ("@" in account or "\\" in account):
		account += "@"+disk.config.domain
	var auth := Session.Domain.authenticate(peer,account,secret)
	if auth.error:
		Session.Media.log_event(disk,"Ochrona • Odmowa logowania • "+kind)
		return auth.error
	var user: Dictionary = auth.user
	if kind=="directory":
		if not user.admin:
			return "Wymagany administrator domeny."
		if not disk.config.dns_service or not Roles.Net.allowed(ui.host,peer,"UDP",53) or not Roles.FW.service(peer,"dns_service",Roles.Net.address(ui.host)):
			return "Włącz DNS na kontrolerze domeny."
		ui.authorize("Dołącz komputer do domeny "+Roles.option(disk,"directory"),join_domain.bind(peer,disk.realm,user.identity))
		return ""
	if kind=="remote":
		var issue := Session.MSC.remote_error(peer,user,Roles.Net.address(ui.host),true)
		if issue:
			return issue
		if peer.get("bios") or peer.is_queued_for_deletion():
			return "System jest niedostępny."
		if not peer.desktop:
			peer.video_texture()
		var view: SubViewport = peer.desktop
		if view.controller_id or view.outgoing():
			return "Komputer uczestniczy już w sesji zdalnej."
		if view.shell and disk.config.admin!=user.login:
			for window in view.shell.windows.values():
				if window.session.job or window.get("dirty") or window.get("edit"):
					return "Inny użytkownik ma niezapisane zmiany lub aktywną operację."
			view.sign_out()
		if view.auth.visible and view.auth.mode not in ["login","lock"]:
			return "Zakończ lokalne potwierdzenie administratora."
		view.auth._close()
		if not view.shell:
			view.start_session(user.login)
		view.controller_id = get_instance_id()
		view.focus(true)
		view.set_devices(true,true)
		view.pointer.hide()
		if not maximized:
			toggle_max()
	elif kind=="vpn":
		if Accounts.remote_denial(disk,user):
			return "Wymagany administrator lub członkostwo w grupie pulpitu zdalnego."
		ui.host.set_meta("vpn_peer",peer.get_instance_id())
	elif kind=="iscsi":
		if not user.admin or not Accounts.current(session.disk).admin or not disk.has("lun"):
			return "Wymagane konto administratora i skonfigurowany dysk."
		if is_instance_id_valid(disk.lun.get("initiator",0)):
			return "Dysk jest już podłączony."
		disk.lun.initiator = get_instance_id()
	elif not disk.has("ftp_site"):
		return "Najpierw skonfiguruj witrynę FTP."
	links[kind] = {"host":peer,"boot":peer.startup,"name":disk.config.host,"user":user,"digest":user.digest}
	Accounts.current(session.disk).last_host = fields[0]
	Session.Media.log_event(disk,"Ochrona • Połączono • "+kind+" • "+user.login)
	if kind in ["iscsi","ftp"]:
		shell.browse_folder(volume(kind).root)
	return ""

func join_domain(peer: Node,realm: String,identity: String) -> void:
	if not Roles.available(ui.host,peer,"directory") or peer.startup.disk.realm!=realm:
		notice = "Utracono połączenie z kontrolerem."
		return
	var dc := Session.Domain.Replica.directory(peer.startup.disk)
	if not dc.users.values().any(func(account):return account.identity==identity and account.admin and not account.get("disabled",false)):
		notice = "Administrator utracił uprawnienia."
		return
	session.config.domain = Roles.option(dc,"directory").to_lower()
	session.config.domain_id = Session.Domain.Replica.domain_id(dc)
	Session.Domain.register(dc,session.disk)
	Session.Domain.apply(ui.host)
	notice = "Dołączono do domeny • "+session.config.domain
	Session.Media.log_event(dc,"Ochrona • Dołączenie komputera • "+session.config.host)
	Session.Media.log_event(session.disk,notice)
	queue_redraw()

func leave_domain() -> void:
	Session.Domain.leave(ui.host)
	notice = "Komputer wrócił do grupy roboczej."
	Session.Media.log_event(session.disk,notice)
	queue_redraw()

func volume(kind: String) -> Dictionary:
	return links[kind].boot.disk["lun" if kind=="iscsi" else "ftp_site"]

func alive(kind: String) -> bool:
	var link: Dictionary = links[kind]
	if not is_instance_valid(link.host):
		return false
	var peer: Node = link.host
	if not is_instance_valid(peer) or not is_same(link.boot,peer.startup) or not Roles.available(ui.host,peer,kind):
		return false
	var disk: Dictionary = link.boot.disk
	var user: Dictionary = link.user
	if not Session.Domain.valid_session(peer,user) or not is_same(disk.users.get(user.login),user) or user.digest!=link.digest or Accounts.locked(disk,user):
		return false
	if kind=="remote":
		return peer.desktop and peer.desktop.controller_id==get_instance_id() and peer.desktop.shell and disk.config.admin==user.login and not Session.MSC.remote_error(peer,user,Roles.Net.address(ui.host),true)
	if kind=="vpn":
		return not Accounts.remote_denial(disk,user)
	return kind!="iscsi" or user.admin

func drop(kind: String,reason := "Rozłączono sesję.") -> void:
	if kind not in links:
		return
	var link: Dictionary = links[kind]
	links.erase(kind)
	if kind=="vpn" and is_instance_valid(ui) and is_instance_valid(ui.host):
		ui.host.remove_meta("vpn_peer")
	if kind=="iscsi" and link.boot.has("disk") and link.boot.disk.has("lun"):
		link.boot.disk.lun.erase("initiator")
	if kind=="remote":
		dragging = false
		if is_instance_valid(link.host) and is_instance_valid(link.host.desktop):
			var view: SubViewport = link.host.desktop
			if view.controller_id==get_instance_id():
				view.controller_id = 0
				if view.is_inside_tree() and not view.is_queued_for_deletion():
					view.focus(false)
					view.lock_screen()
		if maximized:
			toggle_max()
	if link.boot.has("disk") and link.boot.disk.has("journal"):
		Session.Media.log_event(link.boot.disk,"Ochrona • Rozłączono • "+kind+" • "+link.user.login)
	notice = reason
	queue_redraw()

func _exit_tree() -> void:
	for kind in links.keys():
		drop(kind)

func _process(delta: float) -> void:
	if not links:
		return
	elapsed += delta
	if elapsed<0.4:
		return
	elapsed = 0
	for kind in links.keys():
		if not alive(kind):
			drop(kind,"Utracono połączenie lub uprawnienia.")
			shell.files_changed()
	if links.has("remote"):
		queue_redraw()

func forward(event: InputEvent,mouse: bool,keyboard: bool) -> bool:
	if not links.has("remote"):
		return false
	if not alive("remote"):
		drop("remote","Utracono dostęp do pulpitu.")
		return true
	var view: SubViewport = links.remote.host.desktop
	if event is InputEventKey:
		if event.ctrl_pressed and event.alt_pressed and event.keycode==KEY_END:
			drop("remote")
			return true
	elif event is InputEventMouse:
		var p: Vector2 = ui.pointer.position-position
		if not mouse or (not dragging and not screen().has_point(p)):
			return false
		if event is InputEventMouseButton and event.button_index==MOUSE_BUTTON_LEFT:
			dragging = event.pressed
		var point := ((p-screen().position)/screen().size*Vector2(1280,720)).clamp(Vector2.ZERO,Vector2(1279,719))
		view.pointer.position = point
		if event is InputEventMouseMotion:
			var move := event.duplicate() as InputEventMouseMotion
			move.relative = Vector2.ZERO
			event = move
	else:
		return false
	view.send(event,mouse,keyboard,false,get_instance_id())
	view.pointer.hide()
	return true
