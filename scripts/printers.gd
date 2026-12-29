extends RefCounted
## IPP endpoints in the simulated office, never on the player's network.
const Media := preload("res://scripts/os_media.gd")
const Discovery := preload("res://scripts/network_discovery.gd")
const Page := preload("res://scripts/print_page.gd")
const OFFICE := {"192.168.10.15":"Vela Mono 410","192.168.10.16":"Vela Color 820"}

static func installed(disk: Dictionary) -> Array:
	if not disk.has("printers"):
		disk.printers = []
	return disk.printers

static func find(disk: Dictionary,ip: String) -> Dictionary:
	for printer in installed(disk):
		if printer.ip==ip:
			return printer
	return {}

static func apply_policy(disk: Dictionary) -> void:
	disk.erase("gpo_default")
	for printer in installed(disk).duplicate():
		if printer.get("managed",false) and not disk.config.has("printer_"+printer.ip) and not printer.queue:
			disk.printers.erase(printer)
	for key in disk.gpo_sources:
		if not key.begins_with("printer_"):
			continue
		var ip: String = key.substr(8)
		if not find(disk,ip):
			if install(disk,ip):
				continue
			find(disk,ip).managed = true
		if disk.config[key]=="Domyślna":
			disk.gpo_default = ip

static func preferred(disk: Dictionary) -> Dictionary:
	if disk.has("gpo_default") and find(disk,disk.gpo_default):
		return find(disk,disk.gpo_default)
	var printer := find(disk,Media.Accounts.current(disk).get("printer",""))
	return printer if printer or not installed(disk) else disk.printers[0]

static func endpoint(host: Node,ip: String) -> Node:
	if not OFFICE.has(ip) or host.startup.get("mode")!="system":
		return null
	var cfg: Dictionary = host.startup.disk.config
	if not cfg.dhcp:
		var shift := 32-int(cfg.prefix)
		if cfg.ip==ip or (Media.ipv4(cfg.ip)>>shift)!=(Media.ipv4(ip)>>shift):
			return null
	# Walk the powered LAN and associated access points, never a global Wi-Fi flag.
	if not Discovery.Firewall.permits(host,true,4,"TCP",631,ip):
		return null
	for entry in Discovery.scan(host,false):
		if entry.type=="Drukarka" and entry.info==ip:
			return instance_from_id(entry.printer_id)
	return null

static func reachable(host: Node,ip: String) -> bool:
	return endpoint(host,ip)!=null

static func discover(host: Node) -> Array:
	var result := []
	for ip in OFFICE:
		if not find(host.startup.disk,ip) and Discovery.Firewall.permits(host,true,5,"UDP",3702,ip) and reachable(host,ip):
			result.append(ip)
	return result

static func problem(disk: Dictionary,ip: String) -> String:
	var address := Media.ipv4(ip)
	if address<=0 or (address>>24) in [0,127] or (address>>24)>=224 or (address&255) in [0,255]:
		return "Podaj poprawny adres IPv4 drukarki."
	if find(disk,ip):
		return "Drukarka o tym adresie jest już zainstalowana."
	if installed(disk).size()>=16:
		return "Osiągnięto limit 16 drukarek."
	return ""

static func install(disk: Dictionary,ip: String) -> String:
	var error := problem(disk,ip)
	if error:
		return error
	var model: String = OFFICE.get(ip,"Drukarka IPP")
	installed(disk).append({"ip":ip,"name":model,"queue":[],"paused":false,"pages":0})
	Media.log_event(disk,"Drukarki • Zainstalowano "+model+" • "+ip)
	return ""

static func remove(disk: Dictionary,ip: String) -> String:
	var printer := find(disk,ip)
	if not printer:
		return "Nie znaleziono drukarki."
	if disk.config.has("printer_"+ip):
		return "Drukarka przypisana przez zasady grupy."
	if printer.queue:
		return "Przed usunięciem opróżnij kolejkę."
	disk.printers.erase(printer)
	for user in disk.users.values():
		if user.get("printer","")==ip:
			user.erase("printer")
	Media.log_event(disk,"Drukarki • Usunięto "+ip)
	return ""

static func enqueue(disk: Dictionary,printer: Dictionary,title: String,content: String,channels := "K") -> String:
	return submit(disk,printer,title,document_pages(content,channels),1,true,false)

static func document_pages(content: String,channels := "K") -> Array:
	var pages := []
	for body in Page.paginate(content):
		pages.append({"text":body,"channels":channels})
	return pages

static func supports_color(printer: Dictionary) -> bool:
	return printer.get("ip")=="192.168.10.16"

static func sheets_per_copy(count: int,duplex: bool) -> int:
	return ceili(count/2.0) if duplex else count

static func submit(disk: Dictionary,printer: Dictionary,title: String,pages: Array,copies: int,color: bool,duplex: bool) -> String:
	if not printer or not is_same(find(disk,printer.ip),printer):
		return "Najpierw dodaj drukarkę."
	if printer.queue.size()>=32:
		return "Kolejka jest pełna."
	if copies<1 or copies>99 or not pages:
		return "Sprawdź dokument i liczbę kopii (1–99)."
	var sheets := []
	var inks := []
	color = color and supports_color(printer)
	for page in pages:
		var code: String = page.get("channels","K")
		if code not in ["C","M","Y","K","CMYK","GRAY"]:
			return "Nieobsługiwane kolory wydruku."
		sheets.append(page.text)
		inks.append(Page.print_color(code,color))
	var user := Media.Accounts.current(disk)
	printer.queue.append({"title":title,"pages":pages.size()*copies,"login":user.login,"identity":user.identity,
		"left":3.0,"sheets":sheets,"inks":inks,"channels":inks[0],"next":0,
		"copies":copies,"color":color,"duplex":duplex,"per_copy":sheets_per_copy(pages.size(),duplex)})
	return ""

static func side(job: Dictionary,index: int) -> Dictionary:
	return {"title":job.title,"number":index+1,"pages":job.sheets.size(),"text":job.sheets[index],
		"channels":job.inks[index],"copy_index":floori(float(job.next)/job.per_copy)+1}

static func tick(host: Node,delta: float) -> void:
	var disk: Dictionary = host.startup.get("disk",{})
	for printer in disk.get("printers",[]):
		if not printer.queue or printer.paused:
			continue
		var device := endpoint(host,printer.ip)
		if not device:
			continue
		var job: Dictionary = printer.queue[0]
		job.left = maxf(0,job.left-delta)
		if job.left>0 or not device.available(job.get("channels","K")):
			continue
		# Each copy begins on a fresh sheet, including odd-length documents.
		var index: int = (job.next%job.per_copy)*(2 if job.duplex else 1)
		var page := side(job,index)
		if job.duplex and index+1<job.sheets.size():
			page.reverse_side = side(job,index+1)
		device.feed(page)
		printer.pages += 2 if page.has("reverse_side") else 1
		job.next += 1
		job.left = 1.5
		if job.next<job.per_copy*job.copies:
			job.channels = job.inks[(job.next%job.per_copy)*(2 if job.duplex else 1)]
		else:
			printer.queue.pop_front()
			Media.log_event(disk,"Drukarki • "+printer.name+" • "+job.login+" • Liczba stron: "+str(job.pages))
