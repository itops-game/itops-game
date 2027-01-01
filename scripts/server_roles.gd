extends RefCounted
## Simulated Fenora services. No host networking or physical disks.
const VlanDhcp := preload("res://scripts/vlan_dhcp.gd")
const Storage := preload("res://scripts/domain_storage.gd")
const Net := preload("res://scripts/network_discovery.gd")
const FW := Net.Firewall
const Media := Net.Media
const MSC := preload("res://scripts/msc.gd")
const Files := Media.Files
const CATALOG := {
	"directory":["Active Directory DS","ldap","Domena","biuro.example","Nową domenę utwórz tutaj. Kolejny kontroler dodaj w dssite.msc."],
	"dns_service":["Serwer DNS","dns","Rekord A","intranet.example","Nazwa kierująca na adres IPv4 tego serwera."],
	"dhcp_service":["Serwer DHCP","dhcp","Zakres /24","100-199","Zakres ostatniego oktetu. Wymagany stały adres IPv4."],
	"files":["Usługi plików • SMB","smb_rule","","","Publikuj foldery w Eksploratorze lub fsmgmt.msc."],
	"web":["Serwer WWW • IIS","www","Nagłówek strony","Witamy w intranecie","Strona HTTP jest dostępna po adresie lub nazwie hosta."],
	"ftp":["Serwer FTP","ftp","Nazwa witryny","Wymiana","Uwierzytelnieni użytkownicy otwierają folder FTP."],
	"vpn":["Dostęp zdalny • VPN","vpn","Nazwa tunelu","Biuro","Tunel SSTP do usług serwera dla uprawnionych kont."],
	"routing":["Routing i dostęp zdalny","routing","Druga podsieć /24","192.168.20.0","Druga brama ma ten sam ostatni oktet co adres serwera."],
	"rds":["Pulpit zdalny • RDS","rdp","Nazwa kolekcji","Pulpity","Jedna aktywna sesja na hosta. Dostęp według grupy."],
	"iscsi":["Serwer docelowy iSCSI","iscsi","Rozmiar LUN w GB","16","Dysk dla jednego inicjatora. Dane pozostają po odłączeniu."]
}

static func roles(disk: Dictionary) -> Array:
	if not disk.has("installed_roles"):
		disk.installed_roles = CATALOG.keys().filter(func(k): return disk.config.get(k,false))
	return disk.installed_roles

static func option(disk: Dictionary,key: String) -> String:
	if key=="web" and Media.Accounts.is_unix(disk):
		return Media.Linux.Config.web_title(disk,"nginx" if Media.Linux.active(disk,"nginx") else "apache2")
	return disk.get("role_options",{}).get(key,CATALOG[key][3])

static func validate(key: String,value: String) -> String:
	if CATALOG[key][2] and not value.strip_edges():
		return "Wypełnij pole konfiguracji."
	if key in ["directory","dns_service"]:
		if "." not in value:
			return "Podaj pełną nazwę DNS."
		for part in value.split("."):
			if not Media.valid_name(part) or part.ends_with("-"):
				return "Niepoprawna nazwa DNS."
	if key=="dhcp_service":
		var parts := value.split("-")
		if parts.size()!=2 or not parts[0].is_valid_int() or not parts[1].is_valid_int() or int(parts[0])<2 or int(parts[1])>254 or int(parts[0])>int(parts[1]):
			return "Wpisz zakres od 2 do 254, np. 100-199."
	if key=="routing" and (Media.ipv4(value)<0 or not value.ends_with(".0")):
		return "Podaj adres sieci /24, np. 192.168.20.0."
	if key=="iscsi" and (not value.is_valid_int() or int(value)<1 or int(value)>1024):
		return "Rozmiar dysku od 1 do 1024 GB."
	return ""

