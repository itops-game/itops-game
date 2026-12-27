extends RefCounted
## Simulated commands operate only on the current in-game disk.
const Shares := preload("res://scripts/network_shares.gd")
const Accounts := Shares.Accounts
const Groups := Accounts.Groups
const Files := Shares.Files

static func words(line: String) -> Array:
	var result := []
	var quoted := false
	var token := ""
	var started := false
	for c in line:
		if c=='"':
			quoted = not quoted
			started = true
		elif c==" " and not quoted:
			if started:
				result.append(token)
			token = ""
			started = false
		else:
			token += c
			started = true
	if started:
		result.append(token)
	return [] if quoted else result

static func local(disk: Dictionary,path: String) -> Dictionary:
	path = path.trim_suffix("/")
	if path=="/srv/zespol" or path.begins_with("/srv/zespol/"):
		path = "Wspólne"+path.trim_prefix("/srv/zespol")
	elif path.begins_with("/home/"+disk.config.admin+"/"):
		path = path.trim_prefix("/home/"+disk.config.admin+"/")
	elif path.begins_with("/"):
		return {}
	var item: Dictionary = disk.root
	for part in path.trim_prefix("~/").split("/",false):
		item = Files.named(item,part)
		if not item or item.name!=part:
			return {}
	return item

static func report(session: RefCounted,message: String) -> void:
	for line in message.split("\n"):
		session.history.append(line)
	while session.history.size()>10:
		session.history.pop_front()
	session.host.desktop.shell.files_changed()

static func run(session: RefCounted,line: String) -> bool:
	var args := words(line.strip_edges())
	if not args:
		return false
	var disk: Dictionary = session.disk
	var unix := Accounts.is_unix(disk)
	var sudo: bool = unix and args[0]=="sudo"
	if sudo:
		args.pop_front()
		if not args:
			return false
	var cmd := " ".join(args)
	var all := Groups.names(disk)
	if not unix:
		if cmd.to_lower()=="net localgroup":
			report(session,"\n".join(all))
			return true
		if args.size()<3 or (args[0]+" "+args[1]).to_lower()!="net localgroup":
			return false
		for group in all:
			if group.to_lower()==args[2].to_lower():
				args[2] = group
		if args.size()==3:
			var members := []
			for user in disk.users.values():
				if args[2] in Groups.memberships(disk,user):
					members.append(user.login)
			report(session,", ".join(members) if args[2] in all else "Brak takiej grupy.")
			return true
		if args.size()==4 and args[3].to_lower()=="/add":
			args = ["groupadd",args[2]]
		elif args.size()==5 and args[4].to_lower() in ["/add","/delete"]:
			for login in disk.users:
				if login.to_lower()==args[3].to_lower():
					args[3] = login
			args = ["usermod","-aG",args[2],args[3]] if args[4].to_lower()=="/add" else ["gpasswd","-d",args[3],args[2]]
		else:
			return false
	elif cmd=="getent group":
		report(session," ".join(all))
		return true
	elif args.size()==2 and args[0] in ["groups","id"]:
		var user: Dictionary = disk.users.get(args[1],{})
		if not user:
			report(session,"Nie znaleziono konta.")
		else:
			var prefix: String = "uid=%d(%s) gid=%d(%s) groups=" % [user.uid,user.login,user.uid,user.login] if args[0]=="id" else user.login+" : "
			report(session,prefix+" ".join(Groups.memberships(disk,user)))
		return true
	elif cmd in ["net usershare list","net usershare info","net usershare help"]:
		var lines := []
		for share in disk.shares:
			lines.append(share.name+("   "+Files.path(session.host,share.folder) if cmd.ends_with("info") else ""))
		if cmd.ends_with("help"):
			lines = ["sudo systemctl enable --now smbd","sudo ufw allow Samba",'sudo net usershare add Dane ~/Dokumenty "" @users:R guest_ok=n',"net usershare list   /   sudo net usershare delete Dane"]
		report(session,"\n".join(lines) if lines else "Brak udziałów.")
		return true
	elif not (cmd in ["systemctl enable --now smbd","systemctl start smbd","systemctl stop smbd","ufw allow Samba","ufw delete allow Samba"] or cmd.begins_with("net usershare ") or args[0] in ["groupadd","usermod","gpasswd","chgrp"]):
		return false
	elif not sudo:
		report(session,"Wymagane sudo. Pomoc: net usershare help")
		return true
	session.host.desktop.authorize(line,_apply.bind(session,args))
	return true

static func _apply(session: RefCounted,args: Array) -> void:
	var result := modify(session.host,args)
	if result=="":
		Accounts.mount(session.disk)
		Shares.Media.log_event(session.disk,"Administracja • "+str(args[0]))
		result = "Zapisano zmiany."
	report(session,result)

static func modify(host: Node,args: Array) -> String:
	var disk: Dictionary = host.startup.disk
	var all := Groups.names(disk)
	var cmd := " ".join(args)
	if args.size()==2 and args[0]=="groupadd":
		var name: String = args[1]
		if not Accounts.valid_login(name,Accounts.is_unix(disk)) or name in all or name in disk.users:
			return "Niepoprawna lub zajęta nazwa grupy."
		if not disk.has("custom_groups"):
			disk.custom_groups = []
		disk.custom_groups.append(name)
	elif args.size()==4 and args[0]=="usermod" and args[1]=="-aG":
		return Accounts.membership(disk,disk.users.get(args[3],{}),args[2],true)
	elif args.size()==4 and args[0]=="gpasswd" and args[1]=="-d":
		return Accounts.membership(disk,disk.users.get(args[2],{}),args[3],false)
	elif args.size()==3 and args[0]=="chgrp":
		var item := local(disk,args[2])
		if not item or args[1] not in all:
			return "Nieznana ścieżka lub grupa."
		item.file_group = args[1]
	elif cmd in ["systemctl enable --now smbd","systemctl start smbd","systemctl stop smbd"]:
		disk.config.files = not cmd.contains("stop")
	elif cmd in ["ufw allow Samba","ufw delete allow Samba"]:
		disk.config.smb_rule = not cmd.contains("delete")
	elif cmd.begins_with("net usershare delete ") and args.size()==4:
		for share in disk.shares:
			if share.name==args[3]:
				Shares.unpublish(disk,share.folder)
				return ""
		return "Nie znaleziono udziału."
	elif cmd.begins_with("net usershare add ") and args.size() in [7,8]:
		if args.size()==8 and args[7]!="guest_ok=n":
			return "Dostęp gościnny jest wyłączony."
		var grants := {}
		for entry in args[6].split(","):
			var parts: PackedStringArray = entry.split(":")
			if parts.size()!=2 or parts[1] not in ["D","R","F"]:
				return "Użyj np. ola:F,@users:R"
			var principal: String = parts[0]
			if disk.users.has(principal):
				principal = disk.users[principal].identity
			elif not principal.begins_with("@") or principal.substr(1) not in all:
				return "Nieznane konto lub grupa."
			grants[principal] = ["D","R","F"].find(parts[1])
		return Shares.publish(host,local(disk,args[4]),args[3],grants,false)
	else:
		return "Niepoprawne argumenty."
	return ""
