extends RefCounted
## Controllers share a domain identifier, distinct from the host identifier.
## Each member keeps local profiles keyed by account identity.
const Replica := preload("res://scripts/directory_replication.gd")
const Server := preload("res://scripts/server_roles.gd")
const Media := Server.Media
const Accounts := Media.Accounts
const Files := Media.Files
const Printers := preload("res://scripts/printers.gd")
const WALLPAPERS := ["Fala","Zmierzch","Ocean","Północ"]
const USER_RULES := {
	"small_icons":"Małe ikony pulpitu",
	"show_files":"Pokaż pliki na pulpicie",
	"seconds":"Sekundy na zegarze",
	"single_click":"Otwieraj jednym kliknięciem",
	"no_cmd":"Zablokuj wiersz poleceń",
	"no_run":"Ukryj okno Uruchom",
	"no_theme":"Zablokuj personalizację",
	"no_install":"Zabroń instalacji aplikacji",
	"no_usb_read":"Odmów odczytu z USB",
	"no_usb_write":"Odmów zapisu na USB",
	"no_usb_exec":"Zabroń uruchamiania z USB"
}
const DEVICE_RULES := {
	"deny_remote":"Zabroń pulpitu zdalnego",
	"force_nla":"Wymagaj uwierzytelniania NLA",
	"admins_only":"Pulpit tylko dla administratorów",
	"audit_login":"Rejestruj logowania",
	"no_cache":"Zabroń logowania offline"
}

static func catalog(dc: Dictionary) -> Dictionary:
	if not dc.has("ad"):
		dc.ad = {"ous":{"":""},"computers":{},"policies":[],"group_ou":{}}
	if not dc.has("custom_groups"):
		dc.custom_groups = []
	return dc.ad

static func register(dc: Dictionary,disk: Dictionary) -> void:
	var devices: Dictionary = catalog(dc).computers
	if not devices.has(disk.realm):
		devices[disk.realm] = {"ou":"","name":disk.config.host}
	devices[disk.realm].name = disk.config.host

static func controller(host: Node) -> Node:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	if not cfg.has("domain_id"):
		return null
	if disk.has("replica") and cfg.directory and cfg.dns_service:
		register(disk.replica,disk)
		return host
	for peer in Server.peers(host):
		var directory := Replica.directory(peer.startup.disk)
		if Replica.domain_id(directory)!=cfg.domain_id or Server.option(directory,"directory").to_lower()!=cfg.domain:
			continue
		if Replica.reachable(host,peer):
			register(directory,disk)
			return peer
	return null

static func scopes(dc: Dictionary,ou: String) -> Array:
	var result := []
	var units: Dictionary = catalog(dc).ous
	while ou and units.has(ou) and ou not in result:
		result.push_front(ou)
		ou = units[ou]
	result.push_front("")
	return result

static func scope_name(dc: Dictionary,ou: String) -> String:
	return " / ".join(scopes(dc,ou).slice(1)) if ou else Server.option(dc,"directory")

static func set_ou(dc: Dictionary,name: String,parent: String,move := false) -> String:
	var units: Dictionary = catalog(dc).ous
	if not name or not name.is_valid_filename() or name.length()>32 or not units.has(parent):
		return "Niepoprawna nazwa lub nadrzędna jednostka."
	if not move and units.keys().any(func(k):return k.to_lower()==name.to_lower()):
		return "Jednostka już istnieje."
	if name in scopes(dc,parent):
		return "Nie można utworzyć pętli w drzewie jednostek."
	units[name] = parent
	return ""

static func create_group(dc: Dictionary,name: String,ou: String) -> String:
	if not name or not name.is_valid_filename() or name.length()>32 or not catalog(dc).ous.has(ou):
		return "Nieprawidłowa grupa."
	for key in Accounts.Groups.names(dc)+dc.users.keys():
		if key.to_lower()==name.to_lower():
			return "Nazwa jest już zajęta."
	dc.custom_groups.append(name)
	dc.ad.group_ou[name] = ou
	return ""

static func create_user(dc: Dictionary,login: String,secret: String,ou: String,disabled := false) -> String:
	if not catalog(dc).ous.has(ou) or secret.length()>48:
		return "Sprawdź jednostkę i długość hasła."
	for group in dc.custom_groups:
		if group.to_lower()==login.to_lower(): return "Nazwa jest zajęta przez grupę."
	var error := Accounts.add(dc,login,secret,false,disabled)
	if not error:
		dc.users[login].ou = ou
	return error

