extends StaticBody3D
## A marked place on a desk stays selectable after taking the peripheral away.
const Kit := preload("res://scripts/installation_kit.gd")
const SIZES := {"monitor": Vector3(0.615,0.358,0.06), "keyboard": Vector3(0.32,0.03,0.125), "mouse": Vector3(0.10,0.045,0.13)}
var device_type: String
var screen_material: Material
var device: Node3D
var marker: Label3D
var hit := CollisionShape3D.new()

func _ready() -> void:
	add_to_group("desk_slots")
	device = Kit.model(device_type)
	if screen_material:
		device.get_node("Screen").material_override = screen_material
	add_child(device)
	marker = Kit._tag(self,Kit.ITEMS[device_type],0,1,0,9,Kit.WHITE)
	add_child(hit)
	hit.shape = BoxShape3D.new()
	_set_occupied(true)

func _set_occupied(value: bool) -> void:
	device.visible = value
	marker.visible = not value
	var size: Vector3 = SIZES[device_type]
	if device_type == "monitor" and not value:
		size = Vector3(0.32,0.03,0.21)
	hit.shape.size = size
	hit.position.y = 0.282 if device_type=="monitor" and value else size.y*0.5

func get_prompt() -> String:
	var g := get_tree().get_first_node_in_group("game")
	var label: String = Kit.ITEMS[device_type]
	if device.visible:
		return "[R] Zabierz " + label if g.held_device == "" else "Miejsce zajęte · " + label
	return "[E / Q] Odłóż " + label if g.held_device == device_type else "Miejsce na sprzęt · " + label

func interact(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if not device.visible and g.held_device == device_type:
		g.held_device = ""
		_set_occupied(true)
		g._update_held()
	else:
		g._message(get_prompt())

func remove_item(_actor: Node) -> void:
	var g := get_tree().get_first_node_in_group("game")
	if device.visible and g.held_device == "":
		g.held_device = device_type
		_set_occupied(false)
		g._update_held()
	else:
		g._message(get_prompt())
