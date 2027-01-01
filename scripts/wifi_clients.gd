extends RefCounted
const Media := preload("res://scripts/os_media.gd")
const Bands := Media.Wifi.Bands
const Traffic := preload("res://scripts/wifi_traffic.gd")

# Locally administered unicast addresses belong to the simulated host
# and adapter type, independent of DHCP, SSID or the current AP.
static func mac(host: Node) -> String:
	var id := host.get_instance_id()
	return "%02X:%02X:%02X:%02X:%02X:%02X" % [2 if Bands.supports_6ghz(host) else 6,
		(id>>32)&255,(id>>24)&255,(id>>16)&255,(id>>8)&255,id&255]

static func list(ap: Node) -> Array:
	var rows := []
	if not Media.Appliance.radio(ap): return rows
	var rates := {}
	for entry in Traffic.active(ap.get_tree()):
		var job: Dictionary = entry[1]
		for hop in job.speed.get("radios",[]):
			if hop.ap==ap.get_instance_id():
				rates[hop.station] = rates.get(hop.station,0)+job.rate
	for host in ap.get_tree().get_nodes_in_group("system_hosts"):
		if host.startup.get("mode")!="system" or not Media.has_radio(host): continue
		var p := Media.Wifi.active(host)
		if p.get("device")!=ap: continue
		var ip := Media.device_ip(host,"wlan0")
		rows.append({"name":host.startup.disk.config.host,"mac":mac(host),"ip":ip if ip else "Brak IP",
			"ssid":p.ssid,"band":Bands.label(p.band),"dbm":p.dbm,
			"speed":Bands.throughput(host,p,Bands.adapter_speed(host)),
			"traffic":rates.get(host.get_instance_id(),0)/125000.0})
	rows.sort_custom(func(a,b):return a.name.naturalnocasecmp_to(b.name)<0)
	return rows

static func report(ap: Node) -> String:
	var rows := list(ap)
	var lines := ["Klienci Wi-Fi   %d" % rows.size()]
	for r in rows:
		lines.append("%s   %s   %s   %s   %s" % [r.name,r.ip,r.mac,r.ssid,r.band])
		lines.append("  %d dBm   łącze %d Mb/s   transfer %.2f Mb/s" % [r.dbm,r.speed,r.traffic])
	return "\n".join(lines)
