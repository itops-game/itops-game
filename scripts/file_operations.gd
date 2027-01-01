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

# Guest sequential read/write rates in decimal MB/s.
const Traffic := preload("res://scripts/wifi_traffic.gd")
const Net := preload("res://scripts/network_discovery.gd")
const Hardware := Net.Hardware
const DRIVES := {"HDD":[170,140],"SSD":[550,480],"NVMe":[3000,2200],"USB":[320,250]}

static func endpoint(host: Node,info: Dictionary) -> Dictionary:
	var machine := host
	var slot: String = info.slot
	var link := {}
	if info.has("remote"):
		var id: int = info.get("peer_id",0)
		if not is_instance_id_valid(id): return {}
		machine = instance_from_id(id)
		link = Net.path_to(host,machine)
		var port: int = {"ftp":21,"iscsi":3260}.get(info.get("protocol",""),445)
		if not link or not Net.Rules.allows(link,"TCP",port): return {}
		# The simulated FTP site and iSCSI file are backed by the server's boot drive.
		if info.get("protocol","") in ["ftp","iscsi"]: slot = machine.startup.slot
	if slot not in machine._slots: return {}
	var kind := Hardware.kind(machine._slots[slot].comp)
	var name: String = {"hdd":"HDD","sata":"SSD","ssd":"SSD","nvme":"NVMe","usb":"USB"}.get(kind,"")
	if not name: return {}
	return {"name":name,"id":machine.get_instance_id(),"slot":slot,"link":link}

static func link_rate(link: Dictionary) -> float:
	# Mb/s to MB/s with a simulated allowance for framing and protocol overhead.
	return link.mbps/8.0*(0.6 if link.wireless else 0.94)

static func download_speed(host: Node,dest: Dictionary,file: Dictionary) -> Dictionary:
	var info := Files.locate(host,dest if dest else host.startup.disk.root)
	if not info or not Files.writable(info): return {"error":"Utracono dostęp do folderu docelowego."}
	if not Files.fits(info.media,file): return {"error":"Brak miejsca na wybranym dysku."}
	var target := endpoint(host,info)
	if not target: return {"error":"Dysk docelowy jest niedostępny."}
	var path := Net.internet_path(host)
	if not path: return {"error":"Utracono połączenie. Pobierz plik ponownie."}
	var rate := minf(path.wan/8.0*0.94,link_rate(path))
	rate = minf(rate,DRIVES[target.name][1])
	var route := ["Internet "+Hardware.link_label(path.wan),("Wi-Fi " if path.wireless else "LAN ")+Hardware.link_label(path.mbps)]
	if target.link:
		rate = minf(rate,link_rate(target.link))
		route.append("Sieć "+Hardware.link_label(target.link.mbps))
	route.append(target.name)
	return {"rate":roundi(rate*1e6),"route":" → ".join(route),"isp":path.isp,
		"radios":path.get("radios",[])+target.link.get("radios",[]),
		"wan":path.wan*117500,"nic":roundi(link_rate(path)*1e6),
		"drive":str(target.id)+"/"+target.slot,"write":int(DRIVES[target.name][1])*1000000}

static func speeds(src: Dictionary,dst: Dictionary) -> Dictionary:
	var read: float = DRIVES[src.name][0]
	var write: float = DRIVES[dst.name][1]
	var rate := minf(read,write)
	# Two partitions on a single device share the same read/write budget.
	if src.id==dst.id and src.slot==dst.slot: rate = 1.0/(1.0/read+1.0/write)
	var route := [src.name]
	for end in [src,dst]:
		if not end.link: continue
		var wireless: bool = end.link.wireless
		rate = minf(rate,link_rate(end.link))
		route.append(("Wi-Fi " if wireless else "LAN ")+Hardware.link_label(end.link.mbps))
	route.append(dst.name)
	return {"rate":roundi(rate*1e6),"route":" → ".join(route),
		"radios":Net.reverse_radios(src.link)+dst.link.get("radios",[])}

static func rate_text(rate: int) -> String:
	return ("%.1f MB/s" % (rate/1e6)).replace(".",",")

static func advance(host: Node,job: Dictionary,delta: float) -> String:
	job.elapsed += delta
	if job.network and job.elapsed>=job.check_at:
		job.check_at = job.elapsed+0.5
		var source := Files.locate(host,job.files[0])
		var target := Files.locate(host,job.dest)
		if not source or not target or not Files.readable(source) or not Files.writable(target):
			return "Utracono dostęp do plików. Kopiowanie przerwane."
		var src := endpoint(host,source)
		var dst := endpoint(host,target)
		if not src or not dst: return "Przerwano połączenie z dyskiem sieciowym."
		var speed := speeds(src,dst)
		job.speed = speed
		job.rate = speed.rate
		job.route = speed.route
		Traffic.rebalance(host)
	job.done = minf(job.bytes,job.done+delta*job.rate)
	job.duration = job.elapsed+(job.bytes-job.done)/job.rate
	return ""

static func prepare(host: Node,dest: Dictionary,sources: Array,cut: bool) -> Dictionary:
	var target := Files.locate(host,dest)
	if not target or not sources: return {"error":"Brak źródła lub folderu docelowego."}
	var bytes := 0
	var count := 0
	var speed := {}
	var network := false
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
		# Explorer selections always belong to one directory.
		if not speed:
			network = src.has("remote") or target.has("remote")
			var from := endpoint(host,src)
			var to := endpoint(host,target)
			if not from or not to: return {"error":"Brak dostępu do dysku lub trasy sieciowej."}
			speed = speeds(from,to)
	if target.media.has("gb") and bytes>Files.available_bytes(target.media): return {"error":"Brak miejsca na partycji docelowej. Potrzeba "+Files.size_text(bytes)+"."}
	if Files._count(target.media.root)+count>Files.MAX_ENTRIES: return {"error":"Za dużo elementów na nośniku."}
	var rate: int = speed.get("rate",0)
	var duration := 0.0 if bytes<8000000 else float(bytes)/rate
	return {"files":sources.duplicate(),"dest":dest,"cut":cut,"bytes":bytes,"rate":rate,"duration":duration,"elapsed":0.0,"done":0.0,"network":network,"speed":speed,"check_at":0.5,"route":speed.get("route",""),"sizes":sizes,"origins":origins}

static func finish(host: Node,job: Dictionary) -> String:
	var now := prepare(host,job.dest,job.files,job.cut)
	if now.has("error"): return now.error
	for i in job.files.size():
		if not is_same(now.origins[i],job.origins[i]) or now.sizes[i]!=job.sizes[i]: return "Zmieniono źródło. Ponów kopiowanie."
	for file in job.files:
		var issue := Files.paste(host,job.dest,file,job.cut)
		if issue: return issue
	return ""
