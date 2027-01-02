extends RefCounted
## Simulated 802.1Q. Internally frames carry a local VID, zero on a wire means untagged.
const Wifi := preload("res://scripts/wireless.gd")
const Config := preload("res://scripts/appliance.gd")
const DEFAULT := {1:{"name":"Default","gateway":"","pool":{}}}
const L2_ONLY := "Ten switch obsługuje tylko L2. Użyj switcha L2/L3, routera lub firewalla."
const PORT := {"mode":"access","access":1,"native":1,"allowed":"all"}

static func supported(unit: Node) -> bool:
	return Config.kind(unit) in ["switch","router","firewall"]

static func l3(unit: Node) -> bool:
	return Config.kind(unit) in ["router","firewall"] or Config.Hardware.is_l3_switch(Config.model_id(unit))

static func networks(unit: Node) -> Dictionary:
	return Config.value(unit,"vlans",DEFAULT)

static func port(unit: Node,dev: String) -> Dictionary:
	if Config.kind(unit)=="ap":
		var tags := [1]
		for row in Wifi.profiles(unit): tags.append(row.vid)
		return {"mode":"trunk","native":1,"allowed":"list","ids":tags}
	return Config.value(unit,"switchports",{}).get(dev,PORT)

static func vid(text: String) -> int:
	if not text.is_valid_int() or text.length()>4: return 0
	var n := int(text)
	return n if n>0 and n<4095 else 0

static func allowed_list(text: String) -> Array:
	var result := {}
	for item in text.split(","):
		var bounds := item.split("-")
		var low := vid(bounds[0])
		var high := vid(bounds[-1])
		if not low or high<low or bounds.size()>2: return []
		for n in range(low,high+1):
			result[n] = true
	return result.keys()

static func permits(p: Dictionary,n: int) -> bool:
	return p.allowed=="all" or n in p.ids

static func hop(unit: Node,dev: String,n: int,peer: Node,other: String) -> int:
	var a := port(unit,dev)
	var b := port(peer,other)
	var tag := 0
	if a.mode=="trunk":
		if not permits(a,n): return 0
		if n!=a.native: tag = n
	elif n!=a.access: return 0
	if b.mode=="access": return 0 if tag else b.access
	if tag and tag==b.native: return 0
	var received: int = tag if tag else b.native
	return received if permits(b,received) and (Config.kind(peer)=="ap" or networks(peer).has(received)) else 0

static func pool_text(segment: Dictionary) -> String:
	var p: Dictionary = segment.pool
	return "%s – %s" % [p.first,p.last] if p else "Wyłączony"

const Subnet := preload("res://scripts/subnet.gd")

static func cidr(s: Dictionary) -> String:
	return s.gateway+"/"+str(s.get("prefix",24)) if s.gateway else ""

static func in_subnet(ip: String,gw: String,bits := 24) -> bool:
	return ip!=gw and Subnet.host(ip,bits) and Subnet.same(ip,gw,bits)

static func save_port(unit: Node,dev: String,key: String,text: String) -> String:
	var ports: Dictionary = Config.value(unit,"switchports",{}).duplicate(true)
	var p := port(unit,dev).duplicate(true)
	if key=="mode":
		if text not in ["access","trunk"]: return "Wybierz access lub trunk."
		p.mode = text
	elif key=="allowed":
		text = text.replace(" ","").to_lower()
		var ids := allowed_list(text)
		if text!="all" and not ids: return "Wpisz all lub listę VLAN, np. 1,10,20-22."
		for n in ids:
			if n not in networks(unit): return "Najpierw utwórz VLAN "+str(n)+"."
		p.allowed = text
		p.ids = ids
	elif key in ["native","access"]:
		var n := vid(text)
		if n not in networks(unit): return "Najpierw utwórz ten VLAN (1–4094)."
		p[key] = n
	else: return "Nieznany parametr portu."
	ports[dev] = p
	Config.set_option(unit,"switchports",ports)
	return ""

