extends RefCounted
## Simulated computer assignments and per-logon SMB folders. All paths refer
## to virtual files in the game. No executable is run on the player's device.
const Link := preload("res://scripts/network_shares.gd")
const AD := Link.Domain
const Files := Link.Files
const Rights := Files.Rights
const Software := Files.Software
const Accounts := Link.Accounts
const FOLDERS := ["redirect_desktop","redirect_docs"]
var host: Node
var disk: Dictionary
var user: Dictionary
var mounts := {}
var roaming := ""
var version := -1
var omitted := []
var statuses := {}

func report(key: String,message: String) -> void:
	if statuses.get(key)!=message:
		statuses[key] = message
		AD.Media.log_event(disk,"Domena • "+AD.title(key)+" • "+message)

# Mount the share with a machine principal for software, never with the
# privileges of an interactive administrator. Personal data uses user SSO.
func source(path: String,machine := false) -> Dictionary:
	var parts := AD.parts(path)
	if not parts: return {}
	var server := AD.Server.resolve(host,parts[0])
	if not server or Link.new(host).endpoint_error(server): return {}
	var remote: Dictionary = server.startup.disk
	var account := {}
	if machine:
		var realm: String = remote.config.get("domain_id",remote.realm if remote.config.directory else "")
		if not realm or realm!=disk.config.get("domain_id",""): return {}
		account = {"login":disk.config.host+"$","identity":disk.realm,"groups":["Komputery domeny"],"access":1,"admin":false}
	else:
		account = AD.share_account(host,server)
		if not account: return {}
	for share in Link.exports(remote):
		if share.name.to_lower()!=parts[1].to_lower(): continue
		var rights := Accounts.Groups.effective(remote,account,share.grants)
		if not rights: return {}
		var info := Link.origin(server,share.folder)
		if not info or info.chain.any(func(x):return x.has("redirected")): return {}
		info.account = account
		info.level = rights
		info.remote = path
		info.parent = {}
		info.boundary = info.chain.size()
		if not Files.readable(info): return {}
		for i in range(2,parts.size()):
			var child := Files.named(info.chain.back(),parts[i])
			if not child: return {}
			info = Rights.child(info,child)
			if not Files.readable(info): return {}
		return info
	return {}

func deploy(machine: Node) -> void:
	host = machine
	disk = host.startup.disk
	var cfg: Dictionary = disk.config
	var shell = host.desktop.shell
	if shell and shell.windows.has(shell.app_count()):
		return
	var changed := false
	for id in Software.native(false):
		var key: String = "deploy_"+id
		if not cfg.has(key): continue
		if id in Software.installed(cfg):
			statuses[key] = "Zainstalowano"
			continue
		var info := source(cfg[key],true)
		if not info:
			report(key,"Sprawdź udział SMB i odczyt dla grupy Komputery domeny.")
			continue
		var file: Dictionary = info.chain.back()
		if file.kind=="folder":
			var found := {}
			for item in file.items:
				if item.get("package")==id and item.get("format")=="exe":
					found = item
					break
			if not found:
				report(key,"Brak pakietu EXE w udziale.")
				continue
			info = Rights.child(info,found)
			file = found
		if file.get("package")!=id or file.get("format")!="exe" or Rights.package_error(info):
			report(key,"Nieprawidłowy pakiet lub brak prawa wykonania.")
			continue
		if not Files.fits(disk,file):
			report(key,"Brak miejsca na dysku.")
			continue
		Software.installed(cfg).append(id)
		if id=="puls": cfg.puls = true
		report(key,"Zainstalowano z "+cfg[key])
		changed = true
	if changed and shell:
		shell.apps = shell.home.navigation()
		shell.apply_devices()

func private_folder(parent: Dictionary,name: String) -> Dictionary:
	if not parent or parent.chain.back().kind!="folder" or not Files.writable(parent): return {}
	var base: Dictionary = parent.chain.back()
	var folder := Files.named(base,name)
	if not folder:
		if parent.chain.size()>=Files.MAX_DEPTH or Files._count(parent.media.root)>=Files.MAX_ENTRIES:
			return {}
		folder = Files.folder(name)
		Rights.owner(folder,parent.account)
		folder.acl = {"@Wszyscy":0,"@Administratorzy":15}
		folder.acl[user.identity] = 15
		base.items.append(folder)
	elif folder.kind!="folder" or not Rights.is_owner(folder,parent.account):
		return {}
	var info := Rights.child(parent,folder)
	return info if Files.readable(info) and Files.writable(info) else {}

