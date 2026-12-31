extends RefCounted
const Appliance := preload("res://scripts/appliance.gd")
## Rebuild from wall outlets after a completed connection changes. A disconnected
## loop of power strips cannot act as a source, even if it used to be energized.
const Mapping := preload("res://scripts/wire_map.gd")
const INLETS := ["C14","C20","DC"]
const OFF := Color("162330")
const GREEN := Color("4dff77")
const AMBER := Color("ffae25")

static func indicator(mesh: MeshInstance3D, tint := GREEN) -> void:
	mesh.name = "PowerLED"
	mesh.set_meta("on_color",tint)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = OFF
	mesh.material_override = mat

static func live(unit: Node) -> bool:
	return unit.get("device_type")=="power_socket" or unit.get_meta("powered",false)

static func online(unit: Node) -> bool:
	return is_instance_valid(unit) and live(unit) and unit.get_meta("running",true)

static func ready(unit: Node) -> bool:
	return online(unit) and (not unit.has_method("post_passed") or unit.post_passed())

static func _lan_ready(port: Dictionary) -> bool:
	var unit: Node = port.unit
	if not Appliance.value(unit,port.get("interface_name","")): return false
	if not ready(unit) or (port.has("part_slot") and unit._slots[port.part_slot].get("faulty",false)):
		return false
	if not unit.has_method("post_passed"):
		return true
	var card := "expansion" if port.get("expansion",false) else "onboard"
	return unit.bios_settings.get("lan",true) and unit.bios_settings.get(card,true)

static func toggle(unit: Node, occupied: Dictionary) -> void:
	var enabled: bool = not unit.get_meta("switch_on")
	unit.set_meta("switch_on",enabled)
	unit.get_node("Chassis/Rocker").rotation.x = deg_to_rad(-13 if enabled else 13)
	refresh(occupied)

static func electrical(unit: Node) -> bool:
	return unit.get_meta("electrical",false) or unit.has_method("set_loose_context") or unit.get("device_type") in ["monitor","power_socket"] or unit.is_in_group("ap_mounts")

static func _poe(source: Dictionary, receiver: Dictionary) -> bool:
	return source.unit.get_meta("poe",false) and receiver.unit.is_in_group("ap_mounts") and Appliance.value(source.unit,"poe_"+source.get("interface_name",""))

# A passive port is a single circuit. Never switch traffic between adjacent sockets.
static func circuit(occupied: Dictionary,a: Dictionary,b: Dictionary) -> Dictionary:
	var rates := preload("res://scripts/hardware.gd").CABLE_MBPS
	var cable: String = occupied[a.id].cable
	var pins: Array = occupied[a.id].transmit(Mapping.STRAIGHT,a)
	var visited := {}
	var jacks := []
	while b.unit.get_meta("permanent",{}).has(b.id):
		if b.id in visited: return {}
		visited[b.id] = true
		var line: Node = b.unit.get_meta("permanent")[b.id]
		pins = line.transmit(pins,b)
		var remote: Dictionary = line.ends[1] if line.ends[0].id==b.id else line.ends[0]
		jacks.append_array([b,remote])
		if not occupied.has(remote.id): return {}
		var lead: Node = occupied[remote.id]
		pins = lead.transmit(pins,remote)
		for part in [line.cable,lead.cable]:
			if rates.get(part,1000)<rates.get(cable,1000): cable = part
		b = lead.ends[1] if lead.ends[0].id==remote.id else lead.ends[0]
	if a.unit==b.unit or (jacks and a.id>b.id): return {}
	var limit := mini(Mapping.limit(pins),mini(Appliance.port_limit(a),Appliance.port_limit(b)))
	if not limit: return {}
	return {"ends":[a,b],"cable":cable,"jacks":jacks,"limit":limit}

