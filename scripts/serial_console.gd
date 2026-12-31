extends RefCounted
## Virtual USB serial adapter. Commands operate only on the appliance at the other plug.
const Ports := preload("res://scripts/port_map.gd")
const Config := preload("res://scripts/appliance.gd")
const Power := preload("res://scripts/device_power.gd")
const HW := Ports.Hardware
var field: Node
var unit: Node
var wire: Node
var host: Node
var slot := ""
var epoch := 0
var state := ""
var user := ""
var kind := ""
var model := ""
var ports := []
var selected := -1

func secret() -> bool:
	return state in ["password","new"]

func prompt() -> String:
	if state=="user": return "Login: "
	if state=="password": return "Hasło: "
	if state=="new": return "Nowe hasło do gry: "
	if not is_instance_valid(unit): return "COM> "
	var name := Config.hostname(unit)
	if selected>=0: return name+"(config-if-"+str(selected+1)+")# "
	return name+("(config)# " if state=="config" else "# ")

func connected() -> bool:
	if not is_instance_valid(wire) or wire.is_queued_for_deletion() or not is_instance_valid(unit) or not Power.online(unit): return false
	return epoch==unit.get_meta("session_epoch",0) and host.bios_settings.get(slot,true) and field.occupied.get(wire.ends[0].id)==wire

func open(machine: Node,args: PackedStringArray,unix: bool) -> String:
	host = machine
	var game := host.get_tree().get_first_node_in_group("game")
	if not game: return "Brak adaptera USB."
	field = game.field
	var devices := {}
	var listing := []
	for p in Ports.ports_for(host):
		if p.kind!="USB-A" or not host.bios_settings.get(p.slot,true): continue
		var lead: Node = field.occupied.get(p.id)
		if not lead or lead.cable!="console_usb": continue
		var target: Node = lead.ends[1 if lead.ends[0].id==p.id else 0].unit
		var port := ("/dev/ttyUSB"+str(devices.size())) if unix else "COM"+str(devices.size()+3)
		devices[port.to_lower()] = [lead,target,p.slot]
		listing.append(port+"   •   "+Config.model(target)+("   •   9600 8N1" if Power.online(target) else "   •   brak zasilania"))
	if not devices: return "Brak adaptera. Podłącz USB-A → CONSOLE i sprawdź USB w BIOS."
	var example := "screen /dev/ttyUSB0 9600" if unix else "serial COM3 9600"
	if args.size()>1 and args[1]=="list" or args.size()==1 and devices.size()>1:
		return "\n".join(listing)+"\n"+example
	var port: String = args[1] if args.size()>1 else devices.keys()[0]
	if port not in devices or args.size()>3: return "Sprawdź serial list. Przykład: "+example
	if args.size()==3 and args[2]!="9600": return "Brak synchronizacji. Ustaw 9600 8N1."
	wire = devices[port][0]
	unit = devices[port][1]
	slot = devices[port][2]
	if not Power.online(unit): return "Brak odpowiedzi z konsoli. Sprawdź zasilanie."
	epoch = unit.get_meta("session_epoch",0)
	model = Config.model_id(unit)
	kind = Config.kind(unit)
	ports = Ports.ports_for(unit).filter(func(p): return p.kind in ["C13","C19"] if kind=="ups" else p.kind=="RJ45")
	state = "user"
	return Config.SYSTEMS[kind]+"    /    "+Config.model(unit)+"    •    9600 8N1    •    Ctrl+C rozłącz"

func setting(key: String,v: Variant,detail: String) -> String:
	Config.set_option(unit,key,v)
	Config.record(unit,"COM • "+detail)
	Power.refresh(field.occupied)
	return "OK   "+detail

func services() -> Array:
	match kind:
		"switch": return ["lan","discovery"]
		"firewall": return ["lan","wan","discovery"]
		"ups": return ["outputs"]
		"ap": return ["lan","radio"]
	return ["lan","wan","radio"] if unit.is_in_group("wireless_routers") else ["lan","wan"]

func help() -> String:
	if state!="config":
		return "show running-config   •   show interfaces [N]   •   show ip\nshow log   •   configure terminal   •   exit"
	if selected>=0:
		return "shutdown   •   no shutdown   •   speed auto|100|1000\n"+("power inline auto|never   •   " if HW.has_poe(model) else "")+"exit   •   end"
	var text := "hostname NAZWA   •   ip address IPv4/24   •   password\n"
	if kind=="ups": text += "outlet N on|off   •   alarm 10|20|30|40|50\n"
	else: text += "interface N   •   shutdown / no shutdown w trybie portu\n"
	if "radio" in services(): text += "ssid NAZWA\n"
	if kind=="router": text += "wan-rate Mb/s\n"
	return text+"on|off dla: "+", ".join(services())+"   np. "+services()[0]+" on\nend   •   exit   •   zmiany zapisują się automatycznie"

func show_config() -> String:
	var report := ["hostname "+Config.hostname(unit),"ip address "+Config.ip(unit)+"/24"]
	for key in services(): report.append(key+(" on" if Config.value(unit,key) else " off"))
	if "radio" in services(): report.append("ssid "+Config.ssid(unit))
	if kind=="router": report.append("wan-rate "+str(Config.wan(unit)))
	if kind=="ups": report.append("alarm %d    •    bateria %d%%" % [Config.value(unit,"alarm",20),Power.percent(unit)])
	for i in ports.size():
		var p: Dictionary = ports[i]
		var key: String = p.get("interface_name",p.label)
		if not Config.value(unit,key): report.append(("outlet %d off" if kind=="ups" else "interface %d shutdown") % (i+1))
		if Config.value(unit,"rate_"+key,40000)!=40000: report.append("interface %d speed %d" % [i+1,Config.value(unit,"rate_"+key)])
		if not Config.value(unit,"poe_"+key): report.append("interface %d power inline never" % (i+1))
	return "\n".join(report)

