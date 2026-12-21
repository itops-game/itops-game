extends StaticBody3D

signal interacted(supply)

const RailsFactory := preload("res://scripts/rails_factory.gd")
const START_STOCK := 3

var stock := START_STOCK
var _bundles: Array[Node3D] = []
var _restocking := false

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0

	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(0.76, 0.98, 0.92)
	col.shape = bs
	col.position = Vector3(0, 0.49, 0)
	add_child(col)

	var steel := Color(0.30, 0.32, 0.36)
	var dark := Color(0.12, 0.13, 0.15)
	var blue := Color(0.14, 0.30, 0.58)

	# cart frame
	_part(Vector3(0.76, 0.05, 0.92), Vector3(0, 0.10, 0), dark)
	_part(Vector3(0.72, 0.03, 0.88), Vector3(0, 0.40, 0), steel)
	for lx in [-0.34, 0.34]:
		for lz in [-0.42, 0.42]:
			_part(Vector3(0.045, 0.62, 0.045), Vector3(lx, 0.40, lz), steel)
			var wheel := MeshInstance3D.new()
			var tire := CylinderMesh.new()
			tire.top_radius = 0.045
			tire.bottom_radius = 0.045
			tire.height = 0.032
			wheel.mesh = tire
			wheel.rotation.z = PI/2
			wheel.position = Vector3(lx,0.045,lz)
			var rubber := StandardMaterial3D.new()
			rubber.albedo_color = dark
			wheel.material_override = rubber
			add_child(wheel)
	for lx in [-0.34, 0.34]:
		_part(Vector3(0.04, 0.06, 0.88), Vector3(lx, 0.72, 0), blue)
	# cardboard crate on the lower deck
	_part(Vector3(0.55, 0.25, 0.60), Vector3(0.02, 0.25, 0.06), Color(0.46, 0.31, 0.17))

	_build_stock()

	var lb := Label3D.new()
	lb.text = "SZYNY MONTAŻOWE"
	lb.font_size = 40
	lb.pixel_size = 0.0019
	lb.position = Vector3(0, 0.98, 0.46)
	lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lb.modulate = Color(0.7, 0.9, 1.0)
	add_child(lb)

func _part(size: Vector3, pos: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic = 0.35
	mat.roughness = 0.55
	m.material_override = mat
	add_child(m)

func _build_stock() -> void:
	for n in _bundles:
		if is_instance_valid(n):
			n.queue_free()
	_bundles.clear()
	for i in range(stock):
		var r: Node3D = RailsFactory.make()
		r.position = Vector3(0, 0.435 + i * 0.055, 0.02)
		r.scale = Vector3(0.98, 0.98, 0.98)
		add_child(r)
		_bundles.append(r)

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if g and g.held_device != "":
		return "Odloz trzymane (Q), aby wziac szyny"
	if stock <= 0:
		return "Dostawa szyn montazowych w drodze..."
	return "[E] Wez szyny montazowe (%d)" % stock

func take() -> bool:
	if stock <= 0:
		return false
	stock -= 1
	if not _bundles.is_empty():
		var top: Node3D = _bundles.pop_back()
		if is_instance_valid(top):
			var tw := create_tween()
			tw.tween_property(top, "position:y", top.position.y + 0.18, 0.18)
			tw.parallel().tween_property(top, "scale", top.scale * 0.5, 0.18)
			tw.tween_callback(top.queue_free)
	if stock <= 0 and not _restocking:
		_restocking = true
		get_tree().create_timer(8.0).timeout.connect(_restock)
	return true

func _restock() -> void:
	_restocking = false
	stock = START_STOCK
	_build_stock()

func interact(_actor: Node) -> void:
	interacted.emit(self)
