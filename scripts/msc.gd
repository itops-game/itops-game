extends RefCounted
## Local operations on the simulated Fenora installation only.
const Plan := preload("res://scripts/install_plan.gd")
const Media := preload("res://scripts/os_media.gd")
const Snap := {
	"compmgmt.msc":["Zarządzanie komputerem","Komputer lokalny","Sprzęt"],
	"eventvwr.msc":["Podgląd zdarzeń","Podgląd zdarzeń","Dziennik"],
	"taskschd.msc":["Harmonogram zadań","Harmonogram zadań","Zegar"],
	"fsmgmt.msc":["Foldery udostępnione","Foldery udostępnione","Pliki"],
	"lusrmgr.msc":["Użytkownicy i grupy lokalne","Użytkownicy i grupy","Konta"],
	"devmgmt.msc":["Menedżer urządzeń","Menedżer urządzeń","Sprzęt"],
	"diskmgmt.msc":["Zarządzanie dyskami","Zarządzanie dyskami","ISO"],
	"services.msc":["Usługi","Usługi","Administracja"],
	"wf.msc":["Zapora z zabezpieczeniami zaawansowanymi","Zapora sieciowa","Ochrona"],
	"secpol.msc":["Zasady zabezpieczeń lokalnych","Zabezpieczenia lokalne","Ochrona"],
	"gpedit.msc":["Edytor lokalnych zasad grupy","Zasady grupy","MMC"]
}
const SERVICES := {
	"files":["Serwer","LanmanServer","Udostępnianie plików przez SMB w sieci lokalnej."],
	"remote":["Usługi pulpitu zdalnego","TermService","Obsługa połączeń pulpitu zdalnego."],
	"updates":["Aktualizacje systemu","wuauserv","Automatyczne aktualizacje systemu Fenora."],
	"web":["Publikowanie w sieci WWW","W3SVC","Rola serwera WWW."],
	"dns_service":["Serwer DNS","DNS","Usługa nazw na tym serwerze."],
	"dhcp_service":["Serwer DHCP","DHCPServer","Wymaga ręcznie ustawionego adresu IPv4."],
	"directory":["Usługi katalogowe","NTDS","Rola usług katalogowych na tym serwerze."]
}
const START := ["Automatyczny","Ręczny","Wyłączony"]
const JOBS := {"storage":"Sprawdzenie wolnego miejsca","network":"Diagnostyka połączenia","shares":"Kontrola udziałów SMB"}
const TRIGGERS := ["Wyłączone","Przy logowaniu","Co 5 minut","Co 15 minut"]

static func command(value: String) -> String:
	var name := value.strip_edges().to_lower()
	if name in ["mmc","mmc.exe"]:
		return "compmgmt.msc"
	name = name.trim_prefix("mmc.exe ").trim_prefix("mmc ").strip_edges()
	return name if name in Snap else ""

static func search(value: String) -> String:
	var key := command(value)
	if key!="":
		return key
	if value.length()>=3:
		for file in Snap:
			if file.begins_with(value) or value in Snap[file][0].to_lower() or value in Snap[file][1].to_lower():
				return file
	return ""

static func service_mode(config: Dictionary,key: String) -> int:
	return config.get("service_modes",{}).get(key,0 if config[key] else 1)

static func schedule(disk: Dictionary,key: String) -> Dictionary:
	if not disk.has("tasks"):
		disk.tasks = {}
	if not disk.tasks.has(key):
		disk.tasks[key] = {"mode":0,"last":"Jeszcze nie uruchomiono"}
	return disk.tasks[key]

static func volume_size(host: Node,slot: String,volume: Dictionary) -> int:
	if volume.has("gb"):
		return volume.gb
	if slot.begins_with("usb"):
		return 64
	return Plan.capacity_gb(host._slots[slot].comp)