static func policy(dc: Dictionary,name: String,ou: String,filter: String) -> String:
	var ad := catalog(dc)
	if not name or name.length()>40 or not ad.ous.has(ou):
		return "Wpisz nazwę i wybierz lokalizację."
	if ad.policies.any(func(item):return item.name.to_lower()==name.to_lower()):
		return "Obiekt zasad o tej nazwie już istnieje."
	ad.policies.append({"order":Time.get_ticks_usec(),"name":name,"links":[ou],"filter":filter,"rules":{},"enabled":true})
	return ""

static func match_filter(item: Dictionary,user: Dictionary) -> bool:
	if not item.filter:
		return true
	return user.identity==item.filter or (item.filter.begins_with("@") and item.filter.substr(1) in user.groups)

const PATHS := {"redirect_desktop":"Pulpit","redirect_docs":"Dokumenty","roaming":"Profil mobilny"}

static func unc(value: String) -> String:
	return value.strip_edges().replace("/","\\").trim_suffix("\\")

static func parts(value: String) -> PackedStringArray:
	var path := unc(value)
	if not path.begins_with("\\\\"):
		return []
	var result := path.substr(2).split("\\")
	if result.size()<2 or result.size()>12:
		return []
	for name in result:
		if not Files.valid_name(name): return []
	return result

static func resource(key: String) -> bool:
	return key in PATHS or key=="wallpaper" or key.begins_with("drive_") or key.begins_with("printer_")

static func title(key: String) -> String:
	if key in Replica.Storage.EVENTS: return Replica.Storage.EVENTS[key]
	if key in PATHS: return PATHS[key]
	if key.begins_with("deploy_"): return "Instalacja • "+Files.Software.label(key.substr(7))
	if key=="wallpaper": return "Tapeta pulpitu"
	if key.begins_with("drive_"): return "Dysk "+key.substr(6)+":"
	if key.begins_with("printer_"): return "Drukarka "+key.substr(8)
	return USER_RULES.get(key,DEVICE_RULES.get(key,key))

static func display(key: String,value: Variant) -> String:
	if key=="wallpaper": return WALLPAPERS[value]
	if key in Replica.Storage.EVENTS: return ", ".join(value)
	if value is bool: return "Włączona" if value else "Wyłączona"
	return str(value)

static func effective(dc: Dictionary,ou: String,user: Dictionary,keys: Dictionary) -> Dictionary:
	var values := {}
	var sources := {}
	for scope in scopes(dc,ou):
		for item in dc.ad.policies:
			if not item.enabled or scope not in item.links or not match_filter(item,user):
				continue
			for key in item.rules:
				if key in Replica.Storage.EVENTS and (key in ["logon","logoff"])==keys.has("no_cmd"):
					if not values.has(key): values[key] = []
					values[key].append_array(item.rules[key])
					sources[key] = (sources[key]+", " if key in sources else "")+item.name
				elif key in keys or (keys.has("no_cmd") and resource(key)) or (keys.has("no_cache") and key.begins_with("deploy_")):
					values[key] = item.rules[key]
					sources[key] = item.name
	return {"values":values,"sources":sources}

static func restore(disk: Dictionary) -> void:
	for key in disk.get("local_rules",{}):
		var value = disk.local_rules[key]
		if value==null:
			disk.config.erase(key)
		else:
			disk.config[key] = value
	disk.local_rules = {}
	disk.gpo_sources = {}

static func overlay(disk: Dictionary,data: Dictionary) -> void:
	for key in data.values:
		disk.local_rules[key] = disk.config.get(key)
		disk.config[key] = data.values[key]
		disk.gpo_sources[key] = data.sources[key]