func personal(path: String,folder: String) -> Dictionary:
	var base := path.trim_suffix("\\%username%").trim_suffix("\\%USERNAME%")
	var info := private_folder(source(base),user.account)
	if not info: return {}
	return private_folder(info,folder)

func room(info: Dictionary,folder: Dictionary,old: Dictionary) -> bool:
	var volume: Dictionary = info.media
	return (not volume.has("gb") or Files.available_bytes(volume)+Files.byte_size(old)>=Files.byte_size(folder)) and Files._count(volume.root)-Files._count(old)+Files._count(folder)<=Files.MAX_ENTRIES and info.chain.size()+Files._depth(folder)-1<=Files.MAX_DEPTH

func mount_folder(key: String) -> void:
	var name: String = AD.PATHS[key]
	var path: String = disk.config[key]
	var local := Files.named(user.home,name)
	if not local:
		local = Files.folder(name)
		Rights.owner(local,user)
		user.home.items.append(local)
	if local.kind!="folder": return
	var info := personal(path,name)
	if not info:
		if not user.has("offline_folders"): user.offline_folders = {}
		if not user.offline_folders.has(name):
			user.offline_folders[name] = local.duplicate(true)
		report(key,"Udział niedostępny. Użyto folderu lokalnego.")
		return
	var target: Dictionary = info.chain.back()
	if not user.has("migrated"): user.migrated = {}
	# Seed a new destination once per workstation. Never overwrite another
	# workstation's files or bring back a file deleted from the server.
	var offline: Dictionary = user.get("offline_folders",{}).get(name,{})
	var first_copy: bool = user.migrated.get(name)!=path
	if first_copy or offline:
		var staged := target.duplicate(true)
		for item in local.items:
			if not first_copy and item==Files.named(offline,item.name): continue
			var prior := Files.named(staged,item.name)
			if prior and (prior==item or (item.kind=="text" and item.text=="")): continue
			var copy: Dictionary = item.duplicate(true)
			if prior: copy.name = Files.unique(staged,item.name)
			Rights.owner(copy,info.account,true)
			staged.items.append(copy)
		if not room(info,staged,target):
			report(key,"Za mało miejsca na przekierowanie.")
			return
		target.items.append_array(staged.items.slice(target.items.size()))
		user.migrated[name] = path
		user.get("offline_folders",{}).erase(name)
	var proxy := Files.folder(name)
	proxy.items = target.items
	proxy.redirected = true
	proxy.local_bytes = Files.byte_size(local)
	var index: int = user.home.items.find(local)
	user.home.items[index] = proxy
	mounts[name] = {"local":local,"proxy":proxy,"target":target,"path":path}
	report(key,"Przekierowano • "+path+"\\"+user.account+"\\"+name)

func locate(chain: Array) -> Dictionary:
	var name: String = chain[1].name
	if not mounts.has(name): return {}
	var entry: Dictionary = mounts[name]
	var info := source(entry.path.trim_suffix("\\%username%").trim_suffix("\\%USERNAME%"))
	if not info: return {}
	var folder := Files.named(info.chain.back(),user.account)
	if not folder or not is_same(Files.named(folder,name),entry.target): return {}
	info = Rights.child(Rights.child(info,folder),entry.target)
	info.boundary = info.chain.size()
	info.remote = entry.path+"\\"+user.account+"\\"+name
	info.protocol = "redirect"
	info.parent = {}
	for item in chain.slice(2):
		info = Rights.child(info,item)
	if chain.size()==3: info.parent = entry.proxy
	return info

func detach() -> void:
	for entry in mounts.values():
		var index: int = user.home.items.find(entry.proxy)
		if index>=0: user.home.items[index] = entry.local
	mounts.clear()

func begin(session: RefCounted) -> void:
	host = session.host
	disk = session.disk
	user = Accounts.current(disk)
	if not user.has("domain_id") or user.domain_id!=disk.config.get("domain_id"): return
	omitted = ["Wspólne"]
	for key in FOLDERS:
		if disk.config.has(key): omitted.append(AD.PATHS[key])
	roaming = disk.config.get("roaming","")
	if roaming: load_profile(session.navigation())
	for key in FOLDERS:
		if disk.config.has(key): mount_folder(key)

func finish(session: RefCounted) -> void:
	detach()
	if roaming and user.get("domain_id")==disk.config.get("domain_id"):
		save_profile(session.navigation())
	roaming = ""
	version = -1
	statuses.clear()

