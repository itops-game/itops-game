extends RefCounted
## Only the gateways reached by a local broadcast can offer a binding.
const VL := preload("res://scripts/vlan.gd")
const FW := preload("res://scripts/fenora_firewall.gd")
const Media := FW.Media

static func clear(cfg: Dictionary) -> void:
	if not cfg.has("vlan_binding"): return
	var old: Dictionary = cfg.vlan_binding
	if cfg.dhcp:
		cfg.dns = old.dns
		cfg.gateway = old.gateway
		cfg.prefix = old.prefix
	cfg.erase("lease")
	cfg.erase("lease_server")
	cfg.erase("vlan_binding")

static func local_edges(host: Node,dev: String) -> Array:
	if dev=="wlan0" or not dev and not Media.lan_up(host):
		return VL.edges(host,"wlan0") if Media.has_radio(host) else []
	if dev: return VL.edges(host,dev) if Media.carrier(host,dev) else []
	var result := []
	for nic in host.get_meta("vlan_edges",{}):
		if Media.carrier(host,nic): result.append_array(VL.edges(host,nic))
	return result

static func request(host: Node,dev: String,cfg: Dictionary) -> bool:
	var disk: Dictionary = host.startup.disk
	var client: String = disk.realm+("/"+dev if Media.managed(host) else "")
	for edge in local_edges(host,dev):
		if edge.wan or not is_instance_id_valid(edge.id): continue
		var server := instance_from_id(edge.id)
		var pool: Dictionary = VL.networks(server).get(edge.vid,{}).get("pool",{})
		if not pool: continue
		if not FW.permits(host,true,9,"UDP",67,edge.gateway,false): return true
		var all: Dictionary = server.get_meta("vlan_leases",{})
		if not all.has(edge.vid): all[edge.vid] = {}
		var leases: Dictionary = all[edge.vid]
		var busy := {}
		for peer in host.get_tree().get_nodes_in_group("system_hosts"):
			if peer.startup.get("mode")!="system": continue
			for nic in Media.interfaces(peer):
				var adapter := Media.adapter(peer,nic)
				if not adapter.dhcp and edge in local_edges(peer,nic): busy[adapter.ip] = true
		var ip: String = leases.get(client,{}).get("ip","")
		if not ip or ip in busy:
			ip = ""
			for entry in leases.values(): busy[entry.ip] = true
			var i := VL.Subnet.number(pool.first)
			var last := VL.Subnet.number(pool.last)
			while i<=last:
				var candidate := VL.Subnet.format_ip(i)
				i += 1
				if candidate not in busy:
					ip = candidate
					break
		if not ip: return true
		leases[client] = {"ip":ip,"name":disk.config.host}
		server.set_meta("vlan_leases",all)
		cfg.vlan_binding = {"id":edge.id,"vid":edge.vid,"gateway":cfg.gateway,"dns":cfg.dns,"prefix":cfg.prefix}
		cfg.lease = ip
		cfg.lease_server = edge.gateway
		cfg.gateway = edge.gateway
		cfg.dns = pool.dns
		cfg.prefix = str(edge.prefix)
		return true
	return false

# Reconcile after a physical or firmware change. Keep existing clients first
# so another client's renewal does not steal their address.
static func reconcile(tree: SceneTree,devices: Dictionary) -> void:
	var waiting := []
	var active := {}
	var changed := {}
	for host in tree.get_nodes_in_group("system_hosts"):
		if host.startup.get("mode")!="system": continue
		var disk: Dictionary = host.startup.disk
		var adapters: Dictionary = disk.lunaris.adapters if Media.managed(host) else {"":disk.config}
		for dev in adapters:
			var cfg: Dictionary = adapters[dev]
			if not cfg.dhcp:
				clear(cfg)
				continue
			var edges := local_edges(host,dev)
			if not cfg.has("vlan_binding") and not edges.any(func(e): return not e.wan): continue
			changed[host] = true
			clear(cfg)
			waiting.append([host,dev,cfg])
			for edge in edges:
				if edge.wan: continue
				var client: String = disk.realm+("/"+dev if dev else "")
				active[[edge.id,edge.vid,client]] = true
	for device in devices:
		if not device.has_meta("vlan_leases"): continue
		var table: Dictionary = device.get_meta("vlan_leases")
		for n in table.keys():
			for client in table[n].keys():
				if not active.has([device.get_instance_id(),n,client]): table[n].erase(client)
	for item in waiting: request(item[0],item[1],item[2])
	for host in changed:
		if Media.managed(host): Media.sync_primary(host,host.startup.disk)

# Movement and door animation do not rebuild the cable graph. Keep an existing
# lease across a handoff on the same VLAN and renew only on a scope change.
static func poll_radios(tree: SceneTree) -> void:
	for host in tree.get_nodes_in_group("system_hosts"):
		if host.startup.get("mode")!="system": continue
		var disk: Dictionary = host.startup.disk
		var managed := Media.managed(host)
		if managed and not disk.lunaris.adapters.has("wlan0"): continue
		if not managed and Media.lan_up(host): continue
		var cfg := Media.adapter(host,"wlan0")
		if not cfg.dhcp: continue
		var p := Media.Wifi.active(host) if Media.has_radio(host) else {}
		var link := [disk.realm,p.get("ssid",""),p.device.get_instance_id() if p and p.device else 0,p.get("vid",0)]
		if host.get_meta("last_radio_link",[])==link: continue
		var initial := not host.has_meta("last_radio_link")
		host.set_meta("last_radio_link",link)
		if initial and not cfg.has("vlan_binding") and (not p or not p.device): continue
		if cfg.has("vlan_binding"):
			var old: Dictionary = cfg.vlan_binding
			if local_edges(host,"wlan0").any(func(e): return not e.wan and e.id==old.id and e.vid==old.vid): continue
		load("res://scripts/server_roles.gd").renew(host,"wlan0")