static func configure(host: Node,key: String,value: String,operation: String,replicating := false) -> String:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	var installed := roles(disk)
	if not Media.IMAGES[disk.edition].server or Media.Accounts.is_unix(disk):
		return "Wymagany system Fenora Server."
	if key=="directory" and cfg.has("domain_id") and not disk.has("replica") and operation=="install" and not replicating:
		return "Na stacji domenowej użyj kreatora w dssite.msc."
	if key=="directory" and disk.has("replica") and (operation=="remove" or (operation in ["install","save"] and value.to_lower()!=cfg.domain)):
		return "Kontroler repliki należy do domeny "+cfg.domain+"."
	if key=="directory" and disk.get("partners",{}).size()>1 and (operation=="remove" or (operation=="save" and value.to_lower()!=option(disk,key).to_lower())):
		return "Domena ma inne kontrolery. Możesz zatrzymać usługę."
	if operation in ["install","save"]:
		var issue := validate(key,value)
		if issue:
			return issue
		if key=="iscsi" and disk.has("lun") and int(value)<disk.lun.gb:
			return "Nie można zmniejszyć istniejącego dysku."
	if operation!="save":
		var enable := operation in ["install","start"]
		var error := MSC.change_service(host,key,"start" if enable else "stop")
		if error:
			return error
		cfg.service_modes[key] = 0 if enable else 1
		if operation=="remove":
			installed.erase(key)
		elif key not in installed:
			installed.append(key)
		if key=="files":
			cfg.smb_rule = enable
		for rule in FW.policy(disk).rules:
			if rule.id==CATALOG[key][1]:
				rule.enabled = enable
	if operation in ["install","save"]:
		if not disk.has("role_options"):
			disk.role_options = {}
		disk.role_options[key] = value.strip_edges()
		if key=="iscsi":
			if not disk.has("lun"):
				disk.lun = {"root":Files.folder("LUN 0"),"fs":"NTFS"}
			disk.lun.gb = int(value)
		if key=="ftp" and not disk.has("ftp_site"):
			disk.ftp_site = {"root":Files.folder("FTP")}
		if key=="dhcp_service":
			disk.leases = {}
	if key=="directory" and cfg.directory:
		Storage.ensure(disk,option(disk,"directory").to_lower())
	if key=="files": disk.erase("directory_smb")
	if key=="directory" and operation=="remove" and disk.has("directory_smb"):
		cfg.files = false
		cfg.smb_rule = false
		disk.erase("directory_smb")
	if key=="dhcp_service" and cfg.dhcp_service:
		for client in peers(host,false):
			if client.startup.disk.config.dhcp:
				renew(client)
	Media.log_event(disk,"Menedżer serwera • "+CATALOG[key][0]+" • "+{"install":"Zainstalowano","remove":"Usunięto rolę","save":"Zapisano","start":"Uruchomiono","stop":"Zatrzymano"}[operation])
	return ""

static func peers(host: Node,forward := true) -> Array:
	var result := []
	for info in Net.scan(host,false,forward):
		if info.has("id") and is_instance_id_valid(info.id):
			result.append(instance_from_id(info.id))
	return result

static func renew(host: Node,dev := "") -> String:
	var managed := Media.managed(host)
	if not dev and managed: dev = Media.primary(host,host.startup.disk)
	var cfg := Media.adapter(host,dev)
	if managed and not host.startup.disk.lunaris.adapters.has(dev): host.startup.disk.lunaris.adapters[dev] = cfg
	VlanDhcp.clear(cfg)
	cfg.erase("lease")
	cfg.erase("lease_server")
	if cfg.has("pre_lease_gateway"):
		cfg.gateway = cfg.pre_lease_gateway
		cfg.erase("pre_lease_gateway")
	if not cfg.dhcp: return cfg.ip
	if VlanDhcp.request(host,dev,cfg):
		if managed: Media.sync_primary(host,host.startup.disk)
		return cfg.get("lease","")
	var nearby := peers(host,false)
	for peer in nearby:
		var disk: Dictionary = peer.startup.disk
		if not disk.config.dhcp_service or not FW.service(peer,"dhcp_service",""): continue
		var path := Net.path_to(host,peer,"",dev)
		if not path or path.has("via") or not FW.permits(host,true,9,"UDP",67,path.to_ip,false): continue
		var adapter := Media.adapter(peer,path.dst)
		if adapter.dhcp or adapter.prefix!="24": continue
		if disk.has("lunaris") and disk.lunaris.live.get("kea-dhcp4",{}).get("network",adapter.ip.get_basename())!=adapter.ip.get_basename(): continue
		var scope := option(disk,"dhcp_service").split("-")
		var base: String = adapter.ip.get_basename()+"."
		if not disk.has("leases"): disk.leases = {}
		var id: String = host.startup.disk.realm+("/"+dev if managed else "")
		var busy := nearby.map(func(n): return Net.remote_ip(host,n))
		var old: String = disk.leases.get(id,"")
		disk.leases.erase(id)
		for i in range(int(scope[0]),int(scope[1])+1):
			var ip := base+str(i)
			if ip in busy or ip in disk.leases.values(): continue
			if not cfg.has("lease") or ip==old: cfg.lease = ip
		if cfg.has("lease"):
			cfg.lease_server = adapter.ip
			var gateway: String = disk.get("lunaris",{}).get("live",{}).get("kea-dhcp4",{}).get("gateway","")
			if gateway:
				cfg.pre_lease_gateway = cfg.gateway
				cfg.gateway = gateway
			disk.leases[id] = cfg.lease
			break
	if managed: Media.sync_primary(host,host.startup.disk)
	return Media.device_ip(host,dev) if managed else Net.address(host)

