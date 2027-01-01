extends RefCounted
## Networking commands operate on the simulated host and cable graph only.
const Server := preload("res://scripts/server_roles.gd")
const Media := Server.Media
const Net := Server.Net
const Linux := Media.Linux
const KEYS := ["ip","prefix","dhcp","gateway","dns"]
const VERBS := ["sysctl","netplan","ip","nmcli","hostname","hostnamectl","resolvectl","ifconfig","dhclient"]

static func needs_root(a: Array) -> bool:
	match a[0]:
		"sysctl": return a.slice(1) not in [[Linux.Routing.KEY],["-n",Linux.Routing.KEY]]
		"netplan": return a.size()>1 and a[1] in ["generate","apply"]
		"hostname": return a.size()>1 and a[1] not in ["-I","-s","-f"]
		"hostnamectl": return a.size()>1 and a[1]!="status"
		"nmcli": return a.size()>2 and a[2] not in ["status","show","wifi","list"] or "connect" in a
		"ip": return a.size()>2 and a[2] in ["set","add","del","replace","flush"]
	return false

static func interfaces(host: Node) -> Array:
	return Media.interfaces(host)

static func up(cfg: Dictionary,dev: String) -> bool:
	return cfg.wifi if dev=="wlan0" else not cfg.get("lan_disabled",false) and dev not in cfg.get("ports_down",[])

static func connected(host: Node,dev: String) -> bool:
	return Media.carrier(host,dev)

static func primary(host: Node) -> String:
	return Media.primary(host,host.startup.disk)

static func profile(cfg: Dictionary) -> Dictionary:
	var p := {}
	for key in KEYS: p[key] = cfg[key]
	return p

static func apply(host: Node,dev: String,settings: Dictionary,save: bool) -> String:
	var disk: Dictionary = host.startup.disk
	var data: Dictionary = disk.lunaris
	var issue := Media.Plan.validate(settings)
	if issue: return issue
	for key in data.adapters:
		var other: Dictionary = data.adapters[key]
		if dev!=key and not other.dhcp and not settings.dhcp and other.ip==settings.ip: return "Powtórzony adres IPv4."
	if save:
		data.profiles[dev] = settings.duplicate(true)
		data.saved_adapters[dev] = settings.duplicate(true)
	data.adapters[dev] = settings.duplicate(true)
	Media.sync_primary(host,disk)
	if settings.dhcp: Server.renew(host,dev)
	Media.log_event(disk,"Sieć • "+dev+" • "+("DHCP" if settings.dhcp else settings.ip+"/"+settings.prefix))
	return dev+"    "+("DHCP" if settings.dhcp else "static")+"    "+Media.device_ip(host,dev)

