extends StaticBody3D
const Appliance := preload("res://scripts/appliance.gd")
## A snap-in wall or ceiling plate. The same AP model is used loose and installed.
const Hardware := preload("res://scripts/hardware.gd")
const WHITE := Color("dae4e9")
const INK := Color("152839")
const BLUE := Color("52c9ff")
var device_type := ""
var _device: Node3D
var _sign: Label3D

static func _shape(parent: Node, mesh: Mesh, pos: Vector3, color: Color, glow := false) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	part.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = 0.62
	if glow:
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	part.material_override = mat
	parent.add_child(part)
	return part

static func _box(parent: Node, size: Vector3, pos: Vector3, color: Color) -> void:
	var shape := BoxMesh.new()
	shape.size = size
	_shape(parent, shape, pos, color)

static func _disc(parent: Node, radius: float, z: float, depth: float, color: Color, glow := false) -> void:
	var shape := CylinderMesh.new()
	shape.top_radius = radius
	shape.bottom_radius = radius + 0.002
	shape.height = depth
	shape.radial_segments = 64
	_shape(parent, shape, Vector3(0, 0, z), color, glow).rotation.x = PI / 2

static func _label(parent: Node, text: String, pos: Vector3, size: float, color: Color) -> Label3D:
	var tag := Label3D.new()
	tag.text = text
	tag.position = pos
	tag.font_size = 48
	tag.pixel_size = size / 48
	tag.outline_size = 0
	tag.modulate = color
	parent.add_child(tag)
	return tag

static func make(id: String) -> Node3D:
	var spec: Dictionary = Hardware.ACCESS_POINTS[id]
	var r: float = spec.diameter / 2
	var body := Node3D.new()
	body.name = id
	var dark := id == "ap_straton"
	var paint := INK if dark else WHITE
	var ink := WHITE if dark else INK
	var led: Color = [Color("24dba3"), Color("fa7155"), BLUE, Color("47e7fa")][spec.tier]
	if id == "ap_klynt":
		_box(body, Vector3(0.127, 0.158, 0.027), Vector3.ZERO, WHITE)
		_box(body, Vector3(0.120, 0.151, 0.004), Vector3(0, 0, 0.015), Color("bdcbd5"))
		_box(body, Vector3(0.115, 0.146, 0.004), Vector3(0, 0, 0.018), WHITE)
		_box(body, Vector3(0.071, 0.004, 0.002), Vector3(0, 0.046, 0.021), led)
		preload("res://scripts/device_power.gd").indicator(body.get_child(-1),led)
		for i in 12:
			_box(body, Vector3(0.003, 0.016, 0.001), Vector3((i - 5.5) * 0.007, -0.049, 0.020), INK)
	else:
		_disc(body, r - 0.006, -0.009, 0.012, ink)
		_disc(body, r - 0.002, 0.001, 0.016, paint)
		var ring := r * (0.68 if id == "ap_lunera" else 0.90)
		_disc(body, ring, 0.011, 0.006, led)
		preload("res://scripts/device_power.gd").indicator(body.get_child(-1),led)
		_disc(body, ring - 0.004, 0.016, 0.008, paint)
		for i in 36:
			var angle := TAU * i / 36
			var shape := BoxMesh.new()
			shape.size = Vector3(0.002, 0.006, 0.001)
			var pos := Vector3(sin(angle), cos(angle), 0) * (r - 0.011)
			pos.z = 0.009
			_shape(body, shape, pos, ink).rotation.z = -angle
	_label(body, spec.model.to_upper(), Vector3(0, 0.008, 0.021), 0.012, ink)
	_label(body, spec.wifi + "   /   PoE", Vector3(0, -0.009, 0.021), 0.008, ink)
	# Recessed PoE input on the underside.
	_box(body, Vector3(0.023, 0.014, 0.016), Vector3(0, -r + 0.006, 0), INK)
	_box(body, Vector3(0.015, 0.002, 0.011), Vector3(0, -r - 0.001, 0), Color("071421"))
	for pin in 8:
		_box(body, Vector3(0.0007, 0.001, 0.004), Vector3((pin - 3.5) * 0.0015, -r - 0.002, 0.002), Color("efbd51"))
	if Hardware.has_console(id):
		var jack := Node3D.new()
		jack.name = "Console"
		body.add_child(jack)
		_box(jack, Vector3(0.015, 0.007, 0.002), Vector3(0, -0.051, 0.021), BLUE)
		_box(jack, Vector3(0.011, 0.004, 0.002), Vector3(0, -0.051, 0.022), INK)
		_label(jack, "CONSOLE", Vector3(0, -0.061, 0.021), 0.006, BLUE)
	return body

func _ready() -> void:
	add_to_group("ap_mounts")
	_disc(self, 0.063, 0.007, 0.014, INK)
	_disc(self, 0.058, 0.015, 0.004, BLUE)
	_disc(self, 0.054, 0.018, 0.004, INK)
	_sign = _label(self, "AP", Vector3(0, 0, 0.021), 0.045, BLUE)
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.225, 0.225, 0.065)
	col.shape = shape
	col.position.z = 0.0325
	add_child(col)
	preview(false)

func preview(placing: bool) -> void:
	visible = placing or device_type != ""
	collision_layer = 1 if visible else 0

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if device_type != "":
		return "[R] Zdejmij " + Hardware.label_of(device_type) if g.held_device == "" else "Najpierw odłóż sprzęt [Q]"
	if g.held_device in Hardware.ACCESS_POINTS:
		return "[E] Zamocuj " + Hardware.label_of(g.held_device)
	return "Uchwyt AP · weź punkt dostępowy z szóstej półki regału A"

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if device_type != "" or g.held_device not in Hardware.ACCESS_POINTS:
		return
	device_type = g.held_device
	Appliance.restore(self,g.held_media)
	_device = make(device_type)
	_device.position.z = 0.036
	add_child(_device)
	_sign.hide()
	g.held_device = ""
	g._update_held()
	g._message("Zamontowano " + Hardware.label_of(device_type))

func remove_item(_actor: Node) -> void:
	if get_meta("wired",0)>0:
		get_tree().get_first_node_in_group("game")._message("Najpierw odepnij przewód [T]")
		return
	var g := get_tree().get_first_node_in_group("game")
	if device_type == "" or g.held_device != "":
		return
	g.held_device = device_type
	g.held_media = Appliance.snapshot(self)
	for key in ["firmware","events","factory_ip"]:
		if has_meta(key): remove_meta(key)
	device_type = ""
	_device.queue_free()
	_sign.show()
	g._update_held()