static func resolve(host: Node,target: String) -> Node:
	var name := target.strip_edges().to_lower()
	if not name:
		return null
	var found: Node
	var nearby := peers(host)
	var domains := []
	for controller in nearby:
		var directory: Dictionary = controller.startup.disk
		if directory.config.directory and directory.config.dns_service and Net.allowed(host,controller,"UDP",53) and FW.service(controller,"dns_service",Net.source_ip(host,controller)) and FW.permits(host,true,6,"UDP",53,Net.address(controller),false):
			domains.append(directory.get("replica",directory).get("forest",directory.realm)+"@"+option(directory,"directory").to_lower())
	for peer in nearby:
		var disk: Dictionary = peer.startup.disk
		var cfg: Dictionary = disk.config
		var match_name: bool = name==cfg.host.to_lower() or (Media.ipv4(name)>=0 and not Net.path_to(host,peer,name).is_empty())
		if not match_name and (cfg.get("domain_id","")+"@"+cfg.get("domain","")) in domains:
			match_name = name==cfg.host.to_lower()+"."+cfg.domain
		if not match_name and cfg.dns_service and Net.allowed(host,peer,"UDP",53) and FW.service(peer,"dns_service",Net.source_ip(host,peer)) and FW.permits(host,true,6,"UDP",53,Net.address(peer),false):
			match_name = name==option(disk,"dns_service").to_lower() or (cfg.directory and name==cfg.host.to_lower()+"."+option(disk,"directory").to_lower())
			if match_name and Media.Accounts.is_unix(disk):
				var address: String = disk.lunaris.live.dnsmasq.get("address","")
				if address:
					var hits := nearby.filter(func(device):return not Net.path_to(host,device,address).is_empty())
					return hits[0] if hits.size()==1 else null
		if match_name:
			if found:
				return null
			found = peer
	return found

# Peer trust and session identity are simulated, never OS VPN interfaces.
static func tunnel(host: Node,peer: Node) -> String:
	var disk: Dictionary = host.startup.disk
	var remote: Dictionary = peer.startup.disk
	if not Media.Accounts.is_unix(disk) or not Media.Accounts.is_unix(remote): return ""
	var a := Net.address(host)
	var b := Net.address(peer)
	var vpn: Dictionary = host.get_meta("lunaris_vpn",{})
	if vpn.get("id")==peer.get_instance_id() and is_same(vpn.boot,peer.startup) and Media.Linux.active(remote,"openvpn") and vpn.generation==remote.lunaris.generation.get("openvpn",0):
		var user: Dictionary = remote.users.get(vpn.login,{})
		var port := Media.Linux.number(remote,"openvpn")
		if user.get("salt")==vpn.salt and not user.get("disabled",false) and not Media.Accounts.locked(remote,user) and Net.allowed(host,peer,"UDP",port) and FW.permits(host,true,13,"UDP",port,b,false) and FW.permits(peer,false,13,"UDP",port,a,false):
			return "tun0"
	if Media.Linux.active(disk,"wg-quick@wg0") and Media.Linux.active(remote,"wg-quick@wg0"):
		var left: Dictionary = disk.lunaris.live["wg-quick@wg0"]
		var right: Dictionary = remote.lunaris.live["wg-quick@wg0"]
		if left.peers.get(remote.config.host.to_lower(),left.peers.get(b))!=right.port: return ""
		if right.peers.get(disk.config.host.to_lower(),right.peers.get(a))!=left.port: return ""
		if Net.allowed(host,peer,"UDP",right.port) and FW.permits(host,true,13,"UDP",right.port,b,false) and FW.permits(peer,false,13,"UDP",right.port,a,false): return "wg0"
	return ""

