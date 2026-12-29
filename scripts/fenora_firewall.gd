extends RefCounted
## Simulated Fenora host firewall. Evaluates new connections only. Replies
## belong to their initiating flow, so no reverse allow rule is required.
const Media := preload("res://scripts/os_media.gd")
const NAMES := ["Domenowy","Prywatny","Publiczny"]
const PROGRAMS := ["Wszystkie programy","Udostępnianie plików","Pulpit zdalny","Przeglądarka","Bufor wydruku","Odnajdowanie sieci","Klient DNS","Serwer WWW","Serwer DNS","Serwer DHCP","Usługi katalogowe","Diagnostyka ICMP","FTP","Serwer VPN","iSCSI","Routing"]
const PROTOCOLS := ["Dowolny","TCP","UDP","ICMPv4"]
const SERVICES := {"files":[1,445],"remote":[2,3389],"web":[7,80],"dns_service":[8,53],"dhcp_service":[9,67],"directory":[10,389],"ftp":[12,21],"vpn":[13,443],"iscsi":[14,3260],"routing":[15,520],"rds":[2,3389]}
const WEB_IP := "203.0.113.10"
const BUILTINS := [
	["smb_rule","Udostępnianie plików (SMB)",1,"TCP","445",false],
	["wsd","Odnajdowanie sieci (WSD)",5,"UDP","3702",true],
	["rdp","Pulpit zdalny (TCP)",2,"TCP","3389",false],
	["echo","Żądanie echa (ICMPv4)",11,"ICMPv4","",false],
	["www","Serwer WWW (HTTP)",7,"TCP","80",false],
	["dns","Serwer DNS (UDP)",8,"UDP","53",false],
	["dhcp","Serwer DHCP (UDP)",9,"UDP","67",false],
	["ldap","Usługi katalogowe (LDAP)",10,"TCP","389",false],
	["web_out","Przeglądarka (HTTPS)",3,"TCP","443",true],
	["ipp","Drukowanie sieciowe (IPP)",4,"TCP","631",true],
	["resolver","Klient DNS",6,"UDP","53",true],
	["wsd_out","Odnajdowanie sieci (WSD)",5,"UDP","3702",true],
	["smb_out","Klient SMB",1,"TCP","445",true],
	["ftp","Serwer FTP",12,"TCP","21",false],
	["vpn","VPN (SSTP)",13,"TCP","443",false],
	["iscsi","Obiekt docelowy iSCSI",14,"TCP","3260",false],
	["routing","Routing (RIP)",15,"UDP","520",false]
]

static func new_rule(outbound: bool) -> Dictionary:
	return {"id":"","name":"","out":outbound,"app":0,"protocol":"TCP","local_port":"","remote_port":"",
		"local_ip":"","remote_ip":"","profiles":7,"allow":true,"enabled":true}

static func policy(disk: Dictionary) -> Dictionary:
	if not disk.has("firewall_policy"):
		var rules := []
		for def in BUILTINS:
			var outgoing: bool = def[0] in ["web_out","ipp","resolver","wsd_out","smb_out"]
			var rule := new_rule(outgoing)
			rule.id = def[0]
			rule.name = def[1]
			rule.app = def[2]
			rule.protocol = def[3]
			rule["remote_port" if outgoing else "local_port"] = def[4]
			rule.enabled = def[5]
			rule.profiles = 7 if outgoing else 3
			rule.remote_ip = "LocalSubnet" if def[0] in ["smb_rule","wsd"] else ""
			rules.append(rule)
		var profiles := []
		for i in 3:
			profiles.append({"enabled":disk.config.firewall,"block_all":false,"inbound":false,"outbound":true,"drops":true,"accepted":false})
		disk.firewall_policy = {"profiles":profiles,"networks":{},"rules":rules,"log":[],"serial":0}
	var data: Dictionary = disk.firewall_policy
	# Existing disks, the share dialog and the quick switch all use this flag.
	data.rules[0].enabled = disk.config.smb_rule
	return data

static func network(host: Node) -> String:
	var config: Dictionary = host.startup.disk.config
	if not Media.lan_up(host) and config.wifi and config.ssid:
		return "Wi-Fi • "+config.ssid
	return "Ethernet"

static func active(host: Node) -> int:
	var name := network(host)
	return policy(host.startup.disk).networks.get(name,1 if name in ["Ethernet","Wi-Fi • Office"] else 2)

static func enabled(host: Node) -> bool:
	var disk: Dictionary = host.startup.disk
	return disk.config.firewall if Media.IMAGES[disk.edition].unix else policy(disk).profiles[active(host)].enabled

static func reset(disk: Dictionary) -> void:
	var networks: Dictionary = policy(disk).networks
	disk.config.firewall = true
	disk.config.smb_rule = false
	disk.erase("firewall_policy")
	policy(disk).networks = networks

static func save(disk: Dictionary,rule: Dictionary) -> void:
	var data := policy(disk)
	if not rule.id:
		data.serial += 1
		rule.id = str(data.serial)
		data.rules.append(rule)
	else:
		for i in data.rules.size():
			if data.rules[i].id==rule.id:
				data.rules[i] = rule
				if rule.id=="smb_rule":
					disk.config.smb_rule = rule.enabled
				break

