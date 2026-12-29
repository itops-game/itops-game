extends RefCounted
## Paths and permissions are resolved only against the simulated disk and SMB.
const SMB := preload("res://scripts/smb_connections.gd")
const AD := SMB.Link.Domain
const Files := AD.Files
const Rights := Files.Rights
const Workspace := preload("res://scripts/domain_workspace.gd")
const ROOTS := {"desktop":"Pulpit","documents":"Dokumenty","public":"Wspólne","downloads":"Pobrane","pictures":"Obrazy"}
var host: Node
var disk: Dictionary
var smb: SMB
var machine: bool
var dc: Node
var profile: String

func _init(unit: Node,system: bool,controller: Node) -> void:
	host = unit
	disk = unit.startup.disk
	machine = system
	dc = controller
	if not machine and host.desktop and host.desktop.shell:
		smb = host.desktop.shell.shares
	var user := AD.Accounts.current(disk)
	profile = "C:\\Users\\"+str(user.get("account",user.login))

func peer(name: String) -> Node:
	if dc and name.to_lower()==AD.Server.option(dc.startup.disk,"directory").to_lower():
		return dc
	if name.to_lower()==disk.config.host.to_lower(): return host
	return AD.Server.resolve(host,name)

func normalize(raw: String) -> String:
	var path := AD.unc(raw).trim_prefix(".\\")
	if path.begins_with("\\\\"): return path
	if path.to_lower().begins_with("c:\\users\\public\\") or path.to_lower()=="c:\\users\\public":
		return "Wspólne"+path.substr("C:\\Users\\Public".length())
	if not machine and path.to_lower().begins_with(profile.to_lower()+"\\"):
		path = path.substr(profile.length()+1)
	if path.to_lower().begins_with("c:\\"): path = path.substr(3)
	if smb and path.length()>=2 and path[1]==":" and (path.length()==2 or path[2]=="\\"):
		for drive in smb.maps:
			if drive.name==path.left(2).to_upper():
				var link: SMB.Link = smb.sessions.get(drive.realm)
				if not link or not smb.export_for(drive): return ""
				return "\\\\"+drive.host+"\\"+drive.share+path.substr(2)
		return ""
	var root := path.get_slice("\\",0)
	return ROOTS.get(root.to_lower(),root)+path.substr(root.length())

func _remote(parts: PackedStringArray) -> Dictionary:
	var server := peer(parts[0])
	if not server: return {}
	if server==host:
		if not disk.config.directory or parts[1].to_upper() not in ["NETLOGON","SYSVOL"]: return {}
		var info := Files.local_info(host,disk[parts[1].to_lower()])
		if machine: info.level = 1
		return info
	if machine:
		var workspace := Workspace.new()
		workspace.host = host
		workspace.disk = disk
		var info := workspace.source("\\\\"+server.startup.disk.config.host+"\\"+parts[1],true)
		if info: info.level = 1
		return info
	if not smb: return {}
	var remote := smb.connect_unc(server,parts[1])
	return remote.link._mount(remote.share) if remote else {}

func resolve(raw: String,create := false) -> Dictionary:
	var path := normalize(raw)
	var remote := path.begins_with("\\\\")
	var parts := AD.parts(path) if remote else path.split("\\")
	if not parts or parts.size()>12: return {}
	for name in parts:
		if not Files.valid_name(name): return {}
	var info := {}
	if remote:
		info = _remote(parts)
	elif machine:
		if parts[0].to_lower()!="wspólne": return {}
		info = {"disk":disk,"media":disk,"chain":[disk.shared],"parent":{},
			"account":{"identity":disk.realm+"-system","login":"SYSTEM","admin":true,"access":2}}
	else:
		var root := Files.named(disk.root,parts[0])
		if not root: return {}
		info = Files.local_info(host,root)
	if not Files.readable(info): return {}
	for i in range(2 if remote else 1,parts.size()):
		var folder: Dictionary = info.chain.back()
		if folder.kind!="folder": return {}
		var next := Files.named(folder,parts[i])
		if not next and create:
			next = Files.folder(parts[i])
			if store_item(info,next,false): return {}
		if not next: return {}
		info = Rights.child(info,next)
		if not Files.readable(info): return {}
	return info

func store_item(info: Dictionary,item: Dictionary,force: bool) -> String:
	if not info or info.chain.back().kind!="folder": return "Brak folderu docelowego lub dostępu."
	if not Files.valid_name(item.name) or Files.reserved(info,item.name): return "Nieprawidłowa nazwa."
	if not Files.writable(info): return "Brak prawa zapisu."
	var folder: Dictionary = info.chain.back()
	var old := Files.named(folder,item.name)
	if old:
		if old.kind=="folder" or not force: return "Element istnieje. Użyj /Y lub -Force."
		if not Files.writable(Rights.child(info,old)): return "Brak prawa zapisu."
	var media: Dictionary = info.media
	if media.has("gb") and Files.available_bytes(media)+Files.byte_size(old)<Files.byte_size(item):
		return "Brak miejsca."
	if info.chain.size()>=Files.MAX_DEPTH or (not old and Files._count(info.chain[0])>=Files.MAX_ENTRIES):
		return "Przekroczono limit folderów lub plików."
	Rights.owner(item,Rights.account(info),true)
	item.erase("cell")
	item.erase("generated")
	if old:
		for key in ["acl","owner","owner_name","mode","file_group","cell"]:
			if old.has(key): item[key] = old[key]
		old.clear()
		old.merge(item)
	else:
		folder.items.append(item)
	return ""

func write(raw: String,body: String,append: bool) -> String:
	var path := normalize(raw)
	var split := path.rfind("\\")
	if split<=0 or path.get_extension().to_lower() not in ["txt","log","csv"]: return "Wybierz ścieżkę do TXT, LOG lub CSV."
	var parent := resolve(path.left(split),true)
	if not parent: return "Brak dostępu do folderu."
	var item := Files.text_file(path.substr(split+1))
	var old := Files.named(parent.chain.back(),item.name)
	if old and old.kind!="text": return "To nie jest plik tekstowy."
	if old and append and not Files.readable(Rights.child(parent,old)): return "Brak odczytu."
	item.text = (old.get("text","") if append else "")+body+"\n"
	if item.text.length()>65536: return "Przekroczono limit pliku."
	return store_item(parent,item,true)

func copy(source: String,dest: String,force: bool) -> String:
	var src := resolve(source)
	if not src or src.chain.back().kind=="folder": return "Brak pliku źródłowego lub odczytu."
	var path := normalize(dest)
	var parent := resolve(path)
	var file: Dictionary = src.chain.back()
	var label: String = file.name
	if not parent or parent.chain.back().kind!="folder":
		var split := path.rfind("\\")
		if split<=0 or dest.ends_with("\\"): return "Nie znaleziono folderu docelowego."
		label = path.substr(split+1)
		parent = resolve(path.left(split))
	if not parent: return "Brak folderu docelowego lub dostępu."
	if is_same(Files.named(parent.chain.back(),label),file): return "To ten sam plik."
	var item := file.duplicate(true)
	item.name = label
	return store_item(parent,item,force)
