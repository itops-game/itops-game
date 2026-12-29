extends RefCounted
## Domain cmdlets use the same in-game directory as dsa.msc. Never interpret
## the contents of a CSV cell as a PowerShell command or parameter name.
const AD := preload("res://scripts/domain_directory.gd")
const Accounts := AD.Accounts
const Management := preload("res://scripts/ad_management.gd")
const CSV := preload("res://scripts/ad_csv.gd")
const USER_PARAMS := ["-name","-displayname","-samaccountname","-givenname","-surname","-userprincipalname","-path","-accountpassword","-enabled","-groups"]
const COMMANDS := Management.COMMANDS+["get-adcomputer","new-aduser","new-adgroup","new-adorganizationalunit","add-adgroupmember",
	"get-aduser","get-adgroup","get-adorganizationalunit","get-adgroupmember","import-module","import-csv"]
const HELP := [
	"New-ADOrganizationalUnit -Name Biuro",
	"New-ADGroup -Name Kadry -GroupScope Global -Path Biuro",
	"New-ADUser -Name Ola -SamAccountName ola -Path Biuro -AccountPassword 'Demo-123!'",
	"Add-ADGroupMember -Identity Kadry -Members ola",
	"Get-ADUser -Filter *    Get-ADGroupMember Kadry",
	"Import-Csv Documents\\konta.csv | New-ADUser -WhatIf",
	"CSV    SamAccountName;Name;Password;Path;Groups",
	"Usuń -WhatIf, aby zapisać konta. Używaj tylko haseł do gry."
]
var shell: RefCounted
var host: Node
var controller: Node
var dc: Dictionary
var domain: String
var actor: String
var changed := false

func _init(session: RefCounted) -> void:
	shell = session
	host = session.paths.host

func connect_directory(write: bool) -> String:
	var disk: Dictionary = host.startup.disk
	if shell.paths.machine: return "Wymagana sesja użytkownika domenowego."
	controller = host if disk.config.directory else AD.controller(host)
	if not controller: return "Brak łączności z kontrolerem domeny."
	AD.Replica.sync(controller)
	dc = AD.Replica.directory(controller.startup.disk)
	domain = AD.Server.option(dc,"directory").to_lower()
	var profile := Accounts.current(disk)
	actor = profile.get("account",profile.login)
	var user: Dictionary = dc.users.get(actor,{})
	if not is_same(disk,dc) and profile.get("domain_id")!=AD.Replica.domain_id(dc):
		return "Zaloguj się na konto domenowe."
	if not user or user.identity!=profile.identity or user.get("salt")!=profile.get("salt") or user.get("disabled",false) or Accounts.locked(dc,user):
		return "Sesja domenowa wygasła."
	if write and not user.admin: return "Wymagane uprawnienia administratora domeny."
	return ""

func execute(line: String) -> String:
	var verb := line.get_slice(" ",0).to_lower()
	if verb=="import-module":
		if line.to_lower()!="import-module activedirectory": return "Dostępny moduł • ActiveDirectory"
		shell.output.append("ActiveDirectory")
		return ""
	if verb=="import-csv":
		return import_csv(line)
	var args: Array = shell.tokens(line)
	if not args: return "Sprawdź cudzysłowy i długość polecenia."
	if verb in Management.COMMANDS: return Management.new(self).execute(verb,args.slice(1))
	var problem := connect_directory(not verb.begins_with("get-"))
	if problem: return problem
	var issue := command(verb,args.slice(1))
	if changed: commit(verb)
	return issue

func commit(action: String) -> void:
	AD.Media.log_event(controller.startup.disk,"AD DS • PowerShell • "+actor+" • "+action)
	AD.Replica.sync(controller)

func dn(ou: String) -> String:
	var parts := AD.scopes(dc,ou).slice(1)
	parts.reverse()
	var labels := PackedStringArray()
	for key in parts: labels.append("OU="+key)
	for name in domain.split("."): labels.append("DC="+name)
	return ",".join(labels)

