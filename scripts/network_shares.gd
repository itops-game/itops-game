extends RefCounted
## Simulated SMB session. No real sockets or credentials from the host OS.
const Discovery := preload("res://scripts/network_discovery.gd")
const Media := Discovery.Media
const Files := Media.Files
const Accounts := Media.Accounts
const Domain := preload("res://scripts/domain_directory.gd")
const LEVELS := ["Brak dostępu","Odczyt","Modyfikacja"]
var client: Node
var peer: Node
var boot := {}
var login := ""
var identity := ""
var revision := ""
var active := {}
var opened := []
var reason := ""

func _init(machine: Node) -> void:
	client = machine

static func exports(disk: Dictionary) -> Array:
	return disk.shares+disk.get("domain_shares",[]) if disk.config.directory else disk.shares

static func published(disk: Dictionary,folder: Dictionary) -> Dictionary:
	for share in exports(disk):
		if is_same(share.folder,folder):
			return share
	return {}

# Locate published folders without switching the account on the other screen.
# All profiles may contain a reference to the same Wspólne directory.
static func origin(machine: Node,folder: Dictionary) -> Dictionary:
	var disk: Dictionary = machine.startup.disk
	var chain := []
	for user in disk.users.values():
		if Files._trace(user.home,folder,chain):
			return {"disk":disk,"media":disk,"chain":chain,"slot":machine.startup.slot,"peer_id":machine.get_instance_id()}
	if Files._trace(disk.shared,folder,chain):
		return {"disk":disk,"media":disk,"chain":[disk.root]+chain,"slot":machine.startup.slot,"peer_id":machine.get_instance_id()}
	var info := Files.local_info(machine,folder)
	if info: info.peer_id = machine.get_instance_id()
	return info

static func publish(machine: Node,folder: Dictionary,label: String,grants: Dictionary,enable: bool) -> String:
	var info := Files.local_info(machine,folder)
	if not info or info.has("remote") or not info.parent or folder.kind!="folder":
		return "Wybierz folder na podłączonym dysku."
	if not Files.valid_name(label) or label.ends_with("$"):
		return "Podaj poprawną nazwę udziału (1–64 znaki)."
	var disk: Dictionary = info.disk
	if enable and disk.config.get("service_modes",{}).get("files",-1)==2:
		return "Usługa Serwer jest wyłączona. Zmień typ w services.msc."
	if info.chain[0].has("sysvol") or (disk.has("sysvol") and label.to_upper() in ["SYSVOL","NETLOGON"]):
		return "Udziałami domeny zarządza AD DS."
	var share := published(disk,folder)
	for other in exports(disk):
		if not is_same(share,other) and other.name.to_lower()==label.to_lower() and origin(machine,other.folder):
			return "Ta nazwa udziału jest już zajęta."
	var access := {}
	for user in Accounts.Groups.principals(disk):
		if grants.get(user.identity,-1) in [0,1,2]:
			access[user.identity] = grants[user.identity]
	if not access.values().any(func(value): return value>0):
		return "Wybierz przynajmniej jedno konto lub grupę z dostępem."
	if not share:
		share = {"folder":folder}
		disk.shares.append(share)
	share.name = label
	share.grants = access
	if enable:
		disk.config.files = true
		disk.config.smb_rule = true
	Media.log_event(disk,"SMB • Udostępniono "+label)
	return ""

static func unpublish(disk: Dictionary,folder: Dictionary) -> void:
	var share := published(disk,folder)
	if share and not share.has("system"):
		disk.shares.erase(share)
		Media.log_event(disk,"SMB • Zakończono udostępnianie "+share.name)

func endpoint_error(machine: Node) -> String:
	if not is_instance_valid(machine) or machine.startup.get("mode")!="system":
		return "Komputer jest wyłączony lub został uruchomiony ponownie."
	var path := Discovery.path_to(client,machine)
	if not path:
		return "Utracono połączenie z komputerem w sieci lokalnej."
	var config: Dictionary = machine.startup.disk.config
	if not same_network(client,machine,path) and not Domain.Server.tunnel(client,machine):
		return "Sprawdź adresy IPv4 i maski podsieci obu komputerów."
	if not config.files:
		return "Na tym komputerze usługa udostępniania plików jest wyłączona."
	if not Discovery.Rules.allows(path,"TCP",445):
		return "Reguła między VLAN-ami blokuje SMB (TCP 445)."
	if not Discovery.Firewall.permits(client,true,1,"TCP",445,path.to_ip):
		return "Zapora klienta blokuje wychodzący ruch SMB (TCP 445)."
	if not Discovery.Firewall.permits(machine,false,1,"TCP",445,path.get("translated",path.from_ip)):
		return "Zapora komputera docelowego blokuje SMB (TCP 445)."
	return ""

