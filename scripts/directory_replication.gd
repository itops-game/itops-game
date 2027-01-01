extends RefCounted
## Each controller owns a detached copy. Only directory attributes travel.
const Roles := preload("res://scripts/server_roles.gd")
const Storage := Roles.Storage
const Accounts := Roles.Media.Accounts
const ATTRS := ["login","display_name","identity","admin","groups","ou","roaming","disabled","manual_lock","digest","salt","previous","failed_logins","last_failure","locked_until"]
const SECURITY := ["password_min","password_history","complex","lock_limit","lock_minutes","lock_reset"]

static func directory(disk: Dictionary) -> Dictionary:
	if disk.config.get("directory",false):
		Storage.ensure(disk,Roles.option(disk,"directory").to_lower())
	if disk.has("replica"):
		disk.replica.config.host = disk.config.host
		disk.replica.config.admin = Accounts.current(disk).get("account","")
		disk.replica.config.directory = disk.config.directory
	return disk.get("replica",disk)

static func domain_id(dc: Dictionary) -> String:
	return dc.get("forest",dc.realm)

static func prepare(dc: Dictionary) -> void:
	if not dc.has("ad"):
		dc.ad = {"ous":{"":""},"computers":{},"policies":[],"group_ou":{}}
	if not dc.has("custom_groups"):
		dc.custom_groups = []
	if not dc.has("partners"):
		dc.partners = {}
		dc.versions = {}
		dc.snapshots = {}
		dc.last_contact = {}
	dc.partners[dc.realm] = dc.config.host

static func reachable(host: Node,peer: Node) -> bool:
	return Roles.available(host,peer,"directory") and peer.startup.disk.config.dns_service and Roles.Net.allowed(host,peer,"UDP",53) and Roles.FW.service(peer,"dns_service",Roles.Net.address(host)) and Roles.FW.permits(host,true,6,"UDP",53,Roles.Net.address(peer),false)

static func partners(host: Node) -> Array:
	var result := []
	var local: Dictionary = host.startup.disk
	if not local.config.directory or not local.config.dns_service:
		return result
	var dc := directory(local)
	prepare(dc)
	for peer in Roles.peers(host):
		if not peer.startup.disk.config.directory:
			continue
		var other := directory(peer.startup.disk)
		if other.realm in dc.partners and domain_id(other)==domain_id(dc) and Roles.option(other,"directory").to_lower()==Roles.option(dc,"directory").to_lower() and reachable(host,peer) and reachable(peer,host):
			result.append(peer)
	return result

static func extract(data: Dictionary,keys: Array) -> Dictionary:
	var out := {}
	for key in keys:
		if data.has(key):
			out[key] = data[key]
	return out

static func capture(dc: Dictionary) -> void:
	prepare(dc)
	var objects := {}
	if dc.has("sysvol"):
		Storage.manifest(dc)
		Storage.collect(objects,dc.sysvol.items[0])
	for user in dc.users.values():
		if not user.has("domain_id"):
			objects["u"+user.login] = extract(user,ATTRS)
	for group in dc.custom_groups:
		objects["g"+group] = dc.ad.group_ou.get(group,"")
	for key in dc.ad.ous:
		objects["o"+key] = dc.ad.ous[key]
	for key in dc.ad.computers:
		objects["c"+key] = dc.ad.computers[key]
	for policy in dc.ad.policies:
		if not policy.has("order"):
			policy.order = Time.get_ticks_usec()
		objects["p"+policy.name] = policy
	for id in dc.partners:
		objects["d"+id] = dc.partners[id]
	if not dc.has("forest"):
		objects["s"] = extract(dc.config,SECURITY)
	else:
		objects["s"] = dc.snapshots.get("s",{})
	# Keep tombstones so a disconnected server cannot resurrect removed objects.
	for key in dc.versions:
		if not objects.has(key):
			objects[key] = null
	for key in objects:
		if not dc.versions.has(key) or objects[key]!=dc.snapshots.get(key):
			dc.versions[key] = maxi(Time.get_ticks_usec(),dc.versions.get(key,0)+1)
	dc.snapshots = objects.duplicate(true)

static func drop_user(dc: Dictionary,login: String) -> void:
	var user: Dictionary = dc.users.get(login,{})
	if not user or user.has("domain_id"): return
	for share in dc.get("shares",[]): share.grants.erase(user.identity)
	# A deletion may reach a previously offline primary while it still
	# has this desktop open. Retain its disabled profile until sign-out.
	if not dc.has("forest") and dc.config.admin==login:
		var archived := login+" #"+str(user.uid)
		user.merge({"login":archived,"disabled":true,"admin":false,"retired":true,"domain_id":"retired"},true)
		dc.users[archived] = user
		dc.config.admin = archived
	dc.users.erase(login)

static func clear_group_acl(item: Dictionary,principal: String) -> void:
	if item.has("acl"): item.acl.erase(principal)
	for child in item.get("items",[]): clear_group_acl(child,principal)

static func drop_group(dc: Dictionary,name: String) -> void:
	dc.custom_groups.erase(name)
	dc.ad.group_ou.erase(name)
	var principal := "@"+name
	for user in dc.users.values():
		user.groups.erase(name)
		clear_group_acl(user.home,principal)
	for share in dc.get("shares",[]): share.grants.erase(principal)
	if dc.has("shared"): clear_group_acl(dc.shared,principal)
	# An empty filter would apply the policy to everyone. Leave an
	# unresolvable target until an administrator selects another one.
	for policy in dc.ad.policies:
		if policy.filter==principal: policy.filter = "deleted:"+principal

