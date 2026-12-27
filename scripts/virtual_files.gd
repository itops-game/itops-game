extends RefCounted
## Only dictionaries on simulated media. No host paths or OS clipboard.
const Rights := preload("res://scripts/file_rights.gd")
const Post := preload("res://scripts/post_codes.gd")
const ISO_NAMES := {"fen":"Fenora-11-Pro","luna":"Lunaris-24-LTS","fen_srv":"Fenora-Server-25","luna_srv":"Lunaris-Server-LTS"}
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

static func slots(host: Node) -> Array:
	var result := []
	for id in host._slots:
		if Post.is_disk(host,id) or host._slots[id].comp=="flash":
			var medium: Dictionary = host._slots[id].get("medium",{})
			if not medium.has("edition") or is_same(medium,host.startup.get("disk")):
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
	if item:
		for slot in slots(host):
			var media: Dictionary = host._slots[slot].get("medium",{})
			var chain := []
			if media.has("root") and _trace(media.root,item,chain):
				return {"disk":host.startup.get("disk",{}),"slot":slot,"media":media,"chain":chain,"parent":chain[-2] if chain.size()>1 else {}}
	return {}

static func path(host: Node, item: Dictionary) -> String:
	var info := locate(host,item)
	if not info:
		return ""
	var parts := PackedStringArray([host.target_label(info.slot)])
	for child in info.chain.slice(1):
		parts.append(child.name)
	return "  /  ".join(parts)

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
	return media.has("edition") and (is_same(desktop_folder(media),item) or is_same(media.shared,item))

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
	Rights.owner(item,Rights.current(dest.disk))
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

static func paste(host: Node, parent: Dictionary, source: Dictionary, cut: bool) -> String:
	var src := locate(host,source)
	var dst := locate(host,parent)
	if not src or not src.parent or not dst or parent.kind!="folder":
		return "Źródło lub folder docelowy jest niedostępny."
	var move: bool = cut and is_same(src.media,dst.media)
	if (not move and not Rights.tree_allowed(src)) or (cut and not Rights.can_remove(src)):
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
	var item: Dictionary = source if move else source.duplicate(true)
	if not move:
		Rights.owner(item,Rights.current(dst.disk),true)
	item.name = unique(parent,source.name)
	item.erase("cell")
	if cut:
		_remove(src.parent,source)
	parent.items.append(item)
	return ""

static func download(disk: Dictionary, id: String,format := "") -> Dictionary:
	var path_name: String = disk.config.download_folder
	var dest := named(disk.root,path_name)
	var base := {"media":disk,"disk":disk,"chain":[disk.root]}
	if not dest and writable(base) and _count(disk.root)<MAX_ENTRIES:
		dest = folder(path_name)
		Rights.owner(dest,Rights.current(disk))
		disk.root.items.append(dest)
	if dest.get("kind")!="folder" or not writable(Rights.child(base,dest)) or _count(disk.root)>=MAX_ENTRIES:
		return {}
	var file: Dictionary
	if id=="puls":
		if format=="":
			format = "deb" if disk.edition.begins_with("luna") else "exe"
		if format not in ["exe","deb","run"]:
			return {}
		file = {"name":unique(dest,"Puls-USB-2.0."+format),"kind":"installer","package":"puls","format":format}
	else:
		file = {"name":unique(dest,ISO_NAMES[id]+"-x64.iso"),"kind":"iso","image":id}
	Rights.owner(file,Rights.current(disk))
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