static func refresh(occupied: Dictionary, removed := []) -> void:
	var devices := {}
	var ethernet := []
	var outputs := {}
	for p in removed:
		devices[p.unit] = true
	for key in occupied:
		var ends: Array = occupied[key].ends
		var a: Dictionary = ends[0]
		var b: Dictionary = ends[1]
		if key!=a.id:
			continue
		devices[a.unit] = true
		devices[b.unit] = true
		var src := a
		var dst := b
		if a.kind=="RJ45":
			if a.unit.get_meta("permanent",{}).has(a.id):
				if b.unit.get_meta("permanent",{}).has(b.id): continue
				var tmp := a
				a = b
				b = tmp
			var path := circuit(occupied,a,b)
			if not path: continue
			ethernet.append(path)
			b = path.ends[1]
			src = a
			dst = b
			if _poe(b,a):
				src = b
				dst = a
			elif not _poe(a,b):
				continue
		elif a.kind in INLETS:
			src = b
			dst = a
		elif b.kind not in INLETS:
			continue
		if src.unit.has_meta("capacity") and not Appliance.output_on(src.unit,src.get("label","")): continue
		if dst.has("part_slot") and dst.unit._slots[dst.part_slot].get("faulty",false): continue
		if not outputs.has(src.unit):
			outputs[src.unit] = []
		outputs[src.unit].append(dst)

	var queue: Array[Node] = []
	var monitor := {}
	for device in devices:
		if Appliance.kind(device) in Appliance.SYSTEMS:
			monitor[device] = [live(device),device.get_meta("links",{}).size(),device.get_meta("grid",false)]
		device.set_meta("powered",false)
		device.set_meta("feeds",{})
		device.set_meta("live_psus",{})
		device.set_meta("links",{})
		device.set_meta("link_limits",{})
		device.set_meta("lan_neighbors",[])
		device.set_meta("lan_paths",[])
		device.set_meta("internet",false)
		device.set_meta("poe_ports",{})
		if live(device):
			queue.append(device)
	# Resolve mains first. Battery-fed loops must never recharge themselves.
	_propagate(queue,outputs)
	for unit in devices:
		if not unit.has_meta("capacity"):
			continue
		var grid := live(unit)
		unit.set_meta("grid",grid)
		if not grid and unit.get_meta("charge")>0 and (outputs.has(unit) or unit.has_meta("firmware") and unit.get_meta("wired",0)>0):
			unit.set_meta("powered",true)
			queue.append(unit)
	_propagate(queue,outputs)
	for unit in devices:
		if unit.has_method("sync_power"):
			if not live(unit):
				unit.set_meta("running",false)
			unit.sync_power()
	var peers := {}
	for path in ethernet:
		var ends: Array = path.ends
		if _lan_ready(ends[0]) and _lan_ready(ends[1]):
			for i in 2:
				if _poe(ends[i],ends[1-i]):
					ends[i].unit.get_meta("poe_ports")[ends[i].id] = true
			for p in ends+path.jacks:
				p.unit.get_meta("links")[p.id] = true
				p.unit.get_meta("link_limits")[p.id] = path.limit
			for i in 2:
				var unit: Node = ends[i].unit
				if not peers.has(unit):
					peers[unit] = []
				peers[unit].append(ends[1-i].unit)
				var peer: Dictionary = ends[1-i]
				var cable: String = path.cable
				unit.get_meta("lan_neighbors").append(peer.unit.get_instance_id())
				unit.get_meta("lan_paths").append({"limit":path.limit,"cable":cable,"dev":ends[i].get("interface_name","eth0"),"other":peer.get("interface_name","eth0"),"id":peer.unit.get_instance_id()})
	_internet(peers)
	for device in devices:
		_update_lights(device)
		if not monitor.has(device): continue
		var prev: Array = monitor[device]
		if prev[0]!=live(device):
			Appliance.invalidate(device)
			if live(device): Appliance.ip(device)
			Appliance.record(device,"Start systemu" if live(device) else "Utrata zasilania")
		elif live(device) and prev[2]!=device.get_meta("grid",false):
			Appliance.record(device,"Zasilanie sieciowe" if device.get_meta("grid") else "Praca na baterii")
		if live(device) and prev[1]!=device.get_meta("links").size():
			Appliance.record(device,"Aktywne łącza • %d" % device.get_meta("links").size())

# In-game routers provide the simulated ISP. Endpoints never forward traffic.
static func _internet(peers: Dictionary) -> void:
	var models := preload("res://scripts/hardware.gd").NETWORK
	var queue := []
	for unit in peers:
		var model: String = unit.get_meta("network_id","")
		if models.get(model,{}).get("kind")=="router" and Appliance.value(unit,"wan"):
			unit.set_meta("internet",true)
			queue.append(unit)
	while queue:
		var source: Node = queue.pop_back()
		for neighbor in peers[source]:
			if neighbor.get_meta("internet",false):
				continue
			neighbor.set_meta("internet",true)
			var model: String = neighbor.get_meta("network_id","")
			if models.get(model,{}).get("kind") in ["switch","firewall"] and Appliance.value(neighbor,"wan"):
				queue.append(neighbor)