# A short unit name is unambiguous in the game's directory. A full DN must
# match every ancestor and this domain, not just its first OU.
func unit(raw: String) -> Dictionary:
	var path := raw.strip_edges().to_lower()
	if not path or path==domain: return {"ou":""}
	for key in dc.ad.ous:
		if key.to_lower()==path or dn(key).to_lower()==path.replace(", ",","):
			return {"ou":key}
	return {}

func group_name(raw: String) -> String:
	for name in dc.custom_groups+["Administratorzy",Accounts.REMOTE_GROUP]:
		if name.to_lower()==raw.strip_edges().to_lower(): return name
	return ""

func command(verb: String,args: Array) -> String:
	if verb.begins_with("get-"): return query(verb,args)
	if verb=="new-aduser":
		var params := user_options(args)
		if not params: return "Sprawdź parametry New-ADUser. Wpisz Get-Help ActiveDirectory."
		var preview := params.erase("-whatif")
		var result := create_user(preview_target() if preview else dc,params)
		if result.has("error"): return result.error
		shell.output.append(("Podgląd • " if preview else "Utworzono konto • ")+result.login+(" • wyłączone" if result.disabled else ""))
		changed = not preview
		return ""
	if verb=="add-adgroupmember":
		var opts: Dictionary = shell.options(args,[],["-identity","-members"])
		if not opts: return "Add-ADGroupMember -Identity grupa -Members login"
		var identity: String = opts.get("-identity","")
		if not identity and opts.args: identity = opts.args.pop_front()
		var group := group_name(identity)
		if not group: return "Nie znaleziono grupy."
		var names: String = opts.get("-members","")
		if opts.args: names += " "+" ".join(opts.args)
		if not names.strip_edges(): return "Podaj użytkowników po -Members."
		var members := []
		for name in names.split(","):
			var user := AD.lookup(dc,name.strip_edges())
			if not user or user.has("domain_id"): return "Nie znaleziono użytkownika • "+name
			members.append(user)
		for user in members:
			var issue := Accounts.membership(dc,user,group,true)
			if issue: return issue
		changed = true
		shell.output.append("Grupa • %s    Konta • %d" % [group,members.size()])
		return ""
	var params := ["-name","-path"]
	if verb=="new-adgroup": params.append_array(["-groupscope","-groupcategory"])
	var opts: Dictionary = shell.options(args,[],params)
	if not opts or opts.args.size()>1 or (opts.args and opts.has("-name")): return "Sprawdź -Name i -Path."
	var name: String = opts.get("-name","".join(opts.args)).strip_edges()
	var parent := unit(opts.get("-path",""))
	if not parent: return "Nie znaleziono jednostki nadrzędnej."
	var issue := ""
	if verb=="new-adorganizationalunit":
		if "," in name or "=" in name: return "Wybierz nazwę OU bez przecinka i znaku równości."
		issue = AD.set_ou(dc,name,parent.ou)
	elif verb=="new-adgroup":
		if opts.get("-groupscope","global").to_lower()!="global" or opts.get("-groupcategory","security").to_lower()!="security":
			return "Gra obsługuje globalne grupy zabezpieczeń."
		issue = AD.create_group(dc,name,parent.ou)
	else: return "Nieznane polecenie katalogowe."
	if issue: return issue
	changed = true
	shell.output.append("Utworzono • "+name+"    "+dn(parent.ou))
	return ""

