extends RefCounted
## IPP endpoints in the simulated office, never on the player's network.
const Media := preload("res://scripts/os_media.gd")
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

static func preferred(disk: Dictionary) -> Dictionary:
	var printer := find(disk,Media.Accounts.current(disk).get("printer",""))
	return printer if printer or not installed(disk) else disk.printers[0]

static func reachable(host: Node,ip: String) -> bool:
	if not OFFICE.has(ip) or host.startup.get("mode")!="system":
		return false
	var cfg: Dictionary = host.startup.disk.config
	var wifi: bool = cfg.wifi and cfg.ssid=="Office" and Media.has_radio(host)
	var lan: bool = Media.lan_up(host) and host.get_meta("internet",false)
	if not (wifi or lan):
		return false
	if cfg.dhcp:
		return true
	var shift := 32-int(cfg.prefix)
	return cfg.ip!=ip and cfg.ip.begins_with("192.168.10.") and (Media.ipv4(cfg.ip)>>shift)==(Media.ipv4(ip)>>shift)

static func discover(host: Node) -> Array:
	var result := []
	for ip in OFFICE:
		if reachable(host,ip) and not find(host.startup.disk,ip):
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
	if printer.queue:
		return "Przed usunięciem opróżnij kolejkę."
	disk.printers.erase(printer)
	for user in disk.users.values():
		if user.get("printer","")==ip:
			user.erase("printer")
	Media.log_event(disk,"Drukarki • Usunięto "+ip)
	return ""

static func enqueue(disk: Dictionary,printer: Dictionary,title: String,content: String) -> String:
	if not printer or not is_same(find(disk,printer.ip),printer):
		return "Najpierw dodaj drukarkę."
	if printer.queue.size()>=32:
		return "Kolejka jest pełna."
	var pages := maxi(1,ceili(content.length()/2500.0))
	pages = maxi(pages,ceili(content.split("\n").size()/56.0))
	var user := Media.Accounts.current(disk)
	printer.queue.append({"title":title,"pages":pages,"login":user.login,"identity":user.identity,"left":3.0+2.0*pages})
	return ""

static func tick(host: Node,delta: float) -> void:
	var disk: Dictionary = host.startup.get("disk",{})
	for printer in disk.get("printers",[]):
		if not printer.queue or printer.paused or not reachable(host,printer.ip):
			continue
		var job: Dictionary = printer.queue[0]
		job.left -= delta
		if job.left<=0:
			printer.pages += job.pages
			printer.queue.pop_front()
			Media.log_event(disk,"Drukarki • "+printer.name+" • "+job.login+" • Liczba stron: "+str(job.pages))