static func write(dc: Dictionary,key: String,value: Variant) -> void:
	var id := key.substr(1)
	match key[0]:
		"f": Storage.write(dc,id,value)
		"u":
			if value==null:
				drop_user(dc,id)
				return
			var user: Dictionary = dc.users.get(id,{})
			if user.get("identity")!=value.identity:
				var profile := {}
				Roles.Files.initialize(profile)
				user = {"identity":value.identity,"uid":dc.next_uid,"home":profile.root,"prefs":dc.defaults.duplicate(true),"access":1,"team":false}
				dc.next_uid += 1
				dc.users[id] = user
				user.login = value.login
				Roles.Files.Rights.owner(user.home,user)
			if user.get("salt")!=value.get("salt") or value.get("disabled",false) or value.get("manual_lock",false):
				user.tickets = {}
			for attr in ATTRS:
				user.erase(attr)
			user.merge(value,true)
		"o":
			if value==null: dc.ad.ous.erase(id)
			else: dc.ad.ous[id] = value
		"g":
			if value==null:
				drop_group(dc,id)
			else:
				if id not in dc.custom_groups: dc.custom_groups.append(id)
				dc.ad.group_ou[id] = value
		"c":
			if value==null: dc.ad.computers.erase(id)
			else: dc.ad.computers[id] = value
		"p":
			var index: int = dc.ad.policies.find_custom(func(p):return p.name==id)
			if index<0:
				if value!=null: dc.ad.policies.append(value)
			elif value==null:
				dc.ad.policies.remove_at(index)
			else:
				dc.ad.policies[index].merge(value,true)
			dc.ad.policies.sort_custom(func(a,b):return a.order<b.order if a.order!=b.order else a.name<b.name)
		"d": dc.partners[id] = value
		"s": dc.config.merge(value,true)

static func receive(dst: Dictionary,src: Dictionary) -> int:
	var changes := 0
	for key in src.versions:
		if src.versions[key]<=dst.versions.get(key,-1):
			continue
		var value: Variant = src.snapshots[key]
		write(dst,key,value.duplicate(true) if value is Dictionary else value)
		dst.versions[key] = src.versions[key]
		dst.snapshots[key] = value.duplicate(true) if value is Dictionary else value
		changes += 1
	if changes and dst.has("sysvol"): Storage.manifest(dst)
	dst.last_contact[src.realm] = Time.get_time_string_from_system()
	return changes

static func sync(host: Node) -> int:
	var disk: Dictionary = host.startup.disk
	if not disk.config.directory:
		return 0
	var dc := directory(disk)
	capture(dc)
	if dc.partners.size()<2:
		return 0
	var online := partners(host)
	var count := 0
	for peer in online:
		var other := directory(peer.startup.disk)
		capture(other)
		count += receive(dc,other)
	for peer in online:
		count += receive(directory(peer.startup.disk),dc)
	if count:
		Roles.Media.log_event(disk,"AD DS • Zreplikowano obiekty • "+str(count))
	return online.size()

static func promote(host: Node,target: String,login: String,secret: String) -> String:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	if disk.has("replica") or cfg.directory or disk.has("ad") or "directory" in Roles.roles(disk):
		return "Ten serwer ma już katalog AD DS."
	var peer := Roles.resolve(host,target)
	if not peer or not reachable(host,peer):
		return "Sprawdź nazwę kontrolera, AD DS, DNS i zaporę."
	sync(peer)
	var src := directory(peer.startup.disk)
	var name := Roles.option(src,"directory").to_lower()
	if cfg.get("domain_id",domain_id(src))!=domain_id(src):
		return "Serwer należy do innej domeny."
	if src.partners.values().any(func(n):return n.to_lower()==cfg.host.to_lower()):
		return "Kontroler o tej nazwie już istnieje."
	var user := {}
	for entry in src.users.values():
		var account: String = entry.login.to_lower()
		if login.strip_edges().to_lower() in [account,name.get_slice(".",0)+"\\"+account,account+"@"+name]:
			user = entry
	if not user or not user.admin or user.has("domain_id") or Accounts.login_error(src,user,secret):
		return "Wymagane konto administratora domeny."
	if not cfg.dns_service:
		var issue := Roles.configure(host,"dns_service",Roles.option(disk,"dns_service"),"install")
		if issue: return issue
	var error := Roles.configure(host,"directory",name,"install",true)
	if error: return error
	cfg.domain_id = domain_id(src)
	cfg.domain = name
	# Local accounts and their files remain independent even for equal logins.
	var dc := {"realm":disk.realm,"forest":cfg.domain_id,"users":{},"next_uid":1000,"defaults":disk.defaults,"edition":disk.edition,"role_options":disk.role_options,"config":cfg.duplicate(true),"journal":disk.journal,"events":disk.events}
	disk.replica = dc
	Storage.ensure(disk,name)
	prepare(dc)
	src.partners[disk.realm] = cfg.host
	capture(src)
	receive(dc,src)
	sync(peer)
	Roles.Media.log_event(disk,"AD DS • Dodano kontroler do "+name)
	return ""
