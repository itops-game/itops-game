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
	_check(server.candidate_slots("ssd").size() == spec.ssds, id + " SSD bays")
	_check(server.candidate_slots("hdd_sled").size() == spec.hdds, id + " HDD bays")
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
			"hdd":
				slot = "hddbay0"
				_check(not server.install_into(slot, part), "Missing sled")
				server.install_into(slot, "hdd_sled")
			"ssd":
				slot = "ssd0"
			"nvme":
				slot = "nvme"
			_:
				continue
		_check(server.install_into(slot, part) and server.take_out(slot) == part, id + " / " + part)
		if kind == "hdd":
			_check(server.take_out(slot) == "hdd_sled", "Sled lost")
	if id == "server_gpu":
		for bay in ["ssd0", "ssd1", "hddbay0", "hddbay1"]:
			var drive: Dictionary = server._slots[bay]
			var fan: Dictionary = server._slots.fan0
			_check(drive.pos.z - drive.hit_size.z / 2 > fan.pos.z + fan.hit_size.z / 2, "Drive crosses fans: " + bay)
			_check(is_equal_approx(drive.pos.y, server._slots.ssd0.pos.y), "G4 drive row: " + bay)
		_check(server.candidate_slots("gpu_px").size() == 6, "G4 GPU capacity")
		for i in 6:
			_check(server.install_into("gpu%d" % i, "gpu_px"), "GPU %d" % i)
		_check(server.candidate_slots("gpu").is_empty(), "Seventh GPU")
		_check(server.take_out("gpu3") == "gpu_px", "Remove middle GPU")
		_check(server.candidate_slots("gpu") == ["gpu3"], "Only GPU 4 should be free")
		_check(server.install_into("gpu3", "gpu"), "Short GPU replacement")
		_check(server.installed_total("gb") == 2048, "VRAM counted as RAM")
		_check(server.installed_total("gb", "gpu") == 416, "GPU VRAM after replacement")
	_check(server.install_into("pcie", "nvme_card"), "NVMe adapter")
	for bay in server.M2_SLOTS:
		_check(server.install_into(bay, "nvme4"), bay)
	_check(server.take_out("pcie") == "", "Adapter removed with disks")
	_check(server.service_attach_lid() and not server.is_lid_open(), "Close over slide-in PSUs")
	bench.free()

func _rack() -> void:
	var rack := Rack.new()
	root.add_child(rack)
	_check(not rack.fits("server4", rack.SLOT_COUNT - 3), "Beyond top of rack")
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
