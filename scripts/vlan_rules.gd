extends RefCounted
## Rules apply to new routed flows. Replies are implicit, broadcasts stay local.
const VL := preload("res://scripts/vlan.gd")
const Config := VL.Config
const FW := preload("res://scripts/fenora_firewall.gd")
const HELP := "rule add allow|deny Z DO IP|* tcp|udp|icmp|any PORTY|*\nrule default allow|deny   •   rule delete N   •   rule move N M"

static func entries(unit: Node) -> Array:
	return Config.value(unit,"vlan_rules",[])

static func fallback(unit: Node) -> bool:
	return Config.value(unit,"vlan_default",true)

static func describe(rule: Dictionary) -> String:
	return "%s %s %s %s %s %s" % ["allow" if rule.allow else "deny",rule.src,rule.dst,rule.target,rule.proto.to_lower(),rule.ports]

static func report(unit: Node) -> String:
	var rows := []
	for rule in entries(unit):
		rows.append("%d   %s" % [rows.size()+1,describe(rule)])
	rows.append("rule default "+("allow" if fallback(unit) else "deny"))
	return "\n".join(rows)

static func save(unit: Node,text: String,index := -1) -> String:
	if not VL.l3(unit): return VL.L2_ONLY
	var fields := text.to_lower().split(" ",false)
	if fields.size()!=6 or fields[0] not in ["allow","deny"]: return "Przykład kolejności pól: allow 10 30 10.30.0.5 tcp 80,443"
	var table := VL.networks(unit)
	var src := VL.vid(fields[1])
	var dst := VL.vid(fields[2])
	if src==dst or not table.has(src) or not table.has(dst): return "Wybierz dwa różne, istniejące VLAN-y."
	var target := fields[3]
	if target!="*" and not VL.in_subnet(target,table[dst].gateway,table[dst].get("prefix",24)):
		return "Wpisz adres hosta w docelowej podsieci lub *."
	var proto := fields[4].to_upper()
	if proto not in ["TCP","UDP","ICMP","ANY"]: return "Wybierz TCP, UDP, ICMP lub ANY."
	var ports := fields[5]
	if proto in ["ANY","ICMP"] and ports!="*": return "Dla ANY i ICMP podaj * zamiast portów."
	if not FW.valid_ports(ports): return "Podaj *, porty 1–65535 lub zakres, np. 80,443,8000-8090."
	var rules := entries(unit).duplicate()
	var rule := {"allow":fields[0]=="allow","src":src,"dst":dst,"target":target,"proto":proto,"ports":ports}
	if index==-1: rules.append(rule)
	elif index>=0 and index<rules.size(): rules[index] = rule
	else: return "Nie ma takiej reguły."
	Config.set_option(unit,"vlan_rules",rules)
	return ""

static func change(unit: Node,args: PackedStringArray) -> String:
	if not VL.l3(unit): return VL.L2_ONLY
	if args.size()<2: return HELP
	if args[0]=="add": return save(unit," ".join(args.slice(1)))
	if args[0]=="default" and args.size()==2 and args[1] in ["allow","deny"]:
		Config.set_option(unit,"vlan_default",args[1]=="allow")
		return ""
	var rules := entries(unit).duplicate()
	if not args[1].is_valid_int() or int(args[1])<1 or int(args[1])>rules.size(): return "Nie ma takiej reguły."
	var index := int(args[1])-1
	if args[0]=="delete" and args.size()==2: rules.remove_at(index)
	elif args[0]=="move" and args.size()==3 and args[2].is_valid_int() and int(args[2])>=1 and int(args[2])<=rules.size():
		var item: Dictionary = rules.pop_at(index)
		rules.insert(int(args[2])-1,item)
	else: return HELP
	Config.set_option(unit,"vlan_rules",rules)
	return ""

static func allows(path: Dictionary,proto: String,port: int) -> bool:
	if path.has("hops"):
		for hop in path.hops:
			if not permits(hop,path.to_ip,proto,port): return false
		return true
	return not path.has("route") or permits(path.route,path.to_ip,proto,port)

static func permits(route: Dictionary,target: String,proto: String,port: int) -> bool:
	if not is_instance_id_valid(route.id): return false
	var unit: Node = instance_from_id(route.id)
	for rule in entries(unit):
		if rule.src!=route.src or rule.dst!=route.dst: continue
		if rule.target!="*" and rule.target!=target: continue
		if rule.proto!="ANY" and rule.proto!=proto: continue
		if FW.matches_port(rule.ports,port): return rule.allow
	return fallback(unit)
