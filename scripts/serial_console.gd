extends RefCounted
const OspfCLI := preload("res://scripts/ospf_console.gd")
const Routes := preload("res://scripts/static_routes.gd")
const Rules := preload("res://scripts/vlan_rules.gd")
## Virtual USB serial adapter. Commands operate only on the appliance at the other plug.
const Ports := preload("res://scripts/port_map.gd")
const Config := preload("res://scripts/appliance.gd")
const Power := preload("res://scripts/device_power.gd")
const HW := Ports.Hardware
const VL := preload("res://scripts/vlan.gd")
const Wifi := VL.Wifi
var wifi_edit := {}
var ospf_context := false
var vlan_id := 0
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
	return state in ["password","new","wifi_key"]

func prompt() -> String:
	if state=="wifi_key": return "Hasło sieci Wi-Fi (8–63 znaki)> "
	if state=="user": return "Login: "
	if state=="password": return "Hasło: "
	if state=="new": return "Nowe hasło do gry: "
	if not is_instance_valid(unit): return "COM> "
	var name := Config.hostname(unit)
	if ospf_context: return name+"(config-router)# "
	if vlan_id: return name+"(config-vlan-"+str(vlan_id)+")# "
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
	ospf_context = false
	selected = -1
	vlan_id = 0
	var layers := "   "+HW.switch_layers(model) if kind=="switch" else ""
	return Config.SYSTEMS[kind]+"    /    "+Config.model(unit)+layers+"    •    9600 8N1    •    Ctrl+C rozłącz"

func setting(key: String,v: Variant,detail: String) -> String:
	if key=="radio" and Config.wifi_managed(unit): return Config.wifi_lock(unit)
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
		var more := "\nshow vlan brief   •   show interfaces trunk" if VL.supported(unit) else ""
		if Config.has_wifi(unit): more += "\nshow wifi   •   show wifi clients   •   show wifi policy"
		if VL.l3(unit): more += "\nshow ip interface brief   •   show ip route   •   show ip dhcp binding   •   show rules\nshow ip ospf   •   show ip ospf neighbor   •   show ip route ospf"
		return "show running-config   •   show interfaces [N]   •   show ip\nshow log   •   configure terminal   •   exit"+more
	if ospf_context: return OspfCLI.HELP
	if vlan_id:
		return "name NAZWA   •   exit"+("\nip address IP/prefiks lub IP MASKA   •   dhcp pool OD DO [DNS]   •   no dhcp pool\nip ospf NR area NR   •   ip ospf cost KOSZT" if VL.l3(unit) else "")
	if selected>=0:
		var more := "\nswitchport mode access|trunk   •   switchport access vlan ID\nswitchport trunk allowed vlan 1,10,20   •   switchport trunk native vlan 1" if VL.supported(unit) else ""
		return "shutdown   •   no shutdown   •   speed auto|100|1000\n"+("power inline auto|never   •   " if HW.has_poe(model) else "")+"exit   •   end"+more
	var text := "hostname NAZWA   •   ip address IPv4/prefiks   •   password\n"
	if VL.supported(unit): text += "vlan ID [name NAZWA]   •   no vlan ID\n"
	if VL.l3(unit): text += "interface vlan ID   •   ip routing   •   no ip routing\nrouter ospf NR   •   no router ospf NR\n"+Routes.HELP+"\n"+Rules.HELP+"\n"
	if kind=="ups": text += "outlet N on|off   •   alarm 10|20|30|40|50\n"
	else: text += "interface N   •   shutdown / no shutdown w trybie portu\n"
	if Config.has_wifi(unit): text += "wifi radio PASMO KANAŁ|auto MOC [MHz]   •   wifi radio PASMO off\nwifi block|unblock MAC   •   wifi limit mac MAC DL UL   •   wifi limit ssid NR DL UL\nwifi set NR native|VLAN TRYB NAZWA   •   wifi delete NR\nTryby   "+", ".join(Wifi.modes(unit))+"\n"
	if "radio" in services(): text += "ssid NAZWA\n"
	if kind=="router": text += "wan-rate Mb/s\n"
	return text+"on|off dla: "+", ".join(services())+"   np. "+services()[0]+" on\nend   •   exit   •   zmiany zapisują się automatycznie"

