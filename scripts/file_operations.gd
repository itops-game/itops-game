extends RefCounted
## Guest volumes keep their own recycle records. An unplugged volume is never
## replaced with another one just because the slot or drive name matches.
const Files := preload("res://scripts/virtual_files.gd")

static func bin(host: Node) -> Array:
	var result := []
	var owner: String = Files.Rights.current(host.startup.disk).identity
	for slot in Files.slots(host):
		var media: Dictionary = host.medium(slot)
		for volume in [media]+media.get("volumes",[]):
			for entry in volume.get("trash",[]):
				if entry.user==owner:
					result.append({"entry":entry,"volume":volume,"slot":slot})
	return result

static func discard(host: Node,items: Array) -> String:
	var pending := []
	for item in items:
		var info := Files.locate(host,item)
		if not info or not info.parent or Files.fixed(info.media,item): return "Nie można usunąć tego elementu."
		if not Files.Rights.tree_allowed(info,true): return "Brak uprawnień do usuwania."
		pending.append(info)
	for info in pending:
		var file: Dictionary = info.chain[-1]
		if not info.has("remote") and not info.chain[0].has("sysvol"):
			if not info.media.has("trash"): info.media.trash = []
			var path := []
			for part in info.chain.slice(1,-1): path.append(part.name)
			info.media.trash.append({"file":file,"user":Files.Rights.current(info.disk).identity,"path":path})
		Files._remove(info.parent,file)
	return ""

static func change_bin(host: Node,items: Array,restore: bool) -> String:
	var records := bin(host)
	var pending := []
	var counts := {}
	for item in items:
		var index := records.find_custom(func(r):return is_same(r.entry.file,item))
		if index<0: return "Element lub dysk jest niedostępny."
		var record: Dictionary = records[index]
		if restore:
			var dest := Files.root(record.volume)
			for name in record.entry.path:
				dest = Files.named(dest,name)
				if dest.get("kind")!="folder": return "Brakuje folderu źródłowego. Przywróć lub utwórz go najpierw."
			var info := Files.local_info(host,dest)
			if not Files.writable(info) or not is_same(info.media,record.volume) or Files.reserved(info,item.name):
				return "Nie można zapisać w pierwotnej lokalizacji."
			var key: String = record.slot+"/"+str(record.volume.get("partition",0))
			if not counts.has(key): counts[key] = Files._count(record.volume.root)
			counts[key] += Files._count(item)
			if counts[key]>Files.MAX_ENTRIES: return "Za dużo elementów na nośniku."
			if info.chain.size()+Files._depth(item)>Files.MAX_DEPTH: return "Zbyt wiele poziomów folderów."
			record.dest = dest
		pending.append(record)
	for record in pending:
		var list: Array = record.volume.trash
		list.remove_at(list.find_custom(func(e):return is_same(e,record.entry)))
		if restore:
			var item: Dictionary = record.entry.file
			item.name = Files.unique(record.dest,item.name)
			record.dest.items.append(item)
	return ""

static func prepare(host: Node,dest: Dictionary,sources: Array,cut: bool) -> Dictionary:
	var target := Files.locate(host,dest)
	if not target or not sources: return {"error":"Brak źródła lub folderu docelowego."}
	var bytes := 0
	var count := 0
	var rate := 900000000
	var sizes := []
	var origins := []
	for file in sources:
		var issue := Files.paste_error(host,dest,file,cut)
		if issue: return {"error":issue}
		var src := Files.locate(host,file)
		origins.append(src.parent)
		var length := Files.byte_size(file)
		sizes.append(length)
		if cut and is_same(src.media,target.media): continue
		bytes += length
		count += Files._count(file)
		if src.has("remote") or target.has("remote"): rate = mini(rate,180000000)
		elif src.slot.begins_with("usb") or target.slot.begins_with("usb"): rate = mini(rate,250000000)
	if target.media.has("gb") and bytes>Files.available_bytes(target.media): return {"error":"Brak miejsca na partycji docelowej. Potrzeba "+Files.size_text(bytes)+"."}
	if Files._count(target.media.root)+count>Files.MAX_ENTRIES: return {"error":"Za dużo elementów na nośniku."}
	var duration := 0.0 if bytes<8000000 else 0.65+float(bytes)/rate
	return {"files":sources.duplicate(),"dest":dest,"cut":cut,"bytes":bytes,"rate":rate,"duration":duration,"elapsed":0.0,"sizes":sizes,"origins":origins}

static func finish(host: Node,job: Dictionary) -> String:
	var now := prepare(host,job.dest,job.files,job.cut)
	if now.has("error"): return now.error
	for i in job.files.size():
		if not is_same(now.origins[i],job.origins[i]) or now.sizes[i]!=job.sizes[i]: return "Zmieniono źródło. Ponów kopiowanie."
	for file in job.files:
		var issue := Files.paste(host,job.dest,file,job.cut)
		if issue: return issue
	return ""
