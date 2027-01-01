extends RefCounted
const Appliance := preload("res://scripts/appliance.gd")
## Only the simulated cable graph and in-game wireless associations are visible.
const Media := preload("res://scripts/os_media.gd")
const Firewall := preload("res://scripts/fenora_firewall.gd")
const Hardware := Media.Hardware
const VL := Media.VL
const Rules := preload("res://scripts/vlan_rules.gd")
const Routes := Media.Routes
const Routing := Media.Linux.Routing

static func association(host: Node) -> String:
	if host.startup.get("mode")!="system":
		return ""
	var config: Dictionary = host.startup.disk.config
	if Media.carrier(host,"wlan0"):
		return config.ssid
	return ""

static func address(host: Node) -> String:
	return Firewall.local_address(host)

static func ping(host: Node,target: String) -> String:
	if target in ["1.1.1.1","8.8.8.8","8.8.4.4","9.9.9.9","192.168.10.1"] and Media.uplink(host,host.startup.disk.config,target) and Firewall.permits(host,true,11,"ICMPv4",0,target):
		return "Odpowiedź z "+target+"    bajtów=32    czas=16 ms"
	for dev in Media.interfaces(host):
		if not Media.carrier(host,dev): continue
		var ip := Media.device_ip(host,dev) if Media.managed(host) else address(host)
		for edge in VL.edges(host,dev):
			if edge.gateway==target and VL.in_subnet(ip,target,edge.prefix) and Firewall.permits(host,true,11,"ICMPv4",0,target):
				return "Odpowiedź z "+target+"    bajtów=32    czas<1 ms"
	if VL.Subnet.unicast(target) and ping_transit(host,target) and Firewall.permits(host,true,11,"ICMPv4",0,target):
		return "Odpowiedź z "+target+"    bajtów=32    czas=2 ms"
	if target in ["127.0.0.1","localhost"]:
		return "Odpowiedź z 127.0.0.1    <1 ms"
	for entry in scan(host,false):
		if entry.has("pair"):
			var local: Dictionary = entry.pair
			for path in entry.paths:
				if path.to_ip==target: local = path
			if not Rules.allows(local,"ICMP",0): continue
			if not local.same and not local.has("via") and (Media.managed(host) or Media.managed(instance_from_id(entry.id))): continue
			entry.info = local.to_ip
		if target!=entry.info and target!=entry.name.to_lower():
			continue
		var ip: String = entry.info
		if Media.ipv4(ip)<0 or not Firewall.permits(host,true,11,"ICMPv4",0,ip):
			break
		if entry.has("id") and not Firewall.permits(instance_from_id(entry.id),false,11,"ICMPv4",0,entry.pair.get("translated",entry.pair.from_ip)):
			break
		if entry.has("id") or entry.has("printer_id") or entry.has("management_id") and local_appliance(host,entry):
			return "Odpowiedź z "+ip+"    bajtów=32    czas<1 ms"
	return "Upłynął limit czasu żądania."

# A transit interface answers only when the echo reply can reach the source.
static func ping_transit(host: Node,target: String) -> bool:
	for src in lan_edges(host):
		var path := Routes.walk(src.unit,src.edge.vid,target,false)
		if not path.has("id") or not Rules.allows({"hops":path.hops,"to_ip":target},"ICMP",0): continue
		var last: Node = instance_from_id(path.id)
		if VL.interface_ip(last,path.vid)==target:
			if Routes.reaches(Routes.walk(last,0,src.ip,false),src.edge): return true
		elif Routes.connected(last,target)==path.vid:
			var peer := Routes.neighbor(last,target)
			if peer and Routes.reaches(Routes.walk(instance_from_id(peer.id),0,src.ip,false),src.edge): return true
	return false

