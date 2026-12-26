extends "res://scripts/pc_model.gd"
## Moving parts use metres inside the network chassis (which is authored in mm).
static func build(body: Node3D, spec: Dictionary) -> void:
	var count: int = spec.channels
	var tray := Node3D.new()
	tray.name = "Drawer"
	tray.scale = Vector3.ONE * 1000
	body.add_child(tray)
	_box(tray,0,6,-230,407,6,456,SLATE)
	var deck := _box(tray,0,11,-228,403,6,448,INK)
	deck.material_override.roughness = 0.91
	var runners := Node3D.new()
	runners.name = "Runners"
	runners.scale = Vector3.ONE * 1000
	body.add_child(runners)
	for side in [-1,1]:
		_box(runners,side*209,19,-241,3,22,475,SLATE)
		_box(runners,side*209,19,-233,4,8,444,METAL)
	for i in 28:
		_box(tray,-135+i*10,14.4,-376,4,1,39,SLATE)
	_tag(tray,"STRATON   /   KVM 17    •    %d PORT" % count,0,15,-316,14,METAL)
	_box(tray,0,21,-4,408,40,8,BLACK)
	for side in [-1,1]:
		_box(tray,side*206,18,-230,5,24,454,METAL)
		_box(tray,side*62,21,5,8,11,11,METAL)
	_box(tray,0,21,12,132,11,6,SLATE)
	preload("res://scripts/device_power.gd").indicator(_box(tray,79,21,1,6,6,2,SLATE))
	_tag(tray,"STRATON   /   KVM 17-%02d" % count,-133,21,0.6,9,WHITE,true)
	for i in count:
		var y := 21.0 + ((count/8-1)*0.5-i/8)*8.0
		_box(tray,95+(i%8)*13,y,1,7,4,2,SLATE).name = "Light%d" % i
	var keys := Node3D.new()
	keys.scale = Vector3.ONE * 0.79
	keys.position = Vector3(-0.055,0.014,-0.17)
	tray.add_child(keys)
	preload("res://scripts/office_models.gd").build(keys,"keyboard")
	_box(tray,0,15,-58,101,2,78,SLATE)
	_box(tray,0,16,-61,96,2,65,BLACK)
	for side in [-1,1]:
		_box(tray,side*24,17,-24,46,3,7,METAL)
	for i in count:
		var x := 100+(i%4)*24
		var z := -240+(i/4)*24
		_box(tray,x,17,z,21,5,20,SLATE).name = "Key%d" % i
		_tag(tray,"%02d" % (i+1),x,20,z,10,WHITE)
	var lid := Node3D.new()
	lid.name = "LCD"
	lid.position = Vector3(0,0.035,-0.434)
	tray.add_child(lid)
	for side in [-1,1]:
		_disc(lid,side*151,-5,0,7,68,METAL).rotation.z = PI/2
	_box(lid,0,0,129,392,10,258,BLACK)
	_box(lid,0,5,129,358,1,76,SLATE)
	_tag(lid,"STRATON    /    CONSOLE",0,6,129,18,WHITE)
	# The panel faces down when folded and toward the operator after opening.
	var panel := QuadMesh.new()
	# Keep the entire 16:9 desktop and its taskbar above the channel strip.
	panel.size = Vector2(0.366,0.206)
	var display := _mesh(lid,panel,Vector3(0,-6,143),WHITE)
	display.name = "Video"
	display.rotation.x = PI/2
	var strip := _box(lid,0,-7,28,366,1,22,INK)
	strip.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var status := _tag(lid,"",0,-8,28,11,Color("67ffda"),true)
	status.name = "Status"
	status.rotation.x = PI/2
	var mat := display.material_override as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_box(lid,0,-6,10,64,2,4,Color("39d6cd")).name = "Bar"


# The key grid, keyboard and screen share one interaction layer.
class ControlSurface extends StaticBody3D:
	var rack: Node

	var ports: Node
	var keyboard := false

	func _key() -> int:
		if not keyboard:
			return -1
		var g := get_tree().get_first_node_in_group("game")
		if not g or g.player.ray.get_collider() != self:
			return -1
		var p := (get_parent() as Node3D).to_local(g.player.ray.get_collision_point()) * 1000
		var col := roundi((p.x-100)/24)
		var row := roundi((p.z+240)/24)
		if col in range(4) and row in range(ports.count/4):
			return row*4+col
		if p.x > -196 and p.x < 86 and p.z > -238 and p.z < -102:
			return -2
		return -1

	func use_screen() -> bool:
		if keyboard and _key()!=-2:
			return false
		ports.use_screen()
		return true

	func get_prompt() -> String:
		var key := _key()
		var action := "[LPM / E] Użyj ekranu"
		if keyboard and key!=-2:
			action = "[E] Wsuń konsolę" if key<0 else "[E] Kanał %02d" % (key+1)
		if not ports.has_power():
			return "KVM bez zasilania   |   [T] Podłącz C14\n"+action
		return ports.status(ports.selected)+"\n[F/R] kanał   "+action

	func interact(_actor: Node) -> void:
		if use_screen():
			return
		var key := _key()
		if key == -1:
			rack.toggle_kvm()
		elif not ports.has_power():
			get_tree().get_first_node_in_group("game")._message("Brak zasilania KVM [T]")
		else:
			ports.select(key)

	func secondary_action() -> void:
		ports.select(ports.selected+1)

	func remove_item(_actor: Node) -> void:
		ports.select(ports.selected-1)

static func add_controls(rack: Node, tray: Node3D) -> void:
	for panel in [false,true]:
		var surface := ControlSurface.new()
		surface.name = "ControlSurface"
		surface.rack = rack
		surface.ports = tray.get_parent().get_node("Ports")
		surface.keyboard = not panel
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.392,0.013,0.258) if panel else Vector3(0.412,0.020,0.46)
		col.shape = shape
		surface.add_child(col)
		surface.position = Vector3(0,0,0.129) if panel else Vector3(0,0.010,-0.23)
		var parent: Node = tray.get_node("LCD") if panel else tray
		parent.add_child(surface)
