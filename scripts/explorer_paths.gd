extends RefCounted
## Address translation is limited to the virtual volumes visible in this session.
const Files := preload("res://scripts/virtual_files.gd")
const Discovery := preload("res://scripts/network_discovery.gd")

static func volumes(view: Control) -> Dictionary:
	var disk: Dictionary = view.session.disk
	var home: String = ("/home/" if view.unix else "C:/Users/")+disk.config.admin
	var result := {home:disk.root}
	if disk.config.directory and disk.has("sysvol"):
		result["C:/Windows/SYSVOL/sysvol"] = disk.sysvol
	if view.unix and Files.named(disk.root,"Wspólne"):
		result["/srv/zespol"] = disk.shared
	var index := 0
	for slot in Files.slots(view.ui.host):
		var medium: Dictionary = view.ui.host.medium(slot)
		for volume in [medium]+medium.get("volumes",[]):
			if not is_same(volume,disk):
				var prefix: String = "/media/disk%d" % (index+1) if view.unix else String.chr(68+index)+":"
				result[prefix] = Files.root(volume)
				index += 1
	return result

static func address(view: Control) -> String:
	if view.exports_view and view.shell.shares.boot:
		return ("smb://" if view.unix else "\\\\")+view.shell.shares.boot.disk.config.host
	if view.network_view:
		return "Sieć"
	if not view.directory:
		return "Komputer" if view.unix else "Ten komputer"
	var info := Files.locate(view.ui.host,view.directory)
	if not info:
		return ""
	var prefix := ""
	var start := 1
	if info.has("remote"):
		start = info.boundary
		prefix = ("smb://" if view.unix else "//")+info.disk.config.host+"/"+info.share_name
		for drive in view.shell.shares.maps:
			if drive.realm==info.disk.realm and drive.share==info.share_name:
				prefix = drive.name
				break
	else:
		var roots := volumes(view)
		for key in roots:
			if is_same(roots[key],info.chain[0]):
				prefix = key
		if view.unix and Files.Rights.in_share(info):
			prefix = "/srv/zespol"
			start = 2
	for child in info.chain.slice(start):
		prefix += "/"+child.name
	if prefix.ends_with(":"):
		prefix += "/"
	return prefix if view.unix else prefix.replace("/","\\")

static func follow(view: Control,folder: Dictionary,tail: Array) -> void:
	for part in tail:
		if part=="" or part==".":
			continue
		var info := Files.locate(view.ui.host,folder)
		if not Files.readable(info):
			view.notice = "Brak dostępu do katalogu."
			return
		var next: Dictionary = info.parent if part==".." else Files.named(folder,part)
		if next.get("kind")!="folder" or (part!=".." and info.disk.edition.begins_with("luna") and next.name!=part):
			view.notice = "Nie znaleziono folderu lub osiągnięto granicę udziału."
			return
		folder = next
	view.browse(folder)

static func open_drive(view: Control,drive: Dictionary,tail := []) -> void:
	var smb = view.shell.shares
	smb.paused.erase(drive.realm)
	smb.refresh()
	var share: Dictionary = smb.export_for(drive)
	if share and smb.focus(smb.sessions[drive.realm].peer) and smb.enter(share):
		follow(view,share.folder,tail)
		return
	for device in Discovery.scan(view.ui.host):
		if device.has("id") and instance_from_id(device.id).startup.disk.realm==drive.realm:
			if smb.focus(instance_from_id(device.id)):
				view.show_exports()
				view.notice = "Sprawdź prawa do udziału lub rozłącz SMB i zmień konto."
			else:
				view.pending_path = [drive.share]+tail
				view.shell.sharing.connect_to(view,device)
			return
	view.notice = "Komputer jest niedostępny. Dysk pozostanie przypisany."

static func navigate(view: Control,raw: String) -> void:
	var path := raw.strip_edges().replace("\\","/")
	if path in ["Ten komputer","Komputer","/"]:
		view.browse({})
		return
	if path=="Sieć":
		view.show_network()
		return
	if path.begins_with("//") or path.begins_with("smb://"):
		var parts := Array(path.trim_prefix("smb:").split("/",false))
		if parts:
			var host_name: String = parts.pop_front()
			if parts and parts[0].to_upper() in ["SYSVOL","NETLOGON"]:
				var dc := preload("res://scripts/domain_scripts.gd").server(view.ui.host)
				if dc:
					var host_disk: Dictionary = dc.startup.disk
					var domain := preload("res://scripts/server_roles.gd").option(host_disk,"directory")
					if host_name.to_lower()==domain.to_lower(): host_name = host_disk.config.host
					if dc==view.ui.host and host_name.to_lower()==host_disk.config.host.to_lower():
						var share_name: String = parts.pop_front()
						follow(view,host_disk.sysvol if share_name.to_upper()=="SYSVOL" else host_disk.netlogon,parts)
						return
			for device in Discovery.scan(view.ui.host):
				if device.has("id") and (device.name.to_lower()==host_name.to_lower() or device.info==host_name):
					view.pending_path = parts
					view.shell.sharing.connect_to(view,device)
					return
		view.notice = "Nie znaleziono tego komputera w sieci."
		return
	var roots := volumes(view)
	roots["~" if view.unix else "C:"] = view.session.disk.root
	for drive in view.shell.shares.maps:
		roots[drive.name] = drive
	for prefix in roots:
		var head := path.left(len(prefix))
		if (head==prefix or (not view.unix and head.to_lower()==prefix.to_lower())) and (path==head or path.substr(len(prefix)).begins_with("/")):
			var tail := Array(path.substr(len(prefix)).split("/",false))
			var item: Dictionary = roots[prefix]
			if item.kind=="network":
				open_drive(view,item,tail)
			else:
				follow(view,item,tail)
			return
	if not path.begins_with("/") and view.directory:
		follow(view,view.directory,Array(path.split("/",false)))
	else:
		view.notice = "Nie znaleziono ścieżki."