static func describe(unit: Node,peer := "") -> Dictionary:
	if unit.is_in_group("office_printers"):
		if not unit.connected():
			return {}
		return {"printer_id":unit.get_instance_id(),"name":unit.device_type,"type":"Drukarka","info":unit.ip,"detail":"IPP   •   "+unit.status()}
	if unit.is_in_group("system_hosts"):
		if unit.startup.get("mode")!="system":
			return {}
		var disk: Dictionary = unit.startup.disk
		var config: Dictionary = disk.config
		var ip := address(unit)
		if ip=="":
			ip = "Brak DHCP"
		var services := []
		for role in ["files","web","directory","dns_service","dhcp_service","remote","ftp","vpn","routing","iscsi","rds"]:
			if config.get(role,false) and Firewall.service(unit,role,peer):
				services.append({"files":"Pliki","web":"WWW","directory":"Katalog","dns_service":"DNS","dhcp_service":"DHCP","remote":"Pulpit zdalny","ftp":"FTP","vpn":"VPN","routing":"Routing","iscsi":"iSCSI","rds":"RDS"}[role])
		if Media.Accounts.is_unix(disk):
			services.erase("Pulpit zdalny")
			services.erase("FTP")
			for key in ["ssh","vsftpd","rsyslog","openvpn","wg-quick@wg0","chrony"]:
				var spec: Array = Media.Linux.UNITS[key]
				if Media.Linux.active(disk,key) and Firewall.permits(unit,false,0,spec[1],Media.Linux.number(disk,key),peer,false):
					services.append(Media.Linux.value(disk,key).to_upper().replace("BOTH","FTP / FTPS") if key=="vsftpd" else spec[0])
		var status := ", ".join(services) if services else "Brak aktywnych usług"
		if not services and Firewall.SERVICES.keys().any(func(k): return config.get(k,false)):
			status = "Blokada zapory"
		return {"id":unit.get_instance_id(),"name":config.host,"type":"Serwer" if Media.IMAGES[disk.edition].server else "Komputer","info":ip,"detail":Media.IMAGES[disk.edition].name+"   •   "+status}
	if unit.is_in_group("ap_mounts") and unit.device_type in Hardware.ACCESS_POINTS:
		var ap: Dictionary = Hardware.ACCESS_POINTS[unit.device_type]
		return {"name":ap.model,"type":"Punkt dostępowy","info":ap.wifi,"detail":Hardware.label_of(unit.device_type)}
	var id: String = unit.get_meta("network_id","")
	if id in Hardware.NETWORK:
		var spec: Dictionary = Hardware.NETWORK[id]
		return {"name":spec.model,"type":Hardware.NET_NAMES[spec.kind],"info":"Ethernet","detail":Hardware.label_of(id)}
	return {}

static func port_mbps(unit: Node,dev: String) -> int:
	if not unit.is_in_group("system_hosts"):
		var id: String = unit.get_meta("network_id","")
		if unit.is_in_group("ap_mounts"): id = unit.device_type
		return Hardware.network_mbps(id)
	if dev=="wlan0":
		return Media.Wifi.Bands.adapter_speed(unit)
	if dev=="eth0": return 1000
	# Match PortMap's numbering, including all jacks on each expansion card.
	var index := int(dev.trim_prefix("eth"))-1
	for key in unit._slots:
		if key not in ["nic","pcie"]: continue
		var part := Hardware.part(unit._slots[key].comp)
		if part.get("connector")!="RJ45": continue
		if index<part.ports: return Hardware.speed_mbps(part.speed)
		index -= part.ports
	return 1000

static func hop_mbps(a: Node,b: Node,dev: String,other: String,cable: String) -> int:
	var limit: int = Hardware.CABLE_MBPS.get(cable,2400 if cable=="radio" else 1000)
	return mini(limit,mini(port_mbps(a,dev),port_mbps(b,other)))

# Record only wireless hops used by this route. Having a radio while
# downloading over Ethernet must not reserve airtime on the AP.
static func radio_path(host: Node,p: Dictionary,direction: String) -> Array:
	if not p.has("band"): return []
	var mbps := Media.Wifi.Bands.throughput(host,p,Media.Wifi.Bands.adapter_speed(host))
	return [{"station":host.get_instance_id(),"ap":p.device.get_instance_id(),"band":p.band,"mbps":mbps,
		"mac":Media.Wifi.Policy.mac(host),"ssid":p.ssid,"direction":direction}]