static func netplan(host: Node,args: Array) -> String:
	var disk: Dictionary = host.startup.disk
	if disk.edition!="luna_srv": return "Netplan jest dostępny w Lunaris Server."
	var files := Media.Plan.sources(disk)
	if args==["netplan","get"]:
		var lines := []
		for file in files: lines.append("# "+file+"\n"+files[file].strip_edges())
		return "\n".join(lines)
	if args.size()!=2 or args[1] not in ["generate","apply"]: return "netplan get | sudo netplan generate | sudo netplan apply"
	var parsed := Media.Plan.read(files,interfaces(host))
	if parsed.has("error"): return "Netplan • "+parsed.error
	if args[1]=="generate": return "Netplan • poprawna konfiguracja. Użyj sudo netplan apply."
	Media.install_plan(disk,parsed.profiles,files)
	Media.sync_primary(host,disk)
	for dev in parsed.profiles:
		if parsed.profiles[dev].dhcp and connected(host,dev): Server.renew(host,dev)
	Media.log_event(disk,"Netplan • "+", ".join(parsed.profiles.keys()))
	return "Zastosowano Netplan • "+", ".join(parsed.profiles.keys())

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
	if enabled and disk.lunaris.profiles.has(dev): return apply(host,dev,disk.lunaris.profiles[dev],true)
	if cfg.dhcp and not Media.managed(host) and (cfg.has("vlan_binding") or Media.VL.edges(host,dev)):
		Server.renew(host)
	if Media.managed(host): Media.sync_primary(host,disk)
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
	var lines := []
	var cmd: String = a[0]
	if cmd=="sysctl": return Linux.Routing.sysctl(data,a.slice(1))
	if cmd=="netplan": return netplan(host,a)
	if cmd in ["hostname","hostnamectl"]:
		if a==["hostname","-I"]:
			for dev in devices:
				var addr := Media.device_ip(host,dev)
				if addr and addr not in lines and up(cfg,dev): lines.append(addr)
			return " ".join(lines)
		if a.size()==1 or a[1] in ["-s","-f","status"]:
			return cfg.host if cmd=="hostname" else "Static hostname: "+cfg.host+"\nOperating System: "+Media.IMAGES[disk.edition].name
		if not (cmd=="hostname" and a.size()==2 or cmd=="hostnamectl" and a.size()==3 and a[1] in ["set-hostname","hostname"]): return "hostnamectl set-hostname NAZWA"
		var name: String = a.back()
		if not Media.valid_name(name): return "Niepoprawna nazwa hosta."
		cfg.host = name
		if cmd=="hostnamectl": data.files["/etc/hostname"] = name+"\n"
		Media.log_event(disk,"hostname • "+name)
		return name
	if cmd=="resolvectl":
		for dev in devices:
			var p := Media.adapter(host,dev)
			if p.dns: lines.append(dev+"    DNS Servers: "+(" ".join(p.servers) if p.get("servers",[]) else p.dns))
		return "\n".join(lines)
	if cmd=="dhclient":
		var dev: String = a[1] if a.size()>1 else active
		if dev not in devices or not connected(host,dev): return "Brak łącza."
		if not Media.adapter(host,dev).dhcp:
			var p := profile(Media.adapter(host,dev))
			p.dhcp = true
			return apply(host,dev,p,false)
		return Server.renew(host,dev)
	if cmd=="ifconfig": a = ["ip","addr"]
	if a[0]=="ip":
		if a.size()<2: return "ip address | link | route"
		if a[1] in ["route","r"]:
			if a.size()==2 or a[2]=="show":
				for dev in devices:
					var p := Media.adapter(host,dev)
					var addr := Media.device_ip(host,dev)
					if not addr or not up(cfg,dev): continue
					var bits := Media.prefix(p)
					var net := Media.ipv4(addr) & (-1<<(32-bits))
					var prefix := "%d.%d.%d.%d/%d" % [(net>>24)&255,(net>>16)&255,(net>>8)&255,net&255,bits]
					lines.append(prefix+" dev "+dev+" src "+addr)
					if p.gateway: lines.append("default via "+p.gateway+" dev "+dev+" metric "+str(p.get("metric",100)))
				return "\n".join(lines) if lines else "Brak tras."
			if a.size() in [6,8] and a[2] in ["add","replace"] and a.slice(3,5)==["default","via"]:
				var dev: String = a[7] if a.size()==8 else active
				if dev not in devices: return "Nieznany interfejs."
				var p := profile(Media.adapter(host,dev))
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
			var p := profile(Media.adapter(host,a[5]))
			var issue := set_ip(p,a[3])
			if issue: return issue
			if Media.Plan.validate(p).begins_with("Brama"): p.gateway = ""
			return apply(host,a[5],p,false)
		if a.size()>2 and a[2] not in ["show","dev","list"]: return "ip addr show | ip addr add IPv4/24 dev eth0"
		var filter: String = a.back() if a.size()>2 and a.back() not in ["show","list"] else ""
		if not filter or filter=="lo": lines.append("1: lo: <LOOPBACK,UP>    inet 127.0.0.1/8")
		for dev in devices:
			if filter and filter!=dev: continue
			lines.append("%d: %s: <%s> state %s" % [2+devices.find(dev),dev,"UP" if up(cfg,dev) else "DOWN","UP" if connected(host,dev) else "DOWN"])
			var p := Media.adapter(host,dev)
			var addr := Media.device_ip(host,dev)
			if a[1]!="link" and addr and (Media.managed(host) or dev==active):
				lines.append("    inet "+addr+"/"+str(Media.prefix(p))+(" dynamic" if p.dhcp else " static"))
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
				var p: Dictionary = data.profiles.get(dev,profile(Media.adapter(host,dev)))
				lines.append("    "+("ipv4.method auto" if p.dhcp else "ipv4.addresses "+p.ip+"/"+p.prefix+"  gateway "+p.gateway+"  dns "+p.dns))
		return "\n".join(lines)
	if a[2]=="wifi":
		if not "wlan0" in devices: return "Brak karty Wi-Fi."
		if a.size()==3 or a[3]=="list":
			var current := Media.Wifi.active(host)
			lines.append("  SSID                     RSSI      SECURITY    AP")
			for p in Media.Wifi.visible(host):
				var selected: bool = current and current.device==p.device and current.ssid==p.ssid and current.get("band")==p.get("band")
				lines.append("%s %-24s %d dBm   %-10s  %s" % ["*" if selected else " ",p.ssid,p.dbm,Media.Wifi.LABEL[p.mode],Media.Wifi.station_label(p)+("  %s  kanał %d  %d MHz" % [Media.Wifi.Bands.label(p.band),p.channel,p.width] if p.has("band") else "")])
			return "\n".join(lines) if lines.size()>1 else "Brak sieci w zasięgu."
		if a[3]=="connect" and (a.size()==5 or a.size()==7 and a[5]=="password"):
			var error := Media.Wifi.join(host,a[4],a[6] if a.size()==7 else "")
			if error: return error
			return link(host,"wlan0",true)
		return "nmcli dev wifi connect SSID [password HASŁO]"
	if a.size()<4 or a[3] not in devices: return "Nieznany interfejs."
	var dev: String = a[3]
	if a[2] in ["up","down","connect","disconnect"]: return link(host,dev,a[2] in ["up","connect"])
	if a[2] in ["mod","modify"] and a.size()>=6 and a.size()%2==0:
		var p: Dictionary = data.profiles.get(dev,profile(Media.adapter(host,dev))).duplicate()
		for i in range(4,a.size(),2):
			match a[i]:
				"ipv4.method":
					if a[i+1] not in ["auto","manual"]: return "Wybierz auto lub manual."
					p.dhcp = a[i+1]=="auto"
				"ipv4.addresses":
					var issue := set_ip(p,a[i+1])
					if issue: return issue
					if "ipv4.gateway" not in a and Media.Plan.validate(p).begins_with("Brama"): p.gateway = ""
				"ipv4.gateway": p.gateway = a[i+1]
				"ipv4.dns":
					p.dns = a[i+1]
					p.servers = [p.dns] if p.dns else []
				_: return "Nieznane ustawienie IPv4."
		if not p.dhcp and Media.Plan.validate(p): return Media.Plan.validate(p)
		data.profiles[dev] = p
		return "Zapisano profil. Użyj sudo nmcli con up "+dev
	return "nmcli con mod INTERFEJS ipv4.method auto"
