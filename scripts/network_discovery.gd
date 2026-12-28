extends RefCounted
## Only the simulated cable graph and in-game wireless associations are visible.
const Media := preload("res://scripts/os_media.gd")
const Hardware := Media.Hardware

static func association(host: Node) -> String:
	if host.startup.get("mode")!="system":
		return ""
	var config: Dictionary = host.startup.disk.config
	if config.wifi and config.ssid!="" and config.ssid in Media.networks(host):
		return config.ssid
	return ""

static func address(host: Node) -> String:
	var config: Dictionary = host.startup.disk.config
	if not config.dhcp:
		return config.ip
	if Media.uplink(host,config)=="":
		return ""
	return "192.168.10.%d" % (30+host.get_instance_id()%210)

static func describe(unit: Node) -> Dictionary:
	if unit.is_in_group("office_printers"):
		if not unit.connected():
			return {}
		return {"printer_id":unit.get_instance_id(),"name":unit.device_type,"type":"Drukarka","info":unit.ip,"detail":"IPP   •   "+unit.status()}
	if unit.is_in_group("system_hosts"):
		if unit.startup.get("mode")!="system":
			return {}
		var disk: Dictionary = unit.startup.disk
		var config: Dictionary = disk.config
		var ip := address(unit)
		if ip=="":
			ip = "Brak DHCP"
		var services := []
		for role in ["files","web","directory","dns_service","dhcp_service","remote"]:
			if config[role]:
				services.append({"files":"Pliki","web":"WWW","directory":"Katalog","dns_service":"DNS","dhcp_service":"DHCP","remote":"Pulpit zdalny"}[role])
		var status := ", ".join(services) if services else "Brak aktywnych usług"
		if services and config.firewall:
			status = "SMB w sieci lokalnej" if config.files and config.smb_rule else "Blokada zapory   •   "+status
		return {"id":unit.get_instance_id(),"name":config.host,"type":"Serwer" if Media.IMAGES[disk.edition].server else "Komputer","info":ip,"detail":Media.IMAGES[disk.edition].name+"   •   "+status}
	if unit.is_in_group("ap_mounts") and unit.device_type in Hardware.ACCESS_POINTS:
		var ap: Dictionary = Hardware.ACCESS_POINTS[unit.device_type]
		return {"name":ap.model,"type":"Punkt dostępowy","info":ap.wifi,"detail":Hardware.label_of(unit.device_type)}
	var id: String = unit.get_meta("network_id","")
	if id in Hardware.NETWORK:
		var spec: Dictionary = Hardware.NETWORK[id]
		return {"name":spec.model,"type":Hardware.NET_NAMES[spec.kind],"info":"Ethernet","detail":Hardware.label_of(id)}
	return {}

static func scan(host: Node) -> Array:
	var result := []
	if not host.is_inside_tree():
		return result
	var ssid := association(host)
	if ssid=="" and not Media.lan_up(host):
		return result
	var tree := host.get_tree()
	var wifi := {}
	for device in tree.get_nodes_in_group("system_hosts"):
		var name := association(device)
		if name!="":
			if not wifi.has(name):
				wifi[name] = []
			wifi[name].append(device)
	for device in tree.get_nodes_in_group("wireless_routers")+tree.get_nodes_in_group("ap_mounts"):
		if device.get_meta("powered",false):
			var name: String = describe(device).get("name","")
			if name!="":
				if not wifi.has(name):
					wifi[name] = []
				wifi[name].append(device)
	# Computers never forward traffic between Ethernet and wireless networks.
	var queue := [host]
	var seen := {}
	while queue:
		var device: Node = queue.pop_front()
		if not is_instance_valid(device) or seen.has(device):
			continue
		seen[device] = true
		var info := describe(device)
		if device!=host:
			if not info:
				continue
			result.append(info)
			if device.is_in_group("system_hosts") or device.is_in_group("office_printers"):
				continue
		var radio: String = ssid if device==host else info.get("name","")
		if radio in wifi:
			queue.append_array(wifi[radio])
			wifi.erase(radio)
		if device!=host or Media.lan_up(device):
			for id in device.get_meta("lan_neighbors",[]):
				if is_instance_id_valid(id):
					queue.append(instance_from_id(id))
	result.sort_custom(func(a,b):return a.name.naturalnocasecmp_to(b.name)<0)
	return result
