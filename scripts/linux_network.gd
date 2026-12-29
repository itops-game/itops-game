extends RefCounted
## Networking commands operate on the simulated host and cable graph only.
const Server := preload("res://scripts/server_roles.gd")
const Media := Server.Media
const Net := Server.Net
const Linux := Media.Linux
const KEYS := ["ip","prefix","dhcp","gateway","dns"]
const VERBS := ["ip","nmcli","hostname","hostnamectl","resolvectl","ifconfig","dhclient"]

static func needs_root(a: Array) -> bool:
	match a[0]:
		"hostname": return a.size()>1 and a[1] not in ["-I","-s","-f"]
		"hostnamectl": return a.size()>1 and a[1]!="status"
		"nmcli": return a.size()>2 and a[2] not in ["status","show","wifi","list"] or "connect" in a
		"ip": return a.size()>2 and a[2] in ["set","add","del","replace","flush"]
	return false

static func interfaces(host: Node) -> Array:
	var result := []
	if host.bios_settings.get("lan",true):
		if host.bios_settings.get("onboard",true): result.append("eth0")
		if host.bios_settings.get("expansion",true):
			var index := 1
			for key in host._slots:
				var slot: Dictionary = host._slots[key]
				if key not in ["nic","pcie"] or Media.Hardware.kind(slot.comp)!="nic" or slot.get("faulty",false): continue
				var part: Dictionary = Media.Hardware.part(slot.comp)
				if part.connector!="RJ45": continue
				for jack in part.ports:
					result.append("eth"+str(index))
					index += 1
	if Media.has_radio(host): result.append("wlan0")
	return result

static func up(cfg: Dictionary,dev: String) -> bool:
	return cfg.wifi if dev=="wlan0" else not cfg.get("lan_disabled",false) and dev not in cfg.get("ports_down",[])

static func connected(host: Node,dev: String) -> bool:
	if dev=="wlan0": return Net.association(host)!=""
	var paths: Array = host.get_meta("lan_paths",[])
	if paths: return paths.any(func(item):return item.dev==dev and Media.path_up(host,item))
	return dev=="eth0" and Media.lan_up(host)

static func primary(host: Node) -> String:
	for dev in interfaces(host):
		if connected(host,dev): return dev
	return ""

static func profile(cfg: Dictionary) -> Dictionary:
	var p := {}
	for key in KEYS: p[key] = cfg[key]
	return p

static func apply(host: Node,dev: String,settings: Dictionary,save: bool) -> String:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	var issue := Media.network_error(settings)
	if issue: return issue
	if save:
		disk.lunaris.profiles[dev] = settings.duplicate()
		disk.lunaris.erase("temporary")
	elif not disk.lunaris.has("temporary"): disk.lunaris.temporary = profile(cfg)
	cfg.merge(settings,true)
	cfg.erase("lease")
	cfg.erase("lease_server")
	if cfg.dhcp_service and (cfg.dhcp or cfg.prefix!="24"): Linux.change(disk,"kea-dhcp4","stop")
	disk.lunaris.files["/etc/resolv.conf"] = "nameserver "+("192.168.10.1" if cfg.dhcp else cfg.dns)+"\n"
	if cfg.dhcp: Server.renew(host)
	Media.log_event(disk,"Sieć • "+dev+" • "+("DHCP" if cfg.dhcp else cfg.ip+"/"+cfg.prefix))
	return dev+"    "+("DHCP" if cfg.dhcp else "static")+"    "+Net.address(host)

static func link(host: Node,dev: String,enabled: bool) -> String:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	if dev=="wlan0": cfg.wifi = enabled
	else:
		if not cfg.has("ports_down"): cfg.ports_down = []
		if enabled:
			cfg.lan_disabled = false
			cfg.ports_down.erase(dev)
		elif dev not in cfg.ports_down: cfg.ports_down.append(dev)
	var current := primary(host)
	if enabled and not current: current = dev
	if current and disk.lunaris.profiles.has(current): return apply(host,current,disk.lunaris.profiles[current],true)
	return dev+(" UP" if enabled else " DOWN")

static func set_ip(p: Dictionary,raw: String) -> String:
	var parts := raw.split("/")
	if parts.size()!=2 or Media.ipv4(parts[0])<0: return "Oczekiwano IPv4/prefiks."
	p.ip = parts[0]
	p.prefix = parts[1]
	p.dhcp = false
	return ""

