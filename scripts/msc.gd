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
const Resultant := {"rsop.msc":["Wynikowy zestaw zasad","Wynikowe zasady","Ochrona"]}
const ServerSnap := {
	"dsa.msc":["Active Directory","Użytkownicy i komputery AD","Konta"],
	"dssite.msc":["Lokacje i usługi AD","Lokacje i usługi AD","Sieć"],
	"gpmc.msc":["Zarządzanie GPO","Zarządzanie zasadami grupy","MMC"],
	"dnsmgmt.msc":["Menedżer DNS","Menedżer DNS","Sieć"],
	"dhcpmgmt.msc":["Menedżer DHCP","Menedżer DHCP","Sieć"],
	"rrasmgmt.msc":["Routing i dostęp zdalny","Routing i dostęp zdalny","Sieć"],
	"tsadmin.msc":["Usługi pulpitu zdalnego","Sesje pulpitu zdalnego","Pulpit zdalny"],
	"iis.msc":["Menedżer internetowych usług informacyjnych","Menedżer IIS","Przeglądarka"]
}

static func snapins(server: bool) -> Dictionary:
	var all := Snap.merged(Resultant)
	return all.merged(ServerSnap) if server else all

const SERVICES := {
	"files":["Serwer","LanmanServer","Udostępnianie plików przez SMB w sieci lokalnej."],
	"remote":["Usługi pulpitu zdalnego","TermService","Obsługa połączeń pulpitu zdalnego."],
	"updates":["Aktualizacje systemu","wuauserv","Automatyczne aktualizacje systemu Fenora."],
	"web":["Publikowanie w sieci WWW","W3SVC","Rola serwera WWW."],
	"dns_service":["Serwer DNS","DNS","Usługa nazw na tym serwerze."],
	"dhcp_service":["Serwer DHCP","DHCPServer","Wymaga ręcznie ustawionego adresu IPv4."],
	"ftp":["Serwer FTP","FTPSVC","Publikowanie katalogu FTP na porcie 21."],
	"vpn":["Dostęp VPN","SstpSvc","Tunel SSTP na porcie 443."],
	"routing":["Routing i dostęp zdalny","RemoteAccess","Przekazywanie ruchu między podsieciami."],
	"iscsi":["Serwer iSCSI","WinTarget","Wirtualny dysk sieciowy na porcie 3260."],
	"rds":["Host sesji zdalnych","SessionHost","Sesje użytkowników przez pulpit zdalny."],
	"directory":["Usługi katalogowe","NTDS","Rola usług katalogowych na tym serwerze."]
}
const START := ["Automatyczny","Ręczny","Wyłączony"]
const JOBS := {"storage":"Sprawdzenie wolnego miejsca","network":"Diagnostyka połączenia","shares":"Kontrola udziałów SMB"}
const TRIGGERS := ["Wyłączone","Przy logowaniu","Co 5 minut","Co 15 minut"]

static func command(value: String,server := false) -> String:
	var name := value.strip_edges().to_lower()
	if name in ["firewall.cpl","control firewall.cpl","firewall","zapora"]:
		return "wf.msc"
	if name in ["mmc","mmc.exe"]:
		return "compmgmt.msc"
	name = name.trim_prefix("mmc.exe ").trim_prefix("mmc ").strip_edges()
	if server and name in ["inetmgr","inetmgr.exe"]:
		return "iis.msc"
	return name if name in snapins(server) else ""

static func search(value: String,server := false) -> String:
	var key := command(value,server)
	if key!="":
		return key
	if value.length()>=3:
		var tools := snapins(server)
		for file in tools:
			if file.begins_with(value) or value in tools[file][0].to_lower() or value in tools[file][1].to_lower():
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

static func max_volume(host: Node,source: Dictionary) -> int:
	var slot: String = source.slot
	if slot not in Media.disks(host) or slot not in Media.Files.slots(host):
		return 0
	var medium: Dictionary = host.medium(slot)
	if not is_same(medium,source.medium) or medium.get("volumes",[]).size()+1>=Plan.MAX_PARTS:
		return 0
	if not source.volume:
		return medium.get("free_gb",0)
	var volume: Dictionary = source.volume
	if not is_same(volume,medium) and not medium.get("volumes",[]).any(func(v): return is_same(v,volume)):
		return 0
	var size := volume_size(host,slot,volume)
	var minimum := Plan.MIN_SYSTEM if volume.has("edition") else 1
	var free := floori(free_space(host,slot,volume))
	return maxi(0,mini(size-minimum,free))

static func split_volume(host: Node,source: Dictionary,gb: int,volume_name: String,fs: String) -> String:
	# Validate again after UAC, including a possible drive swap or file write.
	var limit := max_volume(host,source)
	var disk: Dictionary = host.startup.disk
	var native := "ext4" if Media.Accounts.is_unix(disk) else "NTFS"
	if gb<=0 or gb>limit:
		return "Zmieniono nośnik lub brakuje miejsca. Sprawdź dostępny rozmiar."
	if fs not in [native,"exFAT"] or not Media.Files.valid_name(volume_name) or volume_name.length()>24:
		return "Sprawdź etykietę i system plików."
	var medium: Dictionary = source.medium
	var number: int = medium.get("volumes",[]).size()+2
	var folder := Media.Files.folder(volume_name)
	Media.Files.Rights.owner(folder,Media.Accounts.current(disk))
	if source.volume:
		var parent: Dictionary = source.volume
		parent.gb = volume_size(host,source.slot,parent)-gb
		parent.partition = parent.get("partition",1)
		parent.fs = parent.get("fs",native)
		Media.Files.root(parent)
	else:
		medium.free_gb -= gb
	if not medium.has("volumes"):
		medium.volumes = []
	medium.volumes.append({"partition":number,"label":volume_name,"gb":gb,"fs":fs,"root":folder})
	Media.log_event(disk,"Dyski • "+volume_name+" • %d GB • " % gb+fs)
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
	if key=="rds" and action!="mode":
		if action!="stop" and service_mode(config,key)==2:
			return "Zmień typ uruchomienia usługi."
		var failure := remote_setting(host,action!="stop")
		if failure:
			return failure
	if not config.has("service_modes"):
		config.service_modes = {}
	var mode := service_mode(config,key)
	if action=="mode":
		config.service_modes[key] = (mode+1)%3
		return ""
	if action!="stop":
		if key=="remote" and config.get("deny_remote",false):
			return "Zasady grupy blokują pulpit zdalny."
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

static func remote_setting(host: Node,enabled: bool) -> String:
	var disk: Dictionary = host.startup.disk
	var error := change_service(host,"remote","start" if enabled else "stop")
	if error:
		return error
	disk.config.service_modes.remote = 0 if enabled else 1
	for rule in preload("res://scripts/fenora_firewall.gd").policy(disk).rules:
		if rule.id=="rdp":
			rule.enabled = enabled
	return ""

# Check a simulated connection against the host, without opening real sockets.
static func remote_error(host: Node,user: Dictionary,peer: String,nla: bool) -> String:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	if disk.get("installed_roles",[]).has("rds") and not cfg.get("rds",false):
		return "Host sesji RDS jest zatrzymany."
	if Media.Accounts.is_unix(disk) or not cfg.remote or cfg.get("deny_remote",false):
		return "Pulpit zdalny wyłączony"
	if (cfg.get("force_nla",false) or cfg.get("nla",true)) and not nla:
		return "Wymagane NLA"
	if not preload("res://scripts/fenora_firewall.gd").service(host,"remote",peer):
		return "Blokada zapory"
	return Media.Accounts.remote_denial(disk,user)