func show_config() -> String:
	var report := ["hostname "+Config.hostname(unit),"ip address "+Config.cidr(unit)]
	for key in services(): report.append(key+(" on" if Config.value(unit,key) else " off"))
	if Config.has_wifi(unit): report.append(Wifi.report(unit))
	if kind=="router": report.append("wan-rate "+str(Config.wan(unit)))
	if kind=="ups": report.append("alarm %d    •    bateria %d%%" % [Config.value(unit,"alarm",20),Power.percent(unit)])
	for i in ports.size():
		var p: Dictionary = ports[i]
		var key: String = p.get("interface_name",p.label)
		if not Config.value(unit,key): report.append(("outlet %d off" if kind=="ups" else "interface %d shutdown") % (i+1))
		if Config.value(unit,"rate_"+key,40000)!=40000: report.append("interface %d speed %d" % [i+1,Config.value(unit,"rate_"+key)])
		if not Config.value(unit,"poe_"+key): report.append("interface %d power inline never" % (i+1))
	if VL.supported(unit): report.append(vlan_report("all"))
	if VL.l3(unit): report.append(Rules.report(unit))
	if OspfCLI.O.enabled(unit): report.append(OspfCLI.report(unit,"show ip ospf"))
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
	if state=="wifi_key":
		var edit := wifi_edit
		wifi_edit = {}
		state = "config"
		if line.length()<8 or line.length()>63: return "Hasło musi mieć 8–63 znaki. Powtórz wifi set."
		return vlan_result(Wifi.save(unit,edit.index,edit.ssid,edit.vid,edit.mode,line),"Wi-Fi • "+edit.ssid)
	if state=="new":
		if line.strip_edges().length()<4 or line.length()>32: return "Wpisz 4–32 znaki."
		Config.change_password(unit,line)
		state = ""
		return "Zmieniono hasło. Zaloguj się ponownie."
	var cmd := line.strip_edges().to_lower()
	var args := cmd.split(" ",false)
	if Config.has_wifi(unit) and cmd=="show wifi policy": return Wifi.Policy.report(unit)
	if Config.has_wifi(unit) and cmd=="show wifi clients": return preload("res://scripts/wifi_clients.gd").report(unit)
	if Config.has_wifi(unit) and cmd=="show wifi": return Wifi.report(unit)
	if Config.has_wifi(unit) and state=="config" and cmd.begins_with("wifi "): return wifi_command(line.strip_edges(),args)
	if VL.supported(unit):
		if cmd in ["show ip ospf","show ip ospf neighbor","show ip ospf interface","show ip route ospf"]:
			var result := OspfCLI.report(unit,cmd)
			return result if result else "Brak tras OSPF."
		if cmd in ["show vlan","show vlan brief","show interfaces trunk","show interfaces switchport"]: return vlan_report(cmd)
		if cmd in ["show rules","show ip route","show ip dhcp binding","show ip dhcp pool"]:
			if not VL.l3(unit): return VL.L2_ONLY
			return Rules.report(unit) if cmd=="show rules" else vlan_report(cmd)
	match cmd:
		"?", "help": return help()
		"show ip","show ip interface brief":
			var lines := ["MGMT   "+Config.cidr(unit)]
			if cmd=="show ip interface brief" and VL.l3(unit):
				var table := VL.networks(unit)
				for n in table:
					if table[n].gateway: lines.append("Vlan%d   %s" % [n,VL.cidr(table[n])])
			return "\n".join(lines)
		"show running-config","show run": return show_config()
		"show log": return "\n".join(unit.get_meta("events",[]))
		"show interfaces","show interfaces status": return interfaces(0)
		"conf t","configure terminal":
			ospf_context = false
			state = "config"
			selected = -1
			vlan_id = 0
			return help()
		"end":
			ospf_context = false
			vlan_id = 0
			selected = -1
			state = "exec"
			return ""
		"exit","logout":
			if cmd=="exit" and ospf_context: ospf_context = false
			elif cmd=="exit" and vlan_id: vlan_id = 0
			elif cmd=="exit" and selected>=0: selected = -1
			elif cmd=="exit" and state=="config": state = "exec"
			else: state = ""
			return ""
	if args.size()==3 and cmd.begins_with("show interfaces ") and args[2].is_valid_int(): return interfaces(int(args[2]))
	if state!="config": return "Użyj configure terminal lub ?"
	if VL.supported(unit) and args:
		var answer := vlan_command(args,line.strip_edges())
		if answer: return answer
	if args.size()==2 and args[0]=="interface" and kind!="ups":
		var n := int(args[1])
		if not args[1].is_valid_int() or n<1 or n>ports.size(): return "Nie ma takiego portu."
		vlan_id = 0
		selected = n-1
		return help()
	if vlan_id: return "Wpisz ? lub exit."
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
	if args.size() in [3,4] and args[0]=="ip" and args[1]=="address":
		var text := " ".join(args.slice(2))
		var error := Config.management_error(unit,text)
		if error: return error
		var address := Config.Subnet.parse(text)
		Config.set_option(unit,"management_prefix",address.prefix)
		return setting("address",address.ip,"IPv4 "+text)
	if args.size()>=2 and (args[0]=="hostname" or args[0]=="ssid" and "radio" in services()):
		var text := line.strip_edges().substr(args[0].length()).strip_edges()
		if text.length()>28 or args[0]=="ssid" and text=="Office": return "Nieprawidłowa nazwa."
		if args[0]=="ssid" and Config.has_wifi(unit):
			var p: Dictionary = Wifi.profiles(unit)[0]
			return vlan_result(Wifi.save(unit,0,text,p.vid,p.mode),"SSID • "+text)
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