static func run(host: Node,a: Array) -> String:
	var disk: Dictionary = host.startup.disk
	var cfg: Dictionary = disk.config
	var data: Dictionary = disk.lunaris
	var devices := interfaces(host)
	var active := primary(host)
	var ip := Net.address(host)
	var gateway: String = "192.168.10.1" if cfg.dhcp else cfg.gateway
	var dns: String = "192.168.10.1" if cfg.dhcp else cfg.dns
	var lines := []
	var cmd: String = a[0]
	if cmd in ["hostname","hostnamectl"]:
		if a==["hostname","-I"]: return ip if active else ""
		if a.size()==1 or a[1] in ["-s","-f","status"]:
			return cfg.host if cmd=="hostname" else "Static hostname: "+cfg.host+"\nOperating System: "+Media.IMAGES[disk.edition].name
		if not (cmd=="hostname" and a.size()==2 or cmd=="hostnamectl" and a.size()==3 and a[1] in ["set-hostname","hostname"]): return "hostnamectl set-hostname NAZWA"
		var name: String = a.back()
		if not Media.valid_name(name): return "Niepoprawna nazwa hosta."
		cfg.host = name
		if cmd=="hostnamectl": data.files["/etc/hostname"] = name+"\n"
		Media.log_event(disk,"hostname • "+name)
		return name
	if cmd=="resolvectl": return "DNS Servers: "+dns
	if cmd=="dhclient":
		var dev: String = a[1] if a.size()>1 else active
		if dev not in devices or not connected(host,dev): return "Brak łącza."
		if not cfg.dhcp:
			var p := profile(cfg)
			p.dhcp = true
			return apply(host,dev,p,false)
		return Server.renew(host)
	if cmd=="ifconfig": a = ["ip","addr"]
	if a[0]=="ip":
		if a.size()<2: return "ip address | link | route"
		if a[1] in ["route","r"]:
			if a.size()==2 or a[2]=="show":
				return "default via "+gateway+" dev "+active+" src "+ip if active and ip else "Brak trasy domyślnej."
			if a.size() in [6,8] and a[2] in ["add","replace"] and a.slice(3,5)==["default","via"]:
				var dev: String = a[7] if a.size()==8 else active
				if dev not in devices: return "Nieznany interfejs."
				var p := profile(cfg)
				p.gateway = a[5]
				p.dhcp = false
				return apply(host,dev,p,false)
			return "ip route replace default via ADRES dev eth0"
		if a[1] not in ["link","addr","a","address"]: return "ip addr show"
		if a.size()>2 and a[2]=="set" and a[1]=="link":
			a.erase("dev")
			if a.size()==5 and a[3] in devices and a[4] in ["up","down"]: return link(host,a[3],a[4]=="up")
			return "ip link set dev INTERFEJS up | down"
		if a.size()==6 and a[2] in ["add","replace"] and a[4]=="dev":
			if a[5] not in devices: return "Nieznany interfejs."
			var p := profile(cfg)
			var issue := set_ip(p,a[3])
			if issue: return issue
			if Media.network_error(p).begins_with("Brama"): p.gateway = p.ip.get_basename()+".1"
			return apply(host,a[5],p,false)
		if a.size()>2 and a[2] not in ["show","dev","list"]: return "ip addr show | ip addr add IPv4/24 dev eth0"
		var filter: String = a.back() if a.size()>2 and a.back() not in ["show","list"] else ""
		if not filter or filter=="lo": lines.append("1: lo: <LOOPBACK,UP>    inet 127.0.0.1/8")
		for dev in devices:
			if filter and filter!=dev: continue
			lines.append("%d: %s: <%s> state %s" % [2+devices.find(dev),dev,"UP" if up(cfg,dev) else "DOWN","UP" if connected(host,dev) else "DOWN"])
			if a[1]!="link" and ip and (active==dev or not active and not cfg.dhcp):
				lines.append("    inet "+ip+"/"+("24" if cfg.dhcp else cfg.prefix)+(" dynamic" if cfg.dhcp else " static"))
		return "\n".join(lines) if lines else "Nieznany interfejs."
	if a.size()==1: a.append("device")
	if a[1] in ["d","dev"]: a[1] = "device"
	if a[1] in ["c","con"]: a[1] = "connection"
	if a[1]=="radio" and a.size()==4 and a[2]=="wifi" and a[3] in ["on","off"]:
		if not "wlan0" in devices: return "Brak karty Wi-Fi."
		return link(host,"wlan0",a[3]=="on")
	if a[1] not in ["device","connection"]: return "nmcli device status | nmcli connection show"
	if a.size()<=2 or a[2] in ["status","show"]:
		lines.append("DEVICE     TYPE        STATE           CONNECTION")
		for dev in devices:
			if a.size()>3 and a[3]!=dev: continue
			var state := "connected" if connected(host,dev) else ("disconnected" if up(cfg,dev) else "disabled")
			lines.append("%-10s %-11s %-15s %s" % [dev,"wifi" if dev=="wlan0" else "ethernet",state,cfg.ssid if dev=="wlan0" else dev])
			if a.size()>2 and a[2]=="show":
				var p: Dictionary = data.profiles.get(dev,profile(cfg))
				lines.append("    "+("ipv4.method auto" if p.dhcp else "ipv4.addresses "+p.ip+"/"+p.prefix+"  gateway "+p.gateway+"  dns "+p.dns))
		return "\n".join(lines)
	if a[2]=="wifi":
		if not "wlan0" in devices: return "Brak karty Wi-Fi."
		if a.size()==3 or a[3]=="list": return "\n".join(Media.networks(host).keys())
		if a.size()==5 and a[3]=="connect":
			if a[4] not in Media.networks(host): return "Nie znaleziono sieci."
			cfg.ssid = a[4]
			return link(host,"wlan0",true)
		return "nmcli dev wifi connect SSID"
	if a.size()<4 or a[3] not in devices: return "Nieznany interfejs."
	var dev: String = a[3]
	if a[2] in ["up","down","connect","disconnect"]: return link(host,dev,a[2] in ["up","connect"])
	if a[2] in ["mod","modify"] and a.size()>=6 and a.size()%2==0:
		var p: Dictionary = data.profiles.get(dev,profile(cfg)).duplicate()
		for i in range(4,a.size(),2):
			match a[i]:
				"ipv4.method":
					if a[i+1] not in ["auto","manual"]: return "Wybierz auto lub manual."
					p.dhcp = a[i+1]=="auto"
				"ipv4.addresses":
					var issue := set_ip(p,a[i+1])
					if issue: return issue
				"ipv4.gateway": p.gateway = a[i+1]
				"ipv4.dns": p.dns = a[i+1]
				_: return "Nieznane ustawienie IPv4."
		if not p.dhcp and Media.network_error(p): return Media.network_error(p)
		data.profiles[dev] = p
		return "Zapisano profil. Użyj sudo nmcli con up "+dev
	return "nmcli con mod INTERFEJS ipv4.method auto"
