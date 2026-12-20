extends SceneTree
## godot --headless --script res://tests/hardware_test.gd

const Factory := preload("res://scripts/device_factory.gd")
const Hardware := Factory.Hardware
const Rack := preload("res://scripts/rack.gd")
const Bench := preload("res://scripts/service_bench.gd")
const Storage := preload("res://scripts/storage.gd")

var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(condition: bool, description: String) -> void:
	if not condition:
		failures += 1
		push_error(description)

func _run() -> void:
	var shelf := Storage.new()
	_check("toolbox" not in shelf.items, "Tools belong on the workbench")
	for id in Hardware.ACCESS_POINTS:
		_check(id in shelf.items, "AP missing from inventory: " + id)
		var ap := Factory.make(id)
		_check(ap.has_node("Console") == (Hardware.ACCESS_POINTS[id].tier == 3), "AP console: " + id)
		ap.free()
	for id in Hardware.PARTS:
		_check(id in shelf.items, "Missing from inventory: " + id)
		var model := Factory.make_component(id)
		_check(model.get_child_count() > 0, "Missing model: " + id)
		if Hardware.kind(id) in ["motherboard", "cpu", "cooler", "gpu"]:
			var mesh := model.get_child(0) as MeshInstance3D
			_check(mesh != null and mesh.name == id, "Missing GLB model: " + id)
			if mesh:
				var size := mesh.get_aabb().size
				match Hardware.kind(id):
					"motherboard":
						_check(size.x > 0.32 and size.z > 0.36 and size.y < 0.05, "Board geometry: " + id)
					"cpu":
						_check(size.x < 0.07 and size.z < 0.09 and size.y < 0.01, "CPU geometry: " + id)
					"gpu":
						var length_m: float = Hardware.PARTS[id].length_mm * 0.001
						_check(size.x > 0.105 and size.y < 0.05, "Full-height GPU: " + id)
						_check(absf(size.z - length_m) < 0.01, "GPU length: " + id)
					"cooler":
						_check(size.y > 0.035, "Cooler geometry: " + id)
		model.free()
	for id in Hardware.CASES:
		_check(id in shelf.items, "Missing chassis: " + id)
		_case(id)
	shelf.free()
	for id in Hardware.PARTS:
		if Hardware.kind(id) == "motherboard":
			_platform(id)
	_rack()
	_rack_sizes()
	_network_devices()
	_occupied_holes()
	_network_expansion()
	print("[HARDWARE] failures = ", failures)
	quit(1 if failures else 0)

func _platform(board: String) -> void:
	var server = Factory.make("server")
	root.add_child(server)
	_check(server.install_into("motherboard", board), board)
	server.set_slot_screw("motherboard", 1.0)
	var spec: Dictionary = Hardware.PARTS[board]
	var cpu := ""
	for id in Hardware.PARTS:
		var part: Dictionary = Hardware.PARTS[id]
		var slot := ""
		var fits := true
		match part.kind:
			"cpu":
				slot = "cpu2"
				fits = part.socket == spec.socket and part.ddr == spec.ddr
			"ram":
				slot = "ram15"
				fits = part.ddr == spec.ddr
			_:
				continue
		_check(server.install_into(slot, id) == fits, board + " / " + id)
		if fits:
			if part.kind == "cpu":
				cpu = id
			_check(server.take_out(slot) == id, "Part lost: " + id)
		else:
			_check(not server.install_block_reason(id).is_empty(), "Missing incompatibility hint")
	for socket in server.CPU_COOLERS:
		var mount: String = server.CPU_COOLERS[socket]
		_check(server.install_into(socket, cpu), board + " / " + socket)
		for id in Hardware.PARTS:
			if Hardware.kind(id) == "cooler":
				_check(not server.install_into(mount, id), "Missing paste: " + id)
		_check(server.apply_paste(socket), "Paste: " + socket)
		var compatible := 0
		for id in Hardware.PARTS:
			if Hardware.kind(id) != "cooler":
				continue
			var fits: bool = Hardware.PARTS[id].brand == spec.brand
			_check(server.install_into(mount, id) == fits, board + " / " + id)
			if not fits:
				_check(spec.brand in server.install_block_reason(id), "Missing brand: " + id)
				continue
			compatible += 1
			server.set_slot_screw(mount, 1.0)
			_check(server.take_out(mount) == "", "Fastened cooler removed")
			_check(server.take_out(socket) == "", "CPU removed under cooler")
			server.set_slot_screw(mount, 0.0)
			_check(server.take_out(mount) == id, "Cooler lost: " + id)
		_check(compatible == 2, "Expected two coolers for " + board)
	server.free()

