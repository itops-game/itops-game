extends StaticBody3D
const Appliance := preload("res://scripts/appliance.gd")

const DeviceFactory := preload("res://scripts/device_factory.gd")
const RailsFactory := preload("res://scripts/rails_factory.gd")

var device_type := ""
var bench_area := Vector2.ZERO
var _label := ""

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	_build()
	if bench_area == Vector2.ZERO:
		_build_marker()
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	if bench_area != Vector2.ZERO:
		bs.size = Vector3(bench_area.x, 0.045, bench_area.y)
		col.position.y = 0.0225
	elif device_type=="printed_a4":
		bs.size = Vector3(0.21,0.02,0.297)
		col.position.y = 0.01
	elif device_type in DeviceFactory.Hardware.ACCESS_POINTS:
		var width: float = DeviceFactory.Hardware.ACCESS_POINTS[device_type].diameter
		bs.size = Vector3(width, 0.046, width)
		col.position.y = 0.023
	elif device_type in DeviceFactory.Hardware.NETWORK:
		bs.size = DeviceFactory.Hardware.NETWORK[device_type].mm * 0.001
		col.position.y = bs.size.y * 0.5
	elif device_type in DeviceFactory.Hardware.Kit.ITEMS:
		var size: Vector3 = get_child(0).get_meta("size")
		bs.size = Vector3(maxf(size.x, 0.15), maxf(size.y, 0.06), maxf(size.z, 0.15))
		col.position.y = bs.size.y * 0.5
	elif DeviceFactory.Hardware.is_part(device_type):
		bs.size = Vector3(0.34, 0.10, 0.34)
		col.position = Vector3(0, 0.05, 0)
	else:
		bs.size = Vector3(0.52, 0.18, 0.72)
		col.position = Vector3(0, 0.09, 0)
	col.shape = bs
	add_child(col)

func _build() -> void:
	if device_type=="printed_a4":
		var sheet: Dictionary = get_meta("medium")
		add_child(preload("res://scripts/print_page.gd").paper(sheet))
		_label = "Wydruk • "+sheet.title
	elif device_type == "rails":
		var r: Node3D = RailsFactory.make()
		r.position.y = 0.055
		r.scale = Vector3(0.85, 0.85, 0.85)
		r.rotation_degrees = Vector3(0, 12, 0)
		add_child(r)
		_label = "Szyny montażowe"
	elif device_type in DeviceFactory.Hardware.Kit.ITEMS and bench_area == Vector2.ZERO:
		var extent: float = {"monitor":0.615, "keyboard":0.31, "mouse":0.115}.get(device_type,0.38 if device_type in DeviceFactory.Hardware.Kit.DUCTS else 0.20)
		var game := get_tree().get_first_node_in_group("game")
		var cm: int = game.reel_remaining(device_type) if game else DeviceFactory.Hardware.Kit.FULL_REEL_CM
		var model := DeviceFactory.Hardware.Kit.display(device_type, extent,get_meta("medium",{}).get("cut_end",-1),cm,get_meta("medium",{}).get("duct_cm",0))
		var size: Vector3 = model.get_meta("size")
		if device_type != "monitor":
			model.rotation.x = -PI/2
			size = Vector3(size.x,size.z,size.y)
			model.set_meta("size",size)
		model.position.y = size.y * 0.5
		add_child(model)
		_label = game.device_label(device_type) if game and device_type.begins_with("reel") else _device_label(device_type)
		if device_type in DeviceFactory.Hardware.Kit.DUCTS: _label = DeviceFactory.Hardware.Kit.duct_label(device_type,get_meta("medium",{}))
	elif DeviceFactory.Hardware.is_part(device_type):
		var comp: Node3D = DeviceFactory.make_component(device_type)
		add_child(comp)
		if bench_area != Vector2.ZERO:
			_fit_on_bench(comp)
		else:
			comp.position.y = 0.02
			comp.scale = Vector3.ONE * (0.75 if device_type.begins_with("motherboard") else 0.85)
			comp.rotation_degrees.y = -14
		_label = _device_label(device_type)
	else:
		var d: Node3D = DeviceFactory.make(device_type)
		if device_type in DeviceFactory.Hardware.ACCESS_POINTS:
			d.rotation.x = -PI / 2
			d.position.y = 0.016
		elif device_type in DeviceFactory.Hardware.NETWORK:
			Appliance.restore(d,get_meta("medium",{}))
			d.position.y = DeviceFactory.Hardware.NETWORK[device_type].mm.y * 0.0005
		else:
			d.position.y = 0.105
			d.scale = Vector3(0.9, 0.9, 0.9)
			d.rotation_degrees = Vector3(0, -14, 0)
		add_child(d)
		if d.has_method("set_interactive"):
			d.set_interactive(false)
		_label = _device_label(device_type)

func _fit_on_bench(comp: Node3D) -> void:
	var bounds := AABB()
	for mesh in comp.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = global_transform.affine_inverse() * mesh.global_transform
		var box: AABB = xf * mesh.get_aabb()
		bounds = bounds.merge(box) if bounds.has_surface() else box
	if not bounds.has_surface():
		return
	var factor := minf(1.0, minf(bench_area.x / bounds.size.x, bench_area.y / bounds.size.z))
	comp.scale = Vector3.ONE * factor
	comp.position = -Vector3(bounds.get_center().x, bounds.position.y, bounds.get_center().z) * factor

func _build_marker() -> void:
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new()
	tm.inner_radius = 0.20
	tm.outer_radius = 0.24
	tm.rings = 30
	tm.ring_segments = 8
	ring.mesh = tm
	ring.position.y = 0.012
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.30, 0.72, 1.0)
	mat.emission_enabled = true
	mat.emission = Color(0.18, 0.62, 1.0)
	mat.emission_energy_multiplier = 1.1
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring.material_override = mat
	add_child(ring)

func _device_label(t: String) -> String:
	if t in DeviceFactory.Hardware.CABLE_MBPS:
		return preload("res://scripts/port_map.gd").patch_label(t,get_meta("medium",{}))
	return DeviceFactory.ServerUnitScript.label_of(t)

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if g != null and g.held_device != "":
		return "Odłóż trzymane (Q), aby podnieść %s" % _label
	return "[E] Podnieś %s" % _label

func interact(_actor: Node) -> void:
	if get_child(0).get_meta("wired",0)>0:
		get_tree().get_first_node_in_group("game")._message("Najpierw odepnij przewody [T]")
		return
	var g := get_tree().get_first_node_in_group("game")
	if g == null:
		return
	if g.held_device != "":
		g._message("Najpierw odłóż trzymane urządzenie (Q)")
		return
	g.held_device = device_type
	g.held_media = Appliance.snapshot(get_child(0)) if device_type in DeviceFactory.Hardware.NETWORK else get_meta("medium",{})
	g._update_held()
	g._message("Podniesiono: %s" % _label)
	print("[ITOps] pickup: ", device_type)
	queue_free()
