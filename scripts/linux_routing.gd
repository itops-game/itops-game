extends RefCounted
## Simulated IPv4 forwarding. All state belongs to the guest disk.
const Config := preload("res://scripts/linux_config.gd")
const KEY := "net.ipv4.ip_forward"
const PROC := "/proc/sys/net/ipv4/ip_forward"
const CONF := "/etc/sysctl.conf"

static func set_forward(data: Dictionary,on: bool) -> String:
	data.ip_forward = on
	data.files[PROC] = ("1" if on else "0")+"\n"
	return KEY+" = "+("1" if on else "0")

static func sysctl(data: Dictionary,args: Array) -> String:
	if args==[KEY] or args==["-n",KEY]:
		var val := "1" if data.ip_forward else "0"
		return val if args[0]=="-n" else KEY+" = "+val
	if args and args[0] in ["-p","--load","--system"]:
		var files := []
		if args==["--system"]:
			for file in data.files:
				if file.get_base_dir()=="/etc/sysctl.d" and file.ends_with(".conf"): files.append(file)
			files.sort()
			files.append(CONF)
		elif args.size()<=2 and args[0]!="--system":
			files.append(CONF if args.size()==1 else args[1])
		else: return "sysctl -p [PLIK] | sysctl --system"
		var value := ""
		for file in files:
			if not data.files.has(file): return "Brak pliku • "+file
			for line in Config.clean(data.files[file]):
				var entry := line.replace(" ","").replace("\t","")
				if entry not in [KEY+"=1",KEY+"=0"]: return "Błędny wpis • "+file+" • "+line
				value = entry.right(1)
		return set_forward(data,value=="1") if value else ""
	if args and args[0]=="-w": args = args.slice(1)
	var command := "".join(args)
	if command in [KEY+"=1",KEY+"=0"]: return set_forward(data,command.ends_with("1"))
	return "sysctl net.ipv4.ip_forward | sudo sysctl -w net.ipv4.ip_forward=1 | sudo sysctl -p"

static func reset(data: Dictionary) -> void:
	data.chains = []
	data.forward_rules = []
	data.nat_rules = []
	data.forward_policy = "ACCEPT"

static func boot(disk: Dictionary) -> void:
	var data: Dictionary = disk.lunaris
	reset(data)
	set_forward(data,false)
	if not data.files.has(CONF): data.files[CONF] = "#net.ipv4.ip_forward=1\n"
	var reply := sysctl(data,["--system"])
	if reply and not reply.begins_with(KEY): data.failures.sysctl = reply

static func parse_rule(args: Array,nat: bool) -> Dictionary:
	if args.size()%2!=0: return {}
	var rule := {}
	for i in range(0,args.size(),2):
		var flag: String = args[i]
		var value: String = args[i+1]
		if rule.has(flag) or not value: return {}
		match flag:
			"-o","-i":
				if (nat and flag=="-i") or not value.is_valid_ascii_identifier(): return {}
			"-s","-d":
				if Config.ipv4(value): value += "/32"
				if not Config.cidr(value): return {}
			"-m":
				if nat or value not in ["state","conntrack"]: return {}
				continue
			"--state","--ctstate":
				if nat or rule.has("--ctstate"): return {}
				flag = "--ctstate"
				for state in value.split(","):
					if state not in ["NEW","ESTABLISHED","RELATED"]: return {}
			"-j":
				if value not in (["MASQUERADE"] if nat else ["ACCEPT","DROP","REJECT"]): return {}
			_: return {}
		rule[flag] = value
	return rule if rule.has("-j") else {}

static func matches(rule: Dictionary,ingress: String,egress: String,src: String,dst: String,reply: bool) -> bool:
	if rule.get("-i",ingress)!=ingress or rule.get("-o",egress)!=egress: return false
	if rule.has("-s") and not Config.contains_ip(rule["-s"],src): return false
	if rule.has("-d") and not Config.contains_ip(rule["-d"],dst): return false
	return not rule.has("--ctstate") or ("ESTABLISHED" if reply else "NEW") in rule["--ctstate"].split(",")

static func permits(data: Dictionary,ingress: String,egress: String,src: String,dst: String,reply: bool) -> bool:
	for rule in data.forward_rules:
		if matches(rule,ingress,egress,src,dst,reply): return rule["-j"]=="ACCEPT"
	return data.forward_policy=="ACCEPT"

static func passes(data: Dictionary,ingress: String,egress: String,src: String,dst: String) -> bool:
	return ingress!=egress and data.get("ip_forward",false) and permits(data,ingress,egress,src,dst,false) and permits(data,egress,ingress,dst,src,true)

