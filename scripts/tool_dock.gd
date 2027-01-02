extends StaticBody3D
## A single returnable tool on the workbench backboard.
const Kit := preload("res://scripts/installation_kit.gd")
var device_type: String
var tool: Node3D
var label: Label3D

func _ready() -> void:
	add_to_group("tool_docks")
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.315, 0.39, 0.12)
	col.shape = shape
	add_child(col)
	Kit._box(self, 0, 0, -55, 318, 394, 20, Kit.INK)
	Kit._box(self, 0, 178, -43, 293, 5, 3, Kit.ORANGE)
	Kit._box(self, 0, -156, -42, 291, 47, 5, Kit.SLATE)
	tool = Kit.display(device_type, 0.268)
	tool.position.y = 0.023
	add_child(tool)
	label = Label3D.new()
	label.position = Vector3(0, -0.156, -0.037)
	label.text = Kit.ITEMS[device_type]
	label.font_size = 40
	label.pixel_size = 0.00052
	label.outline_size = 0
	add_child(label)

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	if device_type=="drill": return "[E] Odłóż wiertarkę" if g.has_drill else "[E] Weź wiertarkę do narzędzi"
	if tool.visible:
		return "[E] Weź " + label.text if g.held_device == "" else "Najpierw odłóż trzymany przedmiot"
	return "[E / Q] Odłóż " + label.text if g.held_device == device_type else "Miejsce na narzędzie · " + label.text

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if device_type=="drill":
		g.has_drill = not g.has_drill
		tool.visible = not g.has_drill
		label.modulate = Kit.ORANGE if g.has_drill else Color.WHITE
	elif tool.visible and g.held_device == "":
		g.held_device = device_type
		tool.hide()
		label.modulate = Kit.ORANGE
	elif not tool.visible and g.held_device == device_type:
		g.held_device = ""
		tool.show()
		label.modulate = Color.WHITE
	else:
		g._message(get_prompt())
		return
	g._update_held()
