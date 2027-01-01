extends StaticBody3D

var width := 1.1
var height := 2.05
var thickness := 0.06
var closed_deg := 0.0
var open_deg := -75.0
var is_rack := false
var is_glass := true
var is_open := false
var close_blocked := false
var close_blocked_text := "Wsuń urządzenie do szafy, aby zamknąć drzwi"

var _tween: Tween

func _ready() -> void:
	collision_layer = 1
	collision_mask = 0
	rotation.y = deg_to_rad(closed_deg)
	_build_leaf()

func _build_leaf() -> void:
	var mesh := MeshInstance3D.new()
	# One inset pane, separate stiles and rails. No overlapping frame faces.
	var edge := 0.024 if is_rack else 0.09
	var middle := Vector2(width - 2*edge, height - 2*edge)
	if is_glass:
		var pane := QuadMesh.new()
		pane.size = middle
		mesh.mesh = pane
		mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	else:
		var core := BoxMesh.new()
		core.size = Vector3(middle.x,middle.y,thickness*0.68)
		mesh.mesh = core
	mesh.position = Vector3(width*0.5,height*0.5,0)
	mesh.material_override = _leaf_material()
	add_child(mesh)
	var frame := Color("242e3b")
	for x in [edge/2, width-edge/2]:
		_strip(Vector3(edge,height,thickness),Vector3(x,height/2,0),frame)
	for y in [edge/2,height-edge/2]:
		_strip(Vector3(middle.x,edge,thickness),Vector3(width/2,y,0),frame)
	var hmat := StandardMaterial3D.new()
	hmat.albedo_color = Color(0.80, 0.73, 0.46)
	hmat.metallic_specular = 0.1
	hmat.roughness = 0.78
	for side in ([1] if is_rack else [-1,1]):
		var handle := MeshInstance3D.new()
		var hb := BoxMesh.new()
		var reach := 0.021 if is_rack else 0.055
		var x := width - edge/2
		hb.size = Vector3(0.014 if is_rack else 0.026,minf(0.18,height*0.44),0.018)
		handle.mesh = hb
		handle.position = Vector3(x,height/2,side*(thickness/2+reach))
		handle.material_override = hmat
		add_child(handle)
		for dy in [-1,1]:
			_strip(Vector3(hb.size.x,0.015,reach),Vector3(x,height/2+dy*hb.size.y*0.39,side*(thickness+reach)/2),frame)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(width, height, thickness)
	col.shape = bs
	col.position = Vector3(width * 0.5, height * 0.5, 0.0)
	if not is_rack:
		col.add_to_group("radio_obstacles")
		col.set_meta("loss_db",3 if is_glass else 7)
	add_child(col)

func _leaf_material() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	if is_glass:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.55, 0.72, 0.86, 0.24)
		m.metallic = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.render_priority = 2
	else:
		m.albedo_color = Color(0.27, 0.21, 0.16)
		m.metallic_specular = 0.0
		m.roughness = 0.92
	return m

func _strip(size: Vector3, pos: Vector3, color: Color) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	m.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.metallic_specular = 0.0
	mat.roughness = 0.9
	m.material_override = mat
	add_child(m)

func toggle_wheels() -> void:
	if is_rack:
		get_parent().toggle_wheels()

func get_prompt() -> String:
	if is_rack and not is_open:
		return get_parent().get_prompt()
	if is_open and close_blocked:
		return close_blocked_text + " [E]"
	return "Zamknij drzwi [E]" if is_open else "Otwórz drzwi [E]"

func interact(_actor: Node) -> void:
	if is_open and close_blocked:
		var g := get_tree().get_first_node_in_group("game")
		if g and g.has_method("_message"):
			g._message(close_blocked_text)
		return
	is_open = not is_open
	var target := deg_to_rad(open_deg if is_open else closed_deg)
	if _tween and _tween.is_valid():
		_tween.kill()
	_tween = create_tween()
	_tween.tween_property(self, "rotation:y", target, 0.45).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
