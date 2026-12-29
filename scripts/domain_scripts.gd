extends RefCounted
## A small, bounded interpreter over the game's own virtual files.
## No process APIs, host paths, shell expansion or evaluation of source code.
const Share := preload("res://scripts/network_shares.gd")
const AD := Share.Domain
const Storage := AD.Replica.Storage
const Files := Share.Files
const Media := Share.Media

static func start(host: Node) -> void:
	if host.startup.get("mode")!="system" or host.startup.has("gpo_started"): return
	host.startup.gpo_started = true
	if host.startup.disk.edition=="fen_srv" and not host.has_node("DirectoryRefresh"):
		var timer := Timer.new()
		timer.name = "DirectoryRefresh"
		timer.wait_time = 10.0
		timer.timeout.connect(background_sync.bind(host))
		host.add_child(timer)
		timer.start()
	run(host,"startup")

static func background_sync(host: Node) -> void:
	if host.startup.get("mode")!="system" or not host.startup.disk.config.directory: return
	if not host.desktop or not host.desktop.shell:
		AD.Replica.sync(host)

static func stop(host: Node) -> void:
	if host.startup.get("mode")!="system" or host.startup.has("gpo_stopped"): return
	if not host.startup.disk.config.directory and not host.startup.disk.config.has("domain_id"): return
	host.startup.gpo_stopped = true
	if host.desktop and host.desktop.shell:
		host.desktop.sign_out()
	run(host,"shutdown")

static func server(host: Node) -> Node:
	var disk: Dictionary = host.startup.disk
	if disk.config.directory: return host
	if not disk.config.has("domain_id"): return null
	var link := Share.new(host)
	for peer in AD.Server.peers(host):
		if not peer.startup.disk.config.directory: continue
		var dc := AD.Replica.directory(peer.startup.disk)
		if AD.Replica.domain_id(dc)==disk.config.domain_id and AD.Server.option(dc,"directory").to_lower()==disk.config.domain and AD.Replica.reachable(host,peer) and not link.endpoint_error(peer):
			return peer
	return null

static func run(host: Node,event: String) -> void:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	if not cfg.directory and not cfg.has("domain_id"): return
	var machine := event in ["startup","shutdown"]
	var profile := AD.Accounts.current(disk)
	if not machine and not profile.has("domain_id") and (not cfg.directory or disk.has("replica")): return
	var peer := server(host)
	if not peer:
		Media.log_event(disk,"Skrypt • "+Storage.EVENTS[event]+" • Brak dostępu do NETLOGON")
		return
	AD.Replica.sync(peer)
	var dc := AD.Replica.directory(peer.startup.disk)
	var person := {"identity":disk.realm,"groups":[]}
	var name := "SYSTEM"
	var ou := ""
	if machine:
		ou = dc.ad.computers.get(disk.realm,{}).get("ou","")
	else:
		name = profile.get("account",profile.login)
		person = dc.users.get(name,{})
		if person.get("identity")!=profile.identity or person.get("disabled",false): return
		ou = person.get("ou","")
	var domain := AD.Server.option(dc,"directory")
	var variables := {"%USERNAME%":name,"%COMPUTERNAME%":cfg.host,"%USERDOMAIN%":domain.get_slice(".",0).to_upper(),"%LOGONSERVER%":"\\\\"+dc.config.host,"%EVENT%":event,"%DATE%":Time.get_date_string_from_system(),"%TIME%":Time.get_time_string_from_system()}
	for scope in AD.scopes(dc,ou):
		for policy in dc.ad.policies:
			if not policy.enabled or scope not in policy.links or not AD.match_filter(policy,person): continue
			for path in policy.rules.get(event,[]):
				var file := Storage.script(dc.netlogon,path)
				var result := "Brak pliku w NETLOGON"
				if file:
					result = execute(host,file.text,variables,machine)
				Media.log_event(disk,"Skrypt • "+Storage.EVENTS[event]+" • "+policy.name+" • "+path+" • "+(result if result else "OK"))

static func execute(host: Node,body: String,variables: Dictionary,machine: bool) -> String:
	var disk: Dictionary = host.startup.disk
	var lines := body.replace("\r","").split("\n")
	if lines.size()>100 or body.length()>16384: return "Przekroczono limit skryptu"
	for i in lines.size():
		var line := lines[i].strip_edges().trim_prefix("@").strip_edges()
		if not line or line.begins_with("::") or line.to_lower().begins_with("rem ") or line.to_lower()=="echo off": continue
		for token in variables:
			line = line.replacen(token,variables[token])
		var verb := line.get_slice(" ",0).to_lower()
		var args := line.substr(verb.length()).strip_edges()
		var error := ""
		match verb:
			"echo":
				var split := args.find(">")
				if split<0:
					Media.log_event(disk,"Skrypt • "+args.left(220))
				else:
					var append := args.substr(split).begins_with(">>")
					error = output(host,args.substr(split+(2 if append else 1)),args.left(split).strip_edges(),machine,append,false)
			"mkdir","md":
				error = output(host,args,"",machine,false,true)
			_: error = "Nieobsługiwane polecenie • "+verb.left(30)
		if error:
			return "Wiersz %d • %s" % [i+1,error]
	return ""

static func output(host: Node,path: String,body: String,machine: bool,append: bool,directory: bool) -> String:
	var disk: Dictionary = host.startup.disk
	var clean := path.strip_edges().trim_prefix('"').trim_suffix('"').replace("\\","/")
	clean = clean.replacen("%USERPROFILE%/","").replacen("%PUBLIC%/","Wspólne/")
	var parts := clean.split("/")
	if parts.size()<2 or parts.size()>10: return "Sprawdź ścieżkę"
	for name in parts:
		if not Files.valid_name(name): return "Nieprawidłowa nazwa"
	var root: String = {"desktop":"Pulpit","documents":"Dokumenty","public":"Wspólne"}.get(parts[0].to_lower(),parts[0])
	if root not in ["Wspólne","Pulpit","Dokumenty"] or (machine and root!="Wspólne"):
		return "Niedostępny katalog"
	var parent: Dictionary = disk.shared if machine else Files.named(disk.root,root)
	if not parent: return "Brak folderu"
	for i in range(1,parts.size()):
		var folder := directory or i<parts.size()-1
		var item := Files.named(parent,parts[i])
		if not item:
			if not folder and parts[i].get_extension().to_lower() not in ["txt","log"]:
				return "Wybierz plik TXT lub LOG"
			item = Files.folder(parts[i]) if folder else Files.text_file(parts[i])
			if machine:
				if Files._count(disk.shared)>=Files.MAX_ENTRIES: return "Brak miejsca"
				Files.Rights.owner(item,{"identity":disk.realm+"-system","login":"SYSTEM"})
				parent.items.append(item)
			else:
				var issue := Files.put(host,parent,item)
				if issue: return issue
		if folder:
			if item.kind!="folder": return "To nie jest folder"
			parent = item
		else:
			if item.kind!="text" or item.name.get_extension().to_lower() not in ["txt","log"]: return "Wybierz plik TXT lub LOG"
			var info := Files.locate(host,item) if not machine else {"media":disk}
			if not machine and not Files.writable(info): return "Brak prawa zapisu"
			var text: String = (item.text if append else "")+body+"\n"
			if text.length()>65536 or (info.media.has("gb") and text.to_utf8_buffer().size()>Files.available_bytes(info.media)+Files.byte_size(item)):
				return "Brak miejsca lub przekroczono limit pliku"
			item.text = text
	return ""