func interfaces(index: int) -> String:
	if index<0 or index>ports.size(): return "Numer spoza zakresu."
	var lines := []
	for i in ports.size():
		if index and index!=i+1: continue
		var p: Dictionary = ports[i]
		if kind=="ups":
			lines.append("%02d   %s   %s" % [i+1,p.label,"230 V" if Config.output_on(unit,p.label) else "off"])
			continue
		var status := "up" if unit.get_meta("links",{}).has(p.id) else "down"
		if not Config.value(unit,p.interface_name): status = "disabled"
		var rate: int = Config.value(unit,"rate_"+p.interface_name,40000)
		var poe := ""
		if HW.has_poe(model): poe = "   PoE "+("auto" if Config.value(unit,"poe_"+p.interface_name) else "off")
		lines.append(p.label+"   "+status+"   "+("auto" if rate==40000 else HW.link_label(rate))+poe)
	return "\n".join(lines)

func run(line: String) -> String:
	if not connected():
		state = ""
		return "Połączenie konsolowe zakończone. Sprawdź kabel i zasilanie."
	if state=="user":
		user = line
		state = "password"
		return ""
	if state=="password":
		if not Config.login(unit,user,line,"COM"):
			state = "user"
			return "Nieprawidłowy login lub hasło."
		state = "exec"
		return help()
	if state=="new":
		if line.strip_edges().length()<4 or line.length()>32: return "Wpisz 4–32 znaki."
		Config.change_password(unit,line)
		state = ""
		return "Zmieniono hasło. Zaloguj się ponownie."
	var cmd := line.strip_edges().to_lower()
	var args := cmd.split(" ",false)
	match cmd:
		"?", "help": return help()
		"show ip","show ip interface brief": return "MGMT   "+Config.ip(unit)+"/24"
		"show running-config","show run": return show_config()
		"show log": return "\n".join(unit.get_meta("events",[]))
		"show interfaces","show interfaces status": return interfaces(0)
		"conf t","configure terminal":
			state = "config"
			selected = -1
			return help()
		"end":
			selected = -1
			state = "exec"
			return ""
		"exit","logout":
			if cmd=="exit" and selected>=0: selected = -1
			elif cmd=="exit" and state=="config": state = "exec"
			else: state = ""
			return ""
	if args.size()==3 and cmd.begins_with("show interfaces ") and args[2].is_valid_int(): return interfaces(int(args[2]))
	if state!="config": return "Użyj configure terminal lub ?"
	if args.size()==2 and args[0]=="interface" and kind!="ups":
		var n := int(args[1])
		if not args[1].is_valid_int() or n<1 or n>ports.size(): return "Nie ma takiego portu."
		selected = n-1
		return help()
	if selected>=0:
		var p: Dictionary = ports[selected]
		var key: String = p.interface_name
		if cmd in ["shutdown","no shutdown"]: return setting(key,cmd=="no shutdown",p.label+" "+cmd)
		if HW.has_poe(model) and cmd in ["power inline auto","power inline never"]:
			return setting("poe_"+key,cmd.ends_with("auto"),p.label+" "+cmd)
		if args.size()==2 and args[0]=="speed":
			var rate := int(args[1])
			if args[1]=="auto": rate = 40000
			elif args[1] not in ["100","1000","2500","10000"] or rate>HW.network_mbps(model): return "Nieobsługiwana prędkość."
			return setting("rate_"+key,rate,p.label+" "+cmd)
		return "Polecenie portu nieznane. Użyj ? lub exit."
	if cmd=="password":
		state = "new"
		return ""
	if args.size()==2 and args[0] in services() and args[1] in ["on","off"]:
		return setting(args[0],args[1]=="on",cmd)
	if args.size()==3 and args[0]=="ip" and args[1]=="address":
		var ip := args[2].trim_suffix("/24")
		if Config.valid_ip(ip): return setting("address",ip,"IPv4 "+ip+"/24")
		return "Podaj prawidłowy adres hosta IPv4 /24."
	if args.size()>=2 and (args[0]=="hostname" or args[0]=="ssid" and "radio" in services()):
		var text := line.strip_edges().substr(args[0].length()).strip_edges()
		if text.length()>28 or args[0]=="ssid" and text=="Office": return "Nieprawidłowa nazwa."
		return setting(args[0],text,args[0]+" "+text)
	if kind=="ups" and args.size()==3 and args[0]=="outlet" and args[2] in ["on","off"]:
		var n := int(args[1])
		if args[1].is_valid_int() and n>=1 and n<=ports.size(): return setting(ports[n-1].label,args[2]=="on",cmd)
		return "Nie ma takiego gniazda."
	if kind=="ups" and args.size()==2 and args[0]=="alarm" and args[1] in ["10","20","30","40","50"]: return setting("alarm",int(args[1]),cmd)
	if kind=="router" and args.size()==2 and args[0]=="wan-rate":
		var maximum: int = HW.WAN_MBPS[HW.NETWORK[model].tier]
		if args[1].is_valid_int() and int(args[1])>0 and int(args[1])<=maximum: return setting("wan_rate",int(args[1]),cmd)
		return "Podaj prędkość od 1 do %d Mb/s." % maximum
	return "Nieznane polecenie lub wartość. Wpisz ?"
