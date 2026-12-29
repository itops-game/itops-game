extends RefCounted
## SYSVOL is a separate tree on the system disk. NETLOGON is a share of
## its scripts directory, not another copy in each administrator's home.
const Files := preload("res://scripts/virtual_files.gd")
const EVENTS := {"logon":"Logowanie","logoff":"Wylogowanie","startup":"Uruchamianie","shutdown":"Zamykanie"}

static func branch(parent: Dictionary,label: String,protected := false) -> Dictionary:
	var child := Files.named(parent,label)
	if not child:
		child = Files.folder(label)
		parent.items.append(child)
	if protected: child.system_folder = true
	return child

static func ensure(disk: Dictionary,name: String) -> void:
	if not disk.has("sysvol"):
		if disk.config.directory and not disk.config.files and not disk.config.get("service_modes",{}).has("files"):
			disk.config.files = true
			disk.config.smb_rule = true
			disk.directory_smb = true
		var root := Files.folder("SYSVOL")
		root.system_folder = true
		root.sysvol = true
		disk.sysvol = root
		var domain := branch(root,name,true)
		branch(domain,"Policies",true)
		disk.netlogon = branch(domain,"scripts",true)
		disk.domain_shares = []
		for dir in [root,disk.netlogon]:
			var label := "SYSVOL" if is_same(dir,root) else "NETLOGON"
			disk.domain_shares.append({"name":label,"folder":dir,"system":true,"grants":{"@Uwierzytelnieni użytkownicy":1,"@Administratorzy":2}})
	disk.sysvol.items[0].name = name
	if disk.has("replica"):
		disk.replica.sysvol = disk.sysvol
		disk.replica.netlogon = disk.netlogon

static func fixed_file(parent: Dictionary,label: String,body: String) -> void:
	var file := Files.named(parent,label)
	if not file:
		file = Files.text_file(label)
		parent.items.append(file)
	file.generated = true
	file.text = body

static func manifest(dc: Dictionary) -> void:
	var policies := branch(dc.sysvol.items[0],"Policies",true)
	for gpo in dc.ad.policies:
		if not gpo.has("folder_id"):
			gpo.folder_id = "{"+Crypto.new().generate_random_bytes(16).hex_encode().to_upper()+"}"
		var dir := branch(policies,gpo.folder_id,true)
		fixed_file(dir,"GPT.INI","[General]\nDisplayName="+gpo.name+"\nEnabled="+str(gpo.enabled))
		for pair in [["User","logon","logoff"],["Machine","startup","shutdown"]]:
			var base := branch(branch(dir,pair[0],true),"Scripts",true)
			var body := ""
			for event in pair.slice(1):
				body += "["+event.capitalize()+"]\n"
				var list: Array = gpo.rules.get(event,[])
				for i in list.size():
					body += "%dCmdLine=%s\n" % [i,list[i]]
			fixed_file(base,"scripts.ini",body)

# Versions and tombstones use one key per path. Changes in separate files
# on different controllers therefore survive a temporary network split.
static func collect(objects: Dictionary,folder: Dictionary,prefix := "") -> void:
	for child in folder.items:
		if child.get("generated",false): continue
		var path: String = prefix+child.name
		if child.kind=="folder":
			if not child.has("system_folder"):
				objects["f"+path] = {"kind":"folder","name":child.name}
			collect(objects,child,path+"/")
		else:
			objects["f"+path] = child

static func write(dc: Dictionary,path: String,value: Variant) -> void:
	var parts := path.split("/")
	var dir: Dictionary = dc.sysvol.items[0]
	for i in parts.size()-1:
		var next := Files.named(dir,parts[i])
		if not next:
			if value==null: return
			next = branch(dir,parts[i])
		if next.kind!="folder": return
		dir = next
	var old := Files.named(dir,parts[-1])
	if old.has("system_folder") or old.has("generated"): return
	if value==null:
		if old: Files._remove(dir,old)
		return
	if old and old.kind==value.kind:
		if old.kind!="folder":
			old.clear()
			old.merge(value)
		return
	if old: Files._remove(dir,old)
	dir.items.append(Files.folder(value.name) if value.kind=="folder" else value)

static func script(root: Dictionary,path: String) -> Dictionary:
	var file := root
	for part in path.replace("\\","/").split("/"):
		if not Files.valid_name(part): return {}
		file = Files.named(file,part)
		if not file: return {}
	return file if file.get("kind")=="text" else {}
