extends StaticBody3D
## The body, pull, tray and book travel together under the centre of the bench.
const Model := preload("res://scripts/pc_model.gd")
const TRAVEL := 0.395
const ORANGE := Color("ff773a")
var book := preload("res://scripts/post_book.gd").new()
var opened := false
var moving := false
var _closed_z: float

func _ready() -> void:
	name = "PostDrawer"
	_closed_z = position.z
	collision_mask = 0
	# Fixed housing below the apron. The tray moves towards the player (+Z).
	var housing := Node3D.new()
	housing.position = position
	get_parent().add_child(housing)
	Model._box(housing,0,69,-225,676,14,460,Model.INK)
	Model._box(housing,0,-66,-235,676,12,440,Model.INK)
	Model._box(housing,0,0,-449,676,138,12,Model.BLACK)
	for side in [-1,1]:
		Model._box(housing,side*332,4,-235,12,136,440,Model.INK)
		Model._box(housing,side*320,0,-230,12,32,418,Model.SLATE)
		Model._box(self,side*310,-5,-219,8,21,412,Model.METAL)
		Model._box(self,side*301,-7,-211,10,86,404,Model.SLATE)
		for z in [-360,-128]:
			Model._box(self,side*301,36,z,10,2,18,ORANGE)
	Model._box(self,0,-48,-209,594,8,400,Model.SLATE)
	Model._box(self,0,-42,-205,590,4,386,Color("19363c"))
	Model._box(self,0,-4,-406,596,82,10,Model.SLATE)
	for side in [-1,1]:
		Model._box(self,side*116,-29,-206,6,22,386,Model.SLATE)
		Model._box(self,side*121,0,21,16,19,32,Model.METAL)
	Model._box(self,0,0,0,664,116,20,Color("202e40"))
	Model._box(self,0,0,38,272,18,16,Model.METAL)
	Model._box(self,0,0,46,242,11,2,Model.INK)
	Model._box(self,-231,0,12,134,54,5,ORANGE)
	Model._tag(self,"POST",-231,0,16,37,Model.BLACK,true)
	for x in [188,214]:
		Model._box(self,x,0,12,15,13,4,ORANGE)
	Model._box(self,260,0,12,52,13,4,ORANGE)
	_hitbox(Vector3.ZERO,Vector3(0.664,0.116,0.032))
	_hitbox(Vector3(0,0,0.03),Vector3(0.272,0.022,0.032))
	_hitbox(Vector3(0,-0.047,-0.211),Vector3(0.612,0.014,0.406))
	book.position = Vector3(0,-0.04,-0.176)
	add_child(book)
	book.hide()

func _hitbox(center: Vector3, size: Vector3) -> void:
	var shape := CollisionShape3D.new()
	shape.position = center
	shape.shape = BoxShape3D.new()
	shape.shape.size = size
	add_child(shape)

func get_prompt() -> String:
	if moving:
		return "Szuflada POST"
	return "[E] Zamknij szufladę POST" if opened else "[E] Wysuń szufladę POST"

func interact(actor: Node) -> void:
	if moving:
		return
	if not opened:
		var offset := to_local(actor.global_position)
		if absf(offset.x)<0.66 and offset.z<TRAVEL+0.38:
			get_tree().get_first_node_in_group("game")._message("Cofnij się o krok, żeby wysunąć szufladę")
			return
	moving = true
	book.collision_layer = 0
	book.visible = not book.taken
	var slide := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	slide.tween_property(self,"position:z",_closed_z if opened else _closed_z+TRAVEL,0.44)
	await slide.finished
	opened = not opened
	moving = false
	book.visible = opened and not book.taken
	book.collision_layer = 1 if book.visible else 0