static func apply(host: Node,interactive := true) -> String:
	var disk: Dictionary = host.startup.disk
	var primary: bool = disk.config.directory and not disk.has("replica")
	if not primary and not disk.config.has("domain_id"):
		return "Komputer poza domeną."
	var profile := Accounts.current(disk)
	var peer := host if primary else controller(host)
	if peer:
		Replica.sync(peer)
		var dc := Replica.directory(peer.startup.disk)
		var computer: Dictionary = dc.ad.computers.get(disk.realm,{"ou":""})
		disk.device_rules = effective(dc,computer.ou,{"identity":disk.realm,"groups":[]},DEVICE_RULES)
		disk.domain_group_names = dc.custom_groups.duplicate()
		if interactive and profile.get("domain_id")==Replica.domain_id(dc):
			var account: Dictionary = dc.users.get(profile.account,{})
			if account.get("identity")==profile.identity and not account.get("disabled",false) and not Accounts.locked(dc,account):
				sync_profile(dc,profile,account)
			else:
				profile.erase("applied")
				profile.erase("cached_login")
				profile.domain_groups = []
				profile.admin = false
				profile.domain_admin = false
	restore(disk)
	if disk.has("device_rules"):
		overlay(disk,disk.device_rules)
	if interactive and primary:
		overlay(disk,effective(disk,profile.get("ou",""),profile,USER_RULES))
	elif interactive and profile.has("applied") and profile.domain_id==disk.config.domain_id:
		overlay(disk,profile.applied)
	Printers.apply_policy(disk)
	if peer and host.desktop:
		host.desktop.enterprise.deploy(host)
	if host.desktop and host.desktop.shell and host.desktop.shell.shares:
		host.desktop.shell.shares.refresh()
	if disk.config.get("deny_remote",false):
		disk.config.remote = false
	if disk.config.get("no_cache",false):
		for entry in disk.users.values():
			entry.erase("cached_login")
	return "Odświeżono zasady domeny." if peer else "Brak łączności z kontrolerem. Zachowano ostatnie zasady."

static func leave(host: Node) -> void:
	var disk: Dictionary = host.startup.disk
	var peer := controller(host)
	if peer:
		Replica.directory(peer.startup.disk).ad.computers.erase(disk.realm)
		Replica.sync(peer)
	restore(disk)
	Printers.apply_policy(disk)
	for account in disk.users.values():
		if account.has("maps"):
			account.maps.assign(account.maps.filter(func(d):return not d.has("managed")))
	disk.erase("device_rules")
	disk.erase("domain_group_names")
	disk.config.erase("domain")
	disk.config.erase("domain_id")
	for profile in disk.users.values():
		profile.erase("cached_login")

static func sync_profile(dc: Dictionary,profile: Dictionary,user: Dictionary) -> void:
	profile.domain_groups = user.groups.filter(func(group): return group in dc.custom_groups)
	profile.admin = user.admin or profile.get("local_admin",false)
	profile.domain_admin = user.admin
	profile.applied = effective(dc,user.get("ou",""),user,USER_RULES)
	if user.get("roaming","") and not profile.applied.sources.has("roaming"):
		profile.applied.values.roaming = user.roaming
		profile.applied.sources.roaming = "Konto AD"
	if profile.get("salt","")!=user.salt:
		profile.tickets = {}
		profile.erase("cached_login")
	profile.salt = user.salt
	# Session version only. The DC remains responsible for checking credentials.
	profile.digest = user.salt

static func local_profile(disk: Dictionary,dc: Dictionary,user: Dictionary) -> Dictionary:
	var key: String = disk.config.domain.get_slice(".",0).to_upper()+"\\"+user.login
	if disk.users.has(key) and disk.users[key].identity!=user.identity:
		var old: Dictionary = disk.users[key]
		var archived: String = key+" #"+str(old.uid)
		if disk.config.admin==key:
			disk.config.admin = archived
		old.login = archived
		disk.users[archived] = old
		disk.users.erase(key)
	if not disk.users.has(key):
		var data := {}
		Files.initialize(data)
		var fresh := {"login":key,"uid":disk.next_uid,"identity":user.identity,"groups":["Użytkownicy"],"home":data.root,"prefs":disk.defaults.duplicate(true),"access":1,"team":false,"admin":false,"domain_id":Replica.domain_id(dc),"account":user.login}
		Files.Rights.owner(fresh.home,fresh)
		disk.next_uid += 1
		disk.users[key] = fresh
	var profile: Dictionary = disk.users[key]
	sync_profile(dc,profile,user)
	return profile

static func lookup(disk: Dictionary,name: String) -> Dictionary:
	for key in disk.users:
		if name.to_lower()==key.to_lower():
			return disk.users[key]
	return {}

