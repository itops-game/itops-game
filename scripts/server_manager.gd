extends "res://scripts/desktop_window.gd"
## Fenora Server Manager, backed by the same services as services.msc.
const Roles := preload("res://scripts/server_roles.gd")
const LEFT := 253
var role := "directory"
var editing := false
var replace := true
var value := ""
var notice := ""
var confirm := ""
var timer := 0.0

func setup(manager: Control,index: int,client: Session) -> void:
	super.setup(manager,index,client)
	minimum = Vector2(1020,580)
	size = Vector2(1140,632)
	position = (shell.work.get_center()-size/2).round()
	select_role(0)

func select_role(index: int) -> void:
	choice = posmod(index,Roles.CATALOG.size())
	role = Roles.CATALOG.keys()[choice]
	value = Roles.option(session.disk,role)
	editing = false
	notice = ""
	confirm = ""
	queue_redraw()

func nav(i: int) -> Rect2:
	return Rect2(11,136+i*38,LEFT-21,35)

func action(i: int) -> Rect2:
	var span := (size.x-LEFT-58)/4
	return Rect2(LEFT+29+i*span,size.y-114,span-8,43)

func field_rect() -> Rect2:
	return Rect2(LEFT+31,352,size.x-LEFT-66,44)

func top_tool(i: int) -> Rect2:
	return Rect2(size.x-462+i*147,62,138,39)

func running() -> bool:
	if role=="files" and session.disk.has("directory_smb"): return false
	return session.config.get(role,false)

func installed() -> bool:
	return role in Roles.roles(session.disk) or running()

func _process(delta: float) -> void:
	timer += delta
	if visible and timer>1.0:
		timer = 0
		queue_redraw()

func _draw() -> void:
	_chrome()
	var cfg := session.config
	var disk := session.disk
	var data: Array = Roles.CATALOG[role]
	box(Rect2(1,47,size.x-2,70),Color("143f6b"))
	icon("Role serwera",Vector2(39,81),37)
	label(72,90,"Menedżer serwera   /   "+cfg.host,22,Color.WHITE,size.x-542,true)
	for i in 3:
		chip(top_tool(i),["Zmień nazwę","Usługi","Zapora"][i])
	box(Rect2(1,117,LEFT-1,size.y-159),panel)
	for i in Roles.CATALOG.size():
		var k: String = Roles.CATALOG.keys()[i]
		var r := nav(i)
		if choice==i:
			box(r,accent,5)
		var on: bool = cfg.get(k,false)
		draw_circle(r.position+Vector2(14,18),5,Color("3ec68b") if on else (Color("ecaf43") if k in Roles.roles(disk) else muted))
		label(r.position.x+28,r.position.y+23,Roles.CATALOG[k][0],15,Color.WHITE if choice==i else ink,r.size.x-32,choice==i)
	var x := LEFT+30
	var width := size.x-x-34
	var port: int = Roles.FW.SERVICES[role][1]
	var ready := running() and Roles.FW.service(ui.host,role,Roles.Net.address(ui.host))
	var states := ["Uruchomiona" if running() else ("Zatrzymana" if installed() else "Brak roli"),Roles.Net.address(ui.host),("UDP " if role in ["routing","dns_service","dhcp_service"] else "TCP ")+str(port)]
	for i in 3:
		var r := Rect2(x+i*width/3,136,width/3-9,78)
		box(r,panel,6,rule)
		box(Rect2(r.position.x,136,4,78),Color("249765") if ready else tint)
		label(r.position.x+17,162,["Stan usługi","Adres IPv4","Port usługi"][i],15,muted,r.size.x-23)
		label(r.position.x+17,193,states[i] if states[i] else "Brak adresu",19,ink,r.size.x-24,true)
	label(x,257,data[0],26,ink,width,true)
	label(x,288,"SYSVOL i NETLOGON są już dostępne przez AD DS." if role=="files" and disk.has("directory_smb") else data[4],17,muted,width)
	if data[2]:
		label(x,337,data[2],16,tint,width,true)
		box(field_rect(),panel,5,tint if editing else rule)
		label(x+15,381,value+("▏" if editing else ""),19,ink,width-35)
	else:
		chip(field_rect(),"Zarządzaj udziałami")
	var detail: String = Roles.MSC.SERVICES[role][1]+"   •   "+("Reguła zapory zezwala na ruch" if ready else ("Sprawdź profil zapory" if running() else "Usługa nieaktywna"))
	if running():
		match role:
			"dhcp_service": detail += "   •   Dzierżawy: "+str(disk.get("leases",{}).size())
			"directory":
				var dc: Dictionary = disk.get("replica",disk)
				var domain: String = dc.get("forest",dc.realm)
				var members := Roles.peers(ui.host).filter(func(n): return n.startup.disk.config.get("domain_id")==domain)
				detail += "   •   Konta %d    Stacje online %d    DC %d" % [dc.users.size(),members.size(),maxi(1,dc.get("partners",{}).size())]
			"rds": detail += "   •   "+("Sesja: "+cfg.admin if ui.controller_id else "Brak sesji")
			"iscsi": detail += "   •   "+("Podłączony" if disk.has("lun") and is_instance_id_valid(disk.lun.get("initiator",0)) else "Wolny")
	label(x,431,detail,16,muted,width)
	var labels := ["Zatrzymaj" if running() else ("Uruchom" if installed() else "Dodaj rolę"),"Zapisz","Usuń rolę","Narzędzia"]
	for i in 4:
		if i==1 and (not installed() or not data[2]) or i==2 and not installed():
			continue
		chip(action(i),"Potwierdź" if confirm==str(i) else labels[i],i==0)
	_footer(notice if notice else "↑ ↓   Wybierz rolę     •     Kliknij pole, aby zmienić konfigurację     •     Enter   Zatwierdź")