func vlan_report(cmd: String) -> String:
	var report := []
	var table := VL.networks(unit)
	var leases: Dictionary = unit.get_meta("vlan_leases",{})
	if VL.l3(unit) and cmd in ["all","show ip route"]:
		report.append("IP routing   "+("ON" if Config.value(unit,"ip_routing",false) else "OFF"))
	for n in table:
		var s: Dictionary = table[n]
		var prefix := "VLAN %d   " % n
		if cmd=="show ip dhcp binding":
			for entry in leases.get(n,{}).values(): report.append(prefix+entry.ip+"   "+entry.name)
		elif cmd=="show ip route":
			if s.gateway: report.append("C   "+VL.Subnet.network(s.gateway,s.get("prefix",24))+"   "+prefix+s.gateway)
		elif not cmd.begins_with("show interfaces"):
			var members := []
			for i in ports.size():
				var p := VL.port(unit,ports[i].interface_name)
				if p.mode=="access" and p.access==n: members.append(str(i+1))
			if cmd!="show ip dhcp pool":
				report.append(prefix+s.name+("   "+VL.cidr(s) if s.gateway else "")+"   access: "+",".join(members))
			if s.pool: report.append(prefix+"DHCP "+VL.pool_text(s)+"   DNS "+s.pool.dns)
	if VL.l3(unit) and cmd in ["all","show ip route"]:
		report.append_array(Routes.report(unit))
		if cmd=="show ip route":
			var learned := OspfCLI.report(unit,"show ip route ospf")
			if learned: report.append(learned)
	if cmd=="all" or cmd.begins_with("show interfaces"):
		for i in ports.size():
			var p := VL.port(unit,ports[i].interface_name)
			if p.mode=="trunk": report.append("RJ45 %d   trunk   native %d   allowed %s" % [i+1,p.native,p.allowed])
			elif cmd=="show interfaces switchport": report.append("RJ45 %d   access %d" % [i+1,p.access])
	return "\n".join(report) if report else "Brak wpisów."

func vlan_result(error: String,detail: String) -> String:
	if error: return error
	Config.record(unit,"COM • "+detail)
	Power.refresh(field.occupied)
	return "OK   "+detail

func vlan_command(a: PackedStringArray,line: String) -> String:
	var cmd := " ".join(a)
	var positive := cmd.trim_prefix("no ")
	if positive.begins_with("router ospf") or positive.begins_with("ip ospf") or positive.get_slice(" ",0) in ["router-id","network","passive-interface","default-information"]:
		var error := OspfCLI.change(unit,cmd,vlan_id)
		if not error and positive.begins_with("router ospf"):
			ospf_context = cmd==positive
			selected = -1
			vlan_id = 0
		return vlan_result(error,cmd)
	if a[0] in ["interface","vlan"]: ospf_context = false
	if cmd.begins_with("ip route ") or cmd.begins_with("no ip route "):
		var remove := a[0]=="no"
		var text := " ".join(a.slice(3 if remove else 2))
		return vlan_result(Routes.save(unit,text,"",remove),cmd)
	if not VL.l3(unit):
		if cmd in ["ip routing","no ip routing"] or cmd.begins_with("interface vlan ") or a[0]=="rule": return VL.L2_ONLY
		if vlan_id and (cmd.begins_with("ip address ") or cmd.begins_with("dhcp pool ") or cmd in ["no ip address","no dhcp pool"]): return VL.L2_ONLY
	if a[0]=="rule": return vlan_result(Rules.change(unit,a.slice(1)),cmd)
	if selected>=0 and a[0]=="switchport":
		var key: String = {"switchport mode":"mode","switchport access vlan":"access","switchport trunk allowed vlan":"allowed","switchport trunk native vlan":"native"}.get(" ".join(a.slice(0,a.size()-1)),"")
		if not key: return help()
		return vlan_result(VL.save_port(unit,ports[selected].interface_name,key,a[-1]),"RJ45 %d • %s" % [selected+1,cmd])
	if cmd in ["ip routing","no ip routing"] and VL.l3(unit):
		return setting("ip_routing",cmd=="ip routing",cmd)
	if a.size()==3 and cmd.begins_with("no vlan "):
		var result := VL.save(unit,VL.vid(a[2]),"delete")
		if not result: vlan_id = 0
		return vlan_result(result,cmd)
	if a[0]=="vlan" or cmd.begins_with("interface vlan ") and VL.l3(unit):
		var svi := a[0]=="interface"
		if svi and a.size()!=3 or not svi and a.size()!=2 and (a.size()<4 or a[2]!="name"): return "vlan ID [name NAZWA]"
		var n := VL.vid(a[2 if svi else 1])
		var title := " ".join(line.split(" ",false).slice(3))
		if n not in VL.networks(unit) or title:
			var error := VL.save(unit,n,"name" if n in VL.networks(unit) else "add",title)
			if error: return error
		selected = -1
		vlan_id = n
		return vlan_result("",cmd)
	if not vlan_id: return ""
	if a[0]=="name" and a.size()>1: return vlan_result(VL.save(unit,vlan_id,"name",line.substr(5)),line)
	if not VL.l3(unit): return ""
	if cmd=="no ip address" or cmd.begins_with("ip address ") and a.size() in [3,4]:
		return vlan_result(VL.save(unit,vlan_id,"gateway","" if a[0]=="no" else " ".join(a.slice(2))),cmd)
	if cmd=="no dhcp pool" or cmd.begins_with("dhcp pool "):
		return vlan_result(VL.save(unit,vlan_id,"pool","off" if a[0]=="no" else " ".join(a.slice(2))),cmd)
	return ""