static func authenticate(host: Node,address: String,password: String,offline := false) -> Dictionary:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	var login := address.strip_edges().to_lower()
	var realm := ""
	if "\\" in login:
		realm = login.get_slice("\\",0)
		login = login.get_slice("\\",1)
	elif "@" in login:
		realm = login.get_slice("@",1)
		login = login.get_slice("@",0)
	var domain: String = cfg.get("domain",Server.option(disk,"directory").to_lower() if cfg.directory else "")
	var local: bool = realm=="." or (realm==cfg.host.to_lower() and realm!=domain.get_slice(".",0)) or (not realm and not offline)
	if not local and (not domain or realm not in ["",domain,domain.get_slice(".",0)]):
		return {"error":"Nieznana domena."}
	var dc := disk
	if not local and cfg.has("domain_id"):
		var peer := controller(host)
		if not peer:
			var saved := lookup(disk,domain.get_slice(".",0)+"\\"+login)
			if offline and not cfg.get("no_cache",false) and saved.get("domain_id")==cfg.domain_id and saved.has("cached_login") and Accounts.verify(saved.cached_login,password):
				return {"error":"","user":saved,"cached":true}
			return {"error":"Kontroler domeny niedostępny."}
		Replica.sync(peer)
		dc = Replica.directory(peer.startup.disk)
	var user := lookup(dc,login)
	if not user or user.has("domain_id") or not user.has("digest"):
		if not is_same(dc,disk):
			lookup(disk,domain.get_slice(".",0)+"\\"+login).erase("cached_login")
		return {"error":"Nieprawidłowy użytkownik lub hasło."}
	var error := Accounts.login_error(dc,user,password)
	if not local:
		Media.log_event(dc,"Ochrona • "+("Odmowa" if error else "Logowanie")+" • "+cfg.host+" • "+user.login)
	if error:
		if not is_same(dc,disk) and (user.get("disabled",false) or Accounts.locked(dc,user)):
			var old := lookup(disk,domain.get_slice(".",0)+"\\"+login)
			old.erase("cached_login")
		return {"error":error}
	if not is_same(dc,disk):
		var profile := local_profile(disk,dc,user)
		if offline and not cfg.get("no_cache",false):
			profile.cached_login = {}
			Accounts.set_password(profile.cached_login,password)
		return {"error":"","user":profile}
	return {"error":"","user":user}

# Issue a simulated SMB session only if both endpoints trust the same directory.
static func share_account(client: Node,server: Node) -> Dictionary:
	var profile := Accounts.current(client.startup.disk)
	if not profile.has("domain_id") or not valid_session(client,profile):
		return {}
	var disk: Dictionary = server.startup.disk
	var dc := disk
	if disk.config.has("domain_id"):
		var peer := controller(server)
		if not peer: return {}
		dc = Replica.directory(peer.startup.disk)
	elif not disk.config.directory:
		return {}
	if Replica.domain_id(dc)!=profile.domain_id:
		return {}
	var user: Dictionary = dc.users.get(profile.account,{})
	if user.get("identity")!=profile.identity or user.get("salt")!=profile.salt or user.get("disabled",false) or Accounts.locked(dc,user):
		return {}
	return user if is_same(dc,disk) else local_profile(disk,dc,user)

static func valid_session(host: Node,user: Dictionary) -> bool:
	if not user or user.get("disabled",false) or Accounts.locked(host.startup.disk,user):
		return false
	if not user.has("domain_id"):
		return true
	var peer := controller(host)
	if not peer or user.domain_id!=Replica.domain_id(Replica.directory(peer.startup.disk)):
		return false
	var dc := Replica.directory(peer.startup.disk)
	var account: Dictionary = dc.users.get(user.account,{})
	return account.get("identity")==user.identity and not account.get("disabled",false) and account.get("salt")==user.salt and not Accounts.locked(dc,account)

static func change_password(host: Node,old: String,password: String) -> String:
	var peer := controller(host)
	if not peer:
		return "Kontroler domeny niedostępny."
	var disk: Dictionary = host.startup.disk
	var profile := Accounts.current(disk)
	var dc := Replica.directory(peer.startup.disk)
	var account: Dictionary = dc.users.get(profile.get("account",""),{})
	if not account or account.identity!=profile.identity:
		return "Konto domenowe jest niedostępne."
	var issue := Accounts.login_error(dc,account,old)
	if not issue:
		issue = Accounts.password_problem(dc,account.login,password)
	if issue:
		return issue
	Accounts.set_password(account,password,dc.config.get("password_history",0))
	sync_profile(dc,profile,account)
	if not disk.config.get("no_cache",false):
		profile.cached_login = {}
		Accounts.set_password(profile.cached_login,password)
	Media.log_event(dc,"Ochrona • Zmiana hasła • "+account.login)
	Replica.sync(peer)
	return ""