func _case(id: String) -> void:
	var server = Factory.make(id)
	root.add_child(server)
	server.set_loose_context(true)
	_check(not server.set_lid(true) and not server.service_detach_lid(), "Floor lid: " + id)
	server.set_loose_context(false)
	var bench := Bench.new()
	root.add_child(bench)
	server.reparent(bench)
	bench.placed_server = server
	_check(server.service_detach_lid() and server.is_lid_open(), "Bench lid: " + id)
	var spec: Dictionary = Hardware.CASES[id]
	_check(server.candidate_slots("psu").size() == spec.psus, id + " PSU bays")
	_check(server.candidate_slots("hdd_sled").size() == spec.bays, id + " HDD slots")
	_check(server.candidate_slots("ssd_adapter").size() == spec.bays, id + " SSD slots")
	for i in spec.bays:
		var bay := "bay%d" % i
		for drive in ["hdd22", "ssd8"]:
			var carrier: String = Hardware.CARRIERS[Hardware.kind(drive)]
			var wrong := "ssd8" if drive == "hdd22" else "hdd22"
			_check(not server.install_into(bay, drive), "Bare drive: " + id + bay)
			_check(server.install_into(bay, carrier), "Carrier: " + id + bay)
			_check(not server.install_into(bay, wrong), "Wrong carrier: " + id + bay)
			_check(server.install_into(bay, drive), "Insert: " + drive)
			_check(not server.install_into(bay, drive), "Occupied: " + bay)
			_check(server.take_out(bay) == drive, "Drive lost: " + bay)
			_check(server.take_out(bay) == carrier, "Carrier lost: " + bay)
	server.install_into("motherboard", "motherboard")
	server.set_slot_screw("motherboard", 1.0)
	for i in 16:
		_check(server.install_into("ram%d" % i, "ram5_128"), "RAM slot %d" % i)
	_check(server.installed_total("gb") == 2048, "DIMM capacity")
	for i in spec.psus:
		var slot := "psu%d" % i
		_check(server.install_into(slot, "psu1600"), "PSU " + slot)
		_check(not server.needs_screws(slot) and server.screw_points(slot).is_empty(), "PSU screws: " + id)
		_check(server._secured(slot) and server.take_out(slot) == "psu1600", "Slide out PSU: " + id)
		_check(server.install_into(slot, "psu1600"), "Refit PSU: " + id)
	_check(server.installed_total("watts") == 1600 * spec.psus, "Power ratings")
	for part in Hardware.PARTS:
		var kind := Hardware.kind(part)
		var slot := ""
		match kind:
			"gpu":
				if id == "server1" or (id != "server_gpu" and Hardware.PARTS[part].length_mm > 182):
					_check(server.candidate_slots(part).is_empty(), id + " clearance " + part)
					continue
				slot = "gpu0" if id == "server_gpu" else "pcie"
			"hdd", "ssd":
				slot = "bay0"
				server.install_into(slot, Hardware.CARRIERS[kind])
			"nvme":
				slot = "nvme"
			_:
				continue
		_check(server.install_into(slot, part) and server.take_out(slot) == part, id + " / " + part)
		if kind in Hardware.CARRIERS:
			_check(server.take_out(slot) == Hardware.CARRIERS[kind], "Carrier lost")
	if id == "server_gpu":
		for i in 6:
			var intake := "intake%d" % i
			_check(server.take_out(intake) == "fan", "Front fan: " + intake)
			_check(not server.install_into(intake, "hdd_sled"), "Drive in fan opening")
			_check(server.install_into(intake, "fan"), "Return fan")
		_check(server.install_into("cpu", "cpu") and server.apply_paste(), "CPU before GPU")
		_check(server.install_into("cooler", "cooler"), "Cooler before GPU")
		_check(not server.install_into("gpu0", "gpu"), "GPU over loose cooler")
		server.set_slot_screw("cooler", 1.0)
		_check(server.take_out("ram0") == "ram5_128", "Prepare free DIMM")
		_check(server.install_into("gpu5", "gpu_px"), "Last GPU slot")
		for part in ["ram", "cpu", "paste", "cooler"]:
			_check(server.candidate_slots(part).is_empty() and server.install_block_reason(part) == server.GPU_HINT, "Blocked: " + part)
		_check(server.take_out("ram1") == "" and server.take_out("cpu") == "", "Hardware under GPU")
		server.set_slot_screw("cooler", 0.0)
		_check(server._secured("cooler"), "Unscrewed cooler under GPU")
		_check(server.take_out("gpu5") == "gpu_px", "Release access")
		_check(server.install_into("ram0", "ram5_128") and server.install_into("cpu2", "cpu"), "Access restored")
		_check(server.candidate_slots("gpu_px").size() == 6, "G4 GPU capacity")
		for i in 6:
			_check(server.install_into("gpu%d" % i, "gpu_px"), "GPU %d" % i)
		_check(server.candidate_slots("gpu").is_empty(), "Seventh GPU")
		_check(server.take_out("gpu3") == "gpu_px", "Remove middle GPU")
		_check(server.candidate_slots("gpu") == ["gpu3"], "Only GPU 4 should be free")
		_check(server.install_into("gpu3", "gpu"), "Short GPU replacement")
		_check(server.installed_total("gb") == 2048, "VRAM counted as RAM")
		_check(server.installed_total("gb", "gpu") == 416, "GPU VRAM after replacement")
	_check(server.install_into("nic", "nic") and server.install_into("pcie", "nic"), "Additional NIC")
	_check(server.lan_port_count() == 5 and not server.install_into("pcie", "nvme_card"), "Shared PCIe slot")
	_check(server.take_out("pcie") == "nic" and server.lan_port_count() == 3, "Remove extra NIC")
	_check(server.install_into("pcie", "nvme_card"), "NVMe adapter")
	for bay in server.M2_SLOTS:
		_check(server.install_into(bay, "nvme4"), bay)
	_check(server.take_out("pcie") == "", "Adapter removed with disks")
	_check(server.service_attach_lid() and not server.is_lid_open(), "Close over slide-in PSUs")
	bench.free()