# LAN paths are described from the requesting host to its peer. For
# reads, reverse each radio hop to describe the direction of the data.
static func reverse_radios(link: Dictionary) -> Array:
	var result := []
	for hop in link.get("radios",[]):
		var reversed: Dictionary = hop.duplicate()
		reversed.direction = "up" if hop.direction=="down" else "down"
		result.append(reversed)
	return result

static func scan(host: Node,discovery := true,forward := true) -> Array:
	var result := []
	if not host.is_inside_tree():
		return result
	if not association(host) and not Media.lan_up(host):
		return result
	var source := address(host)
	# AP clients enter a specific local VID. Never join clients just because
	# their SSID strings match on unrelated physical devices.
	var associations := {}
	var stations := {}
	var office := []
	var connected := {}
	for station in host.get_tree().get_nodes_in_group("system_hosts"):
		if station.startup.get("mode")!="system" or not Media.has_radio(station): continue
		var profile := Media.Wifi.active(station)
		if not profile: continue
		associations[station] = profile
		if station==host: connected = profile
		if not profile.device:
			office.append(station)
			continue
		var key := [profile.device,profile.vid]
		if not stations.has(key): stations[key] = []
		stations[key].append(station)
	# Walk each originating interface separately. A computer terminates the path.
	var queue := [[host,"","",40000,false,1,"","",{}]]
	var seen := {}
	var indexed := {}
	while queue:
		var step: Array = queue.pop_front()
		var device: Node = step[0]
		var src: String = step[1]
		var dst: String = step[2]
		var mbps: int = step[3]
		var wireless: bool = step[4]
		var vlan: int = step[5]
		var via: String = step[6]
		var return_gw: String = step[7]
		var route: Dictionary = step[8]
		if not is_instance_valid(device): continue
		var token := "%d/%d/%s/%s/%s" % [device.get_instance_id(),vlan,via,return_gw,src]+str(route.get("id",0))+("/"+dst if device.is_in_group("system_hosts") else "")
		if seen.has(token): continue
		seen[token] = true
		if device==host and src: continue
		var info := describe(device,source)
		var bridge := VL.supported(device) or Appliance.kind(device)=="ap"
		var expose := not bridge or (vlan==1 and not via)
		if expose and info and Appliance.kind(device) in Appliance.SYSTEMS and device.get_meta("powered",false):
			info.management_id = device.get_instance_id()
			info.info = Appliance.ip(device)
			info.sources = [src]
			if indexed.has(device): indexed[device].sources.append(src)
		if device!=host and expose:
			if not info: continue
			if via and not info.has("id"): continue
			if info.has("id"):
				var pair := pair_info(host,device,src,dst)
				if via:
					var remote := Media.adapter(device,dst)
					var local := Media.adapter(host,src)
					if not VL.in_subnet(pair.to_ip,return_gw,route.prefix) or remote.gateway!=return_gw: continue
					if not VL.Subnet.same(pair.to_ip,return_gw,Media.prefix(remote)) or not VL.Subnet.same(pair.from_ip,via,Media.prefix(local)): continue
					if VL.Subnet.same(pair.from_ip,pair.to_ip,mini(Media.prefix(local),Media.prefix(remote))): continue
					var gateway: Node = instance_from_id(route.id)
					if Routes.entries(gateway) and (Routes.lookup(gateway,pair.to_ip).has("via") or Routes.lookup(gateway,pair.from_ip).has("via")): continue
					pair.route = route
					pair.via = via
					pair.same = false
				pair.mbps = mbps
				pair.wireless = wireless
				if wireless:
					pair.radios = []
					if src=="wlan0": pair.radios.append_array(radio_path(host,connected,"up"))
					if dst=="wlan0": pair.radios.append_array(radio_path(device,associations.get(device,{}),"down"))
				info.info = pair.to_ip if pair.to_ip else "Brak DHCP"
				info.pair = pair
				if discovery and not Firewall.permits(device,false,5,"UDP",3702,pair.from_ip,false): continue
			if discovery and (info.has("id") or info.has("printer_id")) and not Firewall.permits(host,true,5,"UDP",3702,info.info,false): continue
			if not indexed.has(device):
				result.append(info)
				indexed[device] = info
				if info.has("id"): info.paths = [info.pair]
			elif info.has("id"):
				var existing: Dictionary = indexed[device]
				existing.paths.append(info.pair)
				if info.pair.same and (not existing.pair.same or (existing.pair.wireless and not wireless)):
					existing.info = info.info
					existing.pair = info.pair
			if device.is_in_group("system_hosts") or device.is_in_group("office_printers"): continue
		if device!=host and (not Appliance.value(device,"lan") or (discovery and not Appliance.value(device,"discovery"))): continue
		# An L3 device may emit the packet on another local VID, even on the
		# same trunk. Never forward broadcast discovery or DHCP this way.
		if bridge and forward and not discovery and not via and VL.l3(device) and Appliance.value(device,"ip_routing",false):
			var segments := VL.networks(device)
			var gw: String = segments[vlan].gateway
			var from_ip := Media.device_ip(host,src) if Media.managed(host) else source
			if gw and VL.in_subnet(from_ip,gw,segments[vlan].get("prefix",24)) and Media.adapter(host,src).gateway==gw:
				for n in segments:
					if n!=vlan and segments[n].gateway:
						var hop := {"id":device.get_instance_id(),"src":vlan,"dst":n,"prefix":segments[n].get("prefix",24)}
						queue.append([device,src,dst,mbps,wireless,n,gw,segments[n].gateway,hop])
		var clients: Array = stations.get([device,vlan],[])
		var destination := 1
		if device==host and connected:
			clients = [connected.device] if connected.device else office
			destination = connected.vid
		for neighbor in clients:
			if neighbor!=host and neighbor!=device:
				var speed := hop_mbps(device,neighbor,"wlan0","wlan0","radio")
				var peak := speed
				for endpoint in [device,neighbor]:
					if associations.has(endpoint):
						speed = mini(speed,Media.Wifi.Bands.throughput(endpoint,associations[endpoint],peak))
				queue.append([neighbor,"wlan0" if device==host else src,"wlan0",mini(mbps,speed),true,destination,via,return_gw,route])
		if device!=host or Media.lan_up(device):
			var paths: Array = device.get_meta("lan_paths",[])
			if paths:
				for link in paths:
					if not Media.path_up(device,link): continue
					var peer: Node = instance_from_id(link.id)
					var next := VL.hop(device,link.dev,vlan,peer,link.other)
					if not next: continue
					var speed := mini(link.get("limit",40000),hop_mbps(device,peer,link.dev,link.other,link.get("cable","")))
					queue.append([peer,link.dev if device==host else src,link.other,mini(mbps,speed),wireless,next,via,return_gw,route])
				continue
			if vlan!=1: continue
			for id in device.get_meta("lan_neighbors",[]):
				if is_instance_id_valid(id): queue.append([instance_from_id(id),"eth0" if device==host else src,"eth0",mini(mbps,1000),wireless,1,via,return_gw,route])
	if forward and not discovery:
		append_static_paths(host,result,indexed)
		append_routes(host,result,indexed)
	result.sort_custom(func(a,b):return a.name.naturalnocasecmp_to(b.name)<0)
	return result