func query(verb: String,args: Array) -> String:
	var opts: Dictionary = shell.options(args,[],["-identity","-filter","-properties"])
	if not opts or opts.args.size()>1 or opts.get("-filter","*")!="*": return "Podaj -Identity lub -Filter *."
	var key: String = opts.get("-identity","".join(opts.args)).to_lower()
	var all := key in ["","*"]
	var start: int = shell.output.size()
	match verb:
		"get-aduser","get-adcomputer":
			var computer := verb=="get-adcomputer"
			var objects: Array = dc.ad.computers.values() if computer else dc.users.values()
			if not all:
				var resolver := Management.new(self)
				resolver.dc = dc
				objects = resolver.matches(key,computer)
			for item in objects:
				if item.has("domain_id"): continue
				var path := dn(item.get("ou",""))
				if computer:
					shell.output.append(item.name+"$    CN="+item.name+","+path)
				else:
					var state := "Disabled" if item.get("disabled",false) else "Enabled"
					if Accounts.locked(dc,item): state += " • LockedOut"
					shell.output.append(item.login+"    "+item.get("display_name",item.login)+"    "+state+"    "+path)
					if opts.has("-properties"):
						shell.output.append("Enabled = "+str(not item.get("disabled",false))+"    LockedOut = "+str(Accounts.locked(dc,item)))
		"get-adorganizationalunit":
			for ou in dc.ad.ous:
				if ou and (all or key==ou.to_lower() or key==dn(ou).to_lower()): shell.output.append(dn(ou))
		"get-adgroup":
			for group in dc.custom_groups+["Administratorzy",Accounts.REMOTE_GROUP]:
				if all or key==group.to_lower(): shell.output.append(group+"    "+dn(dc.ad.group_ou.get(group,"")))
		"get-adgroupmember":
			var group := group_name(key)
			if not group: return "Nie znaleziono grupy."
			for user in dc.users.values():
				if not user.has("domain_id") and group in Accounts.Groups.memberships(dc,user): shell.output.append(user.login)
			if shell.output.size()==start: shell.output.append("Brak członków.")
	return "Nie znaleziono obiektów." if shell.output.size()==start else ""

func unwrap_passwords(args: Array,params: Array) -> Array:
	# Only the fixed ConvertTo-SecureString form is supported.
	var i := 0
	var result := []
	while i<args.size():
		var key: String = args[i].to_lower()
		result.append(args[i])
		i += 1
		if key not in params or i>=args.size(): continue
		if args[i].to_lower()=="(convertto-securestring":
			if i+3>=args.size() or args[i+2].to_lower()!="-asplaintext" or args[i+3].to_lower()!="-force)": return []
			result.append(args[i+1])
			i += 4
		else:
			result.append(args[i])
			i += 1
	return result

func user_options(args: Array) -> Dictionary:
	args = unwrap_passwords(args,["-accountpassword"])
	var opts: Dictionary = shell.options(args,["-whatif"],USER_PARAMS)
	if not opts or opts.args: return {}
	opts.erase("args")
	return opts

func create_user(target: Dictionary,p: Dictionary) -> Dictionary:
	var login: String = p.get("-samaccountname",p.get("-name","")).strip_edges()
	var secret: String = p.get("-accountpassword","")
	var enabled: String = p.get("-enabled","true" if secret else "false").to_lower().trim_prefix("$")
	if enabled not in ["true","false","1","0"]: return {"error":"Sprawdź wartość Enabled."}
	var disabled := enabled in ["false","0"]
	if not disabled and not secret: return {"error":"Aktywne konto wymaga hasła."}
	if p.get("-userprincipalname",login+"@"+domain).to_lower()!=(login+"@"+domain).to_lower():
		return {"error":"UPN musi odpowiadać loginowi i domenie."}
	var parent := unit(p.get("-path",""))
	if not parent: return {"error":"Nie znaleziono OU."}
	var groups := []
	var raw: String = p.get("-groups","")
	for name in raw.replace(";",",").split(",",false):
		var group := group_name(name)
		if not group: return {"error":"Nie znaleziono grupy • "+name}
		if group not in groups: groups.append(group)
	var full: String = (p.get("-givenname","")+" "+p.get("-surname","")).strip_edges()
	var label: String = p.get("-displayname",p.get("-name",full if full else login)).strip_edges()
	if not label or label.length()>80: return {"error":"Sprawdź nazwę wyświetlaną."}
	var issue := AD.create_user(target,login,secret,parent.ou,disabled)
	if issue: return {"error":issue}
	var user: Dictionary = target.users[login]
	user.display_name = label
	for group in groups:
		issue = Accounts.membership(target,user,group,true)
		if issue:
			target.users.erase(login)
			return {"error":issue}
	return {"login":login,"disabled":disabled}