static func routed(host: Node,peer: Node,nearby: Array,target := "") -> bool:
	var path := Net.path_to(host,peer,target if Media.ipv4(target)>=0 else "")
	if path.has("via"): return true
	if Media.managed(host) or Media.managed(peer):
		if not path: return false
		if path.same or tunnel(host,peer): return true
		if path.from_ip!=Net.address(host) or path.to_ip!=Net.address(peer): return false
	elif tunnel(host,peer): return true
	var a := Net.address(host)
	var b := Net.address(peer)
	if not a or not b:
		return a==b
	var from_cfg: Dictionary = host.startup.disk.config
	var to_cfg: Dictionary = peer.startup.disk.config
	if a==b:
		return false
	var same := true
	for cfg in [from_cfg,to_cfg]:
		var shift := 32-Media.prefix(cfg)
		if Media.ipv4(a)>>shift!=Media.ipv4(b)>>shift:
			same = false
	if same:
		return true
	for router in nearby:
		var ip := Net.address(router)
		if not ip or not router.startup.disk.config.get("routing",false):
			continue
		var other := option(router.startup.disk,"routing").trim_suffix(".0")+"."+ip.get_slice(".",3)
		var gateways := {Media.ipv4(ip)>>8:ip,Media.ipv4(other)>>8:other}
		if gateways.get(Media.ipv4(a)>>8)==from_cfg.gateway and gateways.get(Media.ipv4(b)>>8)==to_cfg.gateway:
			return true
	return false

static func available(host: Node,peer: Node,key: String) -> bool:
	if not is_instance_valid(peer) or peer.startup.get("mode")!="system" or not peer.startup.disk.config.get(key,false):
		return false
	var nearby := peers(host)
	if peer not in nearby:
		return false
	if key=="remote" and Media.Accounts.is_unix(peer.startup.disk): return false
	var spec: Array = FW.SERVICES[key]
	var vpn: bool = key!="vpn" and host.get_meta("vpn_peer",0)==peer.get_instance_id() and peer.startup.disk.config.get("vpn",false) and FW.service(peer,"vpn",Net.address(host))
	if key!="vpn" and not vpn and not routed(host,peer,nearby):
		return false
	var proto := "UDP" if key in ["dns_service","dhcp_service","routing"] else "TCP"
	if not Net.allowed(host,peer,proto,spec[1]): return false
	return FW.permits(host,true,spec[0],proto,spec[1],Net.address(peer),false) and FW.service(peer,key,Net.source_ip(host,peer))

static func site(host: Node,url: String) -> Dictionary:
	var target := url.trim_prefix("http://").trim_suffix("/")
	var port := int(target.get_slice(":",1)) if ":" in target else 80
	target = target.get_slice(":",0)
	var local: Dictionary = host.startup.disk
	var own := target.to_lower() in ["localhost","127.0.0.1",local.config.host.to_lower(),Net.address(host)]
	var peer := host if own else resolve(host,target)
	if not peer or not peer.startup.disk.config.web: return {}
	var disk: Dictionary = peer.startup.disk
	var title := option(disk,"web")
	if Media.Accounts.is_unix(disk):
		var matched := false
		for unit in ["nginx","apache2"]:
			if Media.Linux.active(disk,unit) and Media.Linux.number(disk,unit)==port:
				matched = true
				title = Media.Linux.Config.web_title(disk,unit)
		if not matched: return {}
		if not own and (not routed(host,peer,peers(host),target) or not Net.allowed(host,peer,"TCP",port,target) or not FW.permits(host,true,FW.SERVICES.web[0],"TCP",port,Net.address(peer),false) or not FW.permits(peer,false,FW.SERVICES.web[0],"TCP",port,Net.source_ip(host,peer,target),false)): return {}
	elif port!=80 or not own and not available(host,peer,"web"): return {}
	return {"title":title,"name":disk.config.host,"ip":"127.0.0.1" if own else Net.remote_ip(host,peer)}
