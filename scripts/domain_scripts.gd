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
					result = execute(host,file.text,variables,machine,path,peer)
				Media.log_event(disk,"Skrypt • "+Storage.EVENTS[event]+" • "+policy.name+" • "+path+" • "+(result if result else "OK"))

const Commands := preload("res://scripts/windows_commands.gd")

static func execute(host: Node,body: String,variables: Dictionary,machine: bool,path := "",peer: Node = null) -> String:
	var shell := Commands.new(host,peer if peer else server(host),machine,path.get_extension().to_lower()=="ps1")
	for token in variables:
		shell.env[token.replace("%","").to_lower()] = variables[token]
	var error := shell.script(body)
	for message in shell.output.slice(-8):
		Media.log_event(host.startup.disk,"Skrypt • "+message.left(220))
	return error