static func pair_info(host: Node,peer: Node,src: String,dst: String) -> Dictionary:
	var a := Media.device_ip(host,src) if Media.managed(host) else address(host)
	var b := Media.device_ip(peer,dst) if Media.managed(peer) else address(peer)
	var left := Media.adapter(host,src)
	var right := Media.adapter(peer,dst)
	var bits := maxi(Media.prefix(left),Media.prefix(right))
	var same := false
	if not a or not b: same = a==b and not (Media.managed(host) or Media.managed(peer))
	elif a!=b: same = (Media.ipv4(a)>>(32-bits))==(Media.ipv4(b)>>(32-bits))
	return {"src":src,"dst":dst,"from_ip":a,"to_ip":b,"same":same}

static func path_to(host: Node,peer: Node,target := "",src := "") -> Dictionary:
	for item in scan(host,false):
		if item.get("id")!=peer.get_instance_id(): continue
		if not target and not src: return item.pair
		for path in item.paths:
			if (not target or target==path.to_ip) and (not src or src==path.src): return path
	return {}

static func allowed(host: Node,peer: Node,proto: String,port: int,target := "") -> bool:
	var path := path_to(host,peer,target if Media.ipv4(target)>=0 else "")
	return not path.is_empty() and Rules.allows(path,proto,port)