func _rack() -> void:
	var rack := Rack.new()
	root.add_child(rack)
	_check(not rack.fits("server4", rack.slot_count() - 3), "Beyond top of rack")
	var first := rack.install_device("server_gpu", 1)
	_check(first != null and rack.slots.count(first) == 4, "4U reservation")
	for extended in [false, true]:
		rack.sliding = extended
		_check(not first.set_lid(true) and not first.service_detach_lid(), "Rack lid")
	rack.sliding = false
	for rail in first.get_node("SlideRails").get_children():
		_check(rail.position.z + rail.get_aabb().end.z <= 0.31, "Rail protrudes through front")
	_check(rack.install_device("server1", 3) == null, "Overlap with 4U")
	var second := rack.install_device("server3", 5)
	_check(second != null and rack.slots.count(second) == 3, "Adjacent 3U")
	_check(rack.detach_device() == second and rack.fits("server3", 5), "Release 3U")
	_check(rack.last_device == first and not rack.remove_rails(1), "Restore 4U")
	rack.free()

# The headless renderer discards MultiMesh transforms. Keep the actual inputs
# so the alignment test checks the same holes on both rendering backends.
class TestRack extends Rack:
	var instances := {}

	func _mm(size: Vector3, xforms: Array[Transform3D], color: Color) -> MultiMeshInstance3D:
		var mesh := super._mm(size, xforms, color)
		instances[mesh] = xforms
		return mesh

