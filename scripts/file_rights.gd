extends RefCounted
## Simulated access checks. Each mounted volume uses the current host identity.
const Software := preload("res://scripts/software.gd")
const Groups := preload("res://scripts/local_groups.gd")
const READ := 4
const WRITE := 2
const EXECUTE := 1
const DELETE := 8

static func owner(item: Dictionary,user: Dictionary,copy := false) -> void:
	item.owner = user.identity
	item.owner_name = user.login
	if copy:
		item.erase("file_group")
		item.erase("acl")
		item.erase("posix_acl")
		item.erase("default_acl")
		item.erase("mode")
	for child in item.get("items",[]):
		owner(child,user,copy)

static func current(disk: Dictionary) -> Dictionary:
	return disk.users[disk.config.admin]

static func is_owner(item: Dictionary,user: Dictionary) -> bool:
	return item.get("owner","")==user.identity

static func native_mode(item: Dictionary,info: Dictionary) -> int:
	# A private directory starts at 755 and a normal file at 644. Shared
	# entries follow the simulated setgid directory's group and other bits.
	var base := 0b111101101
	if not info.media.has("edition"):
		base = 0b111111111
	elif in_share(info):
		base = 0b111111000 | [0,5,7][info.disk.others]
	return base if item.kind=="folder" else (base & 0b110110110)

static func in_share(info: Dictionary) -> bool:
	return info.media.has("shared") and info.chain.size()>1 and is_same(info.chain[1],info.media.shared)

static func group_of(item: Dictionary,info: Dictionary) -> String:
	return item.get("file_group","zespol" if in_share(info) else item.get("owner_name","root"))

static func store_acl(item: Dictionary,acl: Dictionary,defaults: Dictionary) -> void:
	item.mode = (acl.owner<<6)|(acl.get("mask",acl.group)<<3)|acl.other
	if acl.has("mask"): item.posix_acl = acl
	else: item.erase("posix_acl")
	if defaults: item.default_acl = defaults
	else: item.erase("default_acl")

static func inherit_acl(parent_item: Dictionary,item: Dictionary) -> void:
	if not parent_item.has("default_acl"): return
	var folder: bool = item.kind=="folder"
	var acl: Dictionary = parent_item.default_acl.duplicate(true)
	var limit := 7 if folder else 6
	acl.owner &= limit
	acl.other &= limit
	if acl.has("mask"): acl.mask &= limit
	else: acl.group &= limit
	store_acl(item,acl,parent_item.default_acl.duplicate(true) if folder else {})

static func posix(entry: Dictionary,info: Dictionary,user: Dictionary,mode: int,extended: bool) -> int:
	if is_owner(entry,user): return mode>>6&7
	var memberships := Groups.memberships(info.disk,user)
	var member: bool = group_of(entry,info) in memberships
	var group_bits := mode>>3&7
	if not extended: return group_bits if member else mode&7
	var acl: Dictionary = entry.posix_acl
	if user.identity in acl.users: return acl.users[user.identity]&group_bits
	var combined: int = acl.group if member else 0
	for group in memberships:
		if group in acl.groups:
			member = true
			combined |= acl.groups[group]
	return combined&group_bits if member else mode&7

static func calculate(info: Dictionary,user: Dictionary,inherit := false) -> int:
	var disk: Dictionary = info.disk
	var linux: bool = disk.edition.begins_with("luna")
	var shared := in_share(info)
	var mask := 15
	for i in info.chain.size():
		var entry: Dictionary = info.chain[i]
		var last: bool = i==info.chain.size()-1
		if linux:
			var mode := 0b111101101 if shared and i==0 else native_mode(entry,info)
			if not (last and inherit):
				mode = entry.get("mode",mode)
			mask = posix(entry,info,user,mode,entry.has("posix_acl") and not (last and inherit))
			if not last and not (mask & EXECUTE):
				return 0
		else:
			if shared and i==1:
				mask &= [0,5,15][user.access]
			if not (last and inherit):
				mask = Groups.effective(disk,user,entry.get("acl",{}),mask)
			if not last and (mask & 5)!=5:
				return 0
	return mask

static func account(info: Dictionary) -> Dictionary:
	return info.account if info.has("account") else current(info.disk)

static func permits(info: Dictionary,bits: int) -> bool:
	if not info or not info.get("disk",{}).has("users"):
		return false
	if str(info.get("slot","")).begins_with("usb"):
		var policy: Dictionary = info.disk.get("config",{})
		if (bits & (WRITE|DELETE)) and policy.get("no_usb_write",false):
			return false
		if (bits & READ) and policy.get("no_usb_read",false):
			return false
		if (bits & EXECUTE) and policy.get("no_usb_exec",false) and info.chain.back().kind!="folder":
			return false
	var user := account(info)
	if info.chain[0].has("sysvol") and (bits & (WRITE|DELETE)):
		if info.chain.back().has("generated") or not user.admin:
			return false
		if info.disk.has("replica") and not user.get("domain_admin",false):
			return false
	if info.has("account") and in_share(info):
		if info.disk.edition.begins_with("luna"):
			if not user.team and info.disk.others==0 and not info.disk.shared.has("posix_acl"):
				return false
		elif user.access==0:
			return false
	var mask := calculate(info,user)
	if info.get("level",2)==1:
		mask &= READ|EXECUTE
	if info.chain.back().kind=="folder" and bits in [READ,WRITE]:
		bits |= EXECUTE
	return (mask & bits)==bits

static func child(info: Dictionary,item: Dictionary) -> Dictionary:
	return info.merged({"chain":info.chain+[item],"parent":info.chain.back()},true)

static func parent(info: Dictionary) -> Dictionary:
	if info.chain.size()<=info.get("boundary",1):
		return {}
	return info.merged({"chain":info.chain.slice(0,-1)},true)

static func can_remove(info: Dictionary) -> bool:
	if info.chain.size()<2 or not permits(parent(info),WRITE):
		return false
	# POSIX unlink checks the parent directory, even for read-only files.
	return info.disk.edition.begins_with("luna") or permits(info,DELETE)

static func tree_allowed(info: Dictionary,remove := false) -> bool:
	if not info:
		return false
	if remove:
		if not can_remove(info):
			return false
	elif not permits(info,READ):
		return false
	for entry in info.chain.back().get("items",[]):
		if not tree_allowed(child(info,entry),remove):
			return false
	return true

static func package_error(info: Dictionary) -> String:
	if not permits(info,READ):
		return "Brak dostępu do pliku instalatora."
	var file: Dictionary = info.chain.back()
	var format: String = file.get("format","")
	if file.get("kind")!="installer" or file.get("package") not in Software.PRODUCTS or format not in Software.PRODUCTS[file.package].formats or file.name.get_extension().to_lower()!=format:
		return "Nieprawidłowy format lub rozszerzenie pliku."
	var linux: bool = info.disk.edition.begins_with("luna")
	if linux and format=="exe":
		return "Lunaris nie obsługuje EXE. Pobierz pakiet DEB lub RUN."
	if not linux and format!="exe":
		return "Fenora wymaga programu EXE. Pobierz wersję dla Fenory."
	if format!="deb" and not permits(info,EXECUTE):
		return "Brak prawa wykonania. Wybierz Uprawnienia i zezwól na uruchamianie."
	return ""
