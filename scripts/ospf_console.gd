extends RefCounted
const O := preload("res://scripts/ospf.gd")
const Config := O.Config
const VL := O.VL
const HELP := "router-id IP   •   network IP WILDCARD area NR\npassive-interface VlanID   •   default-information originate   •   exit"

static func report(unit: Node,cmd: String) -> String:
	if not VL.l3(unit): return VL.L2_ONLY
	var lines := []
	if cmd=="show ip route ospf":
		var routes := O.Routes.learned(unit)
		for prefix in routes:
			var r: Dictionary = routes[prefix]
			lines.append(("O*E1 " if prefix==O.Routes.DEFAULT else "O    ")+prefix+"   [110/%d] via %s, Vlan%d" % [r.cost,r.via,r.vid])
		return "\n".join(lines)
	if not O.enabled(unit): return "OSPF wyłączony."
	if cmd=="show ip ospf neighbor":
		lines.append("Router ID      Stan      Adres      Interfejs      Koszt")
		for link in O.neighbors(unit):
			lines.append("%s   FULL   %s   Vlan%d   %d" % [link.rid,link.via,link.vid,link.cost])
		if lines.size()==1: lines.append("Brak sąsiadów.")
	else:
		lines.append("router ospf %d   •   router-id %s   •   area %d" % [Config.value(unit,"ospf_process"),O.rid(unit),O.area(unit)])
		if not Config.value(unit,"ip_routing",false): lines.append("Routing wyłączony. Włącz ip routing.")
		if Config.value(unit,"ospf_default",false): lines.append("default-information originate")
		for n in VL.networks(unit):
			var s: Dictionary = VL.networks(unit)[n]
			if s.gateway:
				lines.append("Vlan%d   %s   %s   cost %d" % [n,VL.cidr(s),O.mode(unit,n),O.cost(unit,n)])
	return "\n".join(lines)

static func change(unit: Node,cmd: String,vid: int) -> String:
	if not VL.l3(unit): return VL.L2_ONLY
	var undo := cmd.begins_with("no ")
	var args := cmd.trim_prefix("no ").split(" ",false)
	if args.size()==3 and args[0]=="router" and args[1]=="ospf":
		if O.number(args[2],65535)<1: return "Numer procesu 1–65535."
		if undo and Config.value(unit,"ospf_process",0)!=int(args[2]): return "Nie ma takiego procesu."
		if not O.enabled(unit) and not Config.value(unit,"ospf_interfaces",{}):
			Config.set_option(unit,"ospf_all",false)
		return O.configure(unit,"process","0" if undo else args[2])
	if cmd.begins_with("ip ospf cost ") or cmd=="no ip ospf cost":
		if not vid: return "Najpierw wybierz interface vlan ID."
		if not undo and (args.size()!=4 or O.number(args[3],65535)<1): return "Koszt 1–65535."
		return O.configure(unit,"cost","0" if undo else args[3],vid)
	if not O.enabled(unit): return "Najpierw uruchom router ospf NR."
	if cmd in ["default-information originate","no default-information originate"]:
		return O.configure(unit,"default","off" if undo else "on")
	if args.size()==2 and args[0]=="router-id" and not undo: return O.configure(unit,"id",args[1])
	if args[0]=="passive-interface" and args.size() in [2,3]:
		var n := VL.vid("".join(args.slice(1)).trim_prefix("vlan"))
		return O.configure(unit,"mode","active" if undo else "passive",n)
	if cmd=="no ip ospf": return O.configure(unit,"mode","off",vid)
	var matches := []
	if args[0]=="network" and args.size()==5 and args[3]=="area":
		var base := O.IP4.number(args[1])
		var wild := O.IP4.number(args[2])
		if base<0 or wild<0: return "Sprawdź adres i maskę odwrotną."
		for n in VL.networks(unit):
			var ip: String = VL.networks(unit)[n].gateway
			if ip and ((O.IP4.number(ip)^base)&~wild)==0: matches.append(n)
	elif args.size()==5 and args[0]=="ip" and args[1]=="ospf" and args[3]=="area":
		if str(Config.value(unit,"ospf_process"))!=args[2]: return "Sprawdź numer procesu."
		if VL.networks(unit).get(vid,{}).get("gateway",""): matches.append(vid)
	else: return HELP
	if not matches: return "Brak pasujących interfejsów VLAN z adresem IP."
	var value := O.IP4.number(args[4]) if "." in args[4] else O.number(args[4],4294967295)
	if value<0: return "Niepoprawny numer obszaru."
	if value!=O.area(unit):
		for n in VL.networks(unit):
			if VL.networks(unit)[n].gateway and O.mode(unit,n)!="off": return "Jeden obszar na urządzenie. Sprawdź area."
		if undo: return "Sprawdź area."
		O.configure(unit,"area",str(value))
	for n in matches:
		if undo or O.mode(unit,n)=="off": O.configure(unit,"mode","off" if undo else "active",n)
	return ""