static func save(unit: Node,n: int,key: String,text := "") -> String:
	if not supported(unit) or n<1 or n>4094: return "Wpisz ID VLAN od 1 do 4094."
	if key in ["gateway","pool"] and not l3(unit): return L2_ONLY
	var table := networks(unit).duplicate(true)
	if key=="add":
		if n in table: return "Taki VLAN już istnieje."
		table[n] = {"name":"VLAN "+str(n),"gateway":"","pool":{}}
	elif not table.has(n): return "Nie ma takiego VLAN-u."
	var s: Dictionary = table[n]
	match key:
		"add","name":
			if key=="name" or text:
				if not text.strip_edges() or text.length()>24: return "Nazwa musi mieć od 1 do 24 znaków."
				s.name = text.strip_edges()
		"delete":
			if n==1: return "VLAN 1 jest domyślny."
			for p in Config.value(unit,"switchports",{}).values():
				if p.access==n or p.native==n or n in p.get("ids",[]):
					return "Usuń VLAN z konfiguracji portów przed skasowaniem."
			for rule in Config.value(unit,"vlan_rules",[]):
				if n in [rule.src,rule.dst]: return "Usuń najpierw reguły dotyczące VLAN-u."
			table.erase(n)
			var ospf: Dictionary = Config.value(unit,"ospf_interfaces",{}).duplicate()
			ospf.erase(n)
			Config.set_option(unit,"ospf_interfaces",ospf)
		"gateway":
			var parsed := Subnet.parse(text)
			if text and not parsed: return "Wpisz adres hosta z maską /1–30 lub maską dziesiętną."
			var gw: String = parsed.get("ip","")
			var bits: int = parsed.get("prefix",24)
			if gw==Config.ip(unit): return "Adres zajęty przez interfejs zarządzania."
			for index in table:
				var other: Dictionary = table[index]
				if index!=n and gw and other.gateway and Subnet.same(gw,other.gateway,mini(bits,other.get("prefix",24))):
					return "Podsieć nakłada się na VLAN "+str(index)+"."
			if s.pool and (s.gateway!=gw or not in_subnet(s.pool.first,gw,bits) or not in_subnet(s.pool.last,gw,bits)):
				return "Najpierw wyłącz lub dostosuj pulę DHCP w tym VLAN-ie."
			for rule in Config.value(unit,"vlan_rules",[]):
				if rule.dst==n and rule.target!="*" and not in_subnet(rule.target,gw,bits):
					return "Najpierw zmień regułę dla "+rule.target+"."
			s.gateway = gw
			s.prefix = bits
		"pool":
			if not s.gateway: return "Najpierw ustaw bramę VLAN."
			if text in ["","off"]: s.pool = {}
			else:
				var args := text.replace("-"," ").split(" ",false)
				if args.size() not in [2,3]: return "Podaj początek i koniec puli oraz opcjonalny DNS."
				var base: String = s.gateway.get_basename()+"."
				var first := base+args[0] if args[0].is_valid_int() else args[0]
				var last := base+args[1] if args[1].is_valid_int() else args[1]
				var dns: String = args[2] if args.size()==3 else s.gateway
				var bits: int = s.get("prefix",24)
				if not in_subnet(first,s.gateway,bits) or not in_subnet(last,s.gateway,bits) or not Subnet.unicast(dns):
					return "Sprawdź zakres w podsieci bramy i adres DNS."
				var a := Subnet.number(first)
				var b := Subnet.number(last)
				if a>b: return "Początek puli musi poprzedzać jej koniec."
				for ip in [s.gateway,Config.ip(unit)]:
					if a<=Subnet.number(ip) and Subnet.number(ip)<=b: return "Zakres obejmuje adres urządzenia."
				s.pool = {"first":first,"last":last,"dns":dns}
		_: return "Nieznane ustawienie VLAN."
	if key in ["pool","delete","gateway"]:
		var leases: Dictionary = unit.get_meta("vlan_leases",{})
		leases.erase(n)
	Config.set_option(unit,"vlans",table)
	return ""

# The built-in office router has a native LAN gateway even before a custom SVI is set.
static func interface_ip(unit: Node,n: int) -> String:
	var address: String = networks(unit)[n].gateway
	if not address and n==1 and Config.kind(unit)=="router": return "192.168.10.1"
	return address

