extends RefCounted
## Simulated OSPFv2. One area per device, a common link-state snapshot
## per topology event and a separate shortest-path tree for each participant.
const Routes := preload("res://scripts/static_routes.gd")
const VL := Routes.VL
const IP4 := VL.Subnet
const Config := VL.Config
const MODES := ["active","passive","off"]
const LABELS := ["Aktywny","Pasywny","Wyłączony"]

static func enabled(unit: Node) -> bool:
	return Config.value(unit,"ospf_process",0)>0

static func rid(unit: Node) -> String:
	return Config.value(unit,"ospf_id",Config.ip(unit))

static func area(unit: Node) -> int:
	return Config.value(unit,"ospf_area",0)

static func neighbors(unit: Node) -> Array:
	return unit.get_meta("ospf_neighbors",[])

static func options(unit: Node,n: int) -> Dictionary:
	return Config.value(unit,"ospf_interfaces",{}).get(n,{})

static func mode(unit: Node,n: int) -> String:
	return options(unit,n).get("mode","active" if Config.value(unit,"ospf_all",true) else "off")

static func cost(unit: Node,n: int,speed := 0) -> int:
	var fixed: int = options(unit,n).get("cost",0)
	if fixed: return fixed
	if not speed: speed = unit.get_meta("vlan_active",{}).get(n,1000)
	return maxi(1,ceili(10000.0/maxi(1,speed)))

static func number(text: String,maximum: int) -> int:
	if not text.is_valid_int() or text.length()>10: return -1
	var value := int(text)
	return value if value>=0 and value<=maximum and str(value)==text else -1

static func configure(unit: Node,key: String,text: String,n := 0) -> String:
	if not VL.l3(unit): return VL.L2_ONLY
	match key:
		"process":
			var pid := number(text,65535)
			if pid<0: return "Numer procesu musi być w zakresie 1–65535."
			Config.set_option(unit,"ospf_process",pid)
		"id":
			if not IP4.unicast(text): return "Podaj unikalny Router ID, np. 1.1.1.1."
			Config.set_option(unit,"ospf_id",text)
		"area":
			var value := IP4.number(text) if "." in text else number(text,4294967295)
			if value<0: return "Podaj obszar jako liczbę lub adres, np. 0 lub 0.0.0.0."
			Config.set_option(unit,"ospf_area",value)
		"default":
			Config.set_option(unit,"ospf_default",text=="on")
		"mode","cost":
			if not VL.networks(unit).get(n,{}).get("gateway",""): return "Najpierw ustaw adres interfejsu VLAN."
			var table: Dictionary = Config.value(unit,"ospf_interfaces",{}).duplicate(true)
			var entry: Dictionary = table.get(n,{})
			if key=="mode":
				if text not in MODES: return "Wybierz active, passive lub off."
				entry.mode = text
			else:
				var metric := number(text,65535)
				if metric<0: return "Koszt 1–65535 lub 0 dla trybu Auto."
				entry.cost = metric
			table[n] = entry
			Config.set_option(unit,"ospf_interfaces",table)
		_: return "Nieznane ustawienie OSPF."
	return ""

static func origin(unit: Node) -> bool:
	if not Config.value(unit,"ospf_default",false) or not Config.value(unit,"wan"): return false
	var via: String = Routes.entries(unit).get(Routes.DEFAULT,"")
	if via: return not Routes.neighbor(unit,via).is_empty()
	return Config.kind(unit)=="router"