static func masquerade(data: Dictionary,egress: String,src: String,dst: String) -> bool:
	for rule in data.nat_rules:
		if matches(rule,"",egress,src,dst,false): return true
	return false

static func lines(data: Dictionary,nat: bool,chain := "") -> Array:
	var result := []
	if not nat:
		for line in Config.rules_text(data.chains,false).split("\n"):
			if line.begins_with("-A ") and (not chain or line.get_slice(" ",1)==chain): result.append(line)
		if chain and chain!="FORWARD": return result
	for rule in data.nat_rules if nat else data.forward_rules:
		var line := "-A POSTROUTING" if nat else "-A FORWARD"
		for flag in ["-i","-o","-s","-d","--ctstate","-j"]:
			if flag not in rule: continue
			if flag=="--ctstate": line += " -m conntrack"
			line += " "+flag+" "+rule[flag]
		result.append(line)
	return result

static func save(data: Dictionary) -> String:
	var out := ["*filter",":FORWARD "+data.forward_policy+" [0:0]"]
	out.append_array(lines(data,false))
	out.append_array(["COMMIT","*nat"])
	out.append_array(lines(data,true))
	out.append("COMMIT")
	return "\n".join(out)+"\n"

static func restore(data: Dictionary,text: String) -> String:
	# Validate both tables before replacing any active rule.
	var staged := {}
	reset(staged)
	var table := ""
	var seen := []
	for line in Config.clean(text):
		if not table and line in ["*filter","*nat"] and line not in seen:
			table = line
			seen.append(table)
		elif table and line=="COMMIT": table = ""
		elif table=="*filter" and line in [":FORWARD ACCEPT [0:0]",":FORWARD DROP [0:0]"]:
			staged.forward_policy = line.get_slice(" ",1)
		elif table and line.begins_with("-A "):
			var args := Array(line.split(" ",false))
			if table=="*nat": args = ["-t","nat"]+args
			if command(staged,args): return "Błędna reguła • "+line
		else: return "Błędny wpis • "+line
	if table or not seen: return "Sprawdź tabelę i COMMIT."
	for key in staged: data[key] = staged[key]
	return ""

static func command(data: Dictionary,args: Array) -> String:
	var nat := false
	if args.size()>=2 and args[0]=="-t":
		if args[1] not in ["filter","nat"]: return "Wybierz filter lub nat."
		nat = args[1]=="nat"
		args = args.slice(2)
	var op: String = args[0] if args else "-L"
	if op in ["-L","-S"]: args = args.filter(func(x):return x not in ["-n","-v","-nv","-vn"])
	var chain: String = args[1] if args.size()>1 else ""
	if chain and chain not in (["POSTROUTING"] if nat else ["INPUT","OUTPUT","FORWARD"]): return "Nieznany łańcuch • "+chain
	if op in ["-L","-S"] and args.size()<=2:
		var out := lines(data,nat,chain)
		if nat: out.push_front("Chain POSTROUTING (policy ACCEPT)" if op=="-L" else "-P POSTROUTING ACCEPT")
		elif not chain or chain=="FORWARD": out.push_front("-P FORWARD "+data.forward_policy)
		return "\n".join(out) if out else "Brak reguł."
	if op=="-P" and chain=="FORWARD" and args.size()==3 and args[2] in ["ACCEPT","DROP"]:
		data.forward_policy = args[2]
		return ""
	if op=="-F" and args.size()<=2:
		if nat: data.nat_rules.clear()
		else:
			if not chain or chain=="FORWARD": data.forward_rules.clear()
			if not chain: data.chains.clear()
			elif chain!="FORWARD": data.chains = data.chains.filter(func(r):return r.outgoing!=(chain=="OUTPUT"))
		return ""
	if not chain or op not in ["-A","-I","-D"]: return "Sprawdź łańcuch i opcje iptables."
	var rules: Array = data.nat_rules if nat else (data.forward_rules if chain=="FORWARD" else data.chains)
	var rule := {}
	if chain in ["INPUT","OUTPUT"]:
		var res := Config.read_rules("*filter\n-A "+" ".join(args.slice(1))+"\nCOMMIT",false)
		if res.has("error"): return res.error
		rule = res.rules[0]
	else:
		rule = parse_rule(args.slice(2),nat)
		if not rule: return "Sprawdź regułę • "+chain
	if op=="-D":
		if rule not in rules: return "Nie znaleziono reguły."
		rules.erase(rule)
	elif rules.size()>=128: return "Limit 128 reguł."
	elif op=="-I": rules.push_front(rule)
	else: rules.append(rule)
	return ""
