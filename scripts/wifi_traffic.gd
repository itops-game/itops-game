extends RefCounted
const Policy := preload("res://scripts/wifi_policy.gd")

# Divide each router subscription between active computers first, then files.
# Slow writers release unused capacity to the remaining consumers.
static func fair_share(limits: Array,budget: int) -> int:
	limits.sort()
	for i in limits.size():
		var share := floori(float(budget)/(limits.size()-i))
		if limits[i]>=share: return maxi(1,share)
		budget -= limits[i]
	return int(limits.back()) if limits else 0

# Inspect the live jobs, without retaining references to closed sessions.
static func active(tree: SceneTree,caller = null) -> Array:
	var jobs := []
	if caller:
		for item in caller.downloads:
			if not item.paused: jobs.append([caller.host,item])
	if not tree: return jobs
	for machine in tree.get_nodes_in_group("system_hosts"):
		if machine.startup.get("mode")!="system" or not machine.desktop or not machine.desktop.shell: continue
		var shell: Control = machine.desktop.shell
		if shell.copying and shell.copying.network: jobs.append([machine,shell.copying])
		if not shell.windows.has(2): continue
		var browser = shell.windows[2].session
		if browser==caller: continue
		for item in browser.downloads:
			if not item.paused: jobs.append([machine,item])
	return jobs

# Share airtime per station on each physical band, across SSIDs and VLANs.
# A slow station gets the same time but transfers fewer bytes. Reassign
# unused time when the WAN, disk or another link caps a station.
static func share_radio(stations: Dictionary) -> void:
	var demands := []
	for client in stations.values():
		var total := 0
		for job in client.files: total += job.cap
		demands.append(ceili(float(total)*1000000.0/client.capacity))
	var airtime := fair_share(demands,1000000)
	for client in stations.values():
		var budget := maxi(1,floori(client.capacity*float(airtime)/1000000.0))
		var limit := fair_share(client.files.map(func(f):return f.cap),budget)
		for job in client.files: job.cap = mini(job.cap,limit)

# Aggregate directional budgets across files and physical bands. Apply
# client limits first so the SSID can reuse a capped client's spare share.
static func add_limit(groups: Dictionary,key: Array,rate: int,hop: Dictionary,item: Dictionary) -> void:
	if rate<=0: return
	if key not in groups: groups[key] = {"budget":rate*125000,"clients":{}}
	var clients: Dictionary = groups[key].clients
	if not clients.has(hop.mac): clients[hop.mac] = []
	clients[hop.mac].append(item)

static func apply_limits(groups: Dictionary) -> void:
	for group in groups.values():
		var demands := []
		for jobs in group.clients.values():
			var total := 0
			for item in jobs: total += item.cap
			demands.append(total)
		var share := fair_share(demands,group.budget)
		for jobs in group.clients.values():
			var limit := fair_share(jobs.map(func(item):return item.cap),share)
			for item in jobs: item.cap = mini(item.cap,limit)

static func rebalance(host: Node,caller = null) -> void:
	var providers := {}
	var radios := {}
	var devices := {}
	var networks := {}
	var jobs := active(host.get_tree() if host.is_inside_tree() else null,caller)
	for entry in jobs:
		var machine: Node = entry[0]
		var item: Dictionary = entry[1]
		var spec: Dictionary = item.speed
		item.cap = spec.rate
		if spec.has("isp"):
			var isp: int = spec.isp
			if isp not in providers: providers[isp] = {}
			if machine not in providers[isp]: providers[isp][machine] = []
			providers[isp][machine].append(item)
		for hop in spec.get("radios",[]):
			if not is_instance_id_valid(hop.ap): continue
			var ap := instance_from_id(hop.ap)
			var client := Policy.client(ap,hop.mac)
			var network := Policy.network(ap,hop.ssid)
			add_limit(devices,[hop.ap,hop.mac,hop.direction],client[hop.direction],hop,item)
			add_limit(networks,[ap.get_meta("wifi_budget",hop.ap),hop.ssid,hop.direction],network[hop.direction],hop,item)
			var key := [hop.ap,hop.band]
			if key not in radios: radios[key] = {}
			var stations: Dictionary = radios[key]
			if hop.station not in stations:
				stations[hop.station] = {"capacity":hop.mbps*75000,"files":[]}
			stations[hop.station].files.append(item)
	apply_limits(devices)
	apply_limits(networks)
	for stations in radios.values(): share_radio(stations)
	for entry in jobs:
		var item: Dictionary = entry[1]
		item.rate = item.cap
	for group in providers.values():
		var demands := []
		var wan := 0
		for files in group.values():
			var total := 0
			var disks := {}
			for item in files:
				var spec: Dictionary = item.speed
				wan = spec.wan
				disks[spec.drive] = disks.get(spec.drive,0)+1
			for item in files:
				var spec: Dictionary = item.speed
				item.cap = mini(item.cap,floori(float(spec.write)/disks[spec.drive]))
				total += item.cap
			demands.append(mini(total,files[0].speed.nic))
		var allowed := fair_share(demands,wan)
		for files in group.values():
			var cap := fair_share(files.map(func(f):return f.cap),mini(allowed,files[0].speed.nic))
			for item in files:
				item.rate = mini(item.cap,cap)
				item.duration = item.elapsed+(item.bytes-item.done)/item.rate
