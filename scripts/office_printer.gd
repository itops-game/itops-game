extends StaticBody3D
## C14 and RJ45 are handled by FieldWork just like a PC's rear ports.
const Power := preload("res://scripts/device_power.gd")
const Page := preload("res://scripts/print_page.gd")
const Printers := preload("res://scripts/printers.gd")
const Model := preload("res://scripts/printer_model.gd")
var ip := ""
var device_type := ""
var large := false
var display: Label3D
var link: MeshInstance3D
var exit_slot: Vector3
var output := []
var feeding := {}
var moving: Node3D
var top: Node3D
var reader: Control
var progress := 0.0

static func place(parent: Node3D, at: Vector3, copier: bool) -> Node3D:
	var unit := new()
	unit.large = copier
	unit.position = at
	parent.add_child(unit)
	return unit

func _ready() -> void:
	ip = "192.168.10.16" if large else "192.168.10.15"
	device_type = Printers.OFFICE[ip]
	name = device_type
	add_to_group("office_printers")
	set_meta("electrical",true)
	Model.build(self)
	refresh_display()
	set_process(false)

func connected() -> bool:
	return Power.live(self) and not get_meta("links",{}).is_empty()

func status() -> String:
	if not Power.live(self):
		return "Brak zasilania"
	if feeding:
		return "Drukowanie"
	if not connected():
		return "Brak LAN"
	if output.size()>=100:
		return "Pełna taca"
	return "Gotowa"

func refresh_display() -> void:
	display.text = status()+"\n"+ip if Power.live(self) else ""
	link.material_override.albedo_color = Power.GREEN if connected() else Power.OFF

func get_prompt() -> String:
	var action := "[E] Czytaj wydruk (%d)   [T] Złącza" % output.size() if output else "[E] Złącza"
	return device_type+"   •   "+status()+"   •   "+action

func interact(user: Node) -> void:
	if not output:
		user.field.open(self)
	elif not reader:
		var overlay := CanvasLayer.new()
		overlay.layer = 18
		add_child(overlay)
		reader = Page.new()
		overlay.add_child(reader)
		reader.begin(self,user)

func available() -> bool:
	return not feeding and connected() and output.size()<100

func feed(page: Dictionary) -> void:
	if not available():
		return
	feeding = page
	progress = 0.0
	moving = Page.paper(page)
	add_child(moving)
	moving.position = exit_slot-Vector3.BACK*0.149
	refresh_display()
	set_process(true)

func _process(delta: float) -> void:
	if not feeding or not Power.live(self):
		return
	# Once the printer has buffered a sheet, only a power loss stops its rollers.
	progress = minf(1.0,progress+delta/(1.05 if large else 1.45))
	moving.position.z = exit_slot.z-0.149+0.300*progress
	if progress<1:
		return
	output.append(feeding)
	feeding = {}
	if top:
		top.queue_free()
	top = moving
	moving = null
	_settle()
	refresh_display()
	if reader:
		reader.queue_redraw()
	set_process(false)

func _settle() -> void:
	var thickness := output.size()*0.00009
	$Stack.visible = output.size()>1
	$Stack.scale.y = maxf(0.1,thickness*1000)
	$Stack.position = exit_slot+Vector3(0,-0.012+thickness*0.5,0.151)
	if top:
		top.position = exit_slot+Vector3(0,-0.011+thickness,0.151)

func remove_sheet(index: int) -> void:
	var last := index==output.size()-1
	output.remove_at(index)
	if last:
		top.queue_free()
		top = null
		if output:
			top = Page.paper(output.back())
			add_child(top)
	_settle()
	refresh_display()
