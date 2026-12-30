extends RefCounted
## Only dictionaries on simulated media. No host paths or OS clipboard.
const Rights := preload("res://scripts/file_rights.gd")
const Software := Rights.Software
const Post := preload("res://scripts/post_codes.gd")
const ISO_NAMES := {"fen":"Fenora-11-Pro","luna":"Lunaris-24-LTS","fen_srv":"Fenora-Server-25","luna_srv":"Lunaris-Server-LTS"}
const IMAGES := {
	"fen":{"name":"Fenora 11 Pro","size":"5,8 GB","server":false,"unix":false},
	"luna":{"name":"Lunaris 24 LTS","size":"3,9 GB","server":false,"unix":true},
	"fen_srv":{"name":"Fenora Server 25","size":"6,3 GB","server":true,"unix":false},
	"luna_srv":{"name":"Lunaris Server LTS","size":"1,8 GB","server":true,"unix":true}
}

const MAX_DEPTH := 24
const MAX_ENTRIES := 2048

static func folder(label: String) -> Dictionary:
	return {"name":label,"kind":"folder","items":[]}

static func text_file(label: String) -> Dictionary:
	return {"name":label,"kind":"text","text":""}

static func initialize(disk: Dictionary) -> void:
	var documents := folder("Dokumenty")
	documents.items.append(text_file("Notatki.txt"))
	disk.root = folder("")
	disk.root.items = [folder("Pobrane"),documents,folder("Obrazy"),folder("Pulpit")]

static func root(media: Dictionary) -> Dictionary:
	if not media.has("root"):
		media.root = folder("")
	return media.root

static func ensure_capacity(host: Node,slot: String,media: Dictionary) -> void:
	if media.has("gb"): return
	var gb := 64 if slot.begins_with("usb") else preload("res://scripts/install_plan.gd").capacity_gb(host._slots[slot].comp)
	if gb>0: media.gb = gb

static func slots(host: Node) -> Array:
	var result := []
	for id in host._slots:
		if Post.is_disk(host,id) or (host._slots[id].comp=="flash" and host.bios_settings.get(id,true)):
			var medium: Dictionary = host._slots[id].get("medium",{})
			if not medium.has("edition") or is_same(medium,host.startup.get("disk")):
				if medium: ensure_capacity(host,id,medium)
				result.append(id)
	return result

static func named(parent: Dictionary, label: String) -> Dictionary:
	for item in parent.get("items",[]):
		if item.name.to_lower()==label.to_lower():
			return item
	return {}

static func _trace(node: Dictionary, item: Dictionary, chain: Array) -> bool:
	chain.append(node)
	if is_same(node,item):
		return true
	for child in node.get("items",[]):
		if _trace(child,item,chain):
			return true
	chain.pop_back()
	return false

static func locate(host: Node, item: Dictionary) -> Dictionary:
	var info := local_info(host,item)
	if not info and item and host.get("desktop") and host.desktop.shell:
		var client: Control = host.desktop.shell.client()
		if client:
			for kind in ["ftp","iscsi"]:
				if kind not in client.links:
					continue
				var media: Dictionary = client.volume(kind)
				var chain := []
				if _trace(media.root,item,chain) and client.alive(kind):
					var link: Dictionary = client.links[kind]
					return {"disk":link.boot.disk,"peer_id":link.host.get_instance_id(),"account":link.user,"protocol":kind,"slot":kind,"media":media,"chain":chain,"parent":chain[-2] if chain.size()>1 else {},"remote":kind.to_upper()+" / "+link.name,"boundary":1}
		return host.desktop.shell.shares.locate(item)
	return info

static func local_info(host: Node, item: Dictionary) -> Dictionary:
	var system: Dictionary = host.startup.get("disk",{})
	if item and system.has("sysvol"):
		var path_nodes := []
		if _trace(system.sysvol,item,path_nodes):
			return {"disk":system,"media":system,"slot":host.startup.slot,"chain":path_nodes,"parent":path_nodes[-2] if path_nodes.size()>1 else {}}
	if item:
		for slot in slots(host):
			var media: Dictionary = host._slots[slot].get("medium",{})
			for volume in [media]+media.get("volumes",[]):
				var chain := []
				if volume.has("root") and _trace(volume.root,item,chain):
					if chain.size()>1 and chain[1].has("redirected"):
						return host.desktop.enterprise.locate(chain) if host.get("desktop") else {}
					return {"disk":host.startup.get("disk",{}),"slot":slot,"media":volume,"chain":chain,"parent":chain[-2] if chain.size()>1 else {}}
	return {}

static func path(host: Node, item: Dictionary) -> String:
	var info := locate(host,item)
	if not info:
		return ""
	if info.has("remote"):
		var remote := PackedStringArray(["Sieć",info.remote])
		for entry in info.chain.slice(info.boundary):
			remote.append(entry.name)
		return "  /  ".join(remote)
	var parts := PackedStringArray(["SYSVOL" if info.chain[0].has("sysvol") else host.target_label(info.slot)])
	if info.media.has("partition"):
		parts.append("P%d   •   %s" % [info.media.partition,info.media.fs])
	for child in info.chain.slice(1):
		parts.append(child.name)
	return "  /  ".join(parts)