# Advertise only along the local broadcast domain. An address or a trunk
# alone never connects two VLANs. A client on a second NIC has a separate offer.
static func flood(source: Node,n: int,wan: bool) -> void:
	var gw: String = networks(source)[n].gateway if wan else interface_ip(source,n)
	var queue := [[source,n,40000,true]]
	var seen := {}
	while queue:
		var step: Array = queue.pop_front()
		var unit: Node = step[0]
		var local: int = step[1]
		var token := "%d:%d" % [unit.get_instance_id(),local]
		if seen.has(token): continue
		seen[token] = true
		if unit!=source and not Config.value(unit,"lan") and not wan: continue
		if wan and not Config.value(unit,"wan"): continue
		for link in unit.get_meta("lan_paths",[]):
			if not is_instance_id_valid(link.id): continue
			var peer: Node = instance_from_id(link.id)
			if peer==source: continue
			var next := hop(unit,link.dev,local,peer,link.other)
			if not next: continue
			if wan: peer.set_meta("internet",true)
			var speed := mini(step[2],link.get("limit",40000))
			speed = mini(speed,Config.Hardware.CABLE_MBPS.get(link.get("cable",""),1000))
			speed = mini(speed,Config.Hardware.network_mbps(Config.model_id(unit)))
			if not wan and unit==source:
				var active: Dictionary = source.get_meta("vlan_active",{})
				active[n] = maxi(active.get(n,0),mini(speed,Config.Hardware.network_mbps(Config.model_id(peer))))
				source.set_meta("vlan_active",active)
			var wan_pass: bool = step[3] and Config.value(peer,"wan")
			if supported(peer):
				if wan and next==1: peer.set_meta("native_wan",true)
				speed = mini(speed,Config.Hardware.network_mbps(Config.model_id(peer)))
				# Next hops are visible only across a working L2 path, including trunks.
				if not wan and l3(peer) and networks(peer).has(next):
					var address := interface_ip(peer,next)
					if address and in_subnet(gw,address,networks(peer)[next].get("prefix",24)):
						var neighbors: Dictionary = source.get_meta("vlan_peers",{})
						var key := [n,address]
						if not neighbors.has(key): neighbors[key] = {"id":link.id,"vid":next,"mbps":speed,"wan":wan_pass}
						elif neighbors[key].id!=link.id: neighbors[key].id = 0
						source.set_meta("vlan_peers",neighbors)
				queue.append([peer,next,speed,wan_pass])
			else:
				var edges: Dictionary = peer.get_meta("vlan_edges",{})
				if not edges.has(link.other): edges[link.other] = []
				var edge := {"id":source.get_instance_id(),"vid":n,"gateway":gw,"prefix":networks(source)[n].get("prefix",24),"wan":wan,"mbps":speed,"wan_pass":wan_pass}
				if Config.kind(peer)=="ap": edge.local_vid = next
				if edge not in edges[link.other]: edges[link.other].append(edge)
				peer.set_meta("vlan_edges",edges)

static func rebuild(peers: Dictionary) -> void:
	for unit in peers:
		if not l3(unit): continue
		var isp: bool = Config.kind(unit)=="router" and Config.value(unit,"wan")
		if isp: unit.set_meta("internet",true)
		for n in networks(unit):
			if networks(unit)[n].gateway or (n==1 and Config.kind(unit)=="router" and Config.value(unit,"static_routes",{})):
				flood(unit,n,false)
			if isp and (n==1 or networks(unit)[n].gateway): flood(unit,n,true)
	for unit in peers:
		if Config.kind(unit)=="firewall" and unit.get_meta("native_wan",false) and Config.value(unit,"wan"):
			for n in networks(unit):
				if networks(unit)[n].gateway: flood(unit,n,true)

static func edges(host: Node,dev: String) -> Array:
	if dev=="wlan0" and host.is_inside_tree() and host.get("startup"):
		var profile := Wifi.active(host)
		var ap: Node = profile.get("device")
		if not ap or Config.kind(ap)!="ap" or not Config.value(ap,"lan"): return []
		return edges(ap,"").filter(func(edge): return edge.local_vid==profile.vid)
	var links: Dictionary = host.get_meta("vlan_edges",{})
	if dev: return links.get(dev,[])
	var result := []
	for entries in links.values(): result.append_array(entries)
	return result

static func internet(host: Node,dev: String,cfg: Dictionary) -> bool:
	var ip: String = cfg.get("lease","") if cfg.dhcp else cfg.ip
	for edge in edges(host,dev):
		if not edge.wan: continue
		if edge.gateway:
			if cfg.gateway==edge.gateway and in_subnet(ip,edge.gateway,edge.prefix): return true
		elif (cfg.dhcp and not ip) or (cfg.gateway=="192.168.10.1" and ip.begins_with("192.168.10.")): return true
	return false