static func valid_ports(value: String) -> bool:
	if value=="" or value=="*":
		return true
	for item in value.split(","):
		var ends := item.strip_edges().split("-")
		if ends.size()>2:
			return false
		for number in ends:
			if not number.is_valid_int() or int(number)<1 or int(number)>65535:
				return false
		if int(ends[0])>int(ends[ends.size()-1]):
			return false
	return true

static func valid_ips(value: String) -> bool:
	if value=="" or value=="*":
		return true
	for part in value.split(","):
		var item := part.strip_edges()
		if item.to_lower()=="localsubnet":
			continue
		var bits := item.get_slice("/",1)
		if item.count("/")>1 or Media.ipv4(item.get_slice("/",0))<0:
			return false
		if "/" in item and (not bits.is_valid_int() or int(bits)<0 or int(bits)>32):
			return false
	return true

static func matches_port(value: String,port: int) -> bool:
	if value=="" or value=="*":
		return true
	for item in value.split(","):
		var ends := item.strip_edges().split("-")
		if int(ends[0])<=port and port<=int(ends[ends.size()-1]):
			return true
	return false

static func matches_ip(value: String,ip: String,local: String,prefix: int) -> bool:
	if value=="" or value=="*":
		return true
	for part in value.split(","):
		var item := part.strip_edges()
		var subnet := item.to_lower()=="localsubnet"
		if subnet and ip=="" and local=="":
			# Direct links in the simulator can operate without a DHCP lease.
			return true
		var bits := prefix if subnet else (int(item.get_slice("/",1)) if "/" in item else 32)
		var base := Media.ipv4(local if subnet else item.get_slice("/",0))
		var address := Media.ipv4(ip)
		if address>=0 and base>=0 and (address>>(32-bits))==(base>>(32-bits)):
			return true
	return false

static func local_address(host: Node) -> String:
	if Media.managed(host):
		var dev := Media.primary(host,host.startup.disk)
		return Media.device_ip(host,dev) if dev else ""
	var cfg: Dictionary = host.startup.disk.config
	if not cfg.dhcp:
		return cfg.ip
	if cfg.get("lease","")!="":
		return cfg.lease
	if Media.physical_uplink(host,cfg)=="":
		return ""
	return "192.168.10.%d" % (30+host.get_instance_id()%210)

static func permits(host: Node,outbound: bool,app: int,protocol: String,port: int,peer: String,record := true) -> bool:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	if Media.IMAGES[disk.edition].unix:
		return Media.Linux.permits(disk,outbound,protocol,port)
	var data := policy(disk)
	var index := active(host)
	var profile: Dictionary = data.profiles[index]
	if not profile.enabled:
		return true
	var local := local_address(host)
	var bits := 24 if cfg.dhcp else int(cfg.prefix)
	var allowed: bool = profile.outbound if outbound else profile.inbound
	var reason := "Zasada domyślna"
	if not outbound and profile.block_all:
		allowed = false
		reason = "Blokuj wszystkie przychodzące"
	else:
		# A stable ephemeral port for the simulated client side of the flow.
		var client := 0 if protocol=="ICMPv4" else 49152
		for rule in data.rules:
			if not rule.enabled or rule.out!=outbound or not (rule.profiles & (1<<index)):
				continue
			if rule.app not in [0,app] or rule.protocol not in ["Dowolny",protocol]:
				continue
			if not matches_port(rule.local_port,client if outbound else port) or not matches_port(rule.remote_port,port if outbound else client):
				continue
			if not matches_ip(rule.remote_ip,peer,local,bits) or not matches_ip(rule.local_ip,local,local,bits):
				continue
			allowed = rule.allow
			reason = rule.name
			if not allowed:
				break
	if record and (profile.accepted if allowed else profile.drops):
		var item := {"allowed":allowed,"out":outbound,"peer":peer,"port":port,"protocol":protocol,"app":app,"profile":index,"reason":reason}
		var log: Array = data.log
		var now := Time.get_datetime_string_from_system(false,true)
		if log and log[0].item==item and log[0].time==now:
			return allowed
		log.push_front({"time":now,"item":item})
		if log.size()>100:
			log.pop_back()
	return allowed

static func service(host: Node,key: String,peer: String) -> bool:
	if Media.Accounts.is_unix(host.startup.disk):
		var disk: Dictionary = host.startup.disk
		if key=="remote": return permits(host,false,2,"TCP",Media.Linux.number(disk,"ssh"),peer,false)
		if key=="ftp" and Media.Linux.number(disk,"vsftpd")!=21: return false
		if key=="web":
			for unit in ["apache2","nginx"]:
				if Media.Linux.active(disk,unit) and permits(host,false,SERVICES.web[0],"TCP",Media.Linux.number(disk,unit),peer,false): return true
			return false
	var spec: Array = SERVICES[key]
	return permits(host,false,spec[0],"UDP" if key in ["dns_service","dhcp_service","routing"] else "TCP",spec[1],peer,false)

static func web(host: Node,record := true) -> bool:
	if host.startup.get("mode")!="system":
		return false
	var cfg: Dictionary = host.startup.disk.config
	return permits(host,true,6,"UDP",53,"192.168.10.1" if cfg.dhcp else cfg.dns,record) and permits(host,true,3,"TCP",443,WEB_IP,record)