# Source visible at the destination after POSTROUTING.
static func source_ip(host: Node,peer: Node,target := "") -> String:
	var path := path_to(host,peer,target if Media.ipv4(target)>=0 else "")
	if not path: return address(host)
	return path.get("translated",path.from_ip)

static func remote_ip(host: Node,peer: Node) -> String:
	if not Media.managed(host) and not Media.managed(peer): return address(peer)
	return path_to(host,peer).get("to_ip","")

# Only directly reachable gateways are eligible. Broadcasts, discovery and
# DHCP stay on their original link. A second scan never forwards recursively.
static func gateways(host: Node,entries: Array) -> Array:
	var result := []
	for entry in entries:
		if not entry.has("id"): continue
		var router: Node = instance_from_id(entry.id)
		var disk: Dictionary = router.startup.disk
		if disk.edition!="luna_srv" or not disk.lunaris.get("ip_forward",false) or not Media.managed(router): continue
		for path in entry.paths:
			if not path.same or not path.to_ip or path.dst not in Media.interfaces(router): continue
			if Media.adapter(host,path.src).gateway==path.to_ip:
				result.append({"router":router,"path":path})
	return result

static func shared_gateway(host: Node,target: String) -> Dictionary:
	for gateway in gateways(host,scan(host,false,false)):
		var router: Node = gateway.router
		var disk: Dictionary = router.startup.disk
		var path: Dictionary = gateway.path
		if not Media.physical_uplink(router,disk.config): continue
		var wan := Media.primary(router,disk)
		if not Routing.passes(disk.lunaris,path.dst,wan,path.from_ip,target): continue
		if Routing.masquerade(disk.lunaris,wan,path.from_ip,target):
			return gateway
	return {}

static func shared_uplink(host: Node,target: String) -> String:
	var gateway := shared_gateway(host,target)
	if not gateway: return ""
	return "Wi-Fi • "+host.startup.disk.config.ssid if gateway.path.src=="wlan0" else "Ethernet"

# Trace the active uplink to an ISP router, never forwarding through a workstation.
static func wired_internet(start: Node,dev: String,limit: int,wireless: bool,start_vlan := 1) -> Dictionary:
	var queue := [[start,limit,start_vlan]]
	var seen := {}
	while queue:
		var step: Array = queue.pop_front()
		var unit: Node = step[0]
		var vlan: int = step[2]
		if seen.has([unit,vlan]): continue
		seen[[unit,vlan]] = true
		var spec: Dictionary = Hardware.NETWORK.get(unit.get_meta("network_id",""),{})
		if not Appliance.value(unit,"wan"): continue
		if spec.get("kind")=="router":
			if vlan!=1 and not VL.networks(unit)[vlan].gateway: continue
			return {"isp":unit.get_instance_id(),"wan":Appliance.wan(unit),"mbps":step[1],"wireless":wireless}
		if unit!=start and spec.get("kind") not in ["switch","firewall"]: continue
		if spec.get("kind")=="firewall" and vlan!=1 and VL.networks(unit)[vlan].gateway:
			queue.append([unit,step[1],1])
		for link in unit.get_meta("lan_paths",[]):
			if unit==start and dev and link.dev!=dev: continue
			if not Media.path_up(unit,link): continue
			var peer: Node = instance_from_id(link.id)
			var next := VL.hop(unit,link.dev,vlan,peer,link.other)
			if not next: continue
			var speed := mini(link.get("limit",40000),hop_mbps(unit,peer,link.dev,link.other,link.get("cable","")))
			queue.append([peer,mini(step[1],speed),next])
	return {}

