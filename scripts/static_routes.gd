extends RefCounted
## IPv4 routes inside the simulated LAN. Store only prefixes and next-hop IPs
## in firmware. Neighbor IDs and speeds come from the live 802.1Q graph.
const VL := preload("res://scripts/vlan.gd")
const Config := VL.Config
const Subnet := VL.Subnet
const DEFAULT := "0.0.0.0/0"
const HELP := "ip route SIEĆ/PREFIKS BRAMA   •   no ip route SIEĆ/PREFIKS"

static func entries(unit: Node) -> Dictionary:
	return Config.value(unit,"static_routes",{})

static func learned(unit: Node) -> Dictionary:
	return unit.get_meta("ospf_routes",{})

static func has_routes(unit: Node) -> bool:
	return not entries(unit).is_empty() or not learned(unit).is_empty()

static func parse(raw: String) -> String:
	if raw=="default": return DEFAULT
	var parts := raw.replace(" ","/").split("/")
	if parts.size()!=2: return ""
	var ip := parts[0]
	var bits := -1
	if parts[1].is_valid_int() and parts[1].length()<=2 and str(int(parts[1]))==parts[1]:
		bits = int(parts[1])
	else:
		var mask := Subnet.number(parts[1])
		for i in 33:
			if Subnet.mask(i)==mask: bits = i
	if bits<0 or bits>32 or Subnet.number(ip)<0: return ""
	if bits>0 and not Subnet.unicast(ip): return ""
	if Subnet.network(ip,bits).get_slice("/",0)!=ip: return ""
	return Subnet.network(ip,bits)

static func connected(unit: Node,ip: String) -> int:
	for vid in VL.networks(unit):
		var gw := VL.interface_ip(unit,vid)
		if gw and Subnet.same(gw,ip,VL.networks(unit)[vid].get("prefix",24)): return vid
	return 0

static func neighbor(unit: Node,via: String) -> Dictionary:
	var vid := connected(unit,via)
	if not vid: return {}
	var peer: Dictionary = unit.get_meta("vlan_peers",{}).get([vid,via],{})
	if not peer or not is_instance_id_valid(peer.id): return {}
	return peer

static func save(unit: Node,text: String,previous := "",remove := false) -> String:
	if not VL.l3(unit): return VL.L2_ONLY
	var args := text.to_lower().split(" ",false)
	var via := ""
	if not remove or args.size()==3 or (args.size()==2 and ("/" in args[0] or args[0]=="default")):
		if args.size()<2: return HELP
		via = args[-1]
		args = args.slice(0,-1)
	var dest := parse(" ".join(args))
	if not dest: return "Wpisz adres sieci i maskę, np. 10.20.0.0/24 lub 0.0.0.0/0."
	var table := entries(unit).duplicate()
	if remove:
		if not table.has(dest) or via and via!=table[dest]: return "Nie ma takiej trasy."
		table.erase(dest)
	else:
		if previous and not table.has(previous): return "Trasa już nie istnieje."
		if previous and previous!=dest and table.has(dest): return "Taka trasa już istnieje."
		var vid := connected(unit,via)
		if not vid or via==Config.ip(unit) or not VL.in_subnet(via,VL.interface_ip(unit,vid),VL.networks(unit)[vid].get("prefix",24)):
			return "Podaj adres innej bramy w bezpośrednio podłączonej podsieci."
		for n in VL.networks(unit):
			var gw := VL.interface_ip(unit,n)
			if gw and Subnet.network(gw,VL.networks(unit)[n].get("prefix",24))==dest:
				return "Ta sieć jest już podłączona bezpośrednio."
		if previous: table.erase(previous)
		table[dest] = via
	Config.set_option(unit,"static_routes",table)
	return ""