# Save only personal preferences. Shortcuts use program names so that a
# different package order or server edition cannot point to the wrong app.
func preferences(apps: Array) -> Dictionary:
	var prefs := Accounts._prefs(disk.config).duplicate(true)
	for key in disk.get("local_rules",{}):
		if not key in Accounts.PERSONAL: continue
		var value: Variant = disk.local_rules[key]
		if value==null: prefs.erase(key)
		else: prefs[key] = value
	for key in ["pins","shortcuts"]:
		if prefs.has(key):
			var names := []
			for id in prefs[key]:
				if id>=0 and id<apps.size()-1: names.append(apps[id])
			prefs[key] = names
	return prefs

func load_profile(apps: Array) -> void:
	version = user.get("roaming_revision",-1) if user.get("roaming_path")==roaming else -1
	var info := personal(roaming,"Profil.V6")
	if not info:
		report("roaming","Serwer niedostępny. Użyto lokalnej kopii profilu.")
		return
	var folder: Dictionary = info.chain.back()
	if user.get("pending_profile")==roaming:
		report("roaming","Zachowano niezapisane zmiany z sesji offline.")
		return
	version = folder.get("revision",0)
	if not version:
		report("roaming","Nowy profil. Zapis przy wylogowaniu.")
		return
	if not Rights.tree_allowed(info):
		report("roaming","Brak dostępu do zawartości profilu.")
		version = -1
		return
	var incoming := Files.folder("")
	for item in folder.items:
		if item.name not in omitted:
			incoming.items.append(item.duplicate(true))
	# Previously redirected folders may be absent from an older profile.
	var keep := omitted.duplicate()
	for name in ["Pulpit","Dokumenty"]:
		if not Files.named(incoming,name) and name not in keep: keep.append(name)
	var preserved: Array = user.home.items.filter(func(f):return f.name in keep)
	var old := Files.folder("")
	old.items = user.home.items.filter(func(f):return f.name not in keep)
	if not room({"media":disk,"chain":[disk.root]},incoming,old):
		version = -1
		report("roaming","Za mało miejsca na lokalną kopię profilu.")
		return
	Rights.owner(incoming,user)
	user.home.items = incoming.items+preserved
	var prefs: Dictionary = folder.get("preferences",{}).duplicate(true)
	for key in ["pins","shortcuts"]:
		if prefs.has(key):
			var ids := []
			for name in prefs[key]:
				var id := apps.find(name)
				if id>=0 and id<apps.size()-1: ids.append(id)
			prefs[key] = ids
	for key in Accounts.PERSONAL:
		if key in disk.local_rules:
			disk.local_rules[key] = prefs.get(key,disk.defaults.get(key))
		elif prefs.has(key):
			disk.config[key] = prefs[key]
		elif disk.defaults.has(key):
			disk.config[key] = disk.defaults[key]
		else:
			disk.config.erase(key)
	report("roaming","Wczytano profil • "+roaming)

func save_profile(apps: Array) -> void:
	user.roaming_path = roaming
	user.roaming_revision = version
	user.pending_profile = roaming
	var info := personal(roaming,"Profil.V6")
	if not info:
		report("roaming","Brak łączności lub uprawnień. Zachowano zmiany lokalnie.")
		return
	var folder: Dictionary = info.chain.back()
	var latest: int = folder.get("revision",0)
	if latest and latest!=version:
		# A second PC already uploaded a newer session. Keep both versions.
		info = personal(roaming,"Kopia-"+disk.config.host+"-"+str(Time.get_ticks_usec()))
		if not info: return
		folder = info.chain.back()
	var data := Files.folder("")
	for item in user.home.items:
		if item.name not in omitted and not item.has("redirected"):
			data.items.append(item.duplicate(true))
	for item in folder.items:
		if item.name in omitted: data.items.append(item)
	if not room(info,data,folder) or not Rights.tree_allowed(info) or not Rights.tree_allowed(info,true):
		report("roaming","Nie zapisano profilu. Sprawdź miejsce i uprawnienia.")
		return
	folder.items = data.items
	folder.preferences = preferences(apps)
	folder.revision = latest+1
	user.roaming_revision = folder.revision
	user.erase("pending_profile")
	report("roaming","Zapisano • "+folder.name if folder.name=="Profil.V6" else "Konflikt sesji. Zapisano "+folder.name)