func wifi_policy(args: PackedStringArray) -> String:
	var error := ""
	if args.size()==3 and args[1] in ["block","unblock"]:
		var address := Wifi.Policy.normalize(args[2])
		var rule := Wifi.Policy.client(unit,address)
		error = Wifi.Policy.save(unit,address,"",str(rule.down),str(rule.up),args[1]=="block")
	elif args.size()==6 and args[1]=="limit":
		if args[2]=="mac":
			var address := Wifi.Policy.normalize(args[3])
			error = Wifi.Policy.save(unit,address,"",args[4],args[5],Wifi.Policy.client(unit,address).blocked)
		elif args[2]=="ssid":
			var n := args[3].to_int()-1
			var profiles := Wifi.profiles(unit)
			if not args[3].is_valid_int() or n<0 or n>=profiles.size(): return "Numer SSID poza zakresem."
			error = Wifi.Policy.save(unit,"",profiles[n].ssid,args[4],args[5])
		else: return help()
	else: return help()
	if error: return error
	preload("res://scripts/wifi_traffic.gd").rebalance(unit)
	return vlan_result(""," ".join(args))

func wifi_command(line: String,args: PackedStringArray) -> String:
	if args.size()>=2 and args[1] in ["block","unblock","limit"]: return wifi_policy(args)
	if args.size()>=3 and args[1]=="radio":
		var band := args[2].replace(",",".")
		if band not in Wifi.Bands.supported(unit): return "Dostępne pasma • "+", ".join(Wifi.Bands.supported(unit))+" GHz"
		var cfg := Wifi.Bands.settings(unit,band)
		var off := args.size()==4 and args[3]=="off"
		if not off:
			if args.size() not in [5,6] or (args[3]!="auto" and not args[3].is_valid_int()) or not args[4].is_valid_int() or (args.size()==6 and not args[5].is_valid_int()):
				return "wifi radio PASMO KANAŁ|auto MOC [MHz]   •   wifi radio PASMO off"
		var automatic: bool = cfg.auto if off else args[3]=="auto"
		var channel: int = cfg.channel if off or automatic else int(args[3])
		var width: int = int(args[5]) if args.size()==6 else cfg.width
		var power: int = cfg.power if off else int(args[4])
		var error := Wifi.Bands.configure(unit,band,not off,channel,power,width,automatic)
		return vlan_result(error,Wifi.Bands.status(unit,band))
	if args.size()<3 or not args[2].is_valid_int(): return help()
	var index := int(args[2])-1
	if index<0 or index>=Wifi.limit(unit) or index>Wifi.profiles(unit).size(): return "Numer SSID poza zakresem."
	if args[1]=="delete" and args.size()==3:
		return vlan_result(Wifi.remove(unit,index),"Usunięto SSID "+args[2])
	if args[1]!="set" or args.size()<6: return help()
	var vid := 1 if args[3]=="native" else VL.vid(args[3])
	if not vid or vid!=1 and not Wifi.tier(unit): return "Ten VLAN jest niedostępny."
	var mode := args[4]
	if mode not in Wifi.modes(unit): return "Dostępne tryby • "+", ".join(Wifi.modes(unit))
	var ssid := " ".join(line.split(" ",false).slice(5))
	if mode=="open": return vlan_result(Wifi.save(unit,index,ssid,vid,mode),"Wi-Fi • "+ssid)
	wifi_edit = {"index":index,"ssid":ssid,"vid":vid,"mode":mode}
	state = "wifi_key"
	return ""