# Longest prefix wins. A connected network wins a tie. Never silently
# fall back to a less specific route when a configured next hop goes down.
static func lookup(unit: Node,ip: String) -> Dictionary:
	var vid := connected(unit,ip)
	var best: int = VL.networks(unit)[vid].get("prefix",24) if vid else -1
	var result := {"vid":vid} if vid else {}
	var table := entries(unit)
	for dest in table:
		var parts: PackedStringArray = dest.split("/")
		var bits := int(parts[1])
		if bits>best and Subnet.same(parts[0],ip,bits):
			best = bits
			result = {"vid":connected(unit,table[dest]),"via":table[dest]}
	for dest in learned(unit):
		var route: Dictionary = learned(unit)[dest]
		if route.bits>best and Subnet.same(route.network,ip,route.bits):
			best = route.bits
			result = {"vid":route.vid,"via":route.via,"cost":route.cost,"protocol":"ospf"}
	return result

static func report(unit: Node) -> Array:
	var result := []
	for dest in entries(unit):
		var via: String = entries(unit)[dest]
		var status := "VLAN "+str(connected(unit,via)) if neighbor(unit,via) else "brama niedostępna"
		result.append(("S*  " if dest==DEFAULT else "S   ")+dest+"   via "+via+"   "+status)
	return result

# Stop at the final directly connected VLAN or at a router's simulated ISP.
# Each hop is resolved afresh, including the independent return path.
static func walk(unit: Node,ingress: int,target: String,wan: bool) -> Dictionary:
	var seen := {}
	var hops := []
	var speed := 40000
	while not seen.has(unit):
		seen[unit] = true
		if not Config.value(unit,"lan") or (wan and not Config.value(unit,"wan")): return {}
		var route := lookup(unit,target)
		var router := Config.kind(unit)=="router"
		if not route:
			if wan and router:
				return {"isp":unit.get_instance_id(),"wan":Config.wan(unit),"mbps":speed,"hops":hops}
			return {}
		if not route.vid: return {}
		if ingress and ingress!=route.vid:
			if not Config.value(unit,"ip_routing",false): return {}
			hops.append({"id":unit.get_instance_id(),"src":ingress,"dst":route.vid})
		if not route.has("via"):
			return {"id":unit.get_instance_id(),"vid":route.vid,"mbps":speed,"hops":hops}
		if Config.kind(unit)=="switch" and not Config.value(unit,"ip_routing",false): return {}
		var peer := neighbor(unit,route.via)
		if not peer or (wan and not peer.wan): return {}
		speed = mini(speed,peer.mbps)
		unit = instance_from_id(peer.id)
		ingress = peer.vid
	return {}

static func reaches(path: Dictionary,edge: Dictionary) -> bool:
	return path.get("id")==edge.id and path.vid==edge.vid

static func matches(edge: Dictionary,cfg: Dictionary,ip: String) -> bool:
	return not edge.wan and edge.gateway==cfg.gateway and VL.in_subnet(ip,edge.gateway,edge.prefix) and Subnet.same(ip,edge.gateway,int(cfg.get("prefix",24)))

# Empty means normal directly attached WAN handling still applies.
static func internet(host: Node,dev: String,cfg: Dictionary,target: String) -> Dictionary:
	var ip: String = cfg.get("lease","") if cfg.dhcp else cfg.ip
	if not ip: return {}
	for edge in VL.edges(host,dev):
		if not matches(edge,cfg,ip) or not is_instance_id_valid(edge.id): continue
		var gateway: Node = instance_from_id(edge.id)
		if not has_routes(gateway) or not lookup(gateway,target).has("via"): continue
		if not edge.get("wan_pass",true): return {"blocked":true}
		var route := walk(gateway,edge.vid,target,true)
		if not route.has("isp"): return {"blocked":true}
		var back := walk(instance_from_id(route.isp),0,ip,true)
		if not reaches(back,edge): return {"blocked":true}
		if route.hops:
			var rules = load("res://scripts/vlan_rules.gd")
			var is_ping := target!="203.0.113.10"
			if not rules.allows({"hops":route.hops,"to_ip":target},"ICMP" if is_ping else "TCP",0 if is_ping else 443): return {"blocked":true}
		route.mbps = mini(edge.get("mbps",40000),mini(route.mbps,back.mbps))
		route.wireless = dev=="wlan0"
		return route
	return {}