func perform(i: int) -> void:
	if i==3:
		match role:
			"directory": shell.open_msc("dsa.msc")
			"files": shell.open_msc("fsmgmt.msc")
			"vpn","routing": shell.open_msc("rrasmgmt.msc")
			"rds": shell.open_msc("tsadmin.msc")
			"web","ftp": shell.open_msc("iis.msc")
			"dhcp_service": shell.open_msc("dhcpmgmt.msc")
			"dns_service": shell.open_msc("dnsmgmt.msc")
			_: shell.open_msc("services.msc")
		return
	if i==1 and (not installed() or not Roles.CATALOG[role][2]) or i==2 and not installed():
		return
	var op: String = ["stop" if running() else ("start" if installed() else "install"),"save","remove"][i]
	if op in ["install","remove"] and confirm!=str(i):
		confirm = str(i)
		notice = ("Dodaj rolę i włącz jej regułę zapory" if op=="install" else "Zatrzymaj i usuń rolę, zachowując dane")+" • "+Roles.CATALOG[role][0]
		queue_redraw()
		return
	confirm = ""
	editing = false
	ui.authorize("Menedżer serwera • "+Roles.CATALOG[role][0],apply_role.bind(role,value,op))

func apply_role(key: String,option: String,op: String) -> void:
	notice = Roles.configure(ui.host,key,option,op)
	if not notice:
		notice = "Zapisano zmiany   •   "+Roles.CATALOG[key][0]
		value = Roles.option(session.disk,key)
	shell.files_changed()
	queue_redraw()

func activate(p: Vector2) -> void:
	for i in Roles.CATALOG.size():
		if nav(i).has_point(p):
			select_role(i)
			return
	for i in 3:
		if top_tool(i).has_point(p):
			if i==0:
				shell.launch(4)
				shell.windows[4].select_tab(0)
				shell.windows[4].session.activate(0)
				shell.windows[4].queue_redraw()
			else:
				shell.open_msc("services.msc" if i==1 else "wf.msc")
			return
	if field_rect().has_point(p):
		if role=="files":
			shell.open_msc("fsmgmt.msc")
			return
		editing = true
		replace = true
		confirm = ""
		queue_redraw()
		return
	for i in 4:
		if action(i).has_point(p):
			perform(i)
			return

func key(event: InputEventKey) -> void:
	var code := event.keycode
	if code in [KEY_UP,KEY_DOWN]:
		select_role(choice+(-1 if code==KEY_UP else 1))
	elif code in [KEY_ENTER,KEY_KP_ENTER] and not event.echo:
		perform(1 if editing and installed() else 0)
	elif editing:
		if code==KEY_BACKSPACE:
			value = "" if replace else value.left(-1)
		elif event.unicode>=32 and event.unicode!=127:
			value = (("" if replace else value)+String.chr(event.unicode)).left(48)
		replace = false
		confirm = ""
	queue_redraw()
