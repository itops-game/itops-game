extends RefCounted
## POSIX ACLs on virtual profile files. Named users follow account identities.
const Files := preload("res://scripts/virtual_files.gd")
const Rights := Files.Rights

static func flags(n: int) -> String:
	return ("r" if n&4 else "-")+("w" if n&2 else "-")+("x" if n&1 else "-")

static func bits(s: String,executable: bool) -> int:
	if s.length()==1 and s in "01234567": return int(s)
	if not s or s.length()>3: return -1
	var mask := 0
	for c in s:
		match c:
			"r": mask |= 4
			"w": mask |= 2
			"x": mask |= 1
			"X":
				if executable: mask |= 1
			"-": pass
			_: return -1
	return mask

static func base(mode: int) -> Dictionary:
	return {"owner":mode>>6&7,"group":mode>>3&7,"other":mode&7,"users":{},"groups":{}}

static func access(info: Dictionary) -> Dictionary:
	var item: Dictionary = info.chain[-1]
	var mode: int = item.get("mode",Rights.native_mode(item,info))
	var acl := base(mode)
	if item.has("posix_acl"):
		acl.merge(item.posix_acl.duplicate(true),true)
		acl.owner = mode>>6&7
		acl.mask = mode>>3&7
		acl.other = mode&7
	return acl

static func effective(prefix: String,key: String,value: int,mask: int) -> String:
	return prefix+key+flags(value)+("    #effective:"+flags(mask&value) if value!=(mask&value) else "")

static func show(acl: Dictionary,disk: Dictionary,prefix := "") -> Array:
	var result := [prefix+"user::"+flags(acl.owner)]
	var mask: int = acl.get("mask",7)
	for id in acl.users:
		var login: String = id.get_slice("-",1)
		for user in disk.users.values():
			if user.identity==id: login = user.login
		result.append(effective(prefix,"user:"+login+":",acl.users[id],mask))
	result.append(effective(prefix,"group::",acl.group,mask))
	for group in acl.groups: result.append(effective(prefix,"group:"+group+":",acl.groups[group],mask))
	if acl.has("mask"): result.append(prefix+"mask::"+flags(mask))
	result.append(prefix+"other::"+flags(acl.other))
	return result

static func describe(info: Dictionary,path: String) -> String:
	var item: Dictionary = info.chain[-1]
	var rows := ["# file: "+path,"# owner: "+item.get("owner_name","root"),"# group: "+Rights.group_of(item,info)]
	rows.append_array(show(access(info),info.disk))
	if item.has("default_acl"): rows.append_array(show(item.default_acl,info.disk,"default:"))
	return "\n".join(rows)

static func change(acl: Dictionary,disk: Dictionary,entry: String,remove: bool,executable: bool) -> String:
	var fields := entry.split(":")
	if fields.size()!=(2 if remove else 3): return "Wpis ACL • "+entry
	var kind := fields[0].left(1)
	if fields[0] not in ["u","user","g","group","o","other","m","mask"]: return "Nieznany typ ACL."
	var name := fields[1]
	var value := 0 if remove else bits(fields[2],executable)
	if value<0: return "Oczekiwano praw rwx lub cyfry 0–7."
	if not name:
		var key: String = {"u":"owner","g":"group","m":"mask","o":"other"}[kind]
		if remove: return "Nie można usunąć wpisu podstawowego."
		acl[key] = value
		if key=="mask": acl.explicit_mask = true
		return ""
	if kind=="u":
		if not disk.users.has(name): return "Nieznane konto • "+name
		name = disk.users[name].identity
	elif kind=="g":
		if not name in Rights.Groups.names(disk): return "Nieznana grupa • "+name
	else: return "Maska i other nie przyjmują nazwy."
	var entries: Dictionary = acl.users if kind=="u" else acl.groups
	if remove:
		if not entries.has(name): return "Nie znaleziono wpisu ACL."
		entries.erase(name)
	else: entries[name] = value
	return ""

static func finalize(acl: Dictionary,no_mask: bool) -> void:
	if not acl: return
	if not acl.get("explicit_mask",false) and (acl.has("mask") or acl.users or acl.groups):
		if not no_mask or not acl.has("mask"):
			acl.mask = acl.group
			for value in acl.users.values()+acl.groups.values(): acl.mask |= value
	acl.erase("explicit_mask")

static func run(editor: RefCounted,args: Array,root: bool) -> String:
	var options := args.slice(1)
	var get_only: bool = args[0]=="getfacl"
	var defaults := false
	var recursive := false
	var no_mask := false
	while options and options[0] in ["-d","--default","-R","--recursive","-n","--no-mask"]:
		match options.pop_front():
			"-d","--default": defaults = true
			"-R","--recursive": recursive = true
			_: no_mask = true
	if not options: return "Podaj ścieżkę."
	var path: String = editor.resolve(options.pop_back())
	var item: Dictionary = editor.personal(path,false)
	var info := Files.local_info(editor.host,item)
	if not info or not root and info.parent and not Rights.permits(Rights.parent(info),Rights.EXECUTE): return "Brak pliku lub dostępu do katalogu."
	if get_only:
		if options: return "getfacl ŚCIEŻKA"
		if defaults: return "\n".join(show(item.default_acl,info.disk,"default:")) if item.has("default_acl") else ""
		return describe(info,path)
	if not options: return "setfacl -m u:ola:rw- PLIK"
	var action: String = options.pop_front()
	if action not in ["-m","-x","-b","-k"] or options.size()!=(1 if action in ["-m","-x"] else 0):
		return "setfacl [-R] [-d] -m WPIS | -x WPIS | -b | -k ŚCIEŻKA"
	var todo := [info]
	var staged := []
	while todo:
		var location: Dictionary = todo.pop_back()
		var target: Dictionary = location.chain[-1]
		if not root and not Rights.is_owner(target,Rights.current(info.disk)): return "Wymagany właściciel lub sudo."
		var folder: bool = target.kind=="folder"
		if recursive and folder:
			for child in target.items: todo.append(Rights.child(location,child))
		var acl := access(location)
		var inherited: Dictionary = target.get("default_acl",{}).duplicate(true)
		if action=="-b":
			acl.users.clear()
			acl.groups.clear()
			acl.erase("mask")
			inherited = {}
		elif action=="-k": inherited = {}
		else:
			for spec in options[0].split(","):
				var as_default: bool = defaults or spec.begins_with("d:") or spec.begins_with("default:")
				if as_default and not folder:
					if recursive: continue
					return "Domyślna ACL wymaga katalogu."
				if as_default and not inherited: inherited = base((acl.owner<<6)|(acl.group<<3)|acl.other)
				var issue := change(inherited if as_default else acl,info.disk,spec.trim_prefix("default:").trim_prefix("d:"),action=="-x",folder or bool((acl.owner|acl.group|acl.other)&1))
				if issue: return issue
				if as_default: inherited.changed = true
				else: acl.changed = true
		for data in [acl,inherited]:
			if data.erase("changed"): finalize(data,no_mask)
		staged.append([target,acl,inherited])
	for row in staged:
		Rights.store_acl(row[0],row[1],row[2])
	return "Zapisano ACL • "+path
