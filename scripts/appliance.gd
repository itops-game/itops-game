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
	for key in ["firmware","events","charge"]:
		if unit.has_meta(key): state[key] = unit.get_meta(key)
	return state

static func restore(unit: Node,state: Dictionary) -> void:
	for key in ["firmware","events","charge"]:
		if state.has(key): unit.set_meta(key,state[key])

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