static func direct_internet(host: Node,uplink: String) -> Dictionary:
	if uplink=="Ethernet":
		var dev := Media.primary(host,host.startup.disk) if Media.managed(host) else ""
		if not host.get_meta("lan_paths",[]):
			return {"isp":0,"wan":Hardware.OFFICE_MBPS,"mbps":port_mbps(host,"eth0"),"wireless":false}
		for nic in host.get_meta("vlan_edges",{}):
			if dev and dev!=nic or not Media.carrier(host,nic): continue
			var routed := Routes.internet(host,nic,Media.adapter(host,nic),"203.0.113.10")
			if routed.has("isp"):
				routed.mbps = mini(routed.mbps,port_mbps(host,nic))
				return routed
		return wired_internet(host,dev,40000,false)
	var p := Media.Wifi.active(host)
	if not p: return {}
	var peak := port_mbps(host,"wlan0")
	if p.device: peak = mini(peak,port_mbps(p.device,"wlan0"))
	var radio := Media.Wifi.Bands.throughput(host,p,peak)
	if not p.device: return {"isp":0,"wan":Hardware.OFFICE_MBPS,"mbps":radio,"wireless":true}
	var route := Routes.internet(host,"wlan0",Media.adapter(host,"wlan0"),"203.0.113.10")
	if route.has("blocked"): return {}
	if route: route.mbps = mini(route.mbps,radio)
	else: route = wired_internet(p.device,"",radio,true,p.vid)
	if route: route.radios = radio_path(host,p,"down")
	return route

static func internet_path(host: Node) -> Dictionary:
	var config: Dictionary = host.startup.disk.config
	var direct := Media.physical_uplink(host,config)
	if direct: return direct_internet(host,direct)
	if not Media.uplink(host,config): return {}
	var gateway := shared_gateway(host,"203.0.113.10")
	if not gateway: return {}
	var router: Node = gateway.router
	var route := direct_internet(router,Media.physical_uplink(router,router.startup.disk.config))
	if route:
		route.radios = route.get("radios",[])+reverse_radios(gateway.path)
		route.mbps = mini(route.mbps,gateway.path.mbps)
		route.wireless = route.wireless or gateway.path.wireless
	return route

# Only hosts with a reachable gateway participate in routed unicast.
# A route never extends a broadcast domain or makes remote management local.
static func lan_edges(host: Node) -> Array:
	var result := []
	for dev in Media.interfaces(host):
		if not Media.carrier(host,dev): continue
		var cfg := Media.adapter(host,dev)
		var ip: String = cfg.get("lease","") if cfg.dhcp else cfg.ip
		if not ip: continue
		for edge in VL.edges(host,dev):
			if not Routes.matches(edge,cfg,ip) or not is_instance_id_valid(edge.id): continue
			var speed := mini(port_mbps(host,dev),edge.get("mbps",40000))
			var radios := []
			if dev=="wlan0":
				var p := Media.Wifi.active(host)
				radios = radio_path(host,p,"up")
				if radios: speed = mini(speed,radios[0].mbps)
			result.append({"edge":edge,"unit":instance_from_id(edge.id),"ip":ip,"dev":dev,
				"bits":Media.prefix(cfg),"mbps":speed,"radios":radios})
	return result