static func _propagate(queue: Array[Node], outputs: Dictionary) -> void:
	while not queue.is_empty():
		var source := queue.pop_back() as Node
		for input in outputs.get(source,[]):
			input.unit.get_meta("feeds")[input.id] = true
			if input.has("part_slot"): input.unit.get_meta("live_psus")[input.part_slot] = true
			if input.unit.get_meta("switch_on",true) and not live(input.unit):
				input.unit.set_meta("powered",true)
				queue.append(input.unit)

static func percent(ups: Node) -> int:
	return ceili(100.0*ups.get_meta("charge")/ups.get_meta("capacity"))

static func tick(occupied: Dictionary, seconds: float) -> void:
	var seen := {}
	var expired := false
	for wire in occupied.values():
		for p in wire.ends:
			var unit: Node = p.unit
			if seen.has(unit) or not unit.has_meta("capacity"):
				continue
			seen[unit] = true
			var charge: float = unit.get_meta("charge")
			if unit.get_meta("grid",false):
				charge = minf(unit.get_meta("capacity"),charge+seconds)
			elif live(unit):
				charge = maxf(0.0,charge-seconds)
				expired = expired or charge==0.0
			if charge!=unit.get_meta("charge"):
				unit.set_meta("charge",charge)
				_update_lights(unit)
	if expired:
		refresh(occupied)

static func _update_lights(unit: Node) -> void:
	var powered := live(unit)
	var bulb := unit.find_child("PowerLED",true,false) as MeshInstance3D
	if bulb:
		bulb.material_override.albedo_color = bulb.get_meta("on_color") if powered else OFF
	if unit.is_in_group("office_printers"):
		unit.refresh_display()
	if unit.get("device_type")=="monitor" and unit.has_method("refresh_video"):
		unit.refresh_video()
	if unit.has_meta("running"):
		unit.refresh_status()
	var chassis := unit.get_node_or_null("Chassis")
	if not chassis:
		return
	var key_mesh := chassis.get_node_or_null("Rocker/Key") as MeshInstance3D
	if key_mesh:
		var red := key_mesh.material_override as StandardMaterial3D
		red.emission_enabled = powered
		red.emission = Color("ff1824")
	var kvm := chassis.get_node_or_null("Ports")
	if kvm:
		kvm.refresh()
	var panel := chassis.get_node_or_null("UPSStatus") as Label3D
	var mains: bool = unit.get_meta("grid",false)
	if panel:
		panel.text = (("AC " if mains else "BAT ")+str(percent(unit))+"%") if powered else ""
		panel.modulate = GREEN if mains else AMBER
		if powered and not mains and percent(unit)<=Appliance.value(unit,"alarm",20): panel.modulate = Color("ff544c")
	var power := chassis.get_node_or_null("lights") as MultiMeshInstance3D
	if power:
		var colors: Array = power.get_meta("on_colors")
		for i in colors.size():
			var color: Color = colors[i]
			if panel:
				color = GREEN if mains else AMBER
				if i<9 and i*100>=percent(unit)*9:
					color = OFF
			power.multimesh.set_instance_color(i,color if powered else OFF)
	var leds := chassis.get_node_or_null("links") as MultiMeshInstance3D
	var pilots := chassis.get_node_or_null("pilots") as MultiMeshInstance3D
	if not leds and not pilots:
		return
	# Two lenses per data jack. The left reports carrier, the right PoE.
	var jacks: Array = unit.get_meta("jacks")
	for i in jacks.size():
		var key := "%d/%d" % [unit.get_instance_id(),i]
		if jacks[i].has("pilot"):
			var fed: bool = unit.get_meta("feeds").has(key)
			pilots.multimesh.set_instance_color(jacks[i].pilot,GREEN if fed else OFF)
		if not jacks[i].has("led"):
			continue
		var n: int = jacks[i].led
		var up: bool = unit.get_meta("links").has(key)
		var poe: bool = up and unit.get_meta("poe",false) and unit.get_meta("poe_ports",{}).has(key)
		leds.multimesh.set_instance_color(n,GREEN if up else OFF)
		leds.multimesh.set_instance_color(n+1,AMBER if poe else OFF)