func _rack_sizes() -> void:
	for n in [42, 36, 24, 18, 12, 9, 6, 4]:
		var rack := TestRack.new()
		rack.units = n
		rack.wall_mounted = n <= 12
		if rack.wall_mounted:
			rack.rotation.y = PI
			rack.position = Vector3(-8.5, 2.0 - rack.height, -2.725 - rack.front_z)
		root.add_child(rack)
		_check(rack.free_slots() == n and not rack.is_slot_free(n), "Capacity %dU" % n)
		_check(is_equal_approx(rack.slot_y(n - 1) - rack.slot_y(0), (n - 1) * 0.04445), "U pitch")
		_check(not rack.fits("server4", n - 3), "Chassis exceeds height")
		var switch := rack.install_device("switch", n - 1)
		_check_mounts(rack, switch, n - 1, 4)
		if rack.wall_mounted:
			rack._door.toggle_wheels()
			_check(not rack.wheels_unlocked, "Wall bracket must stay fixed")
		if n <= 6:
			_check(not rack.install_rails(0) and not rack.fits("server1", 0), "Shallow cabinet")
		else:
			_check(rack.install_rails(0), "Rails in U1")
			_check_mounts(rack, rack.rail_slots[0], 0, 8)
			_check(rack.install_rails(1) and rack.remove_rails(1) and rack.last_rail_slot == 0, "Previous rails")
			_check(rack.install_device("server_gpu", 0) != null, "4U in deep cabinet")
		rack.free()

func _check_mounts(rack: TestRack, part: Node3D, slot: int, expected: int) -> void:
	var count := 0
	for pivot in part.get_children():
		if not pivot.has_meta("z1"):
			continue
		count += 1
		_check(not pivot.get_meta("bore").visible, "Exposed screw bore")
		var screw := rack.to_local(pivot.global_position)
		var face := "Front" if screw.z > 0 else "Rear"
		var holes := rack.get_node(face + "MountHoles")
		var index := 2 * (slot + (rack.units if screw.x > 0 else 0)) + int(pivot.position.y > 0)
		var centre: Vector3 = rack.instances[holes][index].origin
		var seated := centre + Vector3.BACK * (0.0005 + Rack.RailsFactory.PLATE + Rack.RailsFactory.HEAD_HEIGHT * 0.5)
		_check(screw.distance_to(seated) < 0.00001, "%dU %s screw %s vs %s" % [rack.units, face, screw, seated])
	_check(count == expected, "Screw count")

func _network_devices() -> void:
	var shelf := Storage.new()
	shelf.shelf_id = "C"
	root.add_child(shelf)
	var shallow := Rack.new()
	shallow.units = 4
	shallow.wall_mounted = true
	root.add_child(shallow)
	var rack := Rack.new()
	rack.units = 9
	rack.wall_mounted = true
	root.add_child(rack)
	var tiers := {}
	for id in Hardware.NETWORK:
		var spec: Dictionary = Hardware.NETWORK[id]
		var cell := shelf.items.find(id)
		var brand := Hardware.network_brand(id)
		var bank: int = cell / (shelf.columns * Storage.BANK_ROWS)
		var group: int = bank * shelf.columns + cell % shelf.columns
		_check(cell >= 0 and Hardware.NETWORK_LINES.keys()[group] == brand, "Shelf C brand: " + id)
		_check(shelf.items.count(id) == 1, "Duplicate catalogue entry: " + id)
		_check(Hardware.label_of(id).contains(spec.model), "Device label: " + id)
		tiers[spec.kind] = tiers.get(spec.kind, 0) | (1 << spec.tier)
		var loose := Factory.make(id)
		var console: bool = spec.kind == "firewall" or spec.tier == 3
		_check(loose.has_node("Chassis/Console") == console, "Console port: " + id)
		_check(loose.has_node("Chassis/case") and loose.has_node("Chassis/metal"), "Geometry: " + id)
		_check(loose.get_child_count() == 1, "Loose device with rack fittings: " + id)
		loose.free()
		var span := Hardware.units(id)
		var slot := rack.first_free_no_rails(id)
		_check(slot == rack.units - span and not rack.fits(id, slot + 1), "Upper bound: " + id)
		_check(shallow.fits(id, 0) == (id not in ["ups", "ups_core"]), "Cabinet depth: " + id)
		var device := rack.install_device(id, slot)
		_check(device != null and rack.slots.count(device) == span, "U reservation: " + id)
		_check_holes(rack, "Front", rack.units - span)
		var heads := 0
		for pivot in device.get_children():
			if pivot.has_meta("z1"):
				heads += 1
				var head: Vector3 = device.position + pivot.position
				_check(is_equal_approx(head.z, rack.front_z + 0.006), "Front seating: " + id)
				var level := slot if pivot.position.y < Rack.SLOT_H * 0.5 else slot + span - 1
				_check(is_equal_approx(absf(head.y - rack.slot_y(level)), Rack.RailsFactory.SCREW_DY), "Ear alignment: " + id)
		_check(heads == (4 if span == 1 else 8), "Ear count: " + id)
		_check(rack.detach_device() == device and rack.free_slots() == rack.units, "Unmount: " + id)
		device.free()
	for kind in Hardware.NET_NAMES:
		_check(tiers.get(kind, 0) == 15, "Missing segment: " + kind)
	_check(Hardware.units("ups_core") == 3 and Hardware.units("patch_core") == 2, "Multi-U chassis")
	_check(Hardware.units("router_home") == 4, "Antenna clearance")
	_check(rack.install_rails(7) and rack.first_free_no_rails("ups_core") == 4, "Skip obstructed range")
	_check(not rack.fits("lan_socket", 0), "Non-rack device")
	shelf.free()
	shallow.free()
	rack.free()