static func append_static_paths(host: Node,result: Array,indexed: Dictionary) -> void:
	var origins := lan_edges(host).filter(func(e): return not Routes.entries(e.unit).is_empty())
	if not origins: return
	for peer in host.get_tree().get_nodes_in_group("system_hosts"):
		if peer==host or peer.startup.get("mode")!="system": continue
		for dest in lan_edges(peer):
			for src in origins:
				if VL.Subnet.same(src.ip,dest.ip,src.bits) or VL.Subnet.same(src.ip,dest.ip,dest.bits): continue
				if not Routes.lookup(src.unit,dest.ip).has("via"): continue
				var path := Routes.walk(src.unit,src.edge.vid,dest.ip,false)
				if not Routes.reaches(path,dest.edge): continue
				var back := Routes.walk(dest.unit,dest.edge.vid,src.ip,false)
				if not Routes.reaches(back,src.edge): continue
				var pair := {"src":src.dev,"dst":dest.dev,"from_ip":src.ip,"to_ip":dest.ip,
					"via":src.edge.gateway,"same":false,"hops":path.hops,"radios":src.radios+reverse_radios(dest),
					"wireless":src.dev=="wlan0" or dest.dev=="wlan0",
					"mbps":mini(mini(src.mbps,dest.mbps),mini(path.mbps,back.mbps))}
				if not indexed.has(peer):
					var entry := describe(peer,src.ip)
					entry.pair = pair
					entry.info = dest.ip
					entry.paths = []
					indexed[peer] = entry
					result.append(entry)
				indexed[peer].paths.append(pair)

static func append_routes(host: Node,result: Array,indexed: Dictionary) -> void:
	for gateway in gateways(host,result):
		var router: Node = gateway.router
		var data: Dictionary = router.startup.disk.lunaris
		var incoming: Dictionary = gateway.path
		for entry in scan(router,false,false):
			if not entry.has("id") or entry.id==host.get_instance_id(): continue
			var peer: Node = instance_from_id(entry.id)
			if peer in indexed: continue
			for outgoing in entry.paths:
				if not outgoing.same or not outgoing.to_ip or outgoing.src not in Media.interfaces(router): continue
				if not Routing.passes(data,incoming.dst,outgoing.src,incoming.from_ip,outgoing.to_ip): continue
				var nat := Routing.masquerade(data,outgoing.src,incoming.from_ip,outgoing.to_ip)
				if not nat and Media.adapter(peer,outgoing.dst).gateway!=outgoing.from_ip: continue
				var path := {"src":incoming.src,"dst":outgoing.dst,"from_ip":incoming.from_ip,"to_ip":outgoing.to_ip,"same":false,"via":incoming.to_ip}
				path.radios = incoming.get("radios",[])+outgoing.get("radios",[])
				path.mbps = mini(incoming.mbps,outgoing.mbps)
				path.wireless = incoming.wireless or outgoing.wireless
				if nat: path.translated = outgoing.from_ip
				entry.pair = path
				entry.paths = [path]
				entry.info = outgoing.to_ip
				indexed[peer] = entry
				result.append(entry)
				break

static func local_appliance(host: Node,entry: Dictionary) -> bool:
	for dev in entry.sources:
		var adapter := Media.adapter(host,dev)
		var src := Media.device_ip(host,dev) if Media.managed(host) else address(host)
		var unit: Node = instance_from_id(entry.management_id)
		var bits := maxi(Media.prefix(adapter),Appliance.value(unit,"management_prefix",24))
		if Media.ipv4(src)>=0 and src!=entry.info and bits<=32 and (Media.ipv4(src)>>(32-bits))==(Media.ipv4(entry.info)>>(32-bits)):
			return true
	return false

# Numeric HTTPS is local. No DNS, simulated ISP or discovery broadcast needed.
static func management_target(host: Node,ip: String) -> Dictionary:
	if not Firewall.permits(host,true,3,"TCP",443,ip,false):
		return {"error":"Zapora komputera blokuje HTTPS (TCP 443)."}
	var found := {}
	for entry in scan(host,false,false):
		if entry.info!=ip: continue
		if found: return {"error":"Konflikt adresów IP. Zmień adres przez konsolę."}
		found = entry
	if not found.has("management_id"): return {}
	if not local_appliance(host,found):
		return {"error":"Sprawdź adres IPv4 komputera i podsieć urządzenia."}
	return {"unit":instance_from_id(found.management_id)}