static func free_space(host: Node,slot: String,volume: Dictionary) -> float:
	var size := volume_size(host,slot,volume)
	if not volume.has("root"):
		return float(size)
	var info := volume.merged({"gb":size})
	return maxf(0.0,Media.Files.available_bytes(info)/1e9)

static func allocate(disk: Dictionary) -> String:
	var space: int = disk.get("free_gb",0)
	if space<=0 or not disk.has("volumes") or disk.volumes.size()+1>=Plan.MAX_PARTS:
		return "Brak wolnego miejsca lub osiągnięto limit partycji."
	var number: int = disk.volumes.size()+2
	var folder := Media.Files.folder("Dane P%d" % number)
	Media.Files.Rights.owner(folder,Media.Accounts.current(disk))
	disk.volumes.append({"partition":number,"gb":space,"fs":"NTFS","root":folder})
	disk.free_gb = 0
	return ""

static func execute_task(host: Node,key: String) -> void:
	var disk: Dictionary = host.startup.disk
	var result := ""
	match key:
		"storage":
			result = "%.2f GB wolnego miejsca" % free_space(host,host.startup.slot,disk)
		"network":
			result = Media.uplink(host,disk.config)
			if not result:
				result = "Brak połączenia z Internetem"
		"shares":
			result = "Udziały: %d   /   SMB %s" % [disk.shares.size(),"działa" if disk.config.files else "zatrzymano"]
	var task := schedule(disk,key)
	task.ran = true
	task.last = Time.get_time_string_from_system(false)+"   •   "+result
	Media.log_event(disk,"Zadanie • "+JOBS[key]+" • "+result)

static func on_login(host: Node) -> void:
	var disk: Dictionary = host.startup.disk
	for key in disk.get("tasks",{}):
		if disk.tasks[key].mode==1:
			execute_task(host,key)

static func tick(host: Node,delta: float) -> void:
	var disk: Dictionary = host.startup.disk
	for key in disk.get("tasks",{}):
		var task: Dictionary = disk.tasks[key]
		if task.mode<2:
			continue
		var interval := 300.0 if task.mode==2 else 900.0
		task.elapsed = task.get("elapsed",0.0)+delta
		if task.elapsed>=interval:
			task.elapsed = fmod(task.elapsed,interval)
			execute_task(host,key)

static func incoming(host: Node) -> Array:
	var result := []
	var realm: String = host.startup.disk.realm
	for pc in host.get_tree().get_nodes_in_group("system_hosts"):
		if pc==host or pc.startup.get("mode")!="system" or not pc.desktop or not pc.desktop.shell:
			continue
		var manager = pc.desktop.shell.shares
		var link = manager.sessions.get(realm)
		if link and link.valid() and link.peer==host:
			result.append({"manager":manager,"link":link,"host":pc.startup.disk.config.host})
	return result

static func disconnect_session(host: Node,entry: Dictionary) -> void:
	var realm: String = host.startup.disk.realm
	var manager = entry.manager
	if is_same(manager.sessions.get(realm),entry.link):
		manager.paused[realm] = true
		manager.sessions.erase(realm)
		entry.link.end_session("Sesja zakończona przez administratora.")

static func change_service(host: Node,key: String,action: String) -> String:
	var config: Dictionary = host.startup.disk.config
	if not config.has("service_modes"):
		config.service_modes = {}
	var mode := service_mode(config,key)
	if action=="mode":
		config.service_modes[key] = (mode+1)%3
		return ""
	if action!="stop":
		if mode==2:
			return "Zmień typ uruchomienia. Usługa jest wyłączona."
		if key=="dhcp_service" and config.dhcp:
			return "Najpierw ustaw stały adres IPv4."
	if not config.service_modes.has(key):
		config.service_modes[key] = mode
	if key=="files" and action in ["restart","stop"]:
		for entry in incoming(host):
			disconnect_session(host,entry)
			# Keep saved drives eligible for reconnection when the service returns.
			entry.manager.paused.erase(host.startup.disk.realm)
	config[key] = action!="stop"
	return ""