func _check_holes(rack: Rack, face: String, exposed: int) -> void:
	for part in ["MountHoles", "MountRims"]:
		var mesh: MultiMesh = rack.get_node(face + part).multimesh
		_check(mesh.visible_instance_count == exposed * 4, "%s%s exposed U: %d" % [face, part, exposed])

func _occupied_holes() -> void:
	var rack := Rack.new()
	rack.units = 9
	rack.wall_mounted = true
	root.add_child(rack)
	rack.refresh_mounts(1, "rails")
	_check_holes(rack, "Front", 8)
	_check_holes(rack, "Rear", 8)
	rack.refresh_mounts()
	_check_holes(rack, "Front", 9)
	_check_holes(rack, "Rear", 9)
	rack.install_device("server_gpu", 1)
	_check_holes(rack, "Front", 5)
	_check_holes(rack, "Rear", 8)
	rack.install_device("ups_core", 5)
	_check_holes(rack, "Front", 2)
	for i in rack.units:
		for label in rack._unit_labels[i]:
			_check(label.visible == (i in [0, 8]), "Front label U%d" % (i + 1))
	rack.detach_device().free()
	_check_holes(rack, "Front", 5)
	rack.detach_device().free()
	_check_holes(rack, "Front", 8)
	_check(not rack._unit_labels[1][0].visible, "Rail still covers U2")
	rack.remove_rails(1)
	_check_holes(rack, "Front", 9)
	_check_holes(rack, "Rear", 9)
	_check(rack._unit_labels[1][0].visible, "U2 restored")
	rack.free()

func _network_expansion() -> void:
	var bench := Bench.new()
	root.add_child(bench)
	var server = Factory.make("server_gpu")
	bench.add_child(server)
	bench.placed_server = server
	server.service_detach_lid()
	_check(server.install_into("motherboard", "motherboard"), "GPU server board")
	server.set_slot_screw("motherboard", 1.0)
	for id in Hardware.PARTS:
		if Hardware.kind(id) != "nic":
			continue
		var spec: Dictionary = Hardware.PARTS[id]
		var card := Factory.make_component(id)
		var ports := card.find_children(spec.connector + "*", "Node3D", false, false)
		_check(ports.size() == spec.ports, "Physical ports: " + id)
		card.free()
		for slot in ["nic", "pcie"]:
			_check(server.install_into(slot, id), slot + " rejects " + id)
			_check(server.lan_port_count() == 1 + spec.ports, "LAN count: " + id)
			_check(server.take_out(slot) == id, "Cannot remove " + id)
			_check(server.network_ports() == {"RJ45": 1}, "Stale port count: " + id)
	_check(server.install_into("nic", "nic25"), "Copper NIC")
	_check(server.install_into("pcie", "nic_sfp10"), "Second NIC")
	_check(server.network_ports() == {"RJ45": 5, "SFP+": 4}, "Mixed port types")
	_check(server.lan_port_count() == 9, "Mixed port count")
	bench.free()