# Only the account table and UID counter are changed by account creation.
# Stage dry runs separately so duplicates within a single file are detected.
func preview_target() -> Dictionary:
	var view := dc.duplicate()
	view.users = dc.users.duplicate()
	return view

func import_csv(line: String) -> String:
	var split := line.find("|")
	var source: Array = shell.tokens(line.left(split).strip_edges() if split>=0 else line)
	if not source: return "Sprawdź ścieżkę CSV."
	var options: Dictionary = shell.options(source.slice(1),[],["-path","-delimiter","-encoding"])
	if not options or options.args.size()+int(options.has("-path"))!=1: return "Import-Csv -Path Documents\\konta.csv | New-ADUser"
	if options.get("-encoding","utf8").to_lower() not in ["utf8","utf-8"]: return "Wybierz UTF8."
	var path: String = options.get("-path","".join(options.args))
	var info: Dictionary = shell.paths.resolve(path)
	if path.get_extension().to_lower()!="csv" or not info or info.chain.back().kind!="text":
		return "Nie znaleziono pliku CSV lub brak prawa odczytu."
	var table := CSV.read_csv(info.chain.back().text,options.get("-delimiter",""))
	if table.has("error"): return table.error
	if split<0:
		shell.output.append("CSV • %d rekordów    %s" % [table.rows.size(),", ".join(table.keys)])
		for row in table.rows.slice(0,10):
			shell.output.append("%d    %s" % [row.line,row.data.get("samaccountname",row.data.get("login","—")) if row.data else "Nieprawidłowy wiersz"])
		return ""
	var pipeline := line.substr(split+1).strip_edges()
	var explicit := pipeline.to_lower().begins_with("foreach-object")
	if explicit:
		var brace := pipeline.find("{")
		if brace<0 or pipeline.left(brace).strip_edges().to_lower()!="foreach-object" or not pipeline.ends_with("}"):
			return "Użyj ForEach-Object { New-ADUser ... }."
		pipeline = pipeline.substr(brace+1,pipeline.length()-brace-2).strip_edges()
	var args: Array = shell.tokens(pipeline,true)
	if not args or args.pop_front().to_lower()!="new-aduser": return "Po Import-Csv użyj New-ADUser."
	var opts := user_options(args)
	if args and not opts: return "Sprawdź parametry New-ADUser."
	var preview := opts.erase("-whatif")
	var columns := {}
	if not explicit:
		var aliases := {"login":"samaccountname","username":"samaccountname","password":"accountpassword",
			"haslo":"accountpassword","hasło":"accountpassword","ou":"path","group":"groups","grupy":"groups"}
		for key in table.keys:
			var param: String = "-"+aliases.get(key,key)
			if not param in USER_PARAMS: continue
			if param in columns: return "Powtórzona kolumna • "+param
			columns[param] = key
	for param in opts.keys():
		var value: String = opts[param]
		if value.begins_with("$_."):
			var column := value.substr(3).to_lower()
			if column not in table.keys: return "Brak kolumny • "+column
			columns[param] = column
			opts.erase(param)
		else:
			columns.erase(param)
	if not columns.has("-samaccountname") and not columns.has("-name"):
		return "Brak kolumny SamAccountName lub Name."
	var issue := connect_directory(true)
	if issue: return issue
	var target := preview_target() if preview else dc
	var count := 0
	var errors := 0
	for row in table.rows:
		var result := {"error":"Sprawdź cudzysłowy i liczbę kolumn."}
		if row.data:
			var params := opts.duplicate()
			for param in columns: params[param] = row.data[columns[param]]
			result = create_user(target,params)
		if result.has("error"):
			errors += 1
			if errors<=100: shell.output.append("Wiersz %d • %s" % [row.line,result.error])
		else: count += 1
	if errors>100: shell.output.append("Pokazano pierwsze 100 błędów.")
	var summary := ("Podgląd • do utworzenia" if preview else "Utworzono")+ " %d    Błędy %d" % [count,errors]
	if count and not preview: commit("Import-Csv • "+summary)
	if errors: return summary
	shell.output.append(summary)
	return ""