static func same_network(a: Node,b: Node,path := {}) -> bool:
	if not path: path = Discovery.path_to(a,b)
	if path.has("via"): return true
	if Media.managed(a) or Media.managed(b): return path.get("same",false)
	var first := Discovery.address(a)
	var second := Discovery.address(b)
	if first=="" or second=="":
		return first==second
	var x := Media.ipv4(first)
	var y := Media.ipv4(second)
	for host in [a,b]:
		var config: Dictionary = host.startup.disk.config
		var bits := Media.prefix(config)
		if (x>>(32-bits))!=(y>>(32-bits)):
			return false
	return x!=y or (a.startup.disk.config.dhcp and b.startup.disk.config.dhcp)

func end_session(message := "") -> void:
	peer = null
	boot = {}
	login = ""
	identity = ""
	revision = ""
	active = {}
	opened.clear()
	reason = message

func authenticate(machine: Node,account: String,password: String) -> String:
	var error := endpoint_error(machine)
	if error!="":
		return error
	var disk: Dictionary = machine.startup.disk
	var name := account.strip_edges()
	if not Accounts.is_unix(disk):
		for key in disk.users:
			if key.to_lower()==name.to_lower():
				name = key
				break
	var user: Dictionary = disk.users.get(name,{})
	var issue := ""
	if not Accounts.is_unix(disk):
		var auth := Domain.authenticate(machine,name,password)
		user = auth.get("user",{})
		issue = auth.error
	elif user:
		issue = Accounts.login_error(disk,user,password)
	if not user or issue:
		Media.log_event(disk,"SMB • Nieudane logowanie z "+client.startup.disk.config.host)
		return "Nieprawidłowy użytkownik lub hasło."
	start(machine,user)
	return ""

func start(machine: Node,user: Dictionary) -> void:
	end_session()
	peer = machine
	boot = peer.startup
	login = user.login
	identity = user.identity
	revision = user.salt
	Media.log_event(boot.disk,"SMB • "+login+" z "+client.startup.disk.config.host)

func valid() -> bool:
	if not boot:
		return false
	var error := endpoint_error(peer) if is_instance_valid(peer) else "Komputer jest niedostępny."
	if error=="":
		var user: Dictionary = boot.disk.users.get(login,{})
		if not is_same(peer.startup,boot) or not Domain.valid_session(peer,user) or user.get("identity")!=identity or user.get("salt")!=revision:
			error = "Sesja wygasła. Zaloguj się ponownie."
	if error!="":
		end_session(error)
		return false
	return true

func _mount(share: Dictionary) -> Dictionary:
	var disk: Dictionary = boot.disk
	var level := mini(2,Accounts.Groups.effective(disk,disk.users[login],share.grants))
	if level==0 or not is_same(published(disk,share.folder),share):
		return {}
	var info := origin(peer,share.folder)
	if not info:
		return {}
	info.account = disk.users[login]
	info.level = level
	info.boundary = info.chain.size()
	info.parent = {}
	info.remote = disk.config.host+"   /   "+share.name
	if not Files.readable(info):
		return {}
	return info

func accessible() -> Array:
	var result := []
	if valid():
		for share in exports(boot.disk):
			var info := _mount(share)
			if info:
				result.append({"name":share.name,"level":2 if Files.writable(info) else 1,"share":share})
	result.sort_custom(func(a,b):return a.name.naturalnocasecmp_to(b.name)<0)
	return result

func enter(share: Dictionary) -> bool:
	if not valid() or not _mount(share):
		return false
	active = share
	opened = opened.filter(func(s): return not is_same(s,share))
	opened.push_front(share)
	return true

func locate(item: Dictionary) -> Dictionary:
	if not valid() or not opened:
		return {}
	for share in opened:
		var info := _locate_share(share,item)
		if info:
			return info
	return {}

func _locate_share(share: Dictionary,item: Dictionary) -> Dictionary:
	var tail := []
	if not Files._trace(share.folder,item,tail):
		return {}
	var info := _mount(share)
	if not info:
		return {}
	info.share_name = share.name
	info.chain.append_array(tail.slice(1))
	if tail.size()>1:
		info.parent = tail[-2]
	return info