static func byte_size(item: Dictionary,skip := {}) -> int:
	if not item or is_same(item,skip):
		return 0
	match item.kind:
		"iso","payload":
			var size: String = IMAGES[item.image].size
			return roundi(size.replace(",",".").to_float()*1000000000)
		"installer": return Software.PRODUCTS[item.package].bytes
		"text": return item.text.to_utf8_buffer().size()
		"pdf","docx","xlsx": return item.data.size()
	var total := 0
	for child in item.get("items",[]):
		total += byte_size(child,skip)
	return total

# Estimates for the installed guest system and packages in the virtual catalog.
const SYSTEM_GB := {"fen":18,"fen_srv":22,"luna":10,"luna_srv":4}
static func apt_bytes(unit: String) -> int:
	return int({"lunaris-desktop":2200,"ansible":180,"smbd":85,"apache2":32,"nginx":12,"ssh":8,"ufw":3,"iptables":5}.get(unit,15))*1000000

static func size_text(amount: int) -> String:
	for unit in [["GB",1000000000],["MB",1000000],["KB",1000]]:
		if amount>=unit[1]: return String.num(float(amount)/unit[1],2).replace(".",",")+" "+unit[0]
	return str(amount)+" B"

static func available_bytes(volume: Dictionary) -> int:
	var available: int = volume.gb*1000000000
	for entry in volume.get("trash",[]): available -= byte_size(entry.file)
	if volume.has("edition"):
		available -= SYSTEM_GB.get(volume.edition,0)*1000000000
		for unit in volume.get("lunaris",{}).get("installed",[]): available -= apt_bytes(unit)
		# The shared folder can be mounted in several profiles at once.
		for package_id in volume.get("config",{}).get("packages",[]):
			available -= Software.PRODUCTS[package_id].bytes
		for user in volume.users.values():
			for item in user.home.items:
				available -= int(item.local_bytes) if item.has("redirected") else byte_size(item,volume.shared)
		if volume.has("sysvol"): available -= byte_size(volume.sysvol)
		return available-byte_size(volume.shared)
	return available-byte_size(root(volume))

static func fits(volume: Dictionary,item: Dictionary) -> bool:
	return not volume.has("gb") or available_bytes(volume)>=byte_size(item)

static func _count(item: Dictionary) -> int:
	var total := 1
	for child in item.get("items",[]):
		total += _count(child)
	return total

static func _depth(item: Dictionary) -> int:
	var value := 0
	for child in item.get("items",[]):
		value = maxi(value,_depth(child))
	return value+1

static func _remove(parent: Dictionary, item: Dictionary) -> void:
	for i in parent.items.size():
		if is_same(parent.items[i],item):
			parent.items.remove_at(i)
			return

static func desktop_folder(media: Dictionary) -> Dictionary:
	return named(media.root,"Pulpit")

static func fixed(media: Dictionary,item: Dictionary) -> bool:
	return item.has("system_folder") or item.has("generated") or (media.has("edition") and (is_same(desktop_folder(media),item) or is_same(media.shared,item)))

static func writable(info: Dictionary) -> bool:
	return Rights.permits(info,Rights.WRITE)

static func readable(info: Dictionary) -> bool:
	return Rights.permits(info,Rights.READ)

static func reserved(info: Dictionary,label: String) -> bool:
	return info.media.has("edition") and info.chain.size()==1 and label.to_lower()=="wspólne"

static func remove(host: Node, item: Dictionary) -> String:
	var info := locate(host,item)
	if not info or not info.parent or fixed(info.media,item):
		return "Nie można usunąć tego elementu."
	if not Rights.tree_allowed(info,true):
		return "Brak uprawnień do usuwania."
	_remove(info.parent,item)
	return ""

static func valid_name(label: String) -> bool:
	return not label.strip_edges().is_empty() and label.length()<=64 and label.is_valid_filename() and label not in [".",".."] and not label.ends_with(".")

static func put(host: Node, parent: Dictionary, item: Dictionary) -> String:
	var dest := locate(host,parent)
	if not dest or parent.kind!="folder":
		return "Folder jest niedostępny."
	if not writable(dest) or reserved(dest,item.name):
		return "Brak uprawnień lub nazwa zarezerwowana."
	if not valid_name(item.name):
		return "Wpisz poprawną nazwę (do 64 znaków)."
	var existing := named(parent,item.name)
	if existing and not is_same(existing,item):
		return "Taka nazwa już istnieje."
	if dest.chain.size()+1>MAX_DEPTH or _count(dest.media.root)>=MAX_ENTRIES:
		return "Osiągnięto limit elementów lub głębokości folderów."
	if not fits(dest.media,item):
		return "Brak miejsca na partycji."
	Rights.owner(item,Rights.account(dest))
	Rights.inherit_acl(parent,item)
	parent.items.append(item)
	return ""

