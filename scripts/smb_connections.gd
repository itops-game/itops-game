extends RefCounted
## One credential context per remote installation, scoped to this desktop.
const Link := preload("res://scripts/network_shares.gd")
var client: Node
var current: Link
var sessions := {}
var paused := {}
var maps: Array
var boot: Dictionary:
	get:
		return current.boot
var login: String:
	get:
		return current.login
var peer: Node:
	get:
		return current.peer
var reason: String:
	get:
		return current.reason

func _init(machine: Node) -> void:
	client = machine
	current = Link.new(client)
	var user := Link.Accounts.current(client.startup.disk)
	if not user.has("maps"):
		user.maps = []
	maps = user.maps
	maps.assign(maps.filter(func(d):return not d.get("temporary",false)))
	refresh()

func endpoint_error(machine: Node) -> String:
	return current.endpoint_error(machine)

func valid() -> bool:
	return current.valid()

func focus(machine: Node) -> bool:
	if not is_instance_valid(machine) or machine.startup.get("mode")!="system":
		return false
	var link: Link = sessions.get(machine.startup.disk.realm)
	if link and link.valid() and link.peer==machine:
		current = link
		return true
	return false

func authenticate(machine: Node,name: String,password: String) -> String:
	var link := Link.new(client)
	var error := link.authenticate(machine,name,password)
	if error=="":
		current = link
		sessions[boot.disk.realm] = link
		paused.erase(boot.disk.realm)
		for drive in maps:
			if not drive.has("managed") and not drive.get("temporary",false) and drive.realm==boot.disk.realm and drive.account==current.identity:
				_remember(drive)
	return error

func end_session() -> void:
	if boot:
		paused[boot.disk.realm] = true
		sessions.erase(boot.disk.realm)
	current.end_session()

func accessible() -> Array:
	return current.accessible()

func enter(share: Dictionary) -> bool:
	return current.enter(share)

func locate(item: Dictionary) -> Dictionary:
	for link in sessions.values():
		var info: Dictionary = link.locate(item)
		if info:
			return info
	return {}

func _remember(drive: Dictionary,link: Link = current) -> void:
	# The remote account revokes all persistent logins on password change.
	var user: Dictionary = link.boot.disk.users[link.login]
	if not user.has("tickets"):
		user.tickets = {}
	if not user.tickets.has(drive.get("ticket","")):
		drive.ticket = Crypto.new().generate_random_bytes(16).hex_encode()
		user.tickets[drive.ticket] = true

func _restore(drive: Dictionary,devices: Array) -> void:
	for device in devices:
		if not device.has("id") or not is_instance_id_valid(device.id):
			continue
		var machine: Node = instance_from_id(device.id)
		if machine.startup.disk.realm!=drive.realm or endpoint_error(machine)!="":
			continue
		var user: Dictionary = machine.startup.disk.users.get(drive.login,{})
		if not Link.Domain.valid_session(machine,user) or user.get("identity")!=drive.account or not user.get("tickets",{}).has(drive.ticket):
			return
		var link := Link.new(client)
		link.start(machine,user)
		sessions[drive.realm] = link
		return

func _policy_maps() -> void:
	var disk: Dictionary = client.startup.disk
	var user := Link.Accounts.current(disk)
	if not user.has("domain_id"):
		return
	for drive in maps.duplicate():
		if drive.has("managed") and disk.config.get(drive.managed)!=drive.unc:
			maps.erase(drive)
	for key in disk.get("gpo_sources",{}):
		if not key.begins_with("drive_"):
			continue
		var letter: String = key.substr(6)+":"
		if maps.any(func(d):return d.name==letter):
			continue
		var last := 67
		for slot in Link.Files.slots(client):
			var volume: Dictionary = client.medium(slot)
			last += int(not is_same(volume,disk))+volume.get("volumes",[]).size()
		if letter.unicode_at(0)<=last:
			continue
		var unc: String = disk.config[key]
		var parts := unc.trim_prefix("\\\\").split("\\")
		if parts.size()!=2: continue
		maps.append({"kind":"network","name":letter,"realm":"","share":parts[1],"login":user.login,"account":user.identity,"host":parts[0],"online":false,"managed":key,"unc":unc,"target":parts[0]})

func _connect_policy(drive: Dictionary) -> void:
	if sessions.has(drive.realm) or paused.has(drive.realm):
		return
	var machine := Link.Domain.Server.resolve(client,drive.target)
	if not machine or endpoint_error(machine):
		return
	drive.realm = machine.startup.disk.realm
	if sessions.has(drive.realm) or paused.has(drive.realm):
		return
	var user := Link.Domain.share_account(client,machine)
	if not user or user.identity!=drive.account:
		return
	var link := Link.new(client)
	link.start(machine,user)
	sessions[drive.realm] = link

