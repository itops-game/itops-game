extends Node3D
## Slide the template in wall coordinates. A placement never moves the player.
const HELP := "WASD • pozycja    V • obróć    Cyfry lub +/− • długość w cm    E • zatwierdź    Esc • anuluj"
const MIN_CM := 10
var stock: int
var cm: int
var typed := ""
const Kit := preload("res://scripts/installation_kit.gd")
var tools: Node
var wall: Node3D
var normal: Vector3
var origin: Vector3
var axes: Basis
const Joint := preload("res://scripts/duct_joint.gd")
var item: String
var span: float
var depth: float
var joints := []

func duct_width() -> float:
	return Kit.DUCTS[item].x*0.001

var ghost: MeshInstance3D
var allowed := false
var previous_lock := false
var offset := Vector2.ZERO

func begin(controller: Node,surface: Node3D,id: String) -> void:
	tools = controller
	wall = surface
	item = id
	stock = Kit.duct_cm(id,tools.game.held_media)
	cm = stock
	var player: Node = tools.field.player
	normal = player.ray.get_collision_normal()
	origin = player.ray.get_collision_point()
	axes = Basis(Vector3.UP,atan2(normal.x,normal.z))
	previous_lock = player.input_locked
	player.input_locked = true
	player.velocity = Vector3.ZERO
	tools.game._clear_held_visual()
	ghost = MeshInstance3D.new()
	ghost.mesh = BoxMesh.new()
	ghost.material_override = StandardMaterial3D.new()
	ghost.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	add_child(ghost)
	update_plan()

func update_plan() -> void:
	var dim: Vector3 = Kit.DUCTS[item]/1000.0
	dim.z = cm*0.01
	span = dim.z
	depth = dim.y
	var vertical: bool = tools.vertical
	var width := maxf(dim.x,0.052)
	var bounds := Vector3(width,dim.z,dim.y) if vertical else Vector3(dim.z,width,dim.y)
	var pos := origin+axes.x*offset.x+Vector3.UP*offset.y
	# Snap adjacent ends without forcing the user onto a room-wide grid.
	for duct in get_tree().get_nodes_in_group("raceways"):
		if not duct.ready_for_wire(): continue
		if not vertical and absf(duct.global_basis.z.dot(normal))<0.01 and absf(duct.global_position.y-pos.y)<0.035:
			var aligned := Vector3(pos.x,duct.global_position.y,pos.z)
			global_transform = Transform3D(axes,aligned)
			if Joint.corner(self,duct): pos = aligned
		if duct.global_basis.z.dot(normal)<0.999: continue
		var delta: Vector3 = axes.inverse()*(duct.global_position-pos)
		if absf(delta.z)>0.01: continue
		var along := absf(duct.global_basis.x.dot(axes.x))>0.9
		var w := maxf(0.052,duct.duct_width())
		var half := (bounds+(Vector3(duct.span,w,0) if along else Vector3(w,duct.span,0)))*0.5
		if absf(delta.x)>half.x+0.03 or absf(delta.y)>half.y+0.03: continue
		for i in 2:
			var snap: float = delta[i]-signf(delta[i])*half[i]
			if absf(delta[i])<0.015: snap = delta[i]
			if absf(snap)<0.015: pos += axes[i]*snap
	var local := wall.to_local(pos).abs()
	var size: Vector3 = wall.get_child(1).shape.size
	var margin := size.z/2-local.z if absf(normal.x)>0.9 else size.x/2-local.x
	allowed = absf(normal.y)<0.01 and margin>=bounds.x/2 and size.y/2-local.y>=bounds.y/2
	allowed = allowed and tools.field._clear(pos+normal*(0.003+dim.y/2),bounds-Vector3(0.002,0.002,0),atan2(normal.x,normal.z))
	global_transform = Transform3D(axes*Basis(Vector3.BACK,PI/2 if vertical else 0.0),pos)
	ghost.mesh.size = Vector3(dim.z,dim.x,dim.y)
	for node in joints: node.queue_free()
	joints.clear()
	var names := []
	for duct in get_tree().get_nodes_in_group("raceways"):
		if not duct.ready_for_wire(): continue
		var joint := Joint.between(self,duct)
		if joint:
			var model := Node3D.new()
			add_child(model)
			Joint.build(model,joint,true)
			joints.append(model)
			names.append(joint.kind)
	ghost.position.z = dim.y/2+0.002
	tools.game._on_prompt_changed(HELP)
	var status := "Wys. %.2f m" % pos.y if allowed else "Brak miejsca"
	if typed and int(typed)!=cm:
		allowed = false
		status = "Wpisz od %d do %d cm" % [MIN_CM,stock]
	elif stock-cm>=MIN_CM and not tools.field.pack.slots.has(null):
		allowed = false
		status = "Zwolnij miejsce w plecaku na resztę"
	elif cm<stock:
		status += "   •   %s %d cm" % ["do plecaka" if stock-cm>=MIN_CM else "odpad",stock-cm]
	if allowed and names: status = " + ".join(names)+"   •   "+status
	ghost.material_override.albedo_color = Color("36edacaa") if allowed else Color("ff6655bb")
	tools.game._message("%s / %d cm   •   %s" % [typed if typed else str(cm),stock,status])

func handle(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed: return
	var step := 0.05 if event.shift_pressed else 0.01
	var digit: int = event.keycode-KEY_0
	if event.keycode>=KEY_KP_0 and event.keycode<=KEY_KP_9: digit = event.keycode-KEY_KP_0
	if digit in range(10) or event.keycode==KEY_BACKSPACE:
		if event.echo: return
		if event.keycode==KEY_BACKSPACE: typed = typed.left(-1)
		else: typed = ("" if typed.length()>=3 else typed)+str(digit)
		cm = clampi(int(typed),MIN_CM,stock) if typed else stock
		update_plan()
		return
	match event.keycode:
		KEY_PLUS,KEY_EQUAL,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT:
			typed = ""
			var sign_step := -1 if event.keycode in [KEY_MINUS,KEY_KP_SUBTRACT] else 1
			cm = clampi(cm+sign_step*(10 if event.shift_pressed else 1),MIN_CM,stock)
		KEY_A,KEY_LEFT: offset.x -= step
		KEY_D,KEY_RIGHT: offset.x += step
		KEY_W,KEY_UP: offset.y += step
		KEY_S,KEY_DOWN: offset.y -= step
		KEY_V:
			if not event.echo: tools.vertical = not tools.vertical
		KEY_E,KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_Q:
			if event.echo: return
			var confirm: bool = event.keycode not in [KEY_ESCAPE,KEY_Q]
			if confirm and not allowed:
				update_plan()
				return
			tools.preview = null
			tools.field.player.input_locked = previous_lock
			tools.field.player._interact_held = true
			tools.field.player._last_prompt = ""
			tools.game._on_prompt_changed("")
			if confirm: tools.plan(wall,item,global_position,normal,cm)
			else: tools.game._message("Anulowano ustawianie maskownicy")
			tools.game._update_held()
			queue_free()
			return
		_: return
	update_plan()
