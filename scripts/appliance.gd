extends RefCounted
## Simulated firmware settings belong to a physical appliance. Port keys use
## connector labels, which stay stable when a rack model is rebuilt.
const Hardware := preload("res://scripts/hardware.gd")
const SYSTEMS := {"switch":"FabricOS","router":"RouteOS","firewall":"GuardOS","ups":"ReserveOS","ap":"AirOS"}

static func model_id(unit: Node) -> String:
	if unit.is_in_group("ap_mounts"): return unit.device_type
	return unit.get_meta("network_id","")

static func kind(unit: Node) -> String:
	var id := model_id(unit)
	if id in Hardware.ACCESS_POINTS: return "ap"
	return Hardware.NETWORK.get(id,{}).get("kind","")

static func model(unit: Node) -> String:
	var id := model_id(unit)
	return Hardware.ACCESS_POINTS[id].model if id in Hardware.ACCESS_POINTS else Hardware.NETWORK[id].model

static func value(unit: Node,key: String,default_value: Variant = true) -> Variant:
	return unit.get_meta("firmware",{}).get(key,default_value)

static func record(unit: Node,entry: String) -> void:
	var events: Array = unit.get_meta("events",[])
	events.push_front(Time.get_time_string_from_system()+"   "+entry)
	if events.size()>24: events.pop_back()
	unit.set_meta("events",events)

static func snapshot(unit: Node) -> Dictionary:
	var state := {}
	for key in ["firmware","events","charge","factory_ip"]:
		if unit.has_meta(key): state[key] = unit.get_meta(key)
	return state

static func restore(unit: Node,state: Dictionary) -> void:
	for key in ["firmware","events","charge","factory_ip"]:
		if state.has(key): unit.set_meta(key,state[key])

static func wifi_managed(unit: Node) -> bool:
	return value(unit,"wifi_owner","")!=""

static func wifi_lock(unit: Node) -> String:
	return "Zmień ustawienia Wi-Fi na kontrolerze "+str(value(unit,"controller_ip",""))+"."

static func has_wifi(unit: Node) -> bool:
	return kind(unit)=="ap" or model_id(unit) in ["router_home","mesh"]

static func radio(unit: Node) -> bool:
	return unit.get_meta("powered",false) and value(unit,"radio")

static func ssid(unit: Node) -> String:
	return value(unit,"ssid",model(unit))

static func wan(unit: Node) -> int:
	var max_rate: int = Hardware.WAN_MBPS[Hardware.NETWORK[model_id(unit)].tier]
	return mini(max_rate,value(unit,"wan_rate",max_rate))

static func output_on(unit: Node,label: String) -> bool:
	return value(unit,"outputs") and value(unit,label)

static func port_limit(p: Dictionary) -> int:
	return value(p.unit,"rate_"+p.get("interface_name",""),40000)

# The factory sticker follows the item through the warehouse and remounts.
static func ip(unit: Node) -> String:
	if not unit.has_meta("factory_ip"):
		var tree := unit.get_tree()
		var index: int = tree.get_meta("next_mgmt",0)
		tree.set_meta("next_mgmt",index+1)
		# Avoid the gateway, built-in printers, static PC and office DHCP pool.
		var pool := range(2,15)+range(17,20)+range(21,30)+range(240,255)
		var subnet := 10+int(index/pool.size())
		unit.set_meta("factory_ip","192.168.%d.%d" % [subnet,pool[index%pool.size()]])
	return value(unit,"address",unit.get_meta("factory_ip"))

static func hostname(unit: Node) -> String:
	return value(unit,"hostname",model_id(unit).to_upper().replace("_","-"))

static func invalidate(unit: Node) -> void:
	unit.set_meta("session_epoch",unit.get_meta("session_epoch",0)+1)

static func login(unit: Node,user: String,password: String,via: String) -> bool:
	var secret: String = value(unit,"secret","")
	var ok: bool = user=="admin" and (password=="admin" if not secret else (value(unit,"salt","")+password).sha256_text()==secret)
	record(unit,via+(" • zalogowano admin" if ok else " • odrzucono logowanie"))
	return ok

static func set_option(unit: Node,key: String,setting: Variant) -> void:
	var settings: Dictionary = unit.get_meta("firmware",{})
	settings[key] = setting
	unit.set_meta("firmware",settings)

static func change_password(unit: Node,password: String) -> void:
	var salt := Crypto.new().generate_random_bytes(16).hex_encode()
	set_option(unit,"salt",salt)
	set_option(unit,"secret",(salt+password).sha256_text())
	invalidate(unit)
	record(unit,"Zmieniono hasło administratora")

const Subnet := preload("res://scripts/subnet.gd")

static func cidr(unit: Node) -> String:
	return ip(unit)+"/"+str(value(unit,"management_prefix",24))

static func management_error(unit: Node,text: String) -> String:
	var address := Subnet.parse(text)
	if not address: return "Wpisz IPv4 z maską, np. 192.168.10.12/25."
	var number := Subnet.number(address.ip)
	for s in value(unit,"vlans",{}).values():
		if s.gateway==address.ip: return "Adres zajęty przez bramę VLAN."
		if s.pool and Subnet.number(s.pool.first)<=number and number<=Subnet.number(s.pool.last):
			return "Adres w puli DHCP. Zmień zakres lub adres."
	return ""