func refresh() -> void:
	_policy_maps()
	for realm in sessions.keys():
		if not sessions[realm].valid():
			sessions.erase(realm)
	var devices := []
	var scanned := false
	for drive in maps:
		if drive.has("managed"):
			_connect_policy(drive)
		elif not drive.get("temporary",false) and not sessions.has(drive.realm) and not paused.has(drive.realm):
			if not scanned:
				devices = Link.Discovery.scan(client,false)
				scanned = true
			_restore(drive,devices)
		drive.online = not export_for(drive).is_empty()

func export_for(drive: Dictionary) -> Dictionary:
	var link: Link = sessions.get(drive.realm)
	if link and link.identity==drive.account and link.valid():
		drive.host = link.boot.disk.config.host
		for entry in link.accessible():
			if entry.name.to_lower()==drive.share.to_lower():
				return entry.share
	return {}

func mapped() -> Dictionary:
	if valid() and current.active:
		for drive in maps:
			if drive.realm==boot.disk.realm and drive.share==current.active.name:
				return drive
	return {}

# Reuse a signed-in SMB account or request domain SSO. Preserve the active
# Explorer location while a script visits another share.
func connect_unc(machine: Node,share_name: String) -> Dictionary:
	if endpoint_error(machine): return {}
	var realm: String = machine.startup.disk.realm
	var link: Link = sessions.get(realm)
	if not link or not link.valid():
		var user := Link.Domain.share_account(client,machine)
		if not user: return {}
		link = Link.new(client)
		link.start(machine,user)
		sessions[realm] = link
		paused.erase(realm)
	for entry in link.accessible():
		if entry.name.to_lower()==share_name.to_lower():
			return {"link":link,"share":entry.share}
	return {}

func map_letter(letter: String,machine: Node,label: String,persistent: bool) -> String:
	var last := 67
	for slot in Link.Files.slots(client):
		var volume: Dictionary = client.medium(slot)
		last += int(not is_same(volume,client.startup.disk))+volume.get("volumes",[]).size()
	if letter.length()!=2 or letter[1]!=":" or letter.unicode_at(0)<=last or letter.unicode_at(0)>90:
		return "Niedostępna litera dysku."
	var remote := connect_unc(machine,label)
	if not remote: return "Brak dostępu do udziału SMB."
	var link: Link = remote.link
	var realm: String = link.boot.disk.realm
	for existing in maps:
		if existing.name!=letter: continue
		if existing.realm!=realm or existing.share.to_lower()!=label.to_lower() or existing.account!=link.identity:
			return "Litera dysku jest zajęta."
		existing.online = true
		if persistent and existing.erase("temporary"): _remember(existing,link)
		return ""
	var drive := {"kind":"network","name":letter,"realm":realm,"share":remote.share.name,
		"login":link.login,"account":link.identity,"host":link.boot.disk.config.host,"online":true}
	if persistent: _remember(drive,link)
	else: drive.temporary = true
	maps.append(drive)
	return ""

func mount() -> String:
	if not valid() or not current.active or not current._mount(current.active):
		return "Udział niedostępny."
	if mapped():
		return "Udział już podłączony."
	var unix := Link.Accounts.is_unix(client.startup.disk)
	var local_count := 0
	if not unix:
		for slot in Link.Files.slots(client):
			var volume: Dictionary = client.medium(slot)
			if not is_same(volume,client.startup.disk):
				local_count += 1
			local_count += volume.get("volumes",[]).size()
	for i in 14:
		if not unix and 90-i<68+local_count:
			break
		var path := "/mnt/net%d" % (i+1) if unix else String.chr(90-i)+":"
		if maps.any(func(d): return d.name==path):
			continue
		var drive := {"kind":"network","name":path,"realm":boot.disk.realm,
			"share":current.active.name,"login":login,"account":current.identity,
			"host":boot.disk.config.host,"online":true}
		_remember(drive)
		maps.append(drive)
		return "Podłączono "+path+"   •   Automatycznie po zalogowaniu"
	return "Brak wolnych miejsc na dyski sieciowe."

func unmount(drive: Dictionary) -> void:
	if drive.has("managed"):
		return
	var link: Link = sessions.get(drive.realm)
	if drive.has("ticket") and link and link.valid() and link.identity==drive.account:
		link.boot.disk.users[link.login].get("tickets",{}).erase(drive.ticket)
	maps.erase(drive)