static func links(unit: Node,participants: Dictionary) -> Array:
	var result := []
	var peers: Dictionary = unit.get_meta("vlan_peers",{})
	for key in peers:
		var n: int = key[0]
		var peer: Dictionary = peers[key]
		if not participants.has(peer.id) or mode(unit,n)!="active": continue
		var other: Node = participants[peer.id]
		var local: Dictionary = VL.networks(unit)[n]
		var remote: Dictionary = VL.networks(other)[peer.vid]
		if not local.gateway or not remote.gateway or mode(other,peer.vid)!="active": continue
		if area(unit)!=area(other) or rid(unit)==rid(other): continue
		if local.get("prefix",24)!=remote.get("prefix",24): continue
		var reverse := Routes.neighbor(other,local.gateway)
		if reverse.get("id")!=unit.get_instance_id() or reverse.vid!=n: continue
		result.append({"id":peer.id,"rid":rid(other),"vid":n,"via":key[1],"cost":cost(unit,n,peer.mbps)})
	result.sort_custom(func(a,b): return a.rid<b.rid if a.rid!=b.rid else a.vid<b.vid)
	return result

static func advertise(unit: Node) -> Dictionary:
	var prefixes := {}
	for n in unit.get_meta("vlan_active",{}):
		var s: Dictionary = VL.networks(unit)[n]
		if s.gateway and mode(unit,n)!="off":
			prefixes[IP4.network(s.gateway,s.get("prefix",24))] = cost(unit,n)
	if origin(unit): prefixes[Routes.DEFAULT] = 1
	return prefixes

static func shortest(root: Node,graph: Dictionary,networks: Dictionary) -> Dictionary:
	var id := root.get_instance_id()
	var remaining := {id:0}
	var visited := {}
	var first := {}
	var routes := {}
	var local := {}
	for n in VL.networks(root):
		var ip := VL.interface_ip(root,n)
		if ip: local[IP4.network(ip,VL.networks(root)[n].get("prefix",24))] = true
	if origin(root): local[Routes.DEFAULT] = true
	while remaining:
		var current: int = remaining.keys()[0]
		for candidate in remaining:
			if remaining[candidate]<remaining[current]: current = candidate
		var distance: int = remaining[current]
		remaining.erase(current)
		visited[current] = true
		if current!=id:
			var exit_link: Dictionary = first[current]
			for prefix in networks[current]:
				if prefix in local or prefix in Routes.entries(root): continue
				var total: int = distance+networks[current][prefix]
				if routes.has(prefix) and routes[prefix].cost<=total: continue
				routes[prefix] = {"network":prefix.get_slice("/",0),"bits":int(prefix.get_slice("/",1)),
					"via":exit_link.via,"vid":exit_link.vid,"cost":total}
		for link in graph[current]:
			var score: int = distance+link.cost
			if visited.has(link.id) or remaining.get(link.id,INF)<=score: continue
			remaining[link.id] = score
			first[link.id] = link if current==id else first[current]
	return routes

static func rebuild(devices: Dictionary) -> void:
	var participants := {}
	for unit in devices:
		if not VL.l3(unit): continue
		if enabled(unit) and Config.value(unit,"ip_routing",false) and Config.value(unit,"lan") and unit.get_meta("powered",false):
			participants[unit.get_instance_id()] = unit
		else:
			if unit.has_meta("ospf_routes"): unit.remove_meta("ospf_routes")
			if unit.has_meta("ospf_neighbors"): unit.remove_meta("ospf_neighbors")
	var graph := {}
	var networks := {}
	for id in participants:
		var unit: Node = participants[id]
		graph[id] = links(unit,participants)
		networks[id] = advertise(unit)
	for id in participants:
		var unit: Node = participants[id]
		var table := shortest(unit,graph,networks)
		for link in neighbors(unit):
			if link not in graph[id]: Config.record(unit,"OSPF • utrata sąsiada "+link.rid+" / VLAN "+str(link.vid))
		for link in graph[id]:
			if link not in neighbors(unit): Config.record(unit,"OSPF • FULL "+link.rid+" / VLAN "+str(link.vid))
		if table!=Routes.learned(unit): Config.record(unit,"OSPF • aktualizacja tras • "+str(table.size()))
		unit.set_meta("ospf_neighbors",graph[id])
		unit.set_meta("ospf_routes",table)