static func rename_item(host: Node, item: Dictionary, label: String) -> String:
	var source := locate(host,item)
	if not source or not source.parent or fixed(source.media,item):
		return "Element jest niedostępny."
	if not Rights.can_remove(source) or reserved(locate(host,source.parent),label):
		return "Brak uprawnień lub nazwa zarezerwowana."
	if not valid_name(label):
		return "Wpisz poprawną nazwę (do 64 znaków)."
	var other := named(source.parent,label)
	if other and not is_same(other,item):
		return "Taka nazwa już istnieje."
	item.name = label
	return ""

static func unique(parent: Dictionary, label: String) -> String:
	var dot := label.rfind(".")
	if dot>0 and label.length()-dot>48:
		dot = -1
	var stem := label.left(dot) if dot>0 else label
	var suffix := label.substr(dot) if dot>0 else ""
	var index := 2
	var result := label
	while named(parent,result):
		var addition := " (%d)" % index
		result = stem.left(maxi(1,64-suffix.length()-addition.length()))+addition+suffix
		index += 1
	return result

static func paste_error(host: Node, parent: Dictionary, source: Dictionary, cut: bool) -> String:
	var src := locate(host,source)
	var dst := locate(host,parent)
	if not src or not src.parent or not dst or parent.kind!="folder":
		return "Źródło lub folder docelowy jest niedostępny."
	var move: bool = cut and is_same(src.media,dst.media)
	if ((not move or src.has("remote")) and not Rights.tree_allowed(src)) or (cut and not Rights.can_remove(src)):
		return "Brak dostępu do źródła lub zawartości folderu."
	if cut and not move and not Rights.tree_allowed(src,true):
		return "Brak uprawnień do usuwania na nośniku źródłowym."
	if not writable(dst) or reserved(dst,source.name):
		return "Brak uprawnień lub nazwa zarezerwowana."
	if cut and fixed(src.media,source):
		return "Nie można przenieść folderu systemowego."
	for item in dst.chain:
		if is_same(item,source):
			return "Nie można wkleić folderu do jego wnętrza."
	if cut and is_same(src.parent,parent):
		return "Element jest już w tym folderze."
	if dst.chain.size()+_depth(source)>MAX_DEPTH:
		return "Zbyt wiele poziomów folderów."
	if not (cut and is_same(src.media,dst.media)) and _count(dst.media.root)+_count(source)>MAX_ENTRIES:
		return "Osiągnięto limit elementów na nośniku."
	if not move and not fits(dst.media,source):
		return "Brak miejsca na partycji docelowej."
	return ""

static func paste(host: Node,parent: Dictionary,source: Dictionary,cut: bool) -> String:
	var error := paste_error(host,parent,source,cut)
	if error: return error
	var src := locate(host,source)
	var dst := locate(host,parent)
	var move: bool = cut and is_same(src.media,dst.media)
	var item: Dictionary = source if move else source.duplicate(true)
	if not move:
		Rights.owner(item,Rights.account(dst),true)
		Rights.inherit_acl(parent,item)
	item.name = unique(parent,source.name)
	item.erase("cell")
	if cut:
		_remove(src.parent,source)
	parent.items.append(item)
	return ""

static func download_file(id: String,format: String,unix: bool) -> Dictionary:
	if id in Software.PRODUCTS:
		var product: Dictionary = Software.PRODUCTS[id]
		if not format: format = Software.default_format(id,unix)
		if format not in product.formats: return {}
		return {"name":product.file+"."+format,"kind":"installer","package":id,"format":format}
	return {"name":ISO_NAMES[id]+"-x64.iso","kind":"iso","image":id}

static func download(disk: Dictionary, id: String,format := "",host: Node = null) -> Dictionary:
	var path_name: String = disk.config.download_folder
	var dest := named(disk.root,path_name)
	var base := {"media":disk,"disk":disk,"chain":[disk.root]}
	if not dest and writable(base) and _count(disk.root)<MAX_ENTRIES:
		dest = folder(path_name)
		Rights.owner(dest,Rights.current(disk))
		disk.root.items.append(dest)
	if dest.get("kind")!="folder" or not writable(Rights.child(base,dest)) or _count(disk.root)>=MAX_ENTRIES:
		return {}
	var file := download_file(id,format,disk.edition.begins_with("luna"))
	if not file: return {}
	file.name = unique(dest,file.name)
	if dest.has("redirected"):
		return file if host and put(host,dest,file)=="" else {}
	if not fits(disk,file):
		return {}
	Rights.owner(file,Rights.current(disk))
	Rights.inherit_acl(dest,file)
	dest.items.append(file)
	return file

static func write_usb(media: Dictionary, id: String) -> void:
	media.clear()
	var efi := folder("EFI")
	var boot := folder("BOOT")
	boot.items.append({"name":"BOOTX64.EFI","kind":"loader","image":id})
	efi.items.append(boot)
	root(media).items = [efi,{"name":"install.img","kind":"payload","image":id}]
	media.iso = id

static func bootable(media: Dictionary) -> bool:
	if not media.has("iso") or not media.has("root"):
		return false
	var loader := named(named(named(media.root,"EFI"),"BOOT"),"BOOTX64.EFI")
	var payload := named(media.root,"install.img")
	return loader.get("kind")=="loader" and payload.get("kind")=="payload" and loader.image==media.iso and payload.image==media.iso
