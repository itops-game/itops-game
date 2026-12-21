extends "res://scripts/pc_model.gd"
## Moving parts use metres inside the network chassis (which is authored in mm).
static func build(body: Node3D) -> void:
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
	_tag(tray,"STRATON   /   KVM 17    •    8 PORT",0,15,-316,14,METAL)
	_box(tray,0,21,-4,408,40,8,BLACK)
	for side in [-1,1]:
		_box(tray,side*206,18,-230,5,24,454,METAL)
		_box(tray,side*62,21,5,8,11,11,METAL)
	_box(tray,0,21,12,132,11,6,SLATE)
	_tag(tray,"STRATON   /   KVM 17",-133,21,0.6,9,WHITE,true)
	for i in 8:
		_box(tray,95+i*13,21,1,7,5,2,Color("3ff9c6") if i==0 else SLATE)
	var keys := Node3D.new()
	keys.scale = Vector3.ONE * 0.79
	keys.position = Vector3(-0.055,0.014,-0.17)
	tray.add_child(keys)
	preload("res://scripts/office_models.gd").build(keys,"keyboard")
	_box(tray,0,15,-58,101,2,78,SLATE)
	_box(tray,0,16,-61,96,2,65,BLACK)
	for side in [-1,1]:
		_box(tray,side*24,17,-24,46,3,7,METAL)
	for i in 8:
		_box(tray,100+(i%4)*24,17,-184+(i/4)*24,21,5,20,SLATE)
		_tag(tray,str(i+1),100+(i%4)*24,20,-184+(i/4)*24,10,WHITE)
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
	panel.size = Vector2(0.366,0.215)
	var display := _mesh(lid,panel,Vector3(0,-6,135),WHITE)
	display.rotation.x = PI/2
	var mat := display.material_override as StandardMaterial3D
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_texture = preload("res://assets/textures/screen_term.png")
	_box(lid,0,-6,13,64,2,4,Color("39d6cd"))


# While extended, clicking the screen or the keyboard can fold the console back.
class ControlSurface extends StaticBody3D:
	var rack: Node

	func get_prompt() -> String:
		return "[E] Złóż ekran i wsuń konsolę KVM"

	func interact(_actor: Node) -> void:
		rack.toggle_kvm()

static func add_controls(rack: Node, tray: Node3D) -> void:
	for panel in [false,true]:
		var surface := ControlSurface.new()
		surface.name = "ControlSurface"
		surface.rack = rack
		var col := CollisionShape3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.392,0.013,0.258) if panel else Vector3(0.412,0.038,0.46)
		col.shape = shape
		surface.add_child(col)
		surface.position = Vector3(0,0,0.129) if panel else Vector3(0,0.02,-0.23)
		var parent: Node = tray.get_node("LCD") if panel else tray
		parent.add_child(surface)
